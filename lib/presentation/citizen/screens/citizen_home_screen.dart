import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/session_service.dart';
import 'package:alerta_desaparecidos/services/police_preview_mode_service.dart';
import '../../../services/spectator_mode_service.dart';
import '../../../services/logout_service.dart';
import '../../screens/welcome_screen.dart';
import 'view_missing_screen.dart';
import 'alerta_amber_screen.dart';
import 'view_found_screen.dart';
import 'report_missing_screen.dart';
import 'feedback_screen.dart';
import 'about_screen.dart';
import 'mi_familia_screen.dart';
import 'comisarias_screen.dart';
import 'directorio_seguro_screen.dart';
import 'citizen_dashboard_screen.dart';
import 'domina_tu_app_screen.dart';
import '../widgets/sos_dialog.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/styles/app_theme.dart';
import '../../../services/theme_service.dart';
import '../../../services/language_service.dart';
import '../../../common/localization/app_strings.dart';
import '../../common_widgets/app_quick_settings_dialog.dart';
import '../../common_widgets/notification_preferences_sheet.dart';
import '../../common_widgets/altoque_elevated_bottom_nav.dart';
import '../../common_widgets/adaptive_command_scaffold.dart';
import '../../common_widgets/lazy_indexed_stack.dart';
import '../widgets/citizen_profile_panel.dart';
import '../widgets/citizen_user_hub_sheet.dart';
import '../../../common/constants/peru_locations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../main.dart' show navigatorKey;
import '../../../services/fcm_notification_service.dart';
import '../../../services/notification_counter_service.dart';
import '../../../services/notification_history_service.dart';
import '../../../services/pwa_install_service.dart';
import '../../../services/app_update_service.dart';
import '../../../core/config/app_distribution.dart';
import '../../../core/architecture/app_health_monitor.dart';
import '../../../core/utils/executive_and_duplicate_helpers.dart';

/// ============================================================================
/// 📱 CITIZEN HOME SCREEN: PORTAL CIUDADANO MULTIPLATAFORMA
/// ============================================================================
/// Pantalla principal para la ciudadanía peruana:
/// 1. Navegación Táctil 'Al Toque': Barra inferior ergonómica de 5 módulos principales:
///    - ALERTA AMBER: Menores de edad en alto riesgo y sustracciones urgentes.
///    - DESAPARECIDOS: Feed nacional y regional con filtros de búsqueda por departamento/provincia.
///    - MI FAMILIA: Bóveda preventiva de carnets familiares y códigos QR.
///    - COMISARÍAS: Geolocalización con radar de dependencias policiales cercanas.
///    - DIRECTORIO: Canales de auxilio oficiales (114 PNP, 105, Línea 100 CEM, SAMU).
/// 2. Optimización de Memoria (LazyIndexedStack): Los módulos se instancian únicamente al visitarlos.
/// 3. Soporte Bilingüe: Conmutación en tiempo real entre Español y Quechua.
/// 4. Acceso Rápido a Ajustes y Temas (Claro/Oscuro con contraste WCAG AAA).
class CitizenHomeScreen extends StatefulWidget {
  final int initialIndex;
  final MissingQuickFilter initialMissingFilter;
  const CitizenHomeScreen({
    super.key,
    this.initialIndex = 0,
    this.initialMissingFilter = MissingQuickFilter.todos,
  });

  @override
  State<CitizenHomeScreen> createState() => _CitizenHomeScreenState();
}

class _CitizenHomeScreenState extends State<CitizenHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _selectedIndex;
  DateTime? _lastBackPressed;

  String _userName = 'Cargando...';
  String _userNombres = '';
  String _userApellidos = '';
  String _userDepartment = 'LIMA';
  String _userProvincia = 'Lima';
  String _userPhone = '';
  bool _isLoadingUserData = true;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _checkInitialTabPreference();
    _loadUserProfile();
    unawaited(NotificationHistoryService().initialize());
    unawaited(NotificationCounterService().initialize());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null &&
          SessionService.isKnownSuperAdminEmail(currentUser.email) &&
          !PolicePreviewModeService.isPreviewActive) {
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/police_home');
          return;
        }
      }

      // UX Experto: coordinar prompts iniciales de forma secuencial para nunca apilar modales.
      PwaInstallService.checkAndShowAutoInstallPrompt(
        context,
        delay: const Duration(seconds: 4),
      );
      unawaited(_runStartupPrompts());
    });
  }

  Future<void> _runStartupPrompts() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    bool showedNotifPrompt = false;
    if (!kIsWeb || !PwaInstallService.isInstallOptionAvailable) {
      showedNotifPrompt =
          await NotificationPreferencesSheet.showContextualPromptIfNeeded(
            context,
            userDepartment: _userDepartment,
          );
    }

    if (AppDistribution.supportsInAppApkOta && mounted) {
      await Future.delayed(
        Duration(seconds: showedNotifPrompt ? 2 : 1),
      );
      if (mounted) {
        await AppUpdateService.checkAndPromptIfAvailable(context);
      }
    }
  }

  Future<void> _checkInitialTabPreference() async {
    try {
      final queryTab = int.tryParse(Uri.base.queryParameters['tab'] ?? '');
      if (queryTab != null && mounted && queryTab != _selectedIndex) {
        setState(() {
          _selectedIndex = queryTab;
        });
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final targetTab = prefs.getInt('citizen_home_initial_tab');
      if (targetTab != null && mounted && targetTab != _selectedIndex) {
        setState(() {
          _selectedIndex = targetTab;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final screenTitle = _getSelectedScreenTitle(context, _selectedIndex);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
          return;
        }
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        if (PolicePreviewModeService.isPreviewActive) {
          PolicePreviewModeService.exitPreviewMode(context);
          return;
        }
        if (_selectedIndex != 0) {
          setState(() {
            _selectedIndex = 0;
          });
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressed == null ||
            now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Text('Presione nuevamente para salir de Alerta Desaparecidos'),
                ],
              ),
              backgroundColor: AppColors.primaryColor,
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: AdaptiveCommandScaffold(
        scaffoldKey: _scaffoldKey,
        eyebrow: strings.isQuechua ? 'LLAQTA YANAPAY' : 'RED SOLIDARIA PERÚ',
        pageTitle: screenTitle,
        brandTitle: 'ALERTA PERÚ',
        brandSubtitle: strings.isQuechua ? 'Chinkasqa Runakuna' : 'Búsqueda Temprana',
        navSections: _buildCitizenNavSections(context, strings),
        sidebarHeaderWidget: _buildSidebarProfileCard(context, strings),
        sidebarFooterWidget: _buildSidebarQuickFooter(context, strings),
        topBarActions: const [],
        profileChip: _buildDesktopProfileChip(context, strings),
        topBanner: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (PolicePreviewModeService.isPreviewActive)
              _buildPolicePreviewBanner(context),
            if (SpectatorModeService.isSpectator)
              _buildSpectatorBanner(context),
          ],
        ),
        body: _CitizenHomeScreenBody(
          selectedIndex: _selectedIndex,
          initialMissingFilter: widget.initialMissingFilter,
          onIndexChanged: (index) {
            setState(() {
              _selectedIndex = index;
            });
          },
        ),
        mobileBottomBar: _buildAlToqueBottomNav(context, isDark),
      ),
    );
  }

  Future<void> _loadUserProfile() async {
    try {
      if (SpectatorModeService.isSpectator) {
        if (mounted) {
          setState(() {
            _userName = 'Modo Espectador';
            _userNombres = '';
            _userApellidos = '';
            _userDepartment = 'PERÚ';
            _userProvincia = 'Nacional';
            _userPhone = 'Visitante';
            _isLoadingUserData = false;
          });
        }
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      String cachedDept =
          prefs.getString('user_departamento') ?? prefs.getString('user_department') ?? 'LIMA';
      String cachedProv = prefs.getString('user_provincia') ?? 'Lima';
      String cachedPhone = prefs.getString('last_phone_number') ?? '';
      String cachedName = 'Usuario';
      String cachedNombres = prefs.getString('user_nombres') ?? '';
      String cachedApellidos = prefs.getString('user_apellidos') ?? '';

      final userData = await SessionService.getUserSession();
      if (userData != null) {
        final sessionName = (userData['name'] ?? '').toString().trim();
        final sessionNombres = (userData['nombres'] ?? '').toString().trim();
        final sessionApellidos = (userData['apellidos'] ?? '').toString().trim();
        if (sessionNombres.isNotEmpty) cachedNombres = sessionNombres;
        if (sessionApellidos.isNotEmpty) cachedApellidos = sessionApellidos;
        if (sessionName.isNotEmpty && sessionName != 'Usuario') {
          cachedName = sessionName;
        } else if ('$cachedNombres $cachedApellidos'.trim().isNotEmpty) {
          cachedName = '$cachedNombres $cachedApellidos'.trim();
        }
        if (userData['departamento'] != null && (userData['departamento'] as String).isNotEmpty) {
          cachedDept = userData['departamento']!;
        }
        if (userData['provincia'] != null && (userData['provincia'] as String).isNotEmpty) {
          cachedProv = userData['provincia']!;
        }
        if (userData['phoneNumber'] != null && (userData['phoneNumber'] as String).isNotEmpty) {
          cachedPhone = userData['phoneNumber']!;
        }
      }

      if (mounted) {
        setState(() {
          _userName = cachedName;
          _userNombres = cachedNombres;
          _userApellidos = cachedApellidos;
          _userDepartment = cachedDept;
          _userProvincia = cachedProv;
          _userPhone = cachedPhone;
          _isLoadingUserData = false;
        });
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 6));

        if (userDoc.exists && userDoc.data() != null) {
          final firestoreData = userDoc.data()!;
          final nombres = (firestoreData['nombres'] ?? cachedNombres).toString().trim();
          final apellidos = (firestoreData['apellidos'] ?? cachedApellidos).toString().trim();
          final fullName = (firestoreData['nombre_completo'] as String?)?.trim();
          final effectiveName = (fullName != null && fullName.isNotEmpty)
              ? fullName
              : ('$nombres $apellidos'.trim().isNotEmpty
                  ? '$nombres $apellidos'.trim()
                  : (user.displayName ?? cachedName));

          final phoneNumber = firestoreData['telefono'] ?? firestoreData['celular'] ?? cachedPhone;
          final String? fsDept = firestoreData['departamento'];
          final String? fsProv = firestoreData['provincia'];

          final finalDept = (fsDept != null && fsDept.trim().isNotEmpty)
              ? fsDept.trim().toUpperCase()
              : cachedDept;
          final finalProv = (fsProv != null && fsProv.trim().isNotEmpty)
              ? PeruLocations.matchProvincia(finalDept, fsProv.trim())
              : cachedProv;

          if (mounted) {
            setState(() {
              _userName = effectiveName;
              _userNombres = nombres;
              _userApellidos = apellidos;
              _userDepartment = finalDept;
              _userProvincia = finalProv;
              _userPhone = phoneNumber ?? '';
            });

            await prefs.setString('user_departamento', finalDept);
            await prefs.setString('user_department', finalDept);
            await prefs.setString('user_provincia', finalProv);
            if (phoneNumber != null && (phoneNumber as String).isNotEmpty) {
              await prefs.setString('last_phone_number', phoneNumber);
            }

            await SessionService.saveUserSession(
              userId: user.uid,
              phoneNumber: phoneNumber ?? '',
              userRole: 'citizen',
              userName: effectiveName,
              nombres: nombres,
              apellidos: apellidos,
              departamento: finalDept,
              provincia: finalProv,
            );

            if (finalDept != cachedDept.trim().toUpperCase()) {
              unawaited(
                FCMNotificationService().syncCurrentSessionAndPreferences(),
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('ℹ️ [CITIZEN_HOME] Error al sincronizar perfil: $e');
    }
  }

  String _resolveUserInitials() {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    return ProfileInitialsHelper.resolve(
      nombres: _userNombres,
      apellidos: _userApellidos,
      fullName: _userName,
      authDisplayName: user?.displayName,
      isSpectator: SpectatorModeService.isSpectator,
    );
  }

  Widget _buildSidebarProfileCard(BuildContext context, AppStrings strings) {
    final sem = context.semantic;
    final initials = _resolveUserInitials();

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.xs),
      child: InkWell(
        borderRadius: AppRadii.cardRadius,
        onTap: () => _openDesktopProfilePanel(context),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: sem.sidebarBorder,
              width: AppBorders.hairline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.sidebarTop,
                      border: Border.all(
                        color: AppColors.accentColor,
                        width: 1.5,
                      ),
                    ),
                    child: _isLoadingUserData
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                            ),
                          )
                        : (initials.isNotEmpty
                            ? Text(
                                initials,
                                style: const TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  color: AppColors.goldLight,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : const Icon(
                                Icons.person_rounded,
                                color: AppColors.goldLight,
                                size: 20,
                              )),
                  ),
                  const SizedBox(width: AppSpacing.xs + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _userName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _userPhone.isNotEmpty
                              ? '$_userProvincia, $_userDepartment • $_userPhone'
                              : '$_userProvincia, $_userDepartment',
                          style: TextStyle(
                            color: sem.sidebarActiveText.withValues(alpha: 0.9),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs + 2,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: sem.sidebarBorder, width: AppBorders.hairline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      strings.isQuechua ? 'Willakuyniyta qhaway' : 'Ver y editar mis datos',
                      style: TextStyle(
                        color: sem.sidebarItemMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 14,
                      color: sem.sidebarActiveText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarQuickFooter(BuildContext context, AppStrings strings) {
    final sem = context.semantic;
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        final isDarkNow = Theme.of(context).brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xxs, AppSpacing.sm, AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: AppRadii.buttonRadius,
                  onTap: () => themeProvider.toggleTheme(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs + 2,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: AppRadii.buttonRadius,
                      border: Border.all(color: sem.sidebarBorder, width: AppBorders.hairline),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDarkNow ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                          size: 14,
                          color: sem.sidebarActiveText,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isDarkNow ? strings.lightMode : strings.darkMode,
                            style: TextStyle(
                              color: sem.sidebarItemText,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              InkWell(
                borderRadius: AppRadii.buttonRadius,
                onTap: () => AppQuickSettingsDialog.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs + 2,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: AppRadii.buttonRadius,
                    border: Border.all(color: sem.sidebarBorder, width: AppBorders.hairline),
                  ),
                  child: Icon(
                    Icons.translate_rounded,
                    size: 15,
                    color: sem.sidebarActiveText,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopProfileChip(BuildContext context, AppStrings strings) {
    final sem = context.semantic;
    final initials = _resolveUserInitials();
    final isDesktop = AdaptiveCommandScaffold.isDesktopViewport(context);
    final hasInstallPrompt = PwaInstallService.isInstallOptionAvailable;

    return ValueListenableBuilder<List<NotificationHistoryItem>>(
      valueListenable: NotificationHistoryService().historyNotifier,
      builder: (context, historyItems, _) {
        final hasUnreadAlerts = historyItems.any(
          (item) => item.type != 'comment' && !item.isRead,
        );
        final showBadgeDot = hasInstallPrompt || hasUnreadAlerts;

        return Semantics(
          button: true,
          label: 'Cuenta y accesos rápidos',
          child: InkWell(
            borderRadius: AppRadii.pillRadius,
            onTap: () => _openUserHubMenu(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: isDesktop
                  ? Container(
                      padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: sem.borderHairline,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildAvatarCircle(
                            sem,
                            initials,
                            size: 32,
                            showInstallDot: showBadgeDot,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            SpectatorModeService.isSpectator
                                ? 'Cuenta'
                                : _firstNameLabel(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: sem.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: sem.textSecondary,
                          ),
                        ],
                      ),
                    )
                  : Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _buildAvatarCircle(
                          sem,
                          initials,
                          size: 38,
                          showInstallDot: showBadgeDot,
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: sem.surfaceCard,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: sem.goldAccent,
                                width: 1.1,
                              ),
                            ),
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 11,
                              color: sem.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  String _firstNameLabel() {
    final trimmed = _userName.trim();
    if (trimmed.isEmpty || trimmed == 'Usuario') return 'Mi Cuenta';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  Widget _buildAvatarCircle(
    AppSemanticTheme sem,
    String initials, {
    required double size,
    bool showInstallDot = false,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.policeCardGradient,
            border: Border.all(color: sem.goldAccent, width: 1.5),
          ),
          child: _isLoadingUserData && initials.isEmpty
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                  ),
                )
              : (initials.isNotEmpty
                  ? Text(
                      initials,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: AppColors.goldLight,
                        fontSize: size >= 36 ? 12 : 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    )
                  : Icon(
                      Icons.person_rounded,
                      color: AppColors.goldLight,
                      size: size >= 36 ? 18 : 16,
                    )),
        ),
        if (showInstallDot)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: sem.emergencyCrimson,
                shape: BoxShape.circle,
                border: Border.all(color: sem.topbarBg, width: 1.4),
              ),
            ),
          ),
      ],
    );
  }

  void _openUserHubMenu(BuildContext context) {
    final initials = _resolveUserInitials();
    final location = _userPhone.isNotEmpty
        ? '$_userProvincia, $_userDepartment • $_userPhone'
        : '$_userProvincia, $_userDepartment';
    CitizenUserHubSheet.show(
      context,
      userName: _userName,
      userLocation: location,
      userInitials: initials,
      isLoadingUserData: _isLoadingUserData,
      isSpectator: SpectatorModeService.isSpectator,
      showInstallPwa: PwaInstallService.isInstallOptionAvailable,
      isIOS: PwaInstallService.isIOS,
      showDownloadApk: PwaInstallService.isInstallOptionAvailable && !PwaInstallService.isIOS,
      showCheckUpdates: AppDistribution.supportsInAppApkOta,
      onOpenProfile: () => _openDesktopProfilePanel(context),
      onOpenSos: () => SosDialog.show(context),
      onOpenQuickSettings: () => AppQuickSettingsDialog.show(context),
      onInstallPwa: () => PwaInstallService.showAutoInstallBanner(context),
      onDownloadApk: PwaInstallService.downloadApk,
      onCheckUpdates: () => AppUpdateService.checkAndPromptIfAvailable(
        context,
        isManualCheck: true,
      ),
      onOpenDiagnostics: () => AppHealthMonitor.showDiagnosticsSheet(context),
      onLogoutOrLogin: () {
        if (SpectatorModeService.isSpectator) {
          SpectatorModeService.promptLogin(context);
        } else {
          _confirmDesktopLogout(context);
        }
      },
    );
  }

  Future<void> _openDesktopProfilePanel(BuildContext context) async {
    if (SpectatorModeService.isSpectator) {
      SpectatorModeService.promptLogin(context);
      return;
    }
    String initialName = 'Usuario';
    String initialPhone = '';
    String? initialDepartamento;
    String? initialProvincia;
    try {
      final prefs = await SharedPreferences.getInstance();
      initialDepartamento =
          prefs.getString('user_departamento') ?? prefs.getString('user_department');
      initialProvincia = prefs.getString('user_provincia');
      initialPhone = prefs.getString('last_phone_number') ?? '';
      final userData = await SessionService.getUserSession();
      if (userData != null) {
        final name = (userData['name'] ?? '').toString().trim();
        if (name.isNotEmpty) initialName = name;
        final phone = (userData['phoneNumber'] ?? '').toString().trim();
        if (phone.isNotEmpty) initialPhone = phone;
        final dept = (userData['departamento'] ?? '').toString().trim();
        if (dept.isNotEmpty) initialDepartamento = dept;
        final prov = (userData['provincia'] ?? '').toString().trim();
        if (prov.isNotEmpty) initialProvincia = prov;
      }
      final currentUser = FirebaseAuth.instance.currentUser;
      if (initialName == 'Usuario' &&
          (currentUser?.displayName ?? '').trim().isNotEmpty) {
        initialName = currentUser!.displayName!.trim();
      }
    } catch (_) {}

    if (!context.mounted) return;
    await CitizenProfilePanel.show(
      context,
      initialName: initialName,
      initialPhone: initialPhone,
      initialDepartamento: initialDepartamento,
      initialProvincia: initialProvincia,
      onUserUpdated: (_, __, ___) {
        _loadUserProfile();
      },
    );
  }

  List<CommandNavSection> _buildCitizenNavSections(
    BuildContext context,
    AppStrings strings,
  ) {
    void selectTab(int index) {
      if (_selectedIndex != index) {
        setState(() => _selectedIndex = index);
      }
    }

    return [
      CommandNavSection(
        title: strings.isQuechua ? 'UTQAY MASKAY' : 'Urgencia y Búsqueda',
        items: [
          CommandNavItem(
            id: 'amber',
            label: strings.isQuechua ? 'Alerta AMBER Perú' : 'Alertas AMBER',
            icon: Icons.campaign_rounded,
            isSelected: _selectedIndex == 0,
            badgeText: 'D.L. 1428',
            badgeColor: AppColors.errorColor,
            onTap: () => selectTab(0),
          ),
          CommandNavItem(
            id: 'missing',
            label: strings.menuMissingPersons,
            icon: Icons.person_search_rounded,
            isSelected: _selectedIndex == 1,
            onTap: () => selectTab(1),
          ),
          CommandNavItem(
            id: 'stations',
            label: strings.isQuechua ? 'Kumisariya GPS' : 'Buscar Comisaría',
            icon: Icons.local_police_rounded,
            isSelected: _selectedIndex == 6,
            onTap: () => selectTab(6),
          ),
          CommandNavItem(
            id: 'directory',
            label: 'Directorio Seguro',
            icon: Icons.contact_phone_rounded,
            isSelected: _selectedIndex == 9,
            onTap: () => selectTab(9),
          ),
        ],
      ),
      CommandNavSection(
        title: strings.isQuechua ? 'AYLLU WAQAYCHAY' : 'Prevención y Resultados',
        items: [
          CommandNavItem(
            id: 'family',
            label: 'Mi Familia Segura',
            icon: Icons.family_restroom_rounded,
            isSelected: _selectedIndex == 4,
            onTap: () => selectTab(4),
          ),
          CommandNavItem(
            id: 'found',
            label: strings.menuFoundPersons,
            icon: Icons.verified_user_rounded,
            isSelected: _selectedIndex == 2,
            onTap: () => selectTab(2),
          ),
          CommandNavItem(
            id: 'dashboard',
            label: 'Panel General',
            icon: Icons.space_dashboard_rounded,
            isSelected: _selectedIndex == 10,
            onTap: () => selectTab(10),
          ),
        ],
      ),
      CommandNavSection(
        title: 'Guías y Comunidad',
        items: [
          CommandNavItem(
            id: 'guides',
            label: strings.menuGuides,
            icon: Icons.school_rounded,
            isSelected: _selectedIndex == 3,
            onTap: () => selectTab(3),
          ),
          CommandNavItem(
            id: 'domina',
            label: 'Domina tu App',
            icon: Icons.rocket_launch_rounded,
            isSelected: _selectedIndex == 5,
            onTap: () => selectTab(5),
          ),
          CommandNavItem(
            id: 'feedback',
            label: strings.menuSuggestions,
            icon: Icons.rate_review_rounded,
            isSelected: _selectedIndex == 7,
            onTap: () => selectTab(7),
          ),
          CommandNavItem(
            id: 'about',
            label: strings.menuAbout,
            icon: Icons.info_outline_rounded,
            isSelected: _selectedIndex == 8,
            onTap: () => selectTab(8),
          ),
        ],
      ),
      CommandNavSection(
        title: 'Sistema y Cuenta',
        items: [
          if (PwaInstallService.isInstallOptionAvailable)
            CommandNavItem(
              id: 'install_pwa',
              label: PwaInstallService.isIOS
                  ? 'Instalar en iPhone / iPad'
                  : (strings.isQuechua ? 'Aplicativota churay' : 'Instalar App Web'),
              icon: PwaInstallService.isIOS
                  ? Icons.ios_share_rounded
                  : Icons.install_mobile_rounded,
              badgeText: PwaInstallService.isIOS ? 'iOS' : 'PWA',
              badgeColor: AppColors.accentColor,
              onTap: () => PwaInstallService.showAutoInstallBanner(context),
            ),
          if (PwaInstallService.isInstallOptionAvailable && !PwaInstallService.isIOS)
            CommandNavItem(
              id: 'download_apk',
              label: strings.isQuechua ? 'APK nisqata uraykachiy' : 'Descargar APK Directo',
              icon: Icons.android_rounded,
              badgeText: 'APK',
              badgeColor: AppColors.accentColor,
              onTap: PwaInstallService.downloadApk,
            ),
          if (AppDistribution.supportsInAppApkOta)
            CommandNavItem(
              id: 'ota',
              label: strings.checkUpdatesAction,
              icon: Icons.system_update_rounded,
              onTap: () => AppUpdateService.checkAndPromptIfAvailable(
                context,
                isManualCheck: true,
              ),
            ),
          CommandNavItem(
            id: 'health',
            label: strings.systemHealthAction,
            icon: Icons.analytics_outlined,
            onTap: () => AppHealthMonitor.showDiagnosticsSheet(context),
          ),
          CommandNavItem(
            id: 'logout',
            label: strings.menuLogout,
            icon: Icons.logout_rounded,
            isDestructive: true,
            onTap: () => _confirmDesktopLogout(context),
          ),
        ],
      ),
    ];
  }

  Future<void> _confirmDesktopLogout(BuildContext context) async {
    final strings = AppStrings.of(context);
    final sem = context.semantic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Row(
          children: [
            Icon(Icons.logout_rounded, color: sem.emergencyCrimson, size: 22),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                strings.menuLogout,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '${strings.logoutConfirmTitle}\n\n${strings.logoutConfirmMessage}',
          style: TextStyle(color: sem.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(strings.cancel, style: TextStyle(color: sem.textSecondary)),
          ),
          ElevatedButton(
            style: AppButtonStyles.dangerButtonStyle,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(strings.menuLogout),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (SpectatorModeService.isSpectator) {
      await SpectatorModeService.exitSpectatorMode(context);
      return;
    }
    CitizenLogoutService.markManualLogout();
    await SessionService.clearUserSession();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_demo_session', false);
      await prefs.setBool('is_superadmin', false);
      await prefs.remove('is_superadmin');
      await prefs.remove('userRole');
      await prefs.remove('user_role');
      await prefs.remove('last_phone_number');
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    if (navigatorKey.currentState != null) {
      navigatorKey.currentState!.pushNamedAndRemoveUntil('/welcome', (r) => false);
    } else if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    }
    Future.delayed(const Duration(milliseconds: 600), CitizenLogoutService.resetLogoutFlag);
  }

  Widget _buildSpectatorBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xxs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2, vertical: AppSpacing.xs + 2),
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: true),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.accentColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.visibility_rounded,
              color: AppColors.goldLight,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MODO EXPLORADOR (TEMPORAL)',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: AppColors.goldLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  'Consulta activa • Registra tus datos para alertas locales',
                  style: TextStyle(
                    color: AppColors.sidebarMutedFg,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          ElevatedButton.icon(
            onPressed: () => SpectatorModeService.promptLogin(context),
            icon: const Icon(Icons.app_registration_rounded, size: 14),
            label: const Text(
              'Registrarme',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
            style: AppButtonStyles.goldButtonStyle.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              ),
              minimumSize: const WidgetStatePropertyAll(Size.zero),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicePreviewBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xxs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2, vertical: AppSpacing.xs + 2),
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: true),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.accentColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.remove_red_eye_rounded,
              color: AppColors.goldLight,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MODO VISTA CIUDADANO (ADMIN)',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: AppColors.goldLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  'Acciones de edición y envío bloqueadas',
                  style: TextStyle(
                    color: AppColors.sidebarMutedFg,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          ElevatedButton.icon(
            onPressed: () => PolicePreviewModeService.exitPreviewMode(context),
            icon: const Icon(Icons.arrow_back_rounded, size: 14),
            label: const Text(
              'Volver',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
            style: AppButtonStyles.goldButtonStyle.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              ),
              minimumSize: const WidgetStatePropertyAll(Size.zero),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  int _getDockIndex(int screenIndex) {
    switch (screenIndex) {
      case 0:
        return 0; // Inicio (Dashboard)
      case 1:
        return 1; // Buscar (Personas Desaparecidas)
      case 4:
        return 2; // Mi Familia Segura
      case 6:
        return 3; // Buscar Mi Comisaría (Mapa GPS)
      case 9:
        return 4; // Directorio Seguro (Agenda PNP & CEM)
      default:
        return -1; // Otros módulos (Encontrados, Guías, Domina tu App, Sugerencias, Acerca de)
    }
  }

  void _onDockItemTapped(int dockIndex) {
    switch (dockIndex) {
      case 0:
        setState(() => _selectedIndex = 0);
        break;
      case 1:
        setState(() => _selectedIndex = 1);
        break;
      case 2:
        setState(() => _selectedIndex = 4); // Mi Familia Segura
        break;
      case 3:
        setState(() => _selectedIndex = 6); // Buscar Mi Comisaría (Mapa GPS)
        break;
      case 4:
        setState(() => _selectedIndex = 9); // Directorio Seguro (Agenda PNP & CEM)
        break;
    }
  }

  Widget _buildAlToqueBottomNav(BuildContext context, bool isDark) {
    final isQuechua = Provider.of<LanguageService>(context).isQuechua;

    final navItems = [
      AlToqueNavItem(
        label: isQuechua ? 'AMBER' : 'AMBER',
        activeIcon: Icons.campaign_rounded,
        inactiveIcon: Icons.campaign_outlined,
        activeColor: AppColors.errorColor,
      ),
      AlToqueNavItem(
        label: isQuechua ? 'Maskay' : 'Buscar',
        activeIcon: Icons.person_search_rounded,
        inactiveIcon: Icons.person_search_outlined,
        activeColor: AppColors.accentColor,
      ),
      AlToqueNavItem(
        label: isQuechua ? 'Ayllu' : 'Mi Familia',
        activeIcon: Icons.family_restroom_rounded,
        inactiveIcon: Icons.family_restroom_outlined,
        activeColor: AppColors.accentColor,
      ),
      AlToqueNavItem(
        label: isQuechua ? 'Kumisariya' : 'Comisaría',
        activeIcon: Icons.local_police_rounded,
        inactiveIcon: Icons.local_police_outlined,
        activeColor: AppColors.accentColor,
      ),
      AlToqueNavItem(
        label: isQuechua ? 'Directorio' : 'Directorio',
        activeIcon: Icons.contact_phone_rounded,
        inactiveIcon: Icons.contact_phone_outlined,
        activeColor: AppColors.accentColor,
      ),
    ];

    return AlToqueElevatedBottomNav(
      selectedIndex: _getDockIndex(_selectedIndex),
      items: navItems,
      onItemSelected: _onDockItemTapped,
      onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
    );
  }

  String _getSelectedScreenTitle(BuildContext context, int selectedIndex) {
    final isQuechua = Provider.of<LanguageService>(context).isQuechua;

    if (isQuechua) {
      switch (selectedIndex) {
        case 0:
          return 'AMBER WILLAKUY';
        case 1:
          return 'CHINKASQAKUNA';
        case 2:
          return 'TARISQAKUNA';
        case 3:
          return 'YACHAY GUÍAKUNA';
        case 4:
          return 'AYLLU WAQAYCHAY';
        case 5:
          return 'APP YACHAY';
        case 6:
          return 'KUMISARIYA GPS';
        case 7:
          return 'SUGERENCIAKUNA';
        case 8:
          return 'SISTEMAMANTA';
        case 9:
          return 'DIRECTORIO DE AUXILIO';
        case 10:
          return 'QALLARIY PANEL';
        default:
          return 'AMBER WILLAKUY';
      }
    }

    switch (selectedIndex) {
      case 0:
        return 'ALERTA AMBER';
      case 1:
        return 'DESAPARECIDOS';
      case 2:
        return 'LOCALIZADOS';
      case 3:
        return 'GUÍAS Y VIDEOS';
      case 4:
        return 'MI FAMILIA SEGURA';
      case 5:
        return 'GUÍA INTERACTIVA';
      case 6:
        return 'COMISARÍA GPS';
      case 7:
        return 'SUGERENCIAS';
      case 8:
        return 'INSTITUCIONAL';
      case 9:
        return 'DIRECTORIO DE AUXILIO';
      case 10:
        return 'PANEL PRINCIPAL • MÓDULOS';
      default:
        return 'ALERTA AMBER';
    }
  }
}

class _CitizenHomeScreenBody extends StatefulWidget {
  final int selectedIndex;
  final MissingQuickFilter initialMissingFilter;
  final Function(int) onIndexChanged;

  const _CitizenHomeScreenBody({
    required this.selectedIndex,
    this.initialMissingFilter = MissingQuickFilter.todos,
    required this.onIndexChanged,
  });

  @override
  State<_CitizenHomeScreenBody> createState() => _CitizenHomeScreenBodyState();
}

class _CitizenHomeScreenBodyState extends State<_CitizenHomeScreenBody> {
  @override
  Widget build(BuildContext context) {
    return LazyIndexedStack(
      index: widget.selectedIndex,
      builders: [
        // Index 0: Módulo Exclusivo e Independiente: Alertas AMBER Perú (D.L. N° 1428) - PANTALLA PRINCIPAL
        (context) => AlertaAmberScreen(
          onNavigateToGeneralCatalog: () => widget.onIndexChanged(1),
        ),
        // Index 1: Personas Desaparecidas (Carga sólo al pulsar 'Buscar')
        (context) => ViewMissingScreen(initialFilter: widget.initialMissingFilter),
        // Index 2: Personas Encontradas (Carga sólo al pulsar 'Encontrados')
        (context) => const ViewFoundScreen(),
        // Index 3: Guías Educativas (con videos didácticos oficiales)
        (context) => ReportMissingScreen(onNavigateToTab: widget.onIndexChanged),
        // Index 4: Mi Familia Segura (Kit Preventivo)
        (context) => const MiFamiliaScreen(),
        // Index 5: Domina tu App (Inducción Interactiva)
        (context) => DominaTuAppScreen(onNavigateToModule: widget.onIndexChanged),
        // Index 6: Buscar Mi Comisaría (con mapa interactivo y radar GPS en vivo)
        (context) => const ComisariasScreen(isActive: true),
        // Index 7: Sugerencias
        (context) => FeedbackScreen(onBack: () => widget.onIndexChanged(0)),
        // Index 8: Acerca de la Plataforma
        (context) => AboutScreen(onBack: () => widget.onIndexChanged(0)),
        // Index 9: Directorio Seguro (con Agenda Policial y Directorio CEM)
        (context) => const DirectorioSeguroScreen(),
        // Index 10: Dashboard Principal de Módulos (Acceso General)
        (context) => CitizenDashboardScreen(
          onNavigateToModule: (int targetIndex) {
            widget.onIndexChanged(targetIndex);
          },
        ),
      ],
    );
  }
}
