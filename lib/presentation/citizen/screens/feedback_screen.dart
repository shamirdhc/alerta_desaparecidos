import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/services/police_preview_mode_service.dart';
import '../../../services/session_service.dart';
import '../../../services/spectator_mode_service.dart';
import '../../../common/localization/app_strings.dart';
import '../../../common/styles/styles.dart';

import '../../../core/utils/app_logger.dart';
class FeedbackScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const FeedbackScreen({super.key, this.onBack});

  @override
  _FeedbackScreenState createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _feedbackController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TabController _tabController;

  // Estado del formulario
  String _selectedPillar = 'idea'; // 'bien', 'fallando', 'idea'
  String _selectedCategory = '📱 Toda la aplicación';
  bool _isSubmitting = false;
  bool _hasText = false;
  String? _errorMessage;

  List<Map<String, dynamic>> _myFeedbackList = [];
  bool _isLoadingHistory = true;

  // Categorías de módulos de la aplicación
  final List<String> _categories = [
    '📱 Toda la aplicación',
    '🔍 Búsqueda y Filtros',
    '🗺️ Mapa y Ubicación',
    '📸 Fotos y Afiches',
    '💬 Pistas y Comentarios',
    '⚡ Rapidez y Rendimiento',
    '🎨 Diseño y Letras',
    '🔔 Alertas y Notificaciones',
  ];

  // Plantillas de 1-toque según el pilar
  final Map<String, List<String>> _quickTemplates = {
    'bien': [
      '👏 Muy fácil de usar',
      '⚡ La app es rápida y clara',
      '💙 Gran iniciativa para salvar vidas',
      '🗺️ El mapa de casos es excelente',
      '📸 Los afiches se ven nítidos',
    ],
    'fallando': [
      '⏳ Tarda mucho en cargar algunas pantallas',
      '📍 El mapa no detecta bien mi ubicación',
      '🔤 Algunas letras se ven pequeñas o difíciles de leer',
      '⚠️ Tuve un error al enviar un comentario',
      '📶 A veces pide conexión aun teniendo internet',
    ],
    'idea': [
      '📲 Botón para compartir directo en grupos de WhatsApp',
      '🔔 Notificación sonora especial para casos urgentes',
      '🔎 Filtro por mi distrito o comisaría más cercana',
      '📷 Permitir subir varias fotos en una pista',
      '🤝 Modo offline para ver alertas guardadas sin datos',
    ],
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadUserFeedback();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _loadUserFeedback() async {
    try {
      final user = await SessionService.ensureFirebaseAuth();
      final prefs = await SharedPreferences.getInstance();
      final effectiveUid = user?.uid ?? prefs.getString('citizen_uid');

      if (effectiveUid != null && effectiveUid.isNotEmpty) {
        final querySnapshot = await _firestore
            .collection('feedback')
            .where('userId', isEqualTo: effectiveUid)
            .orderBy('timestamp', descending: true)
            .get();

        final list = <Map<String, dynamic>>[];
        for (var doc in querySnapshot.docs) {
          final data = doc.data();
          list.add({
            'id': doc.id,
            ...data,
          });
        }

        if (mounted) {
          setState(() {
            _myFeedbackList = list;
            _isLoadingHistory = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoadingHistory = false;
          });
        }
      }
    } catch (e) {
      AppLogger.error('FeedbackScreen', 'Error loading feedback: $e');
      if (mounted) {
        setState(() {
          _isLoadingHistory = false;
        });
      }
    }
  }

  Future<void> _submitFeedback() async {
    if (SpectatorModeService.isSpectator) {
      SpectatorModeService.showLimitationModal(
        context,
        actionTitle: 'Enviar Aporte Cívico',
        description: 'Para enviar sugerencias o comentarios de mejora, inicia sesión con tu cuenta Google.',
      );
      return;
    }

    if (PolicePreviewModeService.isPreviewActive) {
      PolicePreviewModeService.showRestrictedActionSnackbar(
        context,
        customMessage:
            'Modo Vista Previa: El envío de aportes cívicos está reservado a ciudadanos.',
      );
      return;
    }

    final message = _feedbackController.text.trim();
    if (message.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor, escribe un breve detalle de tu aporte.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final user = await SessionService.ensureFirebaseAuth();
      final prefs = await SharedPreferences.getInstance();

      String citizenUid = user?.uid ?? prefs.getString('citizen_uid') ?? '';
      if (citizenUid.isEmpty) {
        final phone = prefs.getString('user_phone') ?? prefs.getString('phoneNumber') ?? '';
        citizenUid = phone.isNotEmpty
            ? 'citizen_$phone'
            : 'citizen_${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('citizen_uid', citizenUid);
      }

      // Obtener datos del ciudadano para guardar solo primer nombre por privacidad
      String citizenName = 'Ciudadano';
      String phoneNumber = 'Sin número';

      if (user != null) {
        try {
          final userDoc = await _firestore
              .collection('ciudadanos')
              .doc(user.uid)
              .get()
              .timeout(const Duration(seconds: 4));

          if (userDoc.exists) {
            final data = userDoc.data()!;
            phoneNumber = data['telefono'] ?? data['celular'] ?? 'Sin número';
            final rawNombres = data['nombres'] as String? ?? '';
            if (rawNombres.trim().isNotEmpty) {
              final parts = rawNombres.trim().split(RegExp(r'\s+'));
              if (parts.isNotEmpty) {
                citizenName = parts.first[0].toUpperCase() +
                    (parts.first.length > 1
                        ? parts.first.substring(1).toLowerCase()
                        : '');
              }
            }
          }
        } catch (_) {}
      }

      if (phoneNumber == 'Sin número') {
        phoneNumber = prefs.getString('user_phone') ?? prefs.getString('phoneNumber') ?? 'Sin número';
        final rawNombres = prefs.getString('user_nombres') ?? prefs.getString('user_name') ?? '';
        if (rawNombres.trim().isNotEmpty) {
          final parts = rawNombres.trim().split(RegExp(r'\s+'));
          if (parts.isNotEmpty) {
            citizenName = parts.first[0].toUpperCase() +
                (parts.first.length > 1
                    ? parts.first.substring(1).toLowerCase()
                    : '');
          }
        }
      }

      // Información del dispositivo y versión
      final packageInfo = await PackageInfo.fromPlatform();
      final deviceInfoPlugin = DeviceInfoPlugin();
      String deviceInfoString = 'Web / Móvil';
      String platformString = 'web';

      if (kIsWeb) {
        final webInfo = await deviceInfoPlugin.webBrowserInfo;
        deviceInfoString = '${webInfo.browserName.name} (Web)';
        platformString = 'web';
      } else {
        if (Platform.isAndroid) {
          final androidInfo = await deviceInfoPlugin.androidInfo;
          deviceInfoString = '${androidInfo.brand} ${androidInfo.model}';
          platformString = 'android';
        } else if (Platform.isIOS) {
          final iosInfo = await deviceInfoPlugin.iosInfo;
          deviceInfoString = '${iosInfo.name} ${iosInfo.model}';
          platformString = 'ios';
        }
      }

      // Guardar en Firestore con estructura clara
      final feedbackDoc = {
        'userId': citizenUid,
        'citizenName': citizenName,
        'phoneNumber': phoneNumber,
        'type': _selectedPillar, // 'bien', 'fallando', 'idea'
        'category': _selectedCategory,
        'message': message,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': DateTime.now().toIso8601String(),
        'status': 'recibido', // 'recibido', 'en_revision', 'implementado'
        'platform': platformString,
        'deviceInfo': deviceInfoString,
        'appVersion': packageInfo.version,
        'responseMessage': _selectedPillar == 'bien'
            ? '¡Muchas gracias por tus palabras! Nos motivan a seguir dándolo todo.'
            : _selectedPillar == 'fallando'
                ? 'Hemos derivado este incidente al equipo técnico para solucionarlo.'
                : '¡Excelente propuesta! Evaluaremos su viabilidad para las próximas actualizaciones.',
      };

      await _firestore
          .collection('feedback')
          .add(feedbackDoc)
          .timeout(const Duration(seconds: 12));

      _feedbackController.clear();
      await _loadUserFeedback();

      if (mounted) {
        _showSuccessDialog();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Ocurrió un error: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        final sem = ctx.semantic;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: sem.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.modalRadius,
            side: BorderSide(color: sem.borderHairline),
          ),
          contentPadding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.md),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [sem.foundEmerald, AppColors.successColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: AppShadows.card(isDark: isDark),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: AppColors.surfaceWhite,
                  size: 38,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '¡Aporte Recibido!',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: sem.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _selectedPillar == 'bien'
                    ? '¡Gracias por tus palabras de aliento! Tu apoyo impulsa a todo nuestro equipo.'
                    : _selectedPillar == 'fallando'
                        ? 'Tu reporte fue registrado para que el equipo técnico lo resuelva de inmediato.'
                        : '¡Gran idea! Las mejores mejoras de la plataforma nacen de sugerencias como la tuya.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: sem.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: sem.execNoteBg,
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(color: sem.execNoteBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.workspace_premium_rounded, color: sem.goldAccent, size: 18),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '🏅 Colaborador de la Comunidad',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: sem.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _tabController.animateTo(1);
                },
                style: AppButtonStyles.primaryButtonStyle,
                child: const Text(
                  'Ver Mis Aportes',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                _buildHeroHeader(sem),
                _buildTabBar(sem),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildCreateFeedbackTab(sem),
                      _buildMyFeedbackHistoryTab(sem),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(AppSemanticTheme sem) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: const Border(
          bottom: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        ),
        boxShadow: AppShadows.topBar(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.surfaceWhite,
                  size: 20,
                ),
                tooltip: strings.isQuechua ? 'Qallariyman kutiy' : 'Volver al Inicio',
                onPressed: () {
                  if (widget.onBack != null) {
                    widget.onBack!();
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.12),
                  padding: const EdgeInsets.all(AppSpacing.xs),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadii.xs),
                        border: Border.all(
                          color: AppColors.goldSoftBorder,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome, color: AppColors.goldLight, size: 12),
                          const SizedBox(width: 5),
                          Text(
                            strings.coCreationBadge,
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      strings.yourVoiceSavesLives,
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.surfaceWhite,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            strings.sendYourIdea,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.sidebarMutedFg,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(AppSemanticTheme sem) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          gradient: AppColors.sidebarActivePillGradient,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(color: AppColors.goldSoftBorder),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        labelColor: AppColors.sidebarActiveFg,
        unselectedLabelColor: sem.textSecondary,
        labelStyle: const TextStyle(
          fontFamily: AppTheme.displayFontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 13.5,
        ),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        tabs: [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_circle_outline_rounded, size: 17),
                const SizedBox(width: 6),
                Flexible(child: Text(strings.newContribution, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.inbox_rounded, size: 17),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _myFeedbackList.isNotEmpty
                        ? '${strings.myContributions} (${_myFeedbackList.length})'
                        : strings.myContributions,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== PESTAÑA 1: NUEVO APORTE ====================
  Widget _buildCreateFeedbackTab(AppSemanticTheme sem) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (PolicePreviewModeService.isPreviewActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.sidebarTop,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(color: AppColors.goldSoftBorder),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.goldLight),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Modo Vista Previa: Esta bandeja es para sugerencias ciudadanas. Como policía, el envío está restringido.',
                      style: TextStyle(color: AppColors.surfaceWhite, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (SpectatorModeService.isSpectator) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.sidebarTop,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(color: AppColors.goldSoftBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.visibility_rounded, color: AppColors.goldLight, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Modo Espectador: Puedes leer y navegar las guías y sugerencias. Para enviar un aporte cívico, inicia sesión.',
                      style: TextStyle(color: AppColors.surfaceWhite, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => SpectatorModeService.promptLogin(context),
                    child: const Text(
                      'Acceder',
                      style: TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],

          Text(
            '1. ¿Qué deseas compartir hoy?',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: sem.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          Row(
            children: [
              Expanded(
                child: _buildPillarCard(
                  sem: sem,
                  isDark: isDark,
                  id: 'bien',
                  title: 'Qué hacemos bien',
                  subtitle: 'Elogios y funciones útiles',
                  icon: Icons.thumb_up_alt_rounded,
                  activeGradient: [sem.foundEmerald, AppColors.successColor],
                  activeColor: sem.foundEmerald,
                  badgeEmoji: '💚',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _buildPillarCard(
                  sem: sem,
                  isDark: isDark,
                  id: 'fallando',
                  title: 'Qué está fallando',
                  subtitle: 'Errores, lentitud o fallas',
                  icon: Icons.warning_amber_rounded,
                  activeGradient: [sem.warningAmber, sem.kpiBronzeGold],
                  activeColor: sem.warningAmber,
                  badgeEmoji: '⚠️',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _buildPillarCard(
                  sem: sem,
                  isDark: isDark,
                  id: 'idea',
                  title: 'Tengo una idea',
                  subtitle: 'Nuevas propuestas',
                  icon: Icons.lightbulb_rounded,
                  activeGradient: [AppColors.sidebarTop, sem.actionPrimary],
                  activeColor: sem.actionPrimary,
                  badgeEmoji: '💡',
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          Text(
            '2. ¿En qué parte del aplicativo?',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: sem.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: FilterChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (val) {
                      setState(() {
                        _selectedCategory = cat;
                      });
                    },
                    selectedColor: AppColors.sidebarTop,
                    backgroundColor: sem.surfaceCard,
                    checkmarkColor: AppColors.goldLight,
                    side: BorderSide(
                      color: isSelected ? AppColors.goldSoftBorder : sem.borderHairline,
                      width: isSelected ? 1.4 : AppBorders.hairline,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                      color: isSelected ? AppColors.goldLight : sem.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.tileRadius,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          Row(
            children: [
              Icon(Icons.bolt_rounded, color: sem.goldAccent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '3. Atajos rápidos con 1 toque (opcional)',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: sem.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: (_quickTemplates[_selectedPillar] ?? []).map((template) {
              return ActionChip(
                label: Text(template),
                backgroundColor: sem.surfaceCard,
                side: BorderSide(color: sem.borderHairline),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.cardRadius,
                ),
                labelStyle: TextStyle(
                  fontSize: 12,
                  color: sem.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
                onPressed: () {
                  if (_feedbackController.text.trim().isEmpty) {
                    _feedbackController.text = template;
                  } else {
                    _feedbackController.text =
                        '${_feedbackController.text.trim()} • $template';
                  }
                  setState(() {
                    _hasText = _feedbackController.text.trim().isNotEmpty;
                  });
                },
              );
            }).toList(),
          ),

          const SizedBox(height: AppSpacing.lg),

          Text(
            '4. Cuéntanos en detalle tu experiencia',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: sem.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          Container(
            decoration: BoxDecoration(
              color: sem.inputFill,
              borderRadius: AppRadii.modalRadius,
              border: Border.all(
                color: _hasText ? sem.inputFocusBorder : sem.inputBorder,
                width: _hasText ? AppBorders.focus : AppBorders.hairline,
              ),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: ClipRRect(
              borderRadius: AppRadii.modalRadius,
              child: TextField(
                controller: _feedbackController,
                enabled: !_isSubmitting,
                maxLines: 5,
                minLines: 3,
                cursorColor: sem.actionPrimary,
                style: TextStyle(
                  fontSize: 15,
                  color: sem.textPrimary,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: sem.inputFill,
                  hintText: _selectedPillar == 'bien'
                      ? '¿Qué función te gustó más o te ayudó recientemente?...'
                      : _selectedPillar == 'fallando'
                          ? 'Describe qué ocurrió, en qué pantalla y qué esperabas ver...'
                          : 'Escribe tu propuesta o sugerencia para mejorar la app...',
                  hintStyle: TextStyle(
                    color: sem.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(AppSpacing.md),
                ),
                onChanged: (val) {
                  final has = val.trim().isNotEmpty;
                  if (has != _hasText) {
                    setState(() {
                      _hasText = has;
                    });
                  }
                },
              ),
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: sem.emergencyCrimson.withValues(alpha: 0.1),
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: sem.emergencyCrimson.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: sem.emergencyCrimson, size: 18),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: sem.emergencyCrimson,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.xl),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitFeedback,
              style: _selectedPillar == 'bien'
                  ? ElevatedButton.styleFrom(
                      backgroundColor: AppColors.successColor,
                      foregroundColor: AppColors.surfaceWhite,
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.heroRadius),
                      elevation: 0,
                    )
                  : _selectedPillar == 'fallando'
                      ? AppButtonStyles.goldButtonStyle
                      : AppButtonStyles.primaryButtonStyle,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.surfaceWhite,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.send_rounded, size: 20),
                        SizedBox(width: 10),
                        Text(
                          'Enviar mi sugerencia o aporte',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 14),

          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, color: sem.textMuted, size: 14),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Tu privacidad está protegida. Solo tu primer nombre es visible.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: sem.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarCard({
    required AppSemanticTheme sem,
    required bool isDark,
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> activeGradient,
    required Color activeColor,
    required String badgeEmoji,
  }) {
    final isSelected = _selectedPillar == id;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedPillar = id;
          });
        },
        borderRadius: AppRadii.modalRadius,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: isDark ? 0.14 : 0.08) : sem.surfaceCard,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(
              color: isSelected ? activeColor : sem.borderHairline,
              width: isSelected ? 1.8 : AppBorders.hairline,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: isSelected ? LinearGradient(colors: activeGradient) : null,
                  color: isSelected ? null : sem.surfaceSubtle,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isSelected
                      ? Icon(icon, color: AppColors.surfaceWhite, size: 22)
                      : Text(badgeEmoji, style: const TextStyle(fontSize: 20)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? activeColor : sem.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? activeColor.withValues(alpha: 0.9) : sem.textSecondary,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== PESTAÑA 2: MIS APORTES ====================
  Widget _buildMyFeedbackHistoryTab(AppSemanticTheme sem) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_isLoadingHistory) {
      return Center(
        child: CircularProgressIndicator(color: sem.goldAccent),
      );
    }

    if (_myFeedbackList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: sem.actionSoftBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: sem.borderHairline),
                ),
                child: Icon(
                  Icons.inbox_outlined,
                  size: 40,
                  color: sem.actionPrimary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Aún no tienes aportes enviados',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: sem.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Tus opiniones, sugerencias e ideas de mejora aparecerán aquí con su estado de revisión.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: sem.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton.icon(
                onPressed: () {
                  _tabController.animateTo(0);
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Crear mi primer aporte',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: AppButtonStyles.primaryButtonStyle,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
      itemCount: _myFeedbackList.length,
      itemBuilder: (context, index) {
        final item = _myFeedbackList[index];
        final type = item['type'] ?? 'idea';
        final category = item['category'] ?? 'General';
        final message = item['message'] ?? '';
        final response = item['responseMessage'] as String?;
        final status = item['status'] ?? 'recibido';

        Color badgeColor;
        IconData badgeIcon;
        String badgeText;

        if (type == 'bien') {
          badgeColor = sem.foundEmerald;
          badgeIcon = Icons.thumb_up_alt_rounded;
          badgeText = 'Lo que hacemos bien';
        } else if (type == 'fallando') {
          badgeColor = sem.warningAmber;
          badgeIcon = Icons.warning_amber_rounded;
          badgeText = 'Reporte de fallo';
        } else {
          badgeColor = sem.actionPrimary;
          badgeIcon = Icons.lightbulb_rounded;
          badgeText = 'Idea / Sugerencia';
        }

        final isImplemented = status == 'implementado';

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: AppRadii.inputRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(badgeIcon, color: badgeColor, size: 14),
                          const SizedBox(width: 5),
                          Text(
                            badgeText,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                      decoration: BoxDecoration(
                        color: isImplemented
                            ? sem.foundEmerald.withValues(alpha: 0.10)
                            : sem.surfaceSubtle,
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(
                          color: isImplemented
                              ? sem.foundEmerald.withValues(alpha: 0.4)
                              : sem.borderHairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isImplemented
                                ? Icons.task_alt_rounded
                                : Icons.radio_button_checked_rounded,
                            size: 11,
                            color: isImplemented ? sem.foundEmerald : sem.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Text(
                            isImplemented ? '¡Implementado! ✨' : 'Recibido',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isImplemented ? sem.foundEmerald : sem.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Icon(Icons.folder_outlined, color: sem.textMuted, size: 14),
                    const SizedBox(width: 5),
                    Text(
                      category,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: sem.textSecondary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.xs),

                Text(
                  message,
                  style: TextStyle(
                    fontSize: 14.5,
                    color: sem.textPrimary,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                if (response != null && response.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(color: sem.borderHairline),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: sem.actionPrimary,
                          size: 16,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Equipo de Desarrollo Cívico:',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: sem.actionPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                response,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: sem.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
