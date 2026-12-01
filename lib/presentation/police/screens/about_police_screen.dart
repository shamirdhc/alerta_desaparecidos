import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../common/styles/styles.dart';
import '../../../core/services/error_telemetry_service.dart';
import '../../../services/session_service.dart';
import '../../superadmin/screens/superadmin_analytics_screen.dart';
import '../../superadmin/screens/superadmin_sync_monitor_screen.dart';

class AboutPoliceScreen extends StatefulWidget {
  const AboutPoliceScreen({super.key});

  @override
  State<AboutPoliceScreen> createState() => _AboutPoliceScreenState();
}

class _AboutPoliceScreenState extends State<AboutPoliceScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  bool _isSuperAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkSuperAdminStatus();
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

  Future<void> _checkSuperAdminStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final role = prefs.getString('userRole') ?? prefs.getString('user_role');
      if (role != 'police') {
        if (mounted) {
          setState(() {
            _isSuperAdmin = false;
          });
        }
        return;
      }
      final isSuperAdminPref = prefs.getBool('is_superadmin') ?? false;
      final currentUser = FirebaseAuth.instance.currentUser;
      final isOwnerUser = await SessionService.isSuperAdminUser(currentUser);

      if (mounted) {
        setState(() {
          _isSuperAdmin = isSuperAdminPref || isOwnerUser;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: Column(
        children: [
          _buildCustomAppBar(),
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: _buildContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomAppBar() {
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
                onTap: () => Navigator.pop(context),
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
                child: Text(
                  'ACERCA DEL SISTEMA',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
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
                  FontAwesomeIcons.shield,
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

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: Column(
            children: [
              _buildHeroSection(),
              const SizedBox(height: AppSpacing.xl),
              _buildDisclaimerCard(), // NUEVO: Disclaimer de independencia
              const SizedBox(height: AppSpacing.lg),
              _buildDeveloperCard(),
              const SizedBox(height: AppSpacing.lg),
              _buildLogisticsCard(),
              const SizedBox(height: AppSpacing.lg),
              _buildSystemInfoCard(),
              const SizedBox(height: AppSpacing.lg),
              _buildTechStackCard(),
              const SizedBox(height: AppSpacing.lg),
              _buildMissionCard(),
              if (_isSuperAdmin) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildDiagnosticCard(),
              ],
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: AppColors.goldSoftBorder),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldLight, width: 2.0),
              boxShadow: AppShadows.elevated(isDark: true),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/icons/icon_police.png',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (context, error, stackTrace) {
                  return const FaIcon(
                    FontAwesomeIcons.search,
                    color: AppColors.goldLight,
                    size: 40,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Alerta Desaparecidos Perú', // CAMBIADO: Removido "PNP"
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Sistema Nacional de Búsqueda\nPersonas Desaparecidas', // CAMBIADO: Removido referencias a PNP
            style: TextStyle(
              color: AppColors.goldLight,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDeveloperCard() {
    return _buildGlassCard(
      title: 'DESARROLLADOR',
      icon: FontAwesomeIcons.code,
      accentColor: AppColors.kpiSteelBlue,
      child: Column(
        children: [
          _buildInfoRow('Grado y Nombre', 'S2 PNP Shamir Deyvis\nHUERTA CCARHUAS'),
          _buildInfoRow('Rol', 'Desarrollador y Creador del Sistema'),
          _buildInfoRow('Unidad Policial', 'DEPITPTIM Andahuaylas\n(Trata de Personas y Tráfico Ilícito de Migrantes)'),
          _buildInfoRow('Jurisdicción', 'Distrito Andahuaylas, Prov. Andahuaylas, Apurímac'),
          _buildInfoRow('Institución', 'Policía Nacional del Perú'),
        ],
      ),
    );
  }

  Widget _buildLogisticsCard() {
    return _buildGlassCard(
      title: 'APOYO LOGÍSTICO Y DIFUSIÓN',
      icon: FontAwesomeIcons.bullhorn,
      accentColor: AppColors.kpiSlateNavy,
      child: Column(
        children: [
          _buildInfoRow('Grado y Nombre', 'S2 PNP Noé\nHURTADO CCARHUAS'),
          _buildInfoRow('Rol', 'Apoyo Logístico y Difusión del Aplicativo'),
          _buildInfoRow('Unidad Policial', 'Comisaría PNP Talavera'),
          _buildInfoRow('Jurisdicción', 'Distrito Talavera, Prov. Andahuaylas, Apurímac'),
          _buildInfoRow('Institución', 'Policía Nacional del Perú'),
        ],
      ),
    );
  }

  Widget _buildSystemInfoCard() {
    return _buildGlassCard(
      title: 'INFORMACIÓN DE LA APP',
      icon: FontAwesomeIcons.microchip,
      accentColor: AppColors.kpiMutedPurple,
      child: Column(
        children: [
          _buildInfoRow('Versión', '1.0.0+1'),
          _buildInfoRow('Fecha de Lanzamiento', 'Diciembre 2024'),
          _buildInfoRow('Última Actualización', 'Diciembre 2024'),
          _buildInfoRow('Estado', 'Versión Estable'),
        ],
      ),
    );
  }

  Widget _buildTechStackCard() {
    return _buildGlassCard(
      title: 'TECNOLOGÍAS UTILIZADAS',
      icon: FontAwesomeIcons.layerGroup,
      accentColor: AppColors.kpiTerracotta,
      child: Column(
        children: [
          _buildTechItem('Flutter', 'Framework de desarrollo móvil', FontAwesomeIcons.mobile),
          _buildTechItem('Firebase', 'Backend y base de datos', FontAwesomeIcons.server),
          _buildTechItem('Dart', 'Lenguaje de programación', FontAwesomeIcons.code),
          _buildTechItem('Cloud Firestore', 'Base de datos en tiempo real', FontAwesomeIcons.database),
          _buildTechItem('Firebase Auth', 'Autenticación de usuarios', FontAwesomeIcons.lock),
          _buildTechItem('Google Maps', 'Servicios de geolocalización', FontAwesomeIcons.mapLocationDot),
        ],
      ),
    );
  }

  Widget _buildMissionCard() {
    final sem = context.semantic;
    return _buildGlassCard(
      title: 'MISIÓN INSTITUCIONAL',
      icon: FontAwesomeIcons.bullseye,
      accentColor: sem.foundEmerald,
      child: Column(
        children: [
          Text(
            'Facilitar la búsqueda y localización de personas desaparecidas mediante tecnología innovadora, conectando a las familias con las autoridades competentes y la comunidad en general.',
            style: TextStyle(
              color: sem.textPrimary,
              fontSize: 15,
              height: 1.6,
            ),
            textAlign: TextAlign.justify,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(
                FontAwesomeIcons.heart,
                color: sem.emergencyCrimson,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  'Desarrollado con el compromiso de servir y proteger',
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 13.5,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard({
    required String title,
    required IconData icon,
    required Color accentColor,
    required Widget child,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: AppRadii.tileRadius,
                ),
                child: FaIcon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: sem.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(color: sem.borderHairline),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            ': ',
            style: TextStyle(color: sem.textSecondary, fontSize: 13.5),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechItem(String name, String description, IconData icon) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: sem.actionSoftBg,
              borderRadius: AppRadii.badgeRadius,
            ),
            child: FaIcon(icon, color: sem.actionPrimary, size: 16),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimerCard() {
    final sem = context.semantic;
    return _buildGlassCard(
      title: 'AVISO IMPORTANTE',
      icon: FontAwesomeIcons.exclamationTriangle,
      accentColor: AppColors.goldBrass,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: sem.execNoteBg,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: sem.execNoteBorder,
            width: AppBorders.hairline,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: sem.eyebrowGold,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'APLICACIÓN INDEPENDIENTE',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: sem.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'IMPORTANTE: Esta es una aplicación ciudadana independiente que facilita la comunicación con autoridades competentes. NO es una aplicación oficial de ninguna institución gubernamental.',
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13.5,
                height: 1.6,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.justify,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Esta aplicación fue desarrollada de forma independiente con el objetivo de ayudar en la búsqueda de personas desaparecidas.',
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 12,
                height: 1.4,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticCard() {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _buildGlassCard(
      title: 'PANEL SUPERADMIN: DIAGNÓSTICO',
      icon: FontAwesomeIcons.terminal,
      accentColor: AppColors.kpiBronzeGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Herramienta de soporte y telemetría de errores del sistema en Firestore. Exclusivo para SuperAdministrador.',
            style: TextStyle(color: sem.textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final summary = await ErrorTelemetryService().generateDiagnosticSummary();
                await Clipboard.setData(ClipboardData(text: summary));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.white),
                          SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              '¡Diagnóstico copiado al portapapeles! Puedes pegarlo al desarrollador.',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: AppColors.sidebarTop,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copiar Diagnóstico del Dispositivo'),
              style: AppButtonStyles.goldButtonStyle,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
                );
              },
              icon: const Icon(Icons.sync_alt_rounded, size: 20),
              label: const Text('Centro de Sincronización PNP (En Vivo)'),
              style: AppButtonStyles.primaryButtonStyle,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SuperAdminAnalyticsScreen()),
                );
              },
              icon: const Icon(Icons.bar_chart, size: 20),
              label: const Text('Panel de Estadísticas y Reportes PDF'),
              style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
            ),
          ),
        ],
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