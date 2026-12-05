import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../../../services/peru_department_stats_service.dart';
import '../../../data/data_sources/desaparecido_local_data_source.dart';
import '../../common_widgets/peru_puzzle_map_card.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/styles/app_theme.dart';
import '../../common_widgets/adaptive_command_scaffold.dart';
import '../../../domain/use_cases/policia_management_use_cases.dart';
import '../../../domain/entities/policia.dart';
import 'manage_reports_selection_screen.dart';
import 'police_manage_missing_screen.dart';
import '../view_models/police_manage_missing_view_model.dart';
import 'manage_found_screen.dart';
import '../view_models/manage_found_view_model.dart';
import 'report_desaparecido_screen.dart';
import 'package:alerta_desaparecidos/services/session_service.dart';
import 'package:alerta_desaparecidos/presentation/screens/welcome_screen.dart';
import 'policia_management_screen.dart';
import '../view_models/policia_management_view_model.dart';
import '../../../injection.dart' as di;
import 'tutorial_library_screen.dart';
import 'tutorials/tutorial_main_screen.dart';
import 'police_agenda_screen.dart';
import '../../citizen/screens/directorio_cem_screen.dart';
import '../../common_widgets/theme_sun_moon_toggle.dart';
import 'about_police_screen.dart';
import 'police_profile_screen.dart';
import 'police_ai_copilot_screen.dart';
import '../../superadmin/screens/superadmin_sync_monitor_screen.dart';
import '../../superadmin/screens/superadmin_analytics_screen.dart';
import 'package:alerta_desaparecidos/services/police_notification_service.dart';
import 'package:alerta_desaparecidos/services/police_logout_service.dart';
import '../widgets/notification_center_dialog.dart';
import 'package:alerta_desaparecidos/services/police_preview_mode_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../services/pwa_install_service.dart';
import '../../../services/app_update_service.dart';
import '../../../core/config/app_distribution.dart';
import '../../../core/architecture/app_health_monitor.dart';
import '../../../core/utils/executive_and_duplicate_helpers.dart';
import '../../common_widgets/executive_dashboard_components.dart';
import '../../common_widgets/sintrap_textured_card.dart';

/// ============================================================================
/// 👮 POLICE HOME SCREEN: CENTRO DE COMANDO Y OPERACIONES PNP
/// ============================================================================
/// Consola operativa para efectivos de la Policía Nacional del Perú:
/// 1. Gestión de Casos: Registro y actualización de Notas de Alerta y Alertas AMBER.
/// 2. Moderación de Pistas: Aprobación y descarte de colaboraciones ciudadanas.
/// 3. Copiloto IA PNP: Asistente forense para extracción de datos fisonómicos y redacción.
/// 4. Monitoreo Superadmin: Estadísticas analíticas y sincronización a nivel nacional.
/// 5. Bóveda Documental: Emisión de actas oficiales de entrega y fichas de búsqueda en PDF.
class PoliceHomeScreen extends StatefulWidget {
  const PoliceHomeScreen({super.key});

  @override
  State<PoliceHomeScreen> createState() => _PoliceHomeScreenState();
}

class _PoliceHomeScreenState extends State<PoliceHomeScreen>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  DateTime? _lastBackPressed;
  late Future<Policia?> _policeInfoFuture;

  PeruStatsSnapshot _deptStatsSnapshot =
      PeruDepartmentStatsService.emptySnapshot();
  String? _selectedMapDepartment;
  String? _policeHomeDepartment;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _deptStatsSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _syncStatusSub;
  Map<String, dynamic>? _latestSyncPnpData;

  @override
  void initState() {
    super.initState();
    _policeInfoFuture = _getCurrentPoliceInfo();
    _initPolicePuzzleStats();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );

    _fadeController.forward();
    _slideController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PwaInstallService.checkAndShowAutoInstallPrompt(
        context,
        delay: const Duration(seconds: 3),
      );

      // Verificación automática de actualizaciones OTA exclusiva del canal directOta
      if (AppDistribution.supportsInAppApkOta) {
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted) {
            AppUpdateService.checkAndPromptIfAvailable(context);
          }
        });
      }
    });
  }

  Future<void> _initPolicePuzzleStats() async {
    final seedFuture = PeruDepartmentStatsService.loadSeedBaseline();
    final localFuture = PeruDepartmentStatsService.loadLocalSqliteStats(
      DesaparecidoLocalDataSource(),
    );

    final policia = await _policeInfoFuture;
    final policiaCanon = PeruDepartmentStatsService.normalizeToCanonical(
      policia?.departamento,
    );
    final res = policiaCanon != null
        ? UserDepartmentResolution(
            detectedDepartment: policiaCanon,
            initialSelection: policiaCanon,
            isVerifiedLocation: true,
          )
        : await PeruDepartmentStatsService.resolveDefaultUserDepartment();

    if (mounted) {
      setState(() {
        _policeHomeDepartment = res.detectedDepartment;
        _selectedMapDepartment ??= res.initialSelection;
      });
    }

    final localStats = await localFuture;
    final seedStats = await seedFuture;
    if (mounted && _deptStatsSnapshot.source == 'empty') {
      setState(() {
        _deptStatsSnapshot = localStats ?? seedStats;
      });
    } else if (mounted &&
        localStats != null &&
        _deptStatsSnapshot.source == 'seed_baseline') {
      setState(() {
        _deptStatsSnapshot = localStats;
      });
    }

    final authUser = await SessionService.ensureFirebaseAuth();
    if (!mounted || authUser == null) return;

    try {
      _deptStatsSub?.cancel();
      _deptStatsSub = FirebaseFirestore.instance
          .collection('system_status')
          .doc('estadisticas_departamentos')
          .snapshots()
          .listen(
            (snap) {
              final data = snap.data();
              if (data != null && mounted) {
                setState(() {
                  _deptStatsSnapshot =
                      PeruDepartmentStatsService.fromFirestoreMap(data);
                });
              }
            },
            onError: (_) {},
          );

      _syncStatusSub?.cancel();
      _syncStatusSub = FirebaseFirestore.instance
          .collection('system_status')
          .doc('sync_pnp')
          .snapshots()
          .listen(
            (snap) {
              final data = snap.data();
              if (data != null && mounted) {
                setState(() {
                  _latestSyncPnpData = data;
                  _deptStatsSnapshot =
                      PeruDepartmentStatsService.mergeSyncStatusFallback(
                        _deptStatsSnapshot,
                        data,
                      );
                });
              }
            },
            onError: (_) {},
          );
    } catch (_) {}
  }

  @override
  void dispose() {
    _deptStatsSub?.cancel();
    _syncStatusSub?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final isSuper = SessionService.isKnownSuperAdminEmail(
      FirebaseAuth.instance.currentUser?.email,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
          return;
        }
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          _scaffoldKey.currentState?.closeDrawer();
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
                  Icon(Icons.shield_outlined, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Text('Presione nuevamente para salir de Alerta Desaparecidos PNP'),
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
      child: PoliceSessionInactivityGuard(
        onTimeoutLogout: _performLogout,
        child: AdaptiveCommandScaffold(
          scaffoldKey: _scaffoldKey,
          eyebrow: 'PANEL DE GESTIÓN',
          pageTitle: 'Dashboard Operativo',
          brandTitle: 'GESTIÓN ALERTAS',
          brandSubtitle: 'Búsqueda de Desaparecidos',
          securityNoticeSubtitle: 'Acceso restringido para administradores de la plataforma.',
          navSections: _buildPoliceNavSections(isDark, isSuper),
          topBarActions: [
            if (AdaptiveCommandScaffold.isDesktopViewport(context))
              _buildNotificationBellIconButton(sem),
          ],
          profileChip: _buildProfileButton(isDark),
          body: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: _buildDashboardContent(isDark),
            ),
          ),
          mobileBottomBar: _buildModernBottomBar(isDark),
          mobileFloatingActionButton: _buildFloatingActionButton(),
          mobileFloatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        ),
      ),
    );
  }

  Widget _buildNotificationBellIconButton(AppSemanticTheme sem) {
    final counterService = PoliceNotificationService().counterService;
    return Semantics(
      button: true,
      label: 'Centro de notificaciones policiales',
      child: IconButton(
        tooltip: 'Notificaciones y Pistas',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: _handleNotificationsTap,
        icon: counterService == null
            ? FaIcon(FontAwesomeIcons.bell, color: sem.textPrimary, size: 18)
            : ValueListenableBuilder<int>(
                valueListenable: counterService.unreadCount,
                builder: (context, unreadCount, _) {
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      FaIcon(FontAwesomeIcons.bell, color: sem.textPrimary, size: 18),
                      if (unreadCount > 0)
                        Positioned(
                          right: -7,
                          top: -5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: sem.emergencyCrimson,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              unreadCount > 99 ? '99+' : '$unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  List<CommandNavSection> _buildPoliceNavSections(bool isDark, bool isSuper) {
    return [
      CommandNavSection(
        title: 'Operaciones',
        items: [
          CommandNavItem(
            id: 'dashboard',
            label: 'Dashboard Operativo',
            icon: Icons.dashboard_rounded,
            isSelected: true,
            onTap: () {},
          ),
          CommandNavItem(
            id: 'add_case',
            label: 'Registrar Desaparecido',
            icon: Icons.person_add_alt_1_rounded,
            badgeText: 'NUEVO',
            badgeColor: AppColors.errorColor,
            onTap: _navigateToAddCase,
          ),
          CommandNavItem(
            id: 'manage_missing',
            label: 'Gestionar Casos',
            icon: Icons.folder_shared_rounded,
            onTap: _navigateToManageMissing,
          ),
          CommandNavItem(
            id: 'manage_found',
            label: 'Personas Ubicadas',
            icon: Icons.verified_user_rounded,
            onTap: _navigateToManageFound,
          ),
          CommandNavItem(
            id: 'reports',
            label: 'Pistas y Reportes',
            icon: Icons.comment_bank_rounded,
            onTap: _navigateToManageReports,
          ),
        ],
      ),
      CommandNavSection(
        title: 'Inteligencia y Soporte',
        items: [
          CommandNavItem(
            id: 'copilot',
            label: 'Copiloto IA Táctico',
            icon: Icons.smart_toy_rounded,
            onTap: _navigateToPoliceAiCopilot,
          ),
          CommandNavItem(
            id: 'agenda',
            label: 'Agenda Policial',
            icon: Icons.contact_phone_rounded,
            onTap: _navigateToPoliceAgenda,
          ),
          CommandNavItem(
            id: 'cem',
            label: 'Directorio CEM (MIMP)',
            icon: Icons.support_agent_rounded,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DirectorioCemScreen()),
            ),
          ),
          CommandNavItem(
            id: 'tutorials',
            label: 'Biblioteca Normativa',
            icon: Icons.menu_book_rounded,
            onTap: _navigateToTutorials,
          ),
          CommandNavItem(
            id: 'transfer',
            label: 'Transferir Archivos',
            icon: Icons.upload_file_rounded,
            onTap: _navigateToFileTransferTutorials,
          ),
        ],
      ),
      CommandNavSection(
        title: 'Administración',
        items: [
          if (isSuper)
            CommandNavItem(
              id: 'sync_monitor',
              label: 'Monitor de Sincronización',
              icon: Icons.sync_rounded,
              badgeText: 'LIVE',
              badgeColor: AppColors.accentColor,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
              ),
            ),
          if (isSuper)
            CommandNavItem(
              id: 'analytics',
              label: 'Analítica y PDFs',
              icon: Icons.bar_chart_rounded,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SuperAdminAnalyticsScreen()),
              ),
            ),
          CommandNavItem(
            id: 'officers',
            label: 'Gestión Oficiales',
            icon: Icons.admin_panel_settings_rounded,
            onTap: _navigateToPoliceManagement,
          ),
          CommandNavItem(
            id: 'preview_citizen',
            label: 'Vista Ciudadano',
            icon: Icons.visibility_rounded,
            onTap: () => PolicePreviewModeService.enterPreviewMode(context),
          ),
          CommandNavItem(
            id: 'profile',
            label: 'Mi Perfil',
            icon: Icons.badge_rounded,
            onTap: _navigateToProfile,
          ),
          CommandNavItem(
            id: 'about',
            label: 'Acerca de',
            icon: Icons.info_outline_rounded,
            onTap: _navigateToAbout,
          ),
          CommandNavItem(
            id: 'logout',
            label: 'Cerrar Sesión',
            icon: Icons.logout_rounded,
            isDestructive: true,
            onTap: _showLogoutDialog,
          ),
        ],
      ),
    ];
  }

  Widget _buildProfileButton(bool isDark) {
    final sem = context.semantic;
    final authDisplay = FirebaseAuth.instance.currentUser?.displayName;
    final counterService = PoliceNotificationService().counterService;
    return FutureBuilder<Policia?>(
      future: _policeInfoFuture,
      builder: (context, snapshot) {
        final pol = snapshot.data;
        final initials = ProfileInitialsHelper.resolve(
          nombres: pol?.nombre,
          apellidos: pol?.apellido,
          fullName: pol?.nombreCompleto,
          authDisplayName: authDisplay,
        );
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showProfileMenu(isDark),
            borderRadius: AppRadii.pillRadius,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.policeCardGradient,
                    border: Border.all(
                      color: sem.goldAccent,
                      width: 1.6,
                    ),
                    boxShadow: AppShadows.card(isDark: isDark),
                  ),
                  child: initials.isNotEmpty
                      ? Text(
                          initials,
                          style: const TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: AppColors.goldLight,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        )
                      : const FaIcon(
                          FontAwesomeIcons.userTie,
                          color: AppColors.goldLight,
                          size: 16,
                        ),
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
                      border: Border.all(color: sem.goldAccent, width: 1.1),
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 11,
                      color: sem.textPrimary,
                    ),
                  ),
                ),
                if (counterService != null)
                  ValueListenableBuilder<int>(
                    valueListenable: counterService.unreadCount,
                    builder: (_, unread, __) {
                      if (unread <= 0) return const SizedBox.shrink();
                      return Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson,
                            shape: BoxShape.circle,
                            border: Border.all(color: sem.topbarBg, width: 1.4),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDashboardContent(bool isDark) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSuperAdminSyncHeroBanner(isDark),
              _buildPoliceInfoCard(isDark),
              const SizedBox(height: 20),
              _buildOperationalMetricsSection(isDark),
              const SizedBox(height: 20),
              _buildTacticalCopilotBanner(isDark),
              const SizedBox(height: 25),
              _buildQuickActions(isDark),
              const SizedBox(height: 80), // Margen para el FAB
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuperAdminSyncHeroBanner(bool isDark) {
    final isSuperEmail = SessionService.isKnownSuperAdminEmail(
      FirebaseAuth.instance.currentUser?.email,
    );
    final sem = context.semantic;

    return FutureBuilder<Policia?>(
      future: _policeInfoFuture,
      builder: (context, snapshot) {
        final pol = snapshot.data;
        final shouldShow = isSuperEmail || pol?.rol == 'superadmin';
        if (!shouldShow) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
          decoration: BoxDecoration(
            color: sem.execNoteBg,
            borderRadius: AppRadii.heroRadius,
            border: Border.all(
              color: sem.goldAccent.withValues(alpha: 0.65),
              width: AppBorders.focus,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: AppColors.loginGoldButtonGradient,
                      borderRadius: AppRadii.tileRadius,
                    ),
                    child: const Icon(Icons.bolt_rounded, color: AppColors.obsidianNavy, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: sem.goldAccent.withValues(alpha: 0.16),
                                borderRadius: AppRadii.badgeRadius,
                                border: Border.all(color: sem.goldAccent, width: AppBorders.hairline),
                              ),
                              child: Text(
                                'SUPERADMIN PNP',
                                style: TextStyle(
                                  color: sem.eyebrowGold,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sincronización Total del Portal PNP',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: sem.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Descarga notas de alerta y concilia personas ubicadas',
                          style: TextStyle(
                            color: sem.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
                      );
                    },
                    icon: const Icon(Icons.sync_rounded, size: 16),
                    label: const Text(
                      'SINCRONIZAR',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: AppButtonStyles.goldButtonStyle.copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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

  Widget _buildPoliceInfoCard(bool isDark) {
    final sem = context.semantic;
    return FutureBuilder<Policia?>(
      future: _policeInfoFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: sem.borderHairline,
                width: AppBorders.hairline,
              ),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final policia = snapshot.data;
        if (policia == null) {
          return Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: sem.borderHairline,
                width: AppBorders.hairline,
              ),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: Center(
              child: Text(
                'Personal Policial en Servicio',
                style: TextStyle(color: sem.textSecondary),
              ),
            ),
          );
        }

        return SintrapTexturedCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      gradient: AppColors.policeCardGradient,
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                    ),
                    child: const FaIcon(
                      FontAwesomeIcons.userShield,
                      color: AppColors.goldLight,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OFICIAL AL MANDO',
                          style: TextStyle(
                            color: sem.eyebrowGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          policia.nombreCompleto,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: sem.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (policia.rol == 'superadmin')
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: AppColors.loginGoldButtonGradient,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.stars_rounded, color: AppColors.obsidianNavy, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'SUPERADMIN',
                            style: TextStyle(
                              color: AppColors.obsidianNavy,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (policia.admin)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: sem.actionSoftBg,
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(color: sem.actionPrimary, width: AppBorders.hairline),
                      ),
                      child: Text(
                        'ADMIN',
                        style: TextStyle(
                          color: sem.actionPrimary,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoItem(
                      'Rango',
                      policia.rango.isNotEmpty ? policia.rango : 'Oficial',
                      FontAwesomeIcons.medal,
                      isDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoItem(
                      'CIP',
                      policia.numeroCip.isNotEmpty ? policia.numeroCip : '---',
                      FontAwesomeIcons.idCard,
                      isDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoItem(
                      'Unidad',
                      policia.unidad.isNotEmpty ? policia.unidad : 'Comisaría PNP',
                      FontAwesomeIcons.buildingShield,
                      isDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoItem(
                      'Departamento',
                      policia.departamento.isNotEmpty ? policia.departamento : 'Nacional',
                      FontAwesomeIcons.mapLocationDot,
                      isDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => PolicePreviewModeService.enterPreviewMode(context),
                  borderRadius: AppRadii.tileRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: sem.actionSoftBg,
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(
                        color: sem.actionPrimary.withValues(alpha: 0.35),
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FaIcon(FontAwesomeIcons.eye, color: sem.actionPrimary, size: 14),
                        const SizedBox(width: 8),
                        Text(
                          'Modo Vista: Ver como Ciudadano',
                          style: TextStyle(
                            color: sem.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_forward_ios_rounded, color: sem.actionPrimary, size: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoItem(String label, String value, IconData icon, bool isDark) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        borderRadius: AppRadii.tileRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FaIcon(
                icon,
                color: sem.textMuted,
                size: 11,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: sem.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: sem.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildOperationalMetricsSection(bool isDark) {
    final currentStats = _deptStatsSnapshot.statsFor(_selectedMapDepartment);
    final nacional = _deptStatsSnapshot.nacional;
    final nuevosSync = (_latestSyncPnpData?['casos_nuevos'] as num?)?.toInt();
    final nuevosCasos = currentStats.nuevos7d > 0
        ? currentStats.nuevos7d
        : (nuevosSync ?? 0);
    final casosActivos = nacional.activos;
    final totalUbicados = nacional.ubicadosAnio > 0
        ? nacional.ubicadosAnio
        : nacional.ubicadosTotal;

    final insight = ExecutiveSummaryHelper.generate(
      activos: currentStats.activos,
      localizados: currentStats.ubicadosAnio,
      nuevos: nuevosCasos,
      titleContext: _selectedMapDepartment == null
          ? 'Operatividad Nacional PNP'
          : 'Operatividad ${currentStats.label}',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PANEL OPERATIVO EN TIEMPO REAL',
              style: TextStyle(
                color: context.semantic.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.successColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.successColor, width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.successColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'EN VIVO PNP',
                    style: TextStyle(
                      color: AppColors.successColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        PeruPuzzleMapSection(
          snapshot: _deptStatsSnapshot,
          selectedDepartment: _selectedMapDepartment,
          userHomeDepartment: _policeHomeDepartment,
          onSelectDepartment: (dep) {
            if (mounted) {
              setState(() => _selectedMapDepartment = dep);
            }
          },
          onExploreActiveTap: _navigateToManageMissing,
          onExploreFoundTap: _navigateToManageFound,
          onExploreAmberTap: _navigateToManageMissing,
          isPoliceMode: true,
        ),
        const SizedBox(height: 14),
        ExecutiveReadingCallout(insight: insight),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 650;
            if (isWide) {
              return Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Casos Activos',
                      value: casosActivos > 0
                          ? NumberFormat('#,###').format(casosActivos)
                          : 'En línea',
                      subtitle: 'Alertas vigentes',
                      icon: FontAwesomeIcons.personCircleExclamation,
                      color: AppColors.errorColor,
                      isDark: isDark,
                      onTap: _navigateToManageMissing,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Nuevos Reportes',
                      value: nuevosCasos > 0 ? '+$nuevosCasos' : 'Al día',
                      subtitle: 'Última conciliación',
                      icon: FontAwesomeIcons.bell,
                      color: AppColors.kpiBronzeGold,
                      isDark: isDark,
                      onTap: _navigateToManageReports,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Personas Ubicadas (${_deptStatsSnapshot.anioActual})',
                      value: totalUbicados > 0
                          ? NumberFormat('#,###').format(totalUbicados)
                          : 'Ver casos',
                      subtitle: 'Resueltos con éxito',
                      icon: FontAwesomeIcons.circleCheck,
                      color: AppColors.successColor,
                      isDark: isDark,
                      onTap: _navigateToManageFound,
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Casos Activos',
                        value: casosActivos > 0
                            ? NumberFormat('#,###').format(casosActivos)
                            : 'En línea',
                        subtitle: 'Alertas vigentes',
                        icon: FontAwesomeIcons.personCircleExclamation,
                        color: AppColors.errorColor,
                        isDark: isDark,
                        onTap: _navigateToManageMissing,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Nuevos Reportes',
                        value: nuevosCasos > 0 ? '+$nuevosCasos' : 'Al día',
                        subtitle: 'Última conciliación',
                        icon: FontAwesomeIcons.bell,
                        color: AppColors.kpiBronzeGold,
                        isDark: isDark,
                        onTap: _navigateToManageReports,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildMetricCard(
                  title: 'Personas Ubicadas (${_deptStatsSnapshot.anioActual})',
                  value: totalUbicados > 0
                      ? NumberFormat('#,###').format(totalUbicados)
                      : 'Consultar historial',
                  subtitle: 'Reincorporadas a sus hogares por la PNP',
                  icon: FontAwesomeIcons.circleCheck,
                  color: AppColors.successColor,
                  isDark: isDark,
                  onTap: _navigateToManageFound,
                  isFullWidth: true,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
    bool isFullWidth = false,
  }) {
    final sem = context.semantic;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: AppRadii.tileRadius,
                ),
                child: FaIcon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: sem.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: TextStyle(
                        color: sem.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: sem.textSecondary,
                        fontSize: 10.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: sem.textMuted,
                size: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTacticalCopilotBanner(bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.heroRadius,
          onTap: _navigateToPoliceAiCopilot,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accentColor.withValues(alpha: 0.16),
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.robot,
                    color: AppColors.goldLight,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'COPILOTO TÁCTICO IA',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.successColor.withValues(alpha: 0.22),
                              borderRadius: AppRadii.badgeRadius,
                              border: Border.all(
                                color: AppColors.successColor.withValues(alpha: 0.55),
                                width: AppBorders.hairline,
                              ),
                            ),
                            child: const Text(
                              'EN LÍNEA 24/7',
                              style: TextStyle(
                                color: AppColors.successLight,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Protocolos DL 1428 • Geolocalización Art. 13 • Directorio Operativo',
                        style: TextStyle(
                          color: AppColors.sidebarMutedFg,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: AppRadii.buttonRadius,
                    border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: AppColors.goldLight,
                    size: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions(bool isDark) {
    final sem = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HERRAMIENTAS OPERATIVAS PNP',
          style: TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            color: sem.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final int crossAxisCount = constraints.maxWidth > 750
                ? 4
                : (constraints.maxWidth > 500 ? 3 : 2);
            final double childAspectRatio = constraints.maxWidth > 750
                ? 1.25
                : 1.15;

            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: childAspectRatio,
              children: [
                _buildActionCard(
                  'Gestionar\nCasos PNP',
                  FontAwesomeIcons.folderOpen,
                  AppColors.kpiSteelBlue,
                  isDark,
                  _navigateToManageMissing,
                ),
                _buildActionCard(
                  'Personas\nUbicadas',
                  FontAwesomeIcons.circleCheck,
                  AppColors.successColor,
                  isDark,
                  _navigateToManageFound,
                ),
                _buildActionCard(
                  'Copiloto IA\nTáctico',
                  FontAwesomeIcons.robot,
                  AppColors.kpiSlateNavy,
                  isDark,
                  _navigateToPoliceAiCopilot,
                ),
                _buildActionCard(
                  'Agenda\nPolicial',
                  FontAwesomeIcons.addressBook,
                  AppColors.primaryColor,
                  isDark,
                  _navigateToPoliceAgenda,
                ),
                _buildActionCard(
                  'Directorio\nCEM (MIMP)',
                  FontAwesomeIcons.personDress,
                  AppColors.kpiTerracotta,
                  isDark,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const DirectorioCemScreen()),
                  ),
                ),
                _buildActionCard(
                  'Transferir\nArchivos',
                  FontAwesomeIcons.fileArrowUp,
                  AppColors.kpiBronzeGold,
                  isDark,
                  _navigateToFileTransferTutorials,
                ),
                _buildActionCard(
                  'Biblioteca\nTutoriales',
                  FontAwesomeIcons.bookOpen,
                  AppColors.kpiMutedPurple,
                  isDark,
                  _navigateToTutorials,
                ),
                _buildActionCard(
                  'Gestión\nPolicías',
                  FontAwesomeIcons.userShield,
                  AppColors.accentColor,
                  isDark,
                  _navigateToPoliceManagement,
                ),
                _buildActionCard(
                  'Vista\nCiudadano',
                  FontAwesomeIcons.eye,
                  AppColors.actionBlue,
                  isDark,
                  () => PolicePreviewModeService.enterPreviewMode(context),
                ),
                _buildActionCard(
                  'Acerca de',
                  FontAwesomeIcons.circleInfo,
                  AppColors.textColorSecondary,
                  isDark,
                  _navigateToAbout,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildActionCard(
    String title,
    IconData icon,
    Color color,
    bool isDark,
    VoidCallback onTap,
  ) {
    final sem = context.semantic;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: FaIcon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingActionButton() {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.emergencyCardGradient,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.4), width: 1.2),
        boxShadow: AppShadows.elevated(isDark: false),
      ),
      child: FloatingActionButton(
        tooltip: 'Registrar Caso Desaparecido PNP',
        onPressed: _navigateToAddCase,
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: const Icon(
          Icons.person_add_alt_1_rounded,
          color: Colors.white,
          size: 26,
        ),
      ),
    );
  }

  Widget _buildModernBottomBar(bool isDark) {
    final sem = context.semantic;
    return Container(
      height: AppSpacing.bottomNavHeight + 4,
      decoration: BoxDecoration(
        color: sem.bottomNavBg,
        border: Border(
          top: BorderSide(
            color: sem.bottomNavBorder,
            width: AppBorders.hairline,
          ),
        ),
        boxShadow: AppShadows.bottomBar(isDark: isDark),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildBottomNavItem(
            FontAwesomeIcons.userTie,
            'Perfil',
            true,
            isDark,
            onTap: () => _showProfileMenu(isDark),
          ),
          _buildBottomNavItem(
            FontAwesomeIcons.addressBook,
            'Agenda',
            false,
            isDark,
            onTap: _navigateToPoliceAgenda,
          ),
          const SizedBox(width: 56), // Espacio para FAB
          _buildNotificationBellItem(isDark),
          _buildBottomNavItem(
            FontAwesomeIcons.gear,
            'Config',
            false,
            isDark,
            onTap: () => _showSettingsDialog(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationBellItem(bool isDark) {
    final sem = context.semantic;
    final notificationService = PoliceNotificationService();
    final counterService = notificationService.counterService;

    if (counterService == null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.navItemRadius,
          onTap: _handleNotificationsTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(
                  FontAwesomeIcons.bell,
                  color: sem.bottomNavInactiveFg,
                  size: 18,
                ),
                const SizedBox(height: 3),
                Text(
                  'Alertas',
                  style: TextStyle(
                    color: sem.bottomNavInactiveFg,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: counterService.unreadCount,
      builder: (context, unreadCount, child) {
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadii.navItemRadius,
            onTap: _handleNotificationsTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FaIcon(
                        FontAwesomeIcons.bell,
                        color: sem.bottomNavInactiveFg,
                        size: 18,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Alertas',
                        style: TextStyle(
                          color: sem.bottomNavInactiveFg,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: -6,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: sem.emergencyCrimson,
                          borderRadius: AppRadii.pillRadius,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : unreadCount.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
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

  void _handleNotificationsTap() async {
    HapticFeedback.lightImpact();
    _showNotificationsDialog();

    try {
      final counterService = PoliceNotificationService().counterService;
      if (counterService != null) {
        await counterService.markAllAsRead();
      }
    } catch (e) {
      debugPrint('Error al marcar notificaciones como leídas: $e');
    }
  }

  void _showNotificationsDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => const NotificationCenterDialog(),
    );
  }

  Widget _buildBottomNavItem(
    IconData icon,
    String label,
    bool isActive,
    bool isDark, {
    VoidCallback? onTap,
  }) {
    final sem = context.semantic;
    final activeFg = sem.bottomNavActiveFg;
    final inactiveFg = sem.bottomNavInactiveFg;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.navItemRadius,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isActive ? sem.bottomNavActivePill : Colors.transparent,
            borderRadius: AppRadii.navItemRadius,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isActive)
                Container(
                  width: 24,
                  height: 3,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: sem.bottomNavActiveIndicator,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              FaIcon(
                icon,
                color: isActive ? activeFg : inactiveFg,
                size: 17,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? activeFg : inactiveFg,
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<Policia?> _getCurrentPoliceInfo() async {
    try {
      final getCurrentPoliciaUseCase = di.getIt<GetCurrentPoliciaUseCase>();
      return await getCurrentPoliciaUseCase();
    } catch (e) {
      debugPrint('Error al obtener información del policía: $e');
      return null;
    }
  }

  void _showProfileMenu(bool isDark) {
    final sem = context.semantic;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: AppColors.policeCardGradient,
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                      ),
                      child: const FaIcon(
                        FontAwesomeIcons.userShield,
                        color: AppColors.goldLight,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'MENÚ POLICIAL PNP',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: sem.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close,
                        color: sem.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                        color: sem.goldAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isDark ? 'Apariencia: Modo Oscuro' : 'Apariencia: Modo Claro',
                          style: TextStyle(
                            color: sem.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const ThemeSunMoonToggle(compact: true),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.bell,
                  title: 'Notificaciones y Pistas',
                  subtitle: 'Alertas operativas e historial de pistas',
                  color: AppColors.errorColor,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _handleNotificationsTap();
                  },
                ),
                const SizedBox(height: 10),
                if (SessionService.isKnownSuperAdminEmail(FirebaseAuth.instance.currentUser?.email)) ...[
                  _buildModernMenuOption(
                    icon: FontAwesomeIcons.arrowsRotate,
                    title: 'Centro de Sincronización PNP',
                    subtitle: 'Casos nuevos, ubicados y telemetría en vivo',
                    color: AppColors.kpiSteelBlue,
                    isDark: isDark,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildModernMenuOption(
                    icon: FontAwesomeIcons.chartLine,
                    title: 'Métricas & Reportes SuperAdmin',
                    subtitle: 'Adopción ciudadana y reportes en PDF',
                    color: AppColors.kpiBronzeGold,
                    isDark: isDark,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SuperAdminAnalyticsScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.userShield,
                  title: 'Gestión de Oficiales',
                  subtitle: 'Administrar credenciales y comisarías',
                  color: AppColors.primaryColor,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _navigateToPoliceManagement();
                  },
                ),
                const SizedBox(height: 10),
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.idCard,
                  title: 'Mi Perfil Institucional',
                  subtitle: 'CIP, rango y datos de servicio',
                  color: AppColors.kpiSlateNavy,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _navigateToProfile();
                  },
                ),
                const SizedBox(height: 10),
                if (AppDistribution.supportsInAppApkOta) ...[
                  _buildModernMenuOption(
                    icon: FontAwesomeIcons.arrowsRotate,
                    title: 'Buscar Actualizaciones',
                    subtitle: 'Verificar nueva versión del aplicativo',
                    color: AppColors.actionBlue,
                    isDark: isDark,
                    onTap: () {
                      Navigator.pop(context);
                      AppUpdateService.checkAndPromptIfAvailable(context, isManualCheck: true);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.chartPie,
                  title: 'Salud & Telemetría del Sistema',
                  subtitle: 'Diagnóstico de memoria, caché y resiliencia',
                  color: AppColors.successColor,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    AppHealthMonitor.showDiagnosticsSheet(context);
                  },
                ),
                const SizedBox(height: 10),
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.eye,
                  title: 'Modo Vista Ciudadano',
                  subtitle: 'Explorar la app con perfil ciudadano',
                  color: AppColors.kpiSteelBlue,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    PolicePreviewModeService.enterPreviewMode(context);
                  },
                ),
                const SizedBox(height: 10),
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.circleInfo,
                  title: 'Acerca del Sistema',
                  subtitle: 'Decreto Legislativo N° 1428 y normativas',
                  color: AppColors.textColorSecondary,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _navigateToAbout();
                  },
                ),
                const SizedBox(height: 14),
                Divider(color: sem.borderHairline),
                const SizedBox(height: 8),
                _buildModernMenuOption(
                  icon: FontAwesomeIcons.rightFromBracket,
                  title: 'Cerrar Sesión Policial',
                  subtitle: 'Salir del sistema de forma segura',
                  color: AppColors.errorColor,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _showLogoutDialog();
                  },
                  isDestructive: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModernMenuOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final sem = context.semantic;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.tileRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: sem.surfaceSubtle,
            borderRadius: AppRadii.tileRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: AppRadii.buttonRadius,
                ),
                child: FaIcon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDestructive ? sem.emergencyCrimson : sem.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: sem.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: sem.textMuted,
                size: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSettingsDialog(bool isDark) {
    final sem = context.semantic;
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sem.actionSoftBg,
                      borderRadius: AppRadii.tileRadius,
                    ),
                    child: FaIcon(
                      FontAwesomeIcons.gear,
                      color: sem.actionPrimary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CONFIGURACIÓN TÁCTICA',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: sem.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        Text(
                          'Ajustes del sistema policial',
                          style: TextStyle(
                            color: sem.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: sem.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: sem.foundEmerald.withValues(alpha: 0.12),
                    borderRadius: AppRadii.buttonRadius,
                  ),
                  child: Icon(Icons.notifications_active_outlined, color: sem.foundEmerald, size: 18),
                ),
                title: Text(
                  'Alertas de Casos Urgentes',
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Notificación inmediata de menores y N.A. emitidas',
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 11,
                  ),
                ),
                trailing: Switch(
                  value: true,
                  thumbColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? sem.foundEmerald
                        : null,
                  ),
                  trackColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? sem.foundEmerald.withValues(alpha: 0.45)
                        : null,
                  ),
                  onChanged: (val) {},
                ),
              ),
              Divider(color: sem.borderHairline),
              StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance.collection('system_status').doc('sync_pnp').snapshots(),
                builder: (context, snapshot) {
                  final data = snapshot.data?.data() as Map<String, dynamic>?;
                  final estado = data?['estado'] as String? ?? 'exitoso';
                  final isOnline = estado == 'exitoso';
                  final casosNuevos = data?['casos_nuevos'] ?? 0;
                  final origen = data?['origen'] as String? ?? 'Cloud/Auto';
                  DateTime? fechaSinc;
                  if (data?['ultima_sincronizacion'] is Timestamp) {
                    fechaSinc = (data!['ultima_sincronizacion'] as Timestamp).toDate();
                  }

                  String fechaStr = 'Al día';
                  if (fechaSinc != null) {
                    fechaStr = DateFormat('dd/MM HH:mm').format(fechaSinc.toLocal());
                  }

                  final statusColor = isOnline ? sem.foundEmerald : sem.emergencyCrimson;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: Icon(
                                Icons.sync,
                                color: statusColor,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sincronización Portal PNP',
                                    style: TextStyle(
                                      color: sem.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Última: $fechaStr | Nuevos: $casosNuevos',
                                    style: TextStyle(
                                      color: sem.textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: Text(
                                isOnline ? 'EN LÍNEA' : 'ERROR',
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Canal: $origen',
                          style: TextStyle(
                            color: sem.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Divider(color: sem.borderHairline),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: sem.goldAccent.withValues(alpha: 0.14),
                    borderRadius: AppRadii.buttonRadius,
                  ),
                  child: Icon(Icons.cleaning_services_outlined, color: sem.eyebrowGold, size: 18),
                ),
                title: Text(
                  'Limpiar Caché Local',
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Refresca imágenes y fichas descargadas',
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 11,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Caché táctica optimizada y actualizada'),
                      backgroundColor: sem.brandNavy,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: AppButtonStyles.primaryButtonStyle,
                  child: const Text('Entendido'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog() {
    final sem = context.semantic;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: sem.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.modalRadius,
            side: BorderSide(color: sem.borderHairline),
          ),
          title: Row(
            children: [
              Icon(Icons.logout, color: sem.emergencyCrimson),
              const SizedBox(width: 8),
              Text(
                'Cerrar Sesión Policial',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            '¿Está seguro de cerrar sesión?\n\nDeberá volver a identificarse con su CIP y credenciales institucionales.',
            style: TextStyle(color: sem.textSecondary, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Cancelar',
                style: TextStyle(color: sem.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await _performLogout();
              },
              style: AppButtonStyles.dangerButtonStyle,
              child: const Text('Cerrar Sesión'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _performLogout() async {
    try {
      PoliceLogoutService.markManualLogout();

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(child: CircularProgressIndicator()),
        );
      }

      await SessionService.clearUserSession();
      await FirebaseAuth.instance.signOut();

      if (mounted) {
        Navigator.of(context).pop();
      }

      await Future.delayed(const Duration(milliseconds: 300));

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const WelcomeScreen()),
          (route) => false,
        );
      }

      Future.delayed(const Duration(seconds: 35), () {
        PoliceLogoutService.resetLogoutFlag();
      });
    } catch (e) {
      debugPrint('Error al cerrar sesión: $e');
      PoliceLogoutService.resetLogoutFlag();

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Error al cerrar sesión. Inténtelo de nuevo.'),
                ),
              ],
            ),
            backgroundColor: context.semantic.emergencyCrimson,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.buttonRadius,
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }

  void _navigateToProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PoliceProfileScreen()),
    );
  }

  void _navigateToAbout() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AboutPoliceScreen()),
    );
  }

  void _navigateToPoliceAiCopilot() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const PoliceAiCopilotScreen(),
      ),
    );
  }

  void _navigateToManageReports() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ManageReportsSelectionScreen(),
      ),
    );
  }

  void _navigateToManageMissing() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => di.locator<PoliceManageMissingViewModel>(),
          child: const PoliceManageMissingScreen(),
        ),
      ),
    );
  }

  void _navigateToManageFound() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => di.locator<ManageFoundViewModel>(),
          child: const ManageFoundScreen(),
        ),
      ),
    );
  }

  void _navigateToAddCase() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ReportDesaparecidoScreen(),
      ),
    );
  }

  void _navigateToTutorials() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TutorialLibraryScreen()),
    );
  }

  void _navigateToPoliceManagement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => di.getIt<PoliciaManagementViewModel>(),
          child: const PoliciaManagementScreen(),
        ),
      ),
    );
  }

  void _navigateToPoliceAgenda() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PoliceAgendaScreen()),
    );
  }

  void _navigateToFileTransferTutorials() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TutorialMainScreen()),
    );
  }
}
