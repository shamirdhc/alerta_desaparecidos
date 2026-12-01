import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import '../../helpers/database_helpers.dart';
import '../../services/fcm_notification_service.dart';
import '../../services/gps_location_service.dart';
import '../../services/session_service.dart';
import '../../services/spectator_mode_service.dart';
import '../../services/pwa_install_service.dart';
import 'modern_login_screen.dart';
import '../common_widgets/language_selector_toggle.dart';
import '../common_widgets/adaptive_command_scaffold.dart';
import '../../common/localization/app_strings.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../common/assets/app_assets.dart';
import '../../core/performance/adaptive_performance_service.dart';

/// Pantalla Oficial de Bienvenida y Configuración Rápida Ciudadana.
/// Reemplaza el antiguo flujo de dos pantallas (Welcome + Login Google).
/// Solicita una única vez en la primera instalación:
/// 1. Nombres
/// 2. Apellidos
/// 3. Número de Celular (9 dígitos)
/// 4. Ubicación de Alerta: Departamento, Provincia y Distrito (con auto-detección GPS).
/// Permite ingresar al instante a la plataforma sin necesidad de contraseña ni correos.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  // Animaciones de entrada
  late AnimationController _fadeController;
  late AnimationController _floatController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _floatAnimation;

  // Controladores de texto
  final TextEditingController _nombresController = TextEditingController();
  final TextEditingController _apellidosController = TextEditingController();
  final TextEditingController _celularController = TextEditingController();

  // Helper de Ubigeo
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<Map<String, dynamic>> _departamentos = [];
  List<Map<String, dynamic>> _provincias = [];
  List<Map<String, dynamic>> _distritos = [];

  Map<String, dynamic>? _selectedDep;
  Map<String, dynamic>? _selectedProv;
  Map<String, dynamic>? _selectedDist;

  bool _isDetectingGps = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadInitialData();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      PwaInstallService.checkAndShowAutoInstallPrompt(
        context,
        delay: const Duration(seconds: 4),
      );
    });
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );

    _floatController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    );
    AdaptivePerformanceService.repeatIfAmbient(_floatController, reverse: true);

    _floatAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.04),
    ).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );

    _fadeController.forward();
  }

  Future<void> _loadInitialData() async {
    try {
      final deps = await _dbHelper.getDepartamentos();
      if (!mounted) return;

      setState(() {
        _departamentos = deps;
      });

      // Intentar auto-seleccionar si hay una ubicación GPS guardada previamente
      final loc = await GpsLocationService.getSavedLocation();
      if (loc != null && mounted && deps.isNotEmpty) {
        _applyDetectedLocation(loc.departamento, loc.provincia, loc.distrito);
      }
    } catch (e) {
      debugPrint('Aviso cargando ubigeo inicial: $e');
    }
  }

  Future<void> _applyDetectedLocation(String deptName, String provName, [String? distName]) async {
    if (_departamentos.isEmpty) {
      final deps = await _dbHelper.getDepartamentos();
      if (!mounted) return;
      setState(() => _departamentos = deps);
    }
    if (_departamentos.isEmpty) return;

    final depMatch = _departamentos.firstWhere(
      (d) => GpsLocationService.matches(d['name'].toString(), deptName),
      orElse: () => <String, dynamic>{},
    );

    if (depMatch.isNotEmpty && depMatch['id'] != null) {
      final depId = depMatch['id'].toString();
      final provs = await _dbHelper.getProvincias(depId);
      if (!mounted) return;

      Map<String, dynamic>? provMatch;
      if (provName.isNotEmpty) {
        provMatch = provs.firstWhere(
          (p) => GpsLocationService.matches(p['name'].toString(), provName),
          orElse: () => <String, dynamic>{},
        );
      }

      List<Map<String, dynamic>> dists = [];
      Map<String, dynamic>? distMatch;

      if (provMatch != null && provMatch.isNotEmpty && provMatch['id'] != null) {
        final provId = provMatch['id'].toString();
        dists = await _dbHelper.getDistritos(provId);
        if (distName != null && distName.isNotEmpty && dists.isNotEmpty) {
          final normTargetDist = GpsLocationService.normalize(distName);

          // 1. Coincidencia exacta normalizada
          distMatch = dists.firstWhere(
            (dist) => GpsLocationService.normalize(dist['name'].toString()) == normTargetDist,
            orElse: () => <String, dynamic>{},
          );

          // 2. Coincidencia por palabra completa dentro del objetivo (ej. "Talavera" en "Talavera de la Reyna")
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                final regex = RegExp(r'\b' + RegExp.escape(dNorm) + r'\b');
                return regex.hasMatch(normTargetDist);
              },
              orElse: () => <String, dynamic>{},
            );
          }

          // 3. Coincidencia inversa de palabra completa (ej. objetivo "Talavera" en nombre de distrito)
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                final regex = RegExp(r'\b' + RegExp.escape(normTargetDist) + r'\b');
                return regex.hasMatch(dNorm);
              },
              orElse: () => <String, dynamic>{},
            );
          }

          // 4. Subcadena bidireccional tolerante
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                return normTargetDist.contains(dNorm) || dNorm.contains(normTargetDist);
              },
              orElse: () => <String, dynamic>{},
            );
          }
        }
      }

      setState(() {
        _selectedDep = depMatch;
        _provincias = provs;
        _selectedProv = (provMatch != null && provMatch.isNotEmpty) ? provMatch : null;
        _distritos = dists;
        _selectedDist = (distMatch != null && distMatch.isNotEmpty) ? distMatch : null;
      });
    }
  }

  Future<void> _detectGpsLocation() async {
    setState(() => _isDetectingGps = true);
    HapticFeedback.lightImpact();

    try {
      final loc = await GpsLocationService.getCurrentLocation(requestPermission: true);
      if (loc != null && loc.departamento.isNotEmpty) {
        await _applyDetectedLocation(loc.departamento, loc.provincia, loc.distrito);
        if (mounted) {
          final distText = loc.distrito.isNotEmpty ? ' • ${loc.distrito}' : '';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ubicación detectada: ${loc.departamento} • ${loc.provincia}$distText',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.successColor,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.tileRadius),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo obtener el GPS exacto. Selecciona tu ubicación manualmente.'),
              backgroundColor: AppColors.warningColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aviso GPS: $e. Elige tu zona en los selectores.'),
            backgroundColor: AppColors.warningColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  Future<void> _onDepartamentoSelected(Map<String, dynamic> dep) async {
    final depId = dep['id'].toString();
    setState(() {
      _selectedDep = dep;
      _selectedProv = null;
      _selectedDist = null;
      _provincias = [];
      _distritos = [];
    });

    try {
      final provs = await _dbHelper.getProvincias(depId);
      if (mounted) {
        setState(() {
          _provincias = provs;
        });
      }
    } catch (e) {
      debugPrint('Error cargando provincias: $e');
    }
  }

  Future<void> _onProvinciaSelected(Map<String, dynamic> prov) async {
    final provId = prov['id'].toString();
    setState(() {
      _selectedProv = prov;
      _selectedDist = null;
      _distritos = [];
    });

    try {
      final dists = await _dbHelper.getDistritos(provId);
      if (mounted) {
        setState(() {
          _distritos = dists;
        });
      }
    } catch (e) {
      debugPrint('Error cargando distritos: $e');
    }
  }

  Future<void> _submitOnboarding() async {
    final nombres = _nombresController.text.trim();
    final apellidos = _apellidosController.text.trim();
    final celular = _celularController.text.trim();

    if (nombres.length < 2) {
      _showWarningSnackBar('Por favor, ingresa tus nombres completos.');
      return;
    }

    if (apellidos.length < 2) {
      _showWarningSnackBar('Por favor, ingresa tus apellidos completos.');
      return;
    }

    if (celular.length != 9 || !celular.startsWith('9')) {
      _showWarningSnackBar('Ingresa un número de celular válido de 9 dígitos (inicia con 9).');
      return;
    }

    if (_selectedDep == null || _selectedProv == null || _selectedDist == null) {
      _showWarningSnackBar('Por favor, selecciona tu Departamento, Provincia y Distrito de alerta.');
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    final depName = _selectedDep!['name'].toString().trim().toUpperCase();
    final provName = _selectedProv!['name'].toString().trim();
    final distName = _selectedDist!['name'].toString().trim();
    final fullName = '$nombres $apellidos'.trim();

    try {
      // 1. Autenticación anónima silenciosa garantizada
      final User? user = await SessionService.ensureFirebaseAuth();
      try {
        await user?.updateDisplayName(fullName);
      } catch (_) {}

      final String effectiveUid = user?.uid ?? 'citizen_${DateTime.now().millisecondsSinceEpoch}';

      // 2. Persistir localmente en SharedPreferences de forma inmediata (Offline-First)
      await SessionService.saveUserSession(
        userRole: 'citizen',
        userId: effectiveUid,
        phoneNumber: celular,
        userName: fullName,
        nombres: nombres,
        apellidos: apellidos,
        departamento: depName,
        provincia: provName,
        distrito: distName,
        markOnboardingCompleted: true,
      );

      // Guardar también en ubicación GPS para filtros del feed
      await GpsLocationService.saveLocation(depName, provName, distrito: distName);
      unawaited(FCMNotificationService().syncCurrentSessionAndPreferences());

      // 3. Sincronizar en Firestore con la colección 'ciudadanos'
      try {
        await FirebaseFirestore.instance.collection('ciudadanos').doc(effectiveUid).set({
          'uid': effectiveUid,
          'nombres': nombres,
          'apellidos': apellidos,
          'nombre_completo': fullName,
          'celular': celular,
          'telefono': celular,
          'departamento': depName,
          'provincia': provName,
          'distrito': distName,
          'fecha_registro': FieldValue.serverTimestamp(),
          'origen_registro': 'onboarding_ciudadano_rapido',
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
      } catch (firestoreError) {
        debugPrint('⚠️ [FIRESTORE SYNC] Aviso al sincronizar perfil: $firestoreError');
      }

      if (!mounted) return;

      // 4. Navegación directa al inicio ciudadano eliminando el historial
      Navigator.of(context).pushNamedAndRemoveUntil('/citizen_home', (route) => false);
    } catch (e) {
      debugPrint('Error durante onboarding: $e');
      if (mounted) {
        _showWarningSnackBar('Ocurrió un inconveniente: $e. Reintenta por favor.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _enterAsExplorer() async {
    setState(() => _isSubmitting = true);
    HapticFeedback.lightImpact();

    try {
      await SpectatorModeService.enterSpectatorMode(context);
    } catch (e) {
      debugPrint('Error entrando en modo explorador: $e');
      if (mounted) {
        _showWarningSnackBar('Inconveniente al iniciar modo explorador. Reintenta por favor.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showWarningSnackBar(String message) {
    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _openSelectorModal({
    required String title,
    required List<Map<String, dynamic>> items,
    required Function(Map<String, dynamic>) onSelected,
  }) async {
    if (items.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String filter = '';
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final filteredItems = items.where((it) {
              final name = it['name']?.toString().toLowerCase() ?? '';
              return name.contains(filter.toLowerCase());
            }).toList();

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Container(
              height: MediaQuery.of(context).size.height * 0.72,
              decoration: BoxDecoration(
                color: AppColors.surfaceDarkElevated,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.modal + 6),
                ),
                border: Border(
                  top: BorderSide(
                    color: AppColors.accentColor.withValues(alpha: 0.35),
                    width: AppBorders.hairline,
                  ),
                ),
              ),
              child: Column(
                children: [
                  // Barra de arrastre
                  Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),

                  // Título
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                  ),

                  // Buscador predictivo rápido
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.08),
                        hintText: 'Buscar en la lista...',
                        hintStyle: const TextStyle(color: Colors.white54, fontSize: 13.5),
                        prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadii.heroRadius,
                          borderSide: const BorderSide(
                            color: AppColors.accentColor,
                            width: AppBorders.focus,
                          ),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() => filter = val.trim());
                      },
                    ),
                  ),

                  // Lista scrolleable
                  Expanded(
                    child: filteredItems.isEmpty
                        ? const Center(
                            child: Text(
                              'No se encontraron coincidencias',
                              style: TextStyle(color: Colors.white54, fontSize: 13.5),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: filteredItems.length,
                            separatorBuilder: (_, __) => Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
                            itemBuilder: (_, index) {
                              final item = filteredItems[index];
                              final itemName = item['name']?.toString() ?? '';
                              return ListTile(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                title: Text(
                                  itemName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 18),
                                onTap: () {
                                  Navigator.pop(modalCtx);
                                  onSelected(item);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
          },
        );
      },
    );
  }

  void _navigateToPoliceLogin() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ModernLoginScreen()),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _floatController.dispose();
    _nombresController.dispose();
    _apellidosController.dispose();
    _celularController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isQuechua = strings.isQuechua;
    final isDesktop = AdaptiveCommandScaffold.isDesktopViewport(context);

    return Scaffold(
      backgroundColor: AppColors.sidebarBottom,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (isDesktop) ...[
            Positioned.fill(
              child: Image.asset(
                AppAssets.imageWelcomeHeroWeb,
                fit: BoxFit.cover,
                alignment: const Alignment(0.22, -0.08),
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const DecoratedBox(
                  decoration: BoxDecoration(gradient: AppColors.sidebarGradient),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      AppColors.sidebarBottom.withValues(alpha: 0.94),
                      const Color(0xCC091C2A),
                      const Color(0x470E2336),
                      AppColors.sidebarBottom.withValues(alpha: 0.86),
                    ],
                    stops: const [0.0, 0.34, 0.62, 1.0],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.sidebarBottom.withValues(alpha: 0.45),
                      Colors.transparent,
                      AppColors.sidebarBottom.withValues(alpha: 0.85),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ] else
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.sidebarGradient),
              ),
            ),
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: isDesktop
                  ? _buildDesktopSplitWelcome(isQuechua)
                  : _buildMobileWelcome(isQuechua),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSplitWelcome(bool isQuechua) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
      child: Row(
        children: [
          // Columna Izquierda: Misión + Acceso 1-Tap de Emergencia
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(right: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: _buildHeaderInsignia(isQuechua)),
                      const SizedBox(width: 12),
                      const LanguageSelectorToggle(),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ALERTA TEMPRANA · D.L. N° 1428',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.2,
                                color: AppColors.accentColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            RichText(
                              text: TextSpan(
                                style: const TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 42,
                                  fontWeight: FontWeight.w800,
                                  height: 1.08,
                                  letterSpacing: -0.8,
                                ),
                                children: [
                                  TextSpan(
                                    text: isQuechua ? 'CHINKASQA\n' : 'ALERTA\n',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  TextSpan(
                                    text: isQuechua ? 'RUNAKUNATA\n' : 'DESAPARECIDOS\n',
                                    style: const TextStyle(color: AppColors.accentColor),
                                  ),
                                  TextSpan(
                                    text: isQuechua ? 'MASKAY' : 'PERÚ 24/7',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.sidebarBottom.withValues(alpha: 0.56),
                                borderRadius: AppRadii.cardRadius,
                                border: Border.all(
                                  color: AppColors.goldSoftBorder.withValues(alpha: 0.28),
                                  width: AppBorders.hairline,
                                ),
                              ),
                              child: Text(
                                isQuechua
                                    ? 'Llaqtanchispi chinkasqa runakunata utqay maskanapaq, pistas apachinapaq hinaspa ayllu waqaychanapaq.'
                                    : 'Consulta alertas AMBER en tiempo real, aporta pistas georreferenciadas y ubica tu comisaría más cercana sin demoras.',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: AppColors.sidebarItemFg,
                                  height: 1.48,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildEmergencyOneTapButton(isQuechua),
                          ],
                        ),
                      ),
                    ],
                  ),
                  _buildFooterAndPoliceLink(isQuechua),
                ],
              ),
            ),
          ),

          // Columna Derecha: Emblema Renovado + Tarjeta de Registro Ciudadano Local
          Expanded(
            flex: 5,
            child: Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _build3DAnimatedLogo(size: 84),
                      const SizedBox(height: 14),
                      _buildQuickRegistrationCard(isQuechua),
                      const SizedBox(height: 16),
                      _buildEnterButton(isQuechua),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileWelcome(bool isQuechua) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: _buildHeaderInsignia(isQuechua)),
                  const SizedBox(width: 8),
                  const LanguageSelectorToggle(),
                ],
              ),
              const SizedBox(height: 18),
              _build3DAnimatedLogo(),
              const SizedBox(height: 14),
              _buildTitleAndSubtitle(isQuechua),
              const SizedBox(height: 18),
              // Acceso de Emergencia 1-Tap arriba del formulario (Crisis UX)
              _buildEmergencyOneTapButton(isQuechua),
              const SizedBox(height: 16),
              _buildDividerOr(isQuechua),
              const SizedBox(height: 16),
              _buildQuickRegistrationCard(isQuechua),
              const SizedBox(height: 18),
              _buildEnterButton(isQuechua),
              const SizedBox(height: 20),
              _buildFooterAndPoliceLink(isQuechua),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyOneTapButton(bool isQuechua) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isSubmitting ? null : _enterAsExplorer,
        icon: const Icon(Icons.campaign_rounded, size: 22),
        label: Text(
          isQuechua
              ? 'UTQAY YAYKUY · CHINKASQAKUNATA QHAWAY'
              : '¿EMERGENCIA? VER ALERTAS ACTIVAS AHORA',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.errorColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderInsignia(bool isQuechua) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
      decoration: BoxDecoration(
        color: AppColors.sidebarBottom.withValues(alpha: 0.72),
        borderRadius: AppRadii.pillRadius,
        border: Border.all(
          color: AppColors.accentColor.withValues(alpha: 0.55),
          width: AppBorders.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldLight, width: 1.0),
            ),
            child: ClipOval(
              child: Image.asset(
                AppAssets.iconAppPolice,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.shield_rounded,
                  color: AppColors.accentColor,
                  size: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              isQuechua
                  ? 'LLAQTAP UTQAY WILLAKUYNIN • PERÚ'
                  : 'RED CIUDADANA DE ALERTA TEMPRANA • PERÚ',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.sidebarActiveFg,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3DAnimatedLogo({double size = 128}) {
    return SlideTransition(
      position: _floatAnimation,
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.policeHeroGradient,
            border: Border.all(
              color: AppColors.accentColor.withValues(alpha: 0.9),
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.accentColor.withValues(alpha: 0.28),
                blurRadius: 30,
                spreadRadius: 3,
                offset: const Offset(0, 6),
              ),
              const BoxShadow(
                color: Colors.black87,
                blurRadius: 20,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              AppAssets.iconAppPolice,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) {
                  return child;
                }
                return Center(
                  child: Icon(
                    Icons.shield_rounded,
                    color: AppColors.accentColor,
                    size: size * 0.42,
                  ),
                );
              },
              errorBuilder: (_, __, ___) => Center(
                child: Icon(
                  Icons.shield_rounded,
                  color: AppColors.accentColor,
                  size: size * 0.42,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleAndSubtitle(bool isQuechua) {
    return Column(
      children: [
        Text(
          isQuechua ? 'CHINKASQA RUNAKUNA WILLAY' : 'ALERTA DESAPARECIDOS',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.4,
            shadows: [
              Shadow(color: Colors.black54, offset: Offset(0, 3), blurRadius: 8),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: AppRadii.inputRadius,
            border: Border.all(
              color: AppColors.accentColor.withValues(alpha: 0.28),
              width: AppBorders.hairline,
            ),
          ),
          child: Text(
            isQuechua
                ? 'Llaqtanchispi chinkasqa runakunata maskanapaq utqay willakuy'
                : 'Red Ciudadana de Búsqueda y Alerta Colaborativa',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.sidebarActiveFg,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            isQuechua
                ? 'Allin yanapakuyta chaskinaykipaq sutiykita, maypi kasqaykita qillqaykuy. Huk kutillatam ruwanki.'
                : 'Para brindarte alertas inmediatas de tu zona y una atención rápida ante emergencias, indícanos tus datos básicos una sola vez.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickRegistrationCard(bool isQuechua) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.sidebarBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.elevated(isDark: true),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_pin_rounded, color: AppColors.accentColor, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                isQuechua
                    ? 'Yanapaq Llaqtamasipa Willakuynin'
                    : 'Datos del Ciudadano Colaborador',
                style: const TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Nombres
          _buildTextField(
            controller: _nombresController,
            label: isQuechua ? 'Sutiykikuna (Nombres)' : 'Nombres',
            hint: isQuechua ? 'Ej. Juan Carlos' : 'Ej. Juan Carlos',
            icon: Icons.person_outline_rounded,
            capitalization: TextCapitalization.words,
          ),

          const SizedBox(height: 12),

          // Apellidos
          _buildTextField(
            controller: _apellidosController,
            label: isQuechua ? 'Ayllu sutiykikuna (Apellidos)' : 'Apellidos',
            hint: isQuechua ? 'Ej. Pérez Quispe' : 'Ej. Pérez Quispe',
            icon: Icons.badge_outlined,
            capitalization: TextCapitalization.words,
          ),

          const SizedBox(height: 12),

          // Celular
          _buildTextField(
            controller: _celularController,
            label: isQuechua ? 'Karu rimana yupay (Celular)' : 'Número de Celular',
            hint: '987 654 321',
            icon: Icons.phone_android_rounded,
            prefixText: '+51 ',
            keyboardType: TextInputType.phone,
            maxLength: 9,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),

          const SizedBox(height: 18),
          Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
          const SizedBox(height: 16),

          // Cabecera de Ubicación Territorial con Botón GPS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: AppColors.successColor, size: 19),
                  const SizedBox(width: 6),
                  Text(
                    isQuechua ? 'Maypi kasqayki kiti' : 'Tu Zona de Alerta',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: _isDetectingGps ? null : _detectGpsLocation,
                borderRadius: AppRadii.tileRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.successColor.withValues(alpha: 0.16),
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(
                      color: AppColors.successColor.withValues(alpha: 0.45),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isDetectingGps)
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.successLight,
                          ),
                        )
                      else
                        const Icon(
                          Icons.my_location_rounded,
                          color: AppColors.successLight,
                          size: 14,
                        ),
                      const SizedBox(width: 6),
                      Text(
                        isQuechua ? 'GPS tariy' : 'Auto-detectar GPS',
                        style: const TextStyle(
                          color: AppColors.successLight,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 1. Selector Departamento
          _buildSelectorTile(
            label: isQuechua ? 'Suyu (Departamento)' : 'Departamento',
            value: _selectedDep?['name']?.toString() ?? (isQuechua ? 'Suyuta akllay' : 'Seleccionar Departamento'),
            isSelected: _selectedDep != null,
            icon: Icons.map_rounded,
            onTap: () {
              _openSelectorModal(
                title: isQuechua ? 'Suyuta akllay' : 'Seleccionar Departamento',
                items: _departamentos,
                onSelected: (dep) => _onDepartamentoSelected(dep),
              );
            },
          ),

          const SizedBox(height: 10),

          // 2. Selector Provincia
          _buildSelectorTile(
            label: isQuechua ? 'Wamani (Provincia)' : 'Provincia',
            value: _selectedProv?['name']?.toString() ?? (isQuechua ? 'Wamanita akllay' : 'Seleccionar Provincia'),
            isSelected: _selectedProv != null,
            icon: Icons.holiday_village_rounded,
            isEnabled: _selectedDep != null,
            onTap: () {
              if (_selectedDep == null) {
                _showWarningSnackBar(isQuechua ? 'Ñawpaqtaqa huk suyuta akllay.' : 'Elige primero un Departamento.');
                return;
              }
              _openSelectorModal(
                title: isQuechua ? 'Wamanita akllay' : 'Seleccionar Provincia',
                items: _provincias,
                onSelected: (prov) => _onProvinciaSelected(prov),
              );
            },
          ),

          const SizedBox(height: 10),

          // 3. Selector Distrito
          _buildSelectorTile(
            label: isQuechua ? 'Kiti (Distrito)' : 'Distrito',
            value: _selectedDist?['name']?.toString() ?? (isQuechua ? 'Kitita akllay' : 'Seleccionar Distrito'),
            isSelected: _selectedDist != null,
            icon: Icons.location_city_rounded,
            isEnabled: _selectedProv != null,
            onTap: () {
              if (_selectedProv == null) {
                _showWarningSnackBar(isQuechua ? 'Ñawpaqtaqa huk wamanita akllay.' : 'Elige primero una Provincia.');
                return;
              }
              _openSelectorModal(
                title: isQuechua ? 'Kitita akllay' : 'Seleccionar Distrito',
                items: _distritos,
                onSelected: (dist) {
                  setState(() => _selectedDist = dist);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? prefixText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.06),
            prefixText: prefixText,
            prefixStyle: const TextStyle(
              color: AppColors.accentColor,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
            prefixIcon: Icon(icon, color: Colors.white70, size: 20),
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 13.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: AppRadii.heroRadius,
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadii.heroRadius,
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadii.heroRadius,
              borderSide: const BorderSide(
                color: AppColors.accentColor,
                width: AppBorders.focus,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectorTile({
    required String label,
    required String value,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
    bool isEnabled = true,
  }) {
    return InkWell(
      onTap: isEnabled ? onTap : null,
      borderRadius: AppRadii.cardRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isEnabled
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: isSelected
                ? AppColors.accentColor.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.12),
            width: isSelected ? 1.4 : AppBorders.hairline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: isSelected
                  ? AppColors.accentColor
                  : (isEnabled ? Colors.white70 : Colors.white24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 13.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: isEnabled ? Colors.white70 : Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnterButton(bool isQuechua) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _submitOnboarding,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentColor,
          foregroundColor: AppColors.primaryDark,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _isSubmitting
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryDark),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    isQuechua ? 'Yaykuchkanmi...' : 'Ingresando al sistema...',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isQuechua ? 'PLATAFORMAMAN YAYKUY' : 'INGRESAR AL SISTEMA',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
      ),
    );
  }

  Widget _buildDividerOr(bool isQuechua) {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.18), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            isQuechua ? 'ICHAQA' : 'O REGISTRA TUS DATOS PARA ALERTAS LOCALES',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.18), height: 1)),
      ],
    );
  }

  Widget _buildFooterAndPoliceLink(bool isQuechua) {
    return Column(
      children: [
        // Aviso Cívico de Independencia + Ley N° 29733
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: AppRadii.tileRadius,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: AppBorders.hairline,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: AppColors.accentColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isQuechua
                          ? 'Llaqtamasi yanapakuy app (Manam Estado institucionpa oficial appschu). Fuente pública: Portal de Desaparecidos.'
                          : 'Plataforma ciudadana independiente. No representa ni es una app oficial de la PNP ni del Estado. Fuente pública de referencia: desaparecidosenperu.policia.gob.pe.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.35,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 13, color: Colors.white.withValues(alpha: 0.6)),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      isQuechua
                          ? 'Willakuyniykikunaqa Ley N° 29733 kamachikuyman hinam waqaychasqa kachkan.'
                          : 'Datos protegidos conforme a la Ley N° 29733 de Protección de Datos.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          children: [
            InkWell(
              onTap: () => launchUrl(
                Uri.parse('https://pnpalerta.web.app/privacidad.html'),
                mode: LaunchMode.externalApplication,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  isQuechua ? 'Pakasqa Kamachiy' : 'Política de Privacidad',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.accentColor,
                    decoration: TextDecoration.underline,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: () => launchUrl(
                Uri.parse('https://pnpalerta.web.app/terminos.html'),
                mode: LaunchMode.externalApplication,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  isQuechua ? 'Llamkay Kamachiykuna' : 'Términos de Uso',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.accentColor,
                    decoration: TextDecoration.underline,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: () => launchUrl(
                Uri.parse('https://pnpalerta.web.app/eliminar-cuenta.html'),
                mode: LaunchMode.externalApplication,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'Eliminar Cuenta',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.72),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Acceso Administrativo discreto
        InkWell(
          onTap: _navigateToPoliceLogin,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.admin_panel_settings_rounded,
                  size: 16,
                  color: AppColors.accentColor,
                ),
                const SizedBox(width: 8),
                Text(
                  isQuechua
                      ? '¿Kamachiqchu kanki? Administrador yaykuy'
                      : '¿Eres Administrador? Acceso de Gestión',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.sidebarActiveFg,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
