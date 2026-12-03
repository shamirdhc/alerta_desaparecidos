import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ota_update/ota_update.dart';
import '../common/styles/styles.dart';
import '../core/config/app_distribution.dart';

/// ============================================================================
/// 🚀 APP UPDATE SERVICE: SISTEMA DE AUTO-ACTUALIZACIÓN IN-APP (OTA)
/// ============================================================================
/// Permite que los usuarios con el APK instalado reciban e instalen automáticamente
/// las nuevas versiones oficiales de la PNP sin necesidad de estar en Google Play Store:
/// 1. Detección automática en segundo plano (Firestore + Web fallback).
/// 2. Diálogo interactivo con notas de versión y mejoras críticas.
/// 3. Descarga nativa y apertura directa del instalador de Android en 1 toque.
/// 4. Preserva el 100% de datos locales, perfiles de familia, carnets y sesiones.

class AppUpdateInfo {
  final bool hasUpdate;
  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final String title;
  final String releaseNotes;
  final String apkUrl;
  final bool forceUpdate;
  final String? sha256;

  AppUpdateInfo({
    required this.hasUpdate,
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.title,
    required this.releaseNotes,
    required this.apkUrl,
    required this.forceUpdate,
    this.sha256,
  });

  factory AppUpdateInfo.noUpdate({
    required String currentVersion,
    required int currentBuild,
  }) {
    return AppUpdateInfo(
      hasUpdate: false,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      latestVersion: currentVersion,
      latestBuild: currentBuild,
      title: '',
      releaseNotes: '',
      apkUrl: '',
      forceUpdate: false,
      sha256: null,
    );
  }
}

class AppUpdateService {
  static const String fallbackJsonUrl = 'https://pnpalerta.web.app/version.json';
  static const String _kSnoozedBuildKey = 'ota_snoozed_build_v1';
  static const String _kSnoozedUntilMsKey = 'ota_snoozed_until_ms_v1';
  static bool _isChecking = false;
  static int? _lastPromptedBuild;

  @visibleForTesting
  static bool isSnoozedForBuild(
    int build, {
    required int? snoozedBuild,
    required int? snoozedUntilMs,
    DateTime? now,
  }) {
    if (snoozedBuild == null || snoozedUntilMs == null) return false;
    if (snoozedBuild != build) return false;
    final refMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return refMs < snoozedUntilMs;
  }

  static bool shouldNotifyForRemoteUpdate({
    required int currentBuild,
    required int remoteBuild,
    required bool supportsOta,
  }) {
    if (!supportsOta) return false;
    if (remoteBuild <= 0) return false;
    return remoteBuild > currentBuild;
  }

  static Future<void> _snoozeBuild(int build) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final untilMs =
          DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch;
      await prefs.setInt(_kSnoozedBuildKey, build);
      await prefs.setInt(_kSnoozedUntilMsKey, untilMs);
    } catch (_) {}
  }

  static Future<void> _clearSnooze() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kSnoozedBuildKey);
      await prefs.remove(_kSnoozedUntilMsKey);
    } catch (_) {}
  }

  /// Consulta si existe una versión superior disponible en la nube (exclusivo para `directOta`)
  static Future<AppUpdateInfo> checkForUpdate() async {
    String currentVersion = '1.1.9';
    int currentBuild = 19;

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      currentVersion = packageInfo.version;
      currentBuild = int.tryParse(packageInfo.buildNumber) ?? 19;
    } catch (e) {
      debugPrint('No se pudo leer package_info: $e');
    }

    if (!AppDistribution.supportsInAppApkOta) {
      return AppUpdateInfo.noUpdate(
        currentVersion: currentVersion,
        currentBuild: currentBuild,
      );
    }

    Map<String, dynamic>? remoteData;

    // 1. Intentar consultar en Firestore (más dinámico y configurable sin redespliegue)
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('version')
          .get()
          .timeout(const Duration(seconds: 4));

      if (doc.exists && doc.data() != null) {
        remoteData = doc.data();
      }
    } catch (e) {
      debugPrint('Aviso: Firestore config/version no accesible: $e');
    }

    // 2. Si falló Firestore, consultar fallback HTTP a version.json de Firebase Hosting
    if (remoteData == null) {
      try {
        final cacheBuster = DateTime.now().millisecondsSinceEpoch;
        final res = await http
            .get(
              Uri.parse('$fallbackJsonUrl?t=$cacheBuster'),
              headers: const {
                'Cache-Control': 'no-cache',
                'Pragma': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          remoteData = jsonDecode(res.body) as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('Aviso: Fallback version.json no accesible: $e');
      }
    }

    if (remoteData == null) {
      return AppUpdateInfo.noUpdate(
        currentVersion: currentVersion,
        currentBuild: currentBuild,
      );
    }

    List<String> supportedAbis = const [];
    if (!kIsWeb) {
      try {
        if (Platform.isAndroid) {
          final androidInfo = await DeviceInfoPlugin().androidInfo;
          supportedAbis = androidInfo.supportedAbis;
        }
      } catch (_) {}
    }

    return evaluateRemoteConfig(
      remoteData,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      supportedAbis: supportedAbis,
    );
  }

  /// Selecciona la URL y SHA-256 óptimo según la arquitectura del dispositivo Android
  /// con respaldo automático al APK universal.
  @visibleForTesting
  static ({String url, String? sha256}) selectApkArtifactForAbis(
    Map<String, dynamic> remoteData,
    List<String> supportedAbis,
  ) {
    final universalUrl = remoteData['apk_url']?.toString().trim();
    final fallbackUrl = (universalUrl != null && universalUrl.isNotEmpty)
        ? universalUrl
        : 'https://storage.googleapis.com/alerta-desaparecidos-pnp.firebasestorage.app/apks/alerta_desaparecidos_oficial.apk';
    final universalSha = remoteData['sha256']?.toString().trim();

    final rawAbiMap = remoteData['abi_artifacts'];
    if (rawAbiMap is Map && supportedAbis.isNotEmpty) {
      for (final abi in supportedAbis) {
        final entry = rawAbiMap[abi];
        if (entry is Map) {
          final url = entry['url']?.toString().trim() ?? '';
          if (url.isNotEmpty) {
            final abiSha = entry['sha256']?.toString().trim();
            return (
              url: url,
              sha256: (abiSha != null && abiSha.isNotEmpty) ? abiSha : universalSha,
            );
          }
        }
      }
    }

    return (
      url: fallbackUrl,
      sha256: (universalSha != null && universalSha.isNotEmpty) ? universalSha : null,
    );
  }

  /// Agrega parámetros de invalidación de caché para evitar descargas obsoletas en CDN/OkHttp.
  @visibleForTesting
  static String buildCacheBustedApkUrl(
    String rawUrl, {
    required String version,
    required int build,
  }) {
    final parsed = Uri.tryParse(rawUrl.trim());
    if (parsed == null || parsed.scheme.isEmpty) return rawUrl.trim();
    final qp = Map<String, String>.from(parsed.queryParameters);
    qp['v'] = '${build}_$version';
    return parsed.replace(queryParameters: qp).toString();
  }

  /// Genera un nombre de APK versionado para evitar colisiones con archivos OTA previos.
  @visibleForTesting
  static String buildDestinationFilename({
    required String version,
    required int build,
  }) {
    final safeVersion = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    return 'alerta_desaparecidos_v${safeVersion}_b$build.apk';
  }

  /// Evalúa los metadatos remotos de versión comparándolos contra la versión instalada.
  @visibleForTesting
  static AppUpdateInfo evaluateRemoteConfig(
    Map<String, dynamic> remoteData, {
    required String currentVersion,
    required int currentBuild,
    List<String> supportedAbis = const [],
  }) {
    final String latestVersion =
        remoteData['version']?.toString() ?? currentVersion;
    final int latestBuild =
        int.tryParse(remoteData['build_number']?.toString() ?? '') ??
            currentBuild;
    final String title =
        remoteData['title']?.toString() ?? 'Nueva Actualización Disponible';
    final String releaseNotes = remoteData['release_notes']?.toString() ??
        '• Mejoras de rendimiento y seguridad.\n• Actualización de la plataforma ciudadana de búsqueda.';
    final selectedArtifact = selectApkArtifactForAbis(remoteData, supportedAbis);
    final bool forceUpdate = remoteData['force_update'] == true;

    final bool hasUpdate = (latestBuild > currentBuild) ||
        (latestVersion != currentVersion &&
            _compareVersions(latestVersion, currentVersion) > 0);

    return AppUpdateInfo(
      hasUpdate: hasUpdate,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      title: title,
      releaseNotes: releaseNotes,
      apkUrl: selectedArtifact.url,
      forceUpdate: forceUpdate,
      sha256: selectedArtifact.sha256,
    );
  }

  /// Compara dos versiones semánticas (ej: "1.0.8" vs "1.0.7")
  static int _compareVersions(String v1, String v2) {
    try {
      final p1 = v1.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      final p2 = v2.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      for (int i = 0; i < 3; i++) {
        final n1 = i < p1.length ? p1[i] : 0;
        final n2 = i < p2.length ? p2[i] : 0;
        if (n1 > n2) return 1;
        if (n1 < n2) return -1;
      }
    } catch (_) {}
    return 0;
  }

  /// Verifica y abre el diálogo si hay una actualización pendiente (deshabilitado en Google Play / iOS)
  static Future<void> checkAndPromptIfAvailable(
    BuildContext context, {
    bool isManualCheck = false,
    bool fromNotification = false,
  }) async {
    if (!AppDistribution.supportsInAppApkOta) {
      if ((isManualCheck || fromNotification) && context.mounted) {
        final sem = context.semantic;
        final isStore = AppDistribution.isManagedStore;
        final storeLabel = AppDistribution.current == StoreChannel.appStore
            ? 'App Store'
            : 'Google Play';
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: sem.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.modalRadius,
              side: BorderSide(color: sem.borderHairline),
            ),
            title: Row(
              children: [
                Icon(Icons.verified_rounded, color: sem.foundEmerald, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isStore ? 'Actualizaciones vía $storeLabel' : 'Versión Web al Día',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: sem.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              isStore
                  ? 'Las actualizaciones de esta aplicación se verifican y distribuyen exclusivamente a través de $storeLabel.'
                  : 'La versión web progresiva se actualiza automáticamente al recargar la página.',
              style: TextStyle(fontSize: 13.5, height: 1.4, color: sem.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Entendido', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
      return;
    }

    if (_isChecking) return;

    _isChecking = true;
    try {
      final info = await checkForUpdate();
      _isChecking = false;

      if (!context.mounted) return;

      if (info.hasUpdate) {
        if (isManualCheck || fromNotification) {
          await _clearSnooze();
        } else if (!info.forceUpdate) {
          if (_lastPromptedBuild != null &&
              info.latestBuild <= _lastPromptedBuild!) {
            return;
          }
          try {
            final prefs = await SharedPreferences.getInstance();
            final snoozedBuild = prefs.getInt(_kSnoozedBuildKey);
            final snoozedUntilMs = prefs.getInt(_kSnoozedUntilMsKey);
            if (isSnoozedForBuild(
              info.latestBuild,
              snoozedBuild: snoozedBuild,
              snoozedUntilMs: snoozedUntilMs,
            )) {
              return;
            }
          } catch (_) {}
        }
        _lastPromptedBuild = info.latestBuild;
        if (!context.mounted) return;
        showUpdateDialog(context, info);
      } else if (isManualCheck || fromNotification) {
        final sem = context.semantic;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: sem.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.modalRadius,
              side: BorderSide(color: sem.borderHairline),
            ),
            title: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: sem.foundEmerald, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aplicación al Día',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: sem.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cuentas con la versión más reciente instalada:\nv${info.currentVersion} (Compilación #${info.currentBuild})',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: sem.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: sem.foundEmerald.withValues(alpha: 0.10),
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(
                      color: sem.foundEmerald.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shield_rounded, size: 16, color: sem.foundEmerald),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Sincronizado con la Red Solidaria de Búsqueda',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: sem.foundEmerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Aceptar', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      _isChecking = false;
      debugPrint('Error en checkAndPromptIfAvailable: $e');
    }
  }

  /// Muestra el modal interactivo de actualización con progreso de descarga en vivo
  static void showUpdateDialog(BuildContext context, AppUpdateInfo info) {
    showModalBottomSheet(
      context: context,
      isDismissible: !info.forceUpdate,
      enableDrag: !info.forceUpdate,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final sem = ctx.semantic;
        double? downloadProgress; // null = no descargando, 0.0 a 1.0 = porcentaje
        String statusMessage = 'Presiona "Actualizar Ahora" para iniciar la instalación.';
        bool isInstalling = false;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void executeOtaInstall() {
              if (!AppDistribution.supportsInAppApkOta) {
                Navigator.pop(ctx);
                return;
              }
              final downloadUrl = buildCacheBustedApkUrl(
                info.apkUrl,
                version: info.latestVersion,
                build: info.latestBuild,
              );
              final destinationFilename = buildDestinationFilename(
                version: info.latestVersion,
                build: info.latestBuild,
              );

              if (kIsWeb) {
                // En web se actualiza al recargar
                launchUrl(Uri.parse(downloadUrl), mode: LaunchMode.externalApplication);
                return;
              }

              if (Platform.isAndroid) {
                try {
                  setModalState(() {
                    downloadProgress = 0.05;
                    statusMessage = 'Conectando con el servidor de descargas...';
                  });

                  final validSha256 = (info.sha256 != null && info.sha256!.length == 64)
                      ? info.sha256
                      : null;

                  OtaUpdate().execute(
                    downloadUrl,
                    headers: const {
                      'Cache-Control': 'no-cache, no-store, must-revalidate',
                      'Pragma': 'no-cache',
                    },
                    destinationFilename: destinationFilename,
                    sha256checksum: validSha256,
                  ).listen(
                    (OtaEvent event) {
                      switch (event.status) {
                        case OtaStatus.DOWNLOADING:
                          final p = double.tryParse(event.value ?? '0') ?? 0.0;
                          setModalState(() {
                            downloadProgress = (p / 100.0).clamp(0.0, 1.0);
                            statusMessage = 'Descargando paquete... ${p.toInt()}%';
                          });
                          break;
                        case OtaStatus.INSTALLING:
                          setModalState(() {
                            downloadProgress = 1.0;
                            isInstalling = true;
                            statusMessage = 'Integridad verificada. Abriendo instalador...';
                          });
                          break;
                        case OtaStatus.CHECKSUM_ERROR:
                        case OtaStatus.INSTALLATION_ERROR:
                          debugPrint('🚨 Error de integridad OTA: ${event.status}');
                          setModalState(() {
                            downloadProgress = null;
                            isInstalling = false;
                            statusMessage = 'Error de verificación SHA-256: archivo alterado o incompleto. Intenta de nuevo.';
                          });
                          break;
                        case OtaStatus.ALREADY_RUNNING_ERROR:
                        case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                        case OtaStatus.INTERNAL_ERROR:
                        case OtaStatus.DOWNLOAD_ERROR:
                        default:
                          debugPrint('Aviso en OTA: ${event.status} -> Fallback');
                          setModalState(() {
                            downloadProgress = null;
                            statusMessage = 'Descarga directa iniciada en el navegador.';
                          });
                          launchUrl(Uri.parse(downloadUrl), mode: LaunchMode.externalApplication);
                          break;
                      }
                    },
                    onError: (err) {
                      debugPrint('Error en stream OTA: $err -> Fallback');
                      setModalState(() {
                        downloadProgress = null;
                        statusMessage = 'Descarga directa iniciada en el navegador.';
                      });
                      launchUrl(Uri.parse(downloadUrl), mode: LaunchMode.externalApplication);
                    },
                  );
                } catch (e) {
                  debugPrint('Excepción iniciando OTA: $e');
                  launchUrl(Uri.parse(downloadUrl), mode: LaunchMode.externalApplication);
                }
              } else {
                // Otras plataformas
                launchUrl(Uri.parse(downloadUrl), mode: LaunchMode.externalApplication);
              }
            }

            return SafeArea(
              child: Container(
                margin: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: sem.surfaceCard,
                  borderRadius: AppRadii.modalRadius,
                  border: Border.all(
                    color: AppColors.goldSoftBorder,
                    width: AppBorders.hairline,
                  ),
                  boxShadow: AppShadows.hero(isDark: isDark),
                ),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Cabecera con Insignia
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: AppColors.policeHeroGradient,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.goldSoftBorder),
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: AppColors.goldLight,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: sem.actionSoftBg,
                                  borderRadius: BorderRadius.circular(AppRadii.xs),
                                  border: Border.all(
                                    color: sem.actionPrimary.withValues(alpha: 0.4),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  'ACTUALIZACIÓN DISPONIBLE',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: sem.actionPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                info.title,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Comparativa de versión
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(color: sem.borderHairline),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Versión instalada:',
                                  style: TextStyle(fontSize: 11, color: sem.textMuted),
                                ),
                                Text(
                                  'v${info.currentVersion}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: sem.actionPrimary,
                            size: 20,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Nueva versión:',
                                  style: TextStyle(fontSize: 11, color: sem.textMuted),
                                ),
                                Text(
                                  'v${info.latestVersion}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: sem.actionPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Novedades
                    Text(
                      'Novedades y mejoras incluidas:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: sem.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(color: sem.borderHairline),
                      ),
                      child: Text(
                        info.releaseNotes,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: sem.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Barra de progreso interactiva durante la descarga
                    if (downloadProgress != null) ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: AppRadii.inputRadius,
                            child: LinearProgressIndicator(
                              value: downloadProgress,
                              minHeight: 10,
                              backgroundColor: sem.borderHairline,
                              color: sem.actionPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                statusMessage,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${((downloadProgress ?? 0) * 100).toInt()}%',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: sem.actionPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ] else ...[
                      Text(
                        statusMessage,
                        style: TextStyle(fontSize: 11.5, color: sem.textMuted),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Botones de acción
                    Row(
                      children: [
                        if (!info.forceUpdate && downloadProgress == null) ...[
                          Expanded(
                            flex: 2,
                            child: OutlinedButton(
                              onPressed: () {
                                _snoozeBuild(info.latestBuild);
                                Navigator.pop(ctx);
                              },
                              style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                              child: const Text('Más tarde'),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            onPressed: (downloadProgress != null && !isInstalling) ? null : executeOtaInstall,
                            icon: const Icon(Icons.download_rounded, size: 20),
                            label: Text(
                              downloadProgress != null
                                  ? (isInstalling ? 'Instalando...' : 'Descargando...')
                                  : 'Actualizar Ahora',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                              ),
                            ),
                            style: AppButtonStyles.primaryButtonStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
