import 'package:flutter/material.dart';
import 'agenda_policial.dart';
import 'directorio_cem_screen.dart';
import '../widgets/sos_dialog.dart';
import '../../../core/services/analytics_telemetry_service.dart';
import '../../../core/performance/adaptive_performance_service.dart';
import '../../../common/localization/app_strings.dart';
import '../../../common/styles/styles.dart';

class DirectorioSeguroScreen extends StatefulWidget {
  final int initialTabIndex;

  const DirectorioSeguroScreen({super.key, this.initialTabIndex = 0});

  @override
  State<DirectorioSeguroScreen> createState() => _DirectorioSeguroScreenState();
}

class _DirectorioSeguroScreenState extends State<DirectorioSeguroScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    AnalyticsTelemetryService().logModuleUsage('Directorio Seguro');
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _tabController.addListener(_onTabChanged);

    // Animación de respiración / pulso alrededor del botón activo (adaptada por gama)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
    AdaptivePerformanceService.repeatIfAmbient(_pulseController, reverse: true, restValue: 0.45);

    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOutSine,
    );
  }

  void _onTabChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant DirectorioSeguroScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex) {
      _tabController.animateTo(widget.initialTabIndex.clamp(0, 1));
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final sem = context.semantic;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(54),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              decoration: BoxDecoration(
                color: sem.topbarBg,
                borderRadius: AppRadii.modalRadius,
                border: Border.all(
                  color: sem.borderHairline,
                  width: AppBorders.hairline,
                ),
                boxShadow: AppShadows.elevated(isDark: isDark),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: false,
                      physics: const BouncingScrollPhysics(),
                      dividerColor: Colors.transparent,
                      overlayColor: WidgetStateProperty.all(Colors.transparent),
                      padding: const EdgeInsets.all(AppSpacing.xxs),
                      labelPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: const BoxDecoration(color: Colors.transparent),
                      tabs: [
                        _buildTabItem(
                          index: 0,
                          title: strings.isQuechua ? 'Policial' : 'Policial',
                          icon: Icons.local_police_rounded,
                          accentColor: sem.actionPrimary,
                          isDark: isDark,
                        ),
                        _buildTabItem(
                          index: 1,
                          title: strings.isQuechua ? 'Centro CEM' : 'Centro CEM',
                          icon: Icons.shield_rounded,
                          accentColor: AppColors.kpiMutedPurple,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                  // Botón rápido de emergencia SOS 105/114
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: Tooltip(
                      message: 'Central de Emergencias SOS 24/7',
                      child: InkWell(
                        onTap: () => SosDialog.show(context),
                        borderRadius: AppRadii.tileRadius,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.errorColor, AppColors.dangerDark],
                            ),
                            borderRadius: AppRadii.tileRadius,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.errorColor.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.emergency_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: AppSpacing.xxs),
                              Text(
                                'SOS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          AgendaPolicialScreen(embeddedInDirectoryTabs: true),
          DirectorioCemScreen(),
        ],
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required String title,
    required IconData icon,
    required Color accentColor,
    required bool isDark,
    String? badge,
  }) {
    final isSelected = _tabController.index == index;
    final sem = context.semantic;

    if (isSelected) {
      return Tab(
        height: AppSpacing.minTouchTarget,
        child: AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, _) {
            final t = _pulseAnimation.value;

            return Transform.scale(
              scale: 1.0 + 0.012 * t,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  gradient: AppColors.loginGoldButtonGradient,
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: Color.lerp(
                      AppColors.goldDark.withValues(alpha: 0.45),
                      AppColors.goldLight,
                      t,
                    )!,
                    width: 1.2 + 0.4 * t,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.goldBrass.withValues(alpha: 0.22 + 0.14 * t),
                      blurRadius: 6.0 + 4.0 * t,
                      spreadRadius: 0.5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: AppColors.obsidianNavy.withValues(alpha: 0.12),
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: Icon(
                        icon,
                        size: 15,
                        color: AppColors.obsidianNavy,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: AppColors.obsidianNavy,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    // Pestaña inactiva
    return Tab(
      height: AppSpacing.minTouchTarget,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: sem.inputFill,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: sem.borderHairline,
            width: AppBorders.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.xxs),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                borderRadius: AppRadii.badgeRadius,
              ),
              child: Icon(
                icon,
                size: 15,
                color: isDark ? AppColors.goldLight : accentColor,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: sem.textPrimary,
                  letterSpacing: 0.1,
                ),
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.25 : 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.4),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : accentColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
