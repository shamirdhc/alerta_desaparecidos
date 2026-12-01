import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../../../common/styles/styles.dart';
import '../view_models/manage_found_view_model.dart';
import '../view_models/police_manage_missing_view_model.dart';
import '../../../injection.dart' as di;
import 'manage_found_screen.dart';
import 'police_manage_missing_screen.dart';

class ManageReportsSelectionScreen extends StatefulWidget {
  const ManageReportsSelectionScreen({super.key});

  @override
  State<ManageReportsSelectionScreen> createState() =>
      _ManageReportsSelectionScreenState();
}

class _ManageReportsSelectionScreenState
    extends State<ManageReportsSelectionScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.elasticOut),
    );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: sem.canvasBg,
        body: Column(
          children: [
            _buildModernAppBar(context),
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: _buildSelectionContent(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernAppBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: Border(
          bottom: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: AppRadii.inputRadius,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.arrowLeft,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GESTIÓN DE REPORTES',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      'Seleccione el tipo de gestión',
                      style: TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.goldLight.withValues(alpha: 0.16),
                  borderRadius: AppRadii.inputRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.folderOpen,
                  color: AppColors.goldLight,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionContent(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabecera ejecutiva
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  gradient: AppColors.policeHeroGradient,
                  borderRadius: AppRadii.heroRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                  boxShadow: AppShadows.hero(isDark: isDark),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.goldSoftBorder),
                      ),
                      child: const FaIcon(
                        FontAwesomeIcons.clipboardList,
                        color: AppColors.goldLight,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      'CENTRO DE GESTIÓN',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Herramientas profesionales para la gestión policial de casos',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.lg),

              // Opciones de gestión
              _buildManagementOption(
                context,
                title: 'GESTIONAR\nDESAPARECIDOS',
                subtitle: 'Control y seguimiento de casos activos',
                icon: FontAwesomeIcons.userMinus,
                accentColor: sem.emergencyCrimson,
                onTap: () => _navigateToManageMissing(),
              ),

              const SizedBox(height: AppSpacing.md),

              _buildManagementOption(
                context,
                title: 'GESTIONAR\nENCONTRADOS',
                subtitle: 'Administración de casos resueltos',
                icon: FontAwesomeIcons.userCheck,
                accentColor: sem.foundEmerald,
                onTap: () => _navigateToManageFound(),
              ),

              const SizedBox(height: AppSpacing.lg),

              // Información adicional
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: sem.execNoteBg,
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(color: sem.execNoteBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: sem.eyebrowGold,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Acceso a herramientas especializadas para la gestión policial de casos',
                        style: TextStyle(
                          color: sem.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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

  Widget _buildManagementOption(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.heroRadius,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.heroRadius,
            border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.hero - 1),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: accentColor, width: AppBorders.activeStripe),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(color: accentColor.withValues(alpha: 0.25)),
                    ),
                    child: FaIcon(icon, color: accentColor, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: sem.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: sem.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.1),
                      borderRadius: AppRadii.badgeRadius,
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: accentColor,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _navigateToManageMissing() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder:
            (context, animation, secondaryAnimation) => ChangeNotifierProvider(
              create: (context) => di.locator<PoliceManageMissingViewModel>(),
              child: const PoliceManageMissingScreen(),
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;

          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  void _navigateToManageFound() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ChangeNotifierProvider(
              create: (context) => di.locator<ManageFoundViewModel>(),
              child: const ManageFoundScreen(),
            ),
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }
}
