import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../services/session_service.dart';
import '../../../services/peru_department_stats_service.dart';
import '../../../data/data_sources/desaparecido_local_data_source.dart';
import 'package:alerta_desaparecidos/services/police_preview_mode_service.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/localization/app_strings.dart';
import '../../../common/assets/app_assets.dart';
import '../../common_widgets/scale_on_tap.dart';
import '../../common_widgets/peru_puzzle_map_card.dart';
import 'directorio_cem_screen.dart';
import 'view_missing_screen.dart';
import 'view_found_screen.dart';
import '../widgets/sos_dialog.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/executive_and_duplicate_helpers.dart';
import '../../common_widgets/executive_dashboard_components.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class CitizenDashboardScreen extends StatefulWidget {
  final Function(int) onNavigateToModule;

  const CitizenDashboardScreen({super.key, required this.onNavigateToModule});

  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen>
    with TickerProviderStateMixin {
  late AnimationController _headerAnimationController;
  late AnimationController _cardsAnimationController;
  late Animation<double> _headerAnimation;
  late Animation<double> _cardsAnimation;

  String _userName = '';
  String _userNombres = '';
  String _userApellidos = '';
  String _userPhone = '';
  String _userZona = 'Perú';
  bool _isLoadingUserData = true;

  PeruStatsSnapshot _deptStatsSnapshot =
      PeruDepartmentStatsService.emptySnapshot();
  String? _selectedMapDepartment;
  String? _userHomeDepartment;
  bool _isDetectingLocation = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _deptStatsSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _syncStatusSub;
  Map<String, dynamic>? _latestSyncPnpData;

  // 🏛️ Lista estructurada y agrupada de módulos con distintivos institucionales SINTRAP
  List<DashboardModule> _getModules(AppStrings s) => [
    DashboardModule(
      title: s.isQuechua ? 'AMBER\nWillakuy' : 'Alertas\nAMBER',
      subtitle: s.isQuechua ? 'Utqay maskay (D.L. 1428)' : 'Emergencias D.L. 1428',
      icon: FontAwesomeIcons.bullhorn,
      color: AppColors.errorColor,
      badgeText: 'D.L. 1428',
      index: 0,
      assetIcon: AppAssets.badgeAmberAlert,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Chinkasqa\nRunakuna' : 'Personas\nDesaparecidas',
      subtitle: s.isQuechua ? 'Kunan kasqankuna' : 'Padrón Nacional',
      icon: FontAwesomeIcons.userMinus,
      color: AppColors.kpiTerracotta,
      badgeText: s.isQuechua ? 'Notas Alerta' : 'Notas Alerta',
      index: 1,
      assetIcon: AppAssets.badgeVerificadoOficial,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Tarisqa\nRunakuna' : 'Personas\nEncontradas',
      subtitle: s.isQuechua ? 'Allinllaña kasqanku' : 'Casos resueltos',
      icon: FontAwesomeIcons.userCheck,
      color: AppColors.successColor,
      badgeText: s.isQuechua ? 'Tarisqakuna' : 'Localizados',
      index: 2,
      assetIcon: AppAssets.badgeLocalizadoExito,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Yachay\nGuíakuna' : 'Guías\nEducativas',
      subtitle: s.isQuechua ? 'Videos yachaykuna' : 'Guías y Videos de Búsqueda',
      icon: FontAwesomeIcons.graduationCap,
      color: AppColors.kpiSteelBlue,
      badgeText: s.isQuechua ? 'Yachay' : 'Videos y Guías',
      index: 3,
      assetIcon: AppAssets.mockupAficheDigital,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Ayllu\nWaqaychay' : 'Mi Familia\nSegura',
      subtitle: s.isQuechua ? 'Wawakuna waqaychay' : 'Kit digital hijos',
      icon: FontAwesomeIcons.peopleRoof,
      color: AppColors.kpiBronzeGold,
      badgeText: 'Kit Digital',
      index: 4,
      assetIcon: AppAssets.iconCarnetSosFamilia,
    ),
    DashboardModule(
      title: s.isQuechua ? 'App Kamachiypaq\nYachay' : 'Domina tu App\n(Inducción)',
      subtitle: s.isQuechua ? 'Mosoq yachaykuna' : 'Academia y Retos',
      icon: FontAwesomeIcons.rocket,
      color: AppColors.actionBlue,
      badgeText: 'Inducción',
      index: 5,
      assetIcon: AppAssets.iconRadarGps,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Kumisariya\nMaskhay' : 'Buscar Mi\nComisaría',
      subtitle: s.isQuechua ? 'Saywiti GPS' : 'Mapa GPS en vivo',
      icon: FontAwesomeIcons.buildingShield,
      color: AppColors.primaryColor,
      badgeText: 'GPS Mapa',
      index: 6,
      assetIcon: AppAssets.iconRadarGps,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Kallpachasqa\nDirectorio' : 'Directorio\nSeguro',
      subtitle: s.isQuechua ? 'Comisariyas • CEM' : 'Comisarías • CEM',
      icon: FontAwesomeIcons.addressBook,
      color: AppColors.kpiSlateNavy,
      badgeText: 'COMISARÍAS • CEM',
      index: 9,
      assetIcon: AppAssets.iconLinea114,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Yuyaychaykuna\nBandeja' : 'Bandeja de\nSugerencias',
      subtitle: s.isQuechua ? 'Willawayku' : 'Canal de feedback',
      icon: FontAwesomeIcons.lightbulb,
      color: AppColors.kpiMutedPurple,
      badgeText: s.isQuechua ? 'Llaqta' : 'Comunidad',
      index: 7,
      assetIcon: AppAssets.thumbPistasComunidad,
    ),
    DashboardModule(
      title: s.isQuechua ? 'Sistemamanta\nWillay' : 'Acerca de la\nPlataforma',
      subtitle: 'Iniciativa Ciudadana',
      icon: FontAwesomeIcons.circleInfo,
      color: AppColors.textColorSecondary,
      badgeText: 'Info',
      index: 8,
      assetIcon: AppAssets.badgeVerificadoOficial,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadUserData();
    _initPuzzleStatsAndRegion();
  }

  Future<void> _initPuzzleStatsAndRegion() async {
    // 1. Resolver departamento del usuario (Sesión -> GPS silencioso -> Perfil -> Lima)
    final regionFuture =
        PeruDepartmentStatsService.resolveDefaultUserDepartment();
    // 2. Semilla inmediata para evitar tarjetas en 0 durante el arranque
    final seedFuture = PeruDepartmentStatsService.loadSeedBaseline();
    // 3. Consulta SQLite local rápida en Android/iOS
    final localFuture = PeruDepartmentStatsService.loadLocalSqliteStats(
      DesaparecidoLocalDataSource(),
    );

    final res = await regionFuture;
    if (mounted) {
      setState(() {
        _userHomeDepartment = res.detectedDepartment;
        _selectedMapDepartment ??= res.initialSelection;
        if (_userZona == 'Perú' && res.detectedDepartment != null) {
          _userZona = PeruDepartmentStatsService.displayLabelFor(
            res.detectedDepartment!,
          );
        }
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

    // 4. Asegurar auth antes de suscribirse a `system_status` para evitar errores iniciales de permisos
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

  Future<void> _handleDetectMyLocation() async {
    if (_isDetectingLocation) return;
    setState(() => _isDetectingLocation = true);
    try {
      final res = await PeruDepartmentStatsService.resolveDefaultUserDepartment(
        promptGpsIfNeeded: true,
      );
      if (mounted && res.isVerifiedLocation && res.detectedDepartment != null) {
        setState(() {
          _userHomeDepartment = res.detectedDepartment;
          _selectedMapDepartment = res.detectedDepartment;
          _userZona = PeruDepartmentStatsService.displayLabelFor(
            res.detectedDepartment!,
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingLocation = false);
      }
    }
  }

  void _initializeAnimations() {
    _headerAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _cardsAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _headerAnimation = CurvedAnimation(
      parent: _headerAnimationController,
      curve: Curves.easeOutCubic,
    );

    _cardsAnimation = CurvedAnimation(
      parent: _cardsAnimationController,
      curve: Curves.easeOutCubic,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _headerAnimationController.forward();
      _cardsAnimationController.forward();
    });
  }

  @override
  void dispose() {
    _deptStatsSub?.cancel();
    _syncStatusSub?.cancel();
    _headerAnimationController.dispose();
    _cardsAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    if (PolicePreviewModeService.isPreviewActive) {
      if (mounted) {
        setState(() {
          _userName = 'Modo Vista Ciudadano';
          _userPhone = 'Vista Previa';
          _isLoadingUserData = false;
        });
      }
      return;
    }
    try {
      final session = await SessionService.getUserSession();
      if (session != null && session['name'] != null && session['name'] != 'Usuario') {
        final dep = (session['departamento'] ?? '').toString().trim();
        final prov = (session['provincia'] ?? '').toString().trim();
        final zona = [if (prov.isNotEmpty) prov, if (dep.isNotEmpty) dep].join(', ');
        if (mounted) {
          setState(() {
            _userName = session['name'];
            _userNombres = (session['nombres'] ?? '').toString().trim();
            _userApellidos = (session['apellidos'] ?? '').toString().trim();
            _userPhone = session['phoneNumber'] ?? 'Teléfono vinculado';
            if (zona.isNotEmpty) _userZona = zona;
            _isLoadingUserData = false;
          });
        }
        return;
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final phoneNumber = user.phoneNumber ?? 'Teléfono vinculado';

        final userDoc = await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(user.uid)
            .get();

        if (userDoc.exists) {
          final userData = userDoc.data() as Map<String, dynamic>;
          final nombres = (userData['nombres'] ?? '').toString().trim();
          final apellidos = (userData['apellidos'] ?? '').toString().trim();
          final fullName = '$nombres $apellidos'.trim();

          if (mounted) {
            setState(() {
              _userName = fullName.isNotEmpty ? fullName : (user.displayName ?? 'Ciudadano');
              _userNombres = nombres;
              _userApellidos = apellidos;
              _userPhone = phoneNumber;
              _isLoadingUserData = false;
            });
          }
          return;
        }
      }

      if (mounted) {
        setState(() {
          _userName = session?['name'] ?? 'Ciudadano';
          _userPhone = session?['phoneNumber'] ?? 'Alerta Perú';
          _isLoadingUserData = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _userName = 'Ciudadano';
          _userPhone = 'Alerta Perú';
          _isLoadingUserData = false;
        });
      }
    }
  }

  Future<void> _callCentral114() async {
    final uri = Uri.parse('tel:114');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Línea gratuita 114 disponible en teléfonos móviles.')),
          );
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final bgColor = sem.canvasBg;
    final s = AppStrings.of(context);

    return Container(
      color: bgColor,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              // 🏛️ Header Ejecutivo de Alta Seguridad
              _buildExecutiveHeader(s),

              const SizedBox(height: 16),

              // 📊 Panel Ejecutivo Nacional PNP (Donut Perú + KPIs + Lectura Ejecutiva)
              _buildCitizenExecutiveOverview(s),

              const SizedBox(height: 16),

              // 🚀 Banner Destacado: Domina tu App (Inducción y Simuladores)
              _buildDominaTuAppDashboardCard(isDark, s),

              const SizedBox(height: 16),

              // 🚨 Cinta de Acción Inmediata (Central 114 + Pistas)
              _buildEmergencyQuickActionBanner(isDark, s),

              const SizedBox(height: 16),

              // 🔴 MÓDULO EXCLUSIVO: ALERTA AMBER PERÚ (Emergencias D.L. 1428)
              _buildAmberAlertEmergencyBanner(isDark, s),

              const SizedBox(height: 22),

              // 📊 Sección de Módulos Operativos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.servicesAndQueries,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: sem.textMuted,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs + 2, vertical: AppSpacing.xxs),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.badgeRadius,
                      border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                    ),
                    child: Text(
                      s.modulesCount,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sem.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.sm),

              // 🔲 Grid Moderno de Módulos
              _buildModulesGrid(isDark, s),

              const SizedBox(height: AppSpacing.xl),

              // 🛡️ Footer Institucional
              _buildInstitutionalFooter(isDark),

              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

    /// 🚨 Módulo Oficial Exclusivo: ALERTA AMBER (Decreto Legislativo N° 1428)
  Widget _buildAmberAlertEmergencyBanner(bool isDark, AppStrings s) {
    final sem = context.semantic;
    return ScaleOnTap(
      onTap: () {
        widget.onNavigateToModule(0);
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: AppRadii.heroRadius,
          color: sem.execNoteBg,
          border: Border.all(
            color: sem.emergencyCrimson.withValues(alpha: isDark ? 0.55 : 0.45),
            width: AppBorders.focus,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Micro-textura sutil de seguridad
            Positioned(
              right: -10,
              top: -10,
              child: Opacity(
                opacity: isDark ? 0.06 : 0.04,
                child: Image.asset(
                  AppAssets.textureGuilloche,
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.policeCardGradient,
                      border: Border.all(color: sem.goldAccent, width: 1.5),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.xs + 2),
                    child: Image.asset(
                      AppAssets.badgeAmberAlert,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: sem.emergencyCrimson,
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: Text(
                                s.isQuechua ? 'UTQAY WILLAY' : 'D.L. N° 1428',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.isQuechua ? 'AMBER WILLAKUY' : 'MÓDULO PRIORITARIO',
                              style: TextStyle(
                                color: sem.eyebrowGold,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.isQuechua ? 'Alerta AMBER Perú' : 'Alertas AMBER Perú',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: sem.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.isQuechua
                              ? 'Erqekuna warmikuna utqay maskanapaq'
                              : 'Por desaparición de niñas, niños y mujeres víctimas de violencia',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: sem.textSecondary,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: sem.brandNavy,
                      borderRadius: AppRadii.buttonRadius,
                      border: Border.all(color: sem.goldAccent.withValues(alpha: 0.65)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ver',
                          style: TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 3),
                        Icon(Icons.arrow_forward_ios_rounded, color: AppColors.goldLight, size: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMissingForSelectedRegion() {
    final targetDep = _selectedMapDepartment ?? _userHomeDepartment;
    ViewMissingScreen.externalDepartmentFilter.value =
        targetDep ?? '__ALL__';
    widget.onNavigateToModule(1);
  }

  void _openFoundForSelectedRegion() {
    final targetDep = _selectedMapDepartment ?? _userHomeDepartment;
    ViewFoundScreen.externalDepartmentFilter.value =
        targetDep ?? '__ALL__';
    widget.onNavigateToModule(2);
  }

  Widget _buildCitizenExecutiveOverview(AppStrings s) {
    final currentStats = _deptStatsSnapshot.statsFor(_selectedMapDepartment);
    final nacional = _deptStatsSnapshot.nacional;
    final nuevosSync = (_latestSyncPnpData?['casos_nuevos'] as num?)?.toInt();
    final nuevos = currentStats.nuevos7d > 0
        ? currentStats.nuevos7d
        : (nuevosSync ?? 0);

    final insight = ExecutiveSummaryHelper.generate(
      activos: currentStats.activos,
      localizados: currentStats.ubicadosAnio,
      nuevos: nuevos,
      titleContext: _selectedMapDepartment == null
          ? (s.isQuechua ? 'Perú Suyu - Chinkasqakuna' : 'Situación Nacional')
          : 'Región ${currentStats.label}',
    );

    final puzzleSection = PeruPuzzleMapSection(
      snapshot: _deptStatsSnapshot,
      selectedDepartment: _selectedMapDepartment,
      userHomeDepartment: _userHomeDepartment,
      onSelectDepartment: (dep) {
        if (mounted) {
          setState(() => _selectedMapDepartment = dep);
        }
      },
      onDetectMyLocationTap: _handleDetectMyLocation,
      isDetectingLocation: _isDetectingLocation,
      onExploreActiveTap: _openMissingForSelectedRegion,
      onExploreFoundTap: _openFoundForSelectedRegion,
      onExploreAmberTap: () => widget.onNavigateToModule(0),
      isQuechua: s.isQuechua,
    );

    final kpisColumn = Column(
      children: [
        SintrapKpiCard(
          title: s.isQuechua ? 'Kunan Alertakuna' : 'Alertas Vigentes (Perú)',
          subtitle: s.isQuechua
              ? 'Chinkasqa runakuna maskhaypi'
              : 'Casos activos en difusión nacional',
          value: nacional.activos > 0
              ? NumberFormat('#,###').format(nacional.activos)
              : 'En línea',
          icon: Icons.campaign_rounded,
          color: AppColors.errorColor,
          onTap: () {
            ViewMissingScreen.externalDepartmentFilter.value = '__ALL__';
            widget.onNavigateToModule(1);
          },
        ),
        const SizedBox(height: 10),
        SintrapKpiCard(
          title: s.isQuechua
              ? 'Tarisqa Runakuna'
              : 'Personas Ubicadas (${_deptStatsSnapshot.anioActual})',
          subtitle: s.isQuechua
              ? 'Ayllunkuman kutipuqkuna'
              : 'Retornos verificados a nivel nacional',
          value: nacional.ubicadosAnio > 0
              ? NumberFormat('#,###').format(nacional.ubicadosAnio)
              : (nacional.ubicadosTotal > 0
                    ? NumberFormat('#,###').format(nacional.ubicadosTotal)
                    : 'Consultar'),
          icon: Icons.verified_user_rounded,
          color: AppColors.successColor,
          onTap: () {
            ViewFoundScreen.externalDepartmentFilter.value = '__ALL__';
            widget.onNavigateToModule(2);
          },
        ),
        const SizedBox(height: 10),
        SintrapKpiCard(
          title: 'Alertas AMBER D.L. 1428',
          subtitle: 'Emergencia niños y mujeres vulnerables',
          value: nacional.amberActivos > 0
              ? '${nacional.amberActivos} activas'
              : (nuevos > 0 ? '+$nuevos nuevos' : 'En vivo'),
          icon: Icons.sync_rounded,
          color: AppColors.kpiSteelBlue,
          onTap: () => widget.onNavigateToModule(0),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 820;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            puzzleSection,
            const SizedBox(height: 16),
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: kpisColumn),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 6,
                    child: ExecutiveReadingCallout(insight: insight),
                  ),
                ],
              )
            else ...[
              kpisColumn,
              const SizedBox(height: 12),
              ExecutiveReadingCallout(insight: insight),
            ],
          ],
        );
      },
    );
  }

Widget _buildExecutiveHeader(AppStrings s) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FadeTransition(
      opacity: _headerAnimation,
      child: Container(
        decoration: BoxDecoration(
          gradient: AppColors.policeHeroGradient,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
          boxShadow: AppShadows.hero(isDark: isDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Micro-trama Guilloché de seguridad documental
            Positioned.fill(
              child: Opacity(
                opacity: 0.08,
                child: Image.asset(
                  AppAssets.textureGuilloche,
                  fit: BoxFit.cover,
                  repeat: ImageRepeat.repeat,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Badge superior: Red activa
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: AppColors.goldSoftBorder,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.successColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.activeNationalNetwork,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                // Distintivo Renovado del Aplicativo + Sello Oficial
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.accentColor, width: 1.4),
                        boxShadow: AppShadows.card(isDark: true),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          AppAssets.iconAppPolice,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: 'Plataforma Ciudadana Verificada',
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.accentColor, width: 1.2),
                        ),
                        child: Image.asset(AppAssets.badgeVerificadoOficial, width: 24, height: 24),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.md),

            // Perfil de usuario
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.accentColor,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      ProfileInitialsHelper.resolve(
                        nombres: _userNombres,
                        apellidos: _userApellidos,
                        fullName: _userName,
                        authDisplayName: FirebaseAuth.instance.currentUser?.displayName,
                        emptyFallback: 'C',
                      ),
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: AppColors.goldLight,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isLoadingUserData
                            ? (s.isQuechua ? 'Perfilta kargachkan...' : 'Cargando perfil...')
                            : s.welcomeGreeting,
                        style: const TextStyle(
                          color: AppColors.sidebarMutedFg,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _userName,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 13,
                            color: AppColors.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Mi Zona: $_userZona${_userPhone.isNotEmpty ? " • $_userPhone" : ""}',
                              style: const TextStyle(
                                color: AppColors.goldLight,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _openMissingForSelectedRegion,
              borderRadius: AppRadii.tileRadius,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(
                    color: AppColors.goldSoftBorder,
                    width: AppBorders.hairline,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.errorColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_search_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.isQuechua
                            ? 'Llaqtaykipi chinkasqakunata qhaway ($_userZona)'
                            : 'Ver personas desaparecidas en tu zona ($_userZona)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: AppColors.goldLight,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
),
);
  }

  Widget _buildEmergencyQuickActionBanner(bool isDark, AppStrings s) {
    final sem = context.semantic;
    return SintrapTexturedCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
      crownColors: const [AppColors.sidebarTop, AppColors.errorColor, AppColors.goldBrass],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: sem.execNoteBg,
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(color: sem.goldAccent.withValues(alpha: 0.45), width: AppBorders.hairline),
                ),
                padding: const EdgeInsets.all(4),
                child: Image.asset(AppAssets.iconLinea114, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            s.central114Pnp,
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: sem.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald.withValues(alpha: 0.14),
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(
                              color: sem.foundEmerald.withValues(alpha: 0.5),
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Text(
                            '24/7',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: sem.foundEmerald,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.emergencyLine114Desc,
                      style: TextStyle(
                        fontSize: 11,
                        color: sem.textSecondary,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => SosDialog.show(context),
                    icon: const Icon(Icons.emergency_rounded, size: 14),
                    label: const Text(
                      'SOS',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                    ),
                    style: AppButtonStyles.dangerButtonStyle.copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      minimumSize: const WidgetStatePropertyAll(Size.zero),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: _callCentral114,
                    style: AppButtonStyles.secondaryButtonStyle(isDark: isDark).copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      minimumSize: const WidgetStatePropertyAll(Size.zero),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      s.callAction,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  color: sem.borderHairline,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.bolt_rounded,
                      size: 12,
                      color: sem.eyebrowGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      s.isQuechua ? 'UTQAYKUNA YANAPAY' : 'ACCESOS DIRECTOS DE AUXILIO',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: sem.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  color: sem.borderHairline,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _buildQuickShortcutTile(
                  context: context,
                  title: s.isQuechua ? 'Directorio\nComisarías' : 'Directorio\nde Auxilio',
                  subtitle: s.isQuechua ? 'Waqyariykuna' : 'Comisarías',
                  badge: 'Nacional',
                  icon: Icons.contact_phone_rounded,
                  color: AppColors.kpiSteelBlue,
                  isDark: isDark,
                  onTap: () {
                    widget.onNavigateToModule(9);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickShortcutTile(
                  context: context,
                  title: s.isQuechua ? 'Kumisariya\nMaskhay' : 'Buscar\nComisaría',
                  subtitle: s.isQuechua ? 'GPS Mapa' : 'Radar GPS',
                  badge: 'En vivo',
                  icon: Icons.radar_rounded,
                  color: AppColors.primaryColor,
                  isDark: isDark,
                  onTap: () {
                    widget.onNavigateToModule(6);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickShortcutTile(
                  context: context,
                  title: s.isQuechua ? 'Directorio\nCEM' : 'Directorio\nCEM',
                  subtitle: s.isQuechua ? 'Línea 100' : 'Línea 100',
                  badge: 'Mujer/Fam.',
                  icon: Icons.shield_rounded,
                  color: AppColors.kpiSlateNavy,
                  isDark: isDark,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DirectorioCemScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 🔘 Tarjeta compacta táctil para accesos directos de auxilio ciudadano
  Widget _buildQuickShortcutTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String badge,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    return ScaleOnTap(
      scaleFactor: 0.96,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: AppRadii.badgeRadius,
                  ),
                  child: Center(
                    child: Icon(icon, color: Colors.white, size: 17),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: sem.surfaceCard,
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(
                      color: sem.borderHairline,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      color: sem.textSecondary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 2,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: sem.textPrimary,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 9,
                  color: sem.textSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 🚀 Banner visual institucional para el módulo autónomo "Domina tu App"
  Widget _buildDominaTuAppDashboardCard(bool isDark, AppStrings s) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.08,
              child: Image.asset(
                AppAssets.textureTacticalDots,
                fit: BoxFit.cover,
                repeat: ImageRepeat.repeat,
              ),
            ),
          ),
          Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            widget.onNavigateToModule(5);
          },
          borderRadius: AppRadii.heroRadius,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.accentColor.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldSoftBorder, width: 1.2),
                  ),
                  child: const Center(
                    child: Icon(Icons.rocket_launch_rounded, color: AppColors.goldLight, size: 24),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.accentColor,
                              borderRadius: AppRadii.badgeRadius,
                            ),
                            child: const Text(
                              'APRENDE EN 3 MIN',
                              style: TextStyle(
                                color: AppColors.obsidianNavy,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'NUEVO MÓDULO',
                            style: TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Domina tu App',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Inducción viva: simuladores de carnets QR, ruta en vivo y comisarías.',
                        style: TextStyle(
                          color: AppColors.sidebarMutedFg,
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                  ),
                  child: const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.goldLight, size: 14),
                ),
              ],
            ),
          ),
        ),
      ),
          ],
        ),
      );
  }

  Widget _buildModulesGrid(bool isDark, AppStrings s) {
    final modules = _getModules(s);
    return FadeTransition(
      opacity: _cardsAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final int crossAxisCount = constraints.maxWidth > 800
              ? 4
              : (constraints.maxWidth > 540 ? 3 : 2);
          final double childAspectRatio = constraints.maxWidth > 800
              ? 1.15
              : (constraints.maxWidth > 540 ? 1.10 : 1.05);

          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: childAspectRatio,
            ),
            itemCount: modules.length,
            itemBuilder: (context, index) {
              final module = modules[index];
              return _buildModernModuleCard(module, isDark);
            },
          );
        },
      ),
    );
  }

  Widget _buildModernModuleCard(DashboardModule module, bool isDark) {
    final sem = context.semantic;
    return SintrapTexturedCard(
      fillHeight: true,
      crownStripeHeight: 2.5,
      crownColors: [AppColors.sidebarTop, module.color, AppColors.goldAmber],
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      onTap: () => widget.onNavigateToModule(module.index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.all(module.assetIcon != null ? 5 : 9),
                      decoration: BoxDecoration(
                        color: module.color.withValues(alpha: isDark ? 0.20 : 0.10),
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(
                          color: module.color.withValues(alpha: 0.30),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: module.assetIcon != null
                          ? Image.asset(module.assetIcon!, width: 28, height: 28, fit: BoxFit.contain)
                          : Icon(
                              module.icon,
                              color: module.color,
                              size: 20,
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                      ),
                      child: Text(
                        module.badgeText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: sem.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.title,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: sem.textPrimary,
                        height: 1.15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      module.subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: sem.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: sem.eyebrowGold,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInstitutionalFooter(bool isDark) {
    final sem = context.semantic;
    return SintrapTexturedCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: sem.brandNavy,
              shape: BoxShape.circle,
              border: Border.all(color: sem.goldAccent.withValues(alpha: 0.6), width: AppBorders.hairline),
            ),
            child: const Icon(
              FontAwesomeIcons.shieldHalved,
              color: AppColors.goldLight,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alerta Desaparecidos Perú',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: sem.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Plataforma Ciudadana Independiente • Enlace Cívico de Búsqueda',
                  style: TextStyle(
                    fontSize: 11,
                    color: sem.textSecondary,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardModule {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String badgeText;
  final int index;
  final String? assetIcon;

  DashboardModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.badgeText,
    required this.index,
    this.assetIcon,
  });
}

