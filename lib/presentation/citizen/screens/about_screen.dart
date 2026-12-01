import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/assets/app_assets.dart';
import '../../../common/styles/styles.dart';

class AboutScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const AboutScreen({super.key, this.onBack});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  Future<void> _compartirApp() async {
    await Share.share(
      '🚨 *ALERTA DESAPARECIDOS PERÚ*\n'
      'Una plataforma ciudadana y tecnológica para apoyar a las familias en la búsqueda inmediata y prevención en la Hora Dorada.\n\n'
      '📱 Descarga y únete a la red solidaria en: https://pnpalerta.web.app\n'
      'Si tienes información sobre una persona desaparecida, llama gratis a la Línea 114 PNP.',
      subject: 'Alerta Desaparecidos Perú - Red Solidaria',
    );
  }

  Future<void> _llamarLinea114() async {
    final uri = Uri(scheme: 'tel', path: '114');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: SafeArea(
        child: Column(
          children: [
            // Cabecera Superior Táctica
            _buildTopBar(context),

            // Contenido Desplazable con Historia Humana
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        // 1. Hero Institucional con Propósito
                        _buildHeroSection(isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 2. Imagen 1 y Manifiesto de Esperanza ("Detrás de cada Alerta hay un Latido")
                        _buildReencuentroImageCard(sem, isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 3. Nuestra Razón de Ser: La Hora Dorada y Empatía Humana
                        _buildHumanMissionCard(sem, isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 4. Pilares de Protección y Solidaridad
                        _buildImpactPillars(sem, isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 5. Imagen 2: Policía y Comunidad Unidos
                        _buildCommunityImageCard(sem, isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 6. Quiénes Integran Este Proyecto (Equipo Fundador Unificado)
                        _buildFoundersTeamCard(isDark),

                        const SizedBox(height: AppSpacing.lg),

                        // 7. Aviso de Independencia y Compromiso Cívico
                        _buildIndependenceNoticeCard(sem, isDark),

                        const SizedBox(height: AppSpacing.xl),

                        // 8. Botonera Final de Acción Solidaria
                        _buildSolidarityActionFooter(),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: Border(
          bottom: BorderSide(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (widget.onBack != null) {
                widget.onBack!();
              } else if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.surfaceWhite,
              size: 20,
            ),
            tooltip: 'Volver',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.1),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NUESTRO PROPÓSITO',
                style: TextStyle(
                  color: AppColors.goldLight,
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                'Acerca de la Plataforma',
                style: TextStyle(
                  color: AppColors.surfaceWhite,
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            onPressed: _compartirApp,
            icon: const Icon(Icons.share_rounded, color: AppColors.goldLight, size: 20),
            tooltip: 'Compartir iniciativa',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.1),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        children: [
          // Emblema con Sello de Verificación
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.sidebarActivePillGradient,
                  border: Border.all(color: AppColors.goldLight, width: 1.8),
                  boxShadow: AppShadows.elevated(isDark: true),
                ),
                child: ClipOval(
                  child: Image.asset(
                    AppAssets.iconAppBase,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: AppColors.sidebarTop,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    AppAssets.badgeVerificadoOficial,
                    width: 26,
                    height: 26,
                  ),
                ),
              ),
            ],
          ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),

          const SizedBox(height: 14),

          // Badge Táctico de Vocación
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
            decoration: BoxDecoration(
              color: AppColors.accentColor.withValues(alpha: 0.18),
              borderRadius: AppRadii.pillRadius,
              border: Border.all(
                color: AppColors.goldSoftBorder,
                width: AppBorders.hairline,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite_rounded, color: AppColors.goldLight, size: 12),
                SizedBox(width: 5),
                Text(
                  'VOCACIÓN DE SERVICIO & SOLIDARIDAD CIUDADANA',
                  style: TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Alerta Desaparecidos Perú',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 23,
              fontWeight: FontWeight.w900,
              color: AppColors.surfaceWhite,
              letterSpacing: -0.3,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Tecnología con alma creada para que ninguna familia peruana enfrente la soledad de una búsqueda sin respuesta.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.sidebarMutedFg,
              height: 1.4,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  /// Imagen de Alto Impacto: Reencuentro Familiar y Lágrimas de Alivio
  Widget _buildReencuentroImageCard(AppSemanticTheme sem, bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.elevated(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.heroRadius,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9.5,
              child: Image.asset(
                AppAssets.imageReencuentroFamiliar,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: sem.surfaceSubtle,
                    child: Center(
                      child: Icon(Icons.family_restroom_rounded, color: sem.textMuted, size: 48),
                    ),
                  );
                },
              ),
            ),

            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      AppColors.obsidianNavy.withValues(alpha: 0.2),
                      AppColors.obsidianNavy.withValues(alpha: 0.88),
                    ],
                    stops: const [0.4, 0.65, 1.0],
                  ),
                ),
              ),
            ),

            Positioned(
              left: 14,
              right: 14,
              bottom: AppSpacing.sm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.successColor.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(AppRadii.xs),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.favorite_rounded, color: AppColors.surfaceWhite, size: 11),
                        SizedBox(width: AppSpacing.xxs),
                        Text(
                          'EL VALOR DE UN REENCUENTRO',
                          style: TextStyle(
                            color: AppColors.surfaceWhite,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '“Detrás de cada alerta no hay un expediente ni una cifra: hay una madre sin dormir y un hogar esperando un abrazo.”',
                    style: TextStyle(
                      color: AppColors.surfaceWhite,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      shadows: [
                        Shadow(color: AppColors.obsidianNavy, blurRadius: 4),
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

  Widget _buildHumanMissionCard(AppSemanticTheme sem, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: sem.emergencyCrimson.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: sem.emergencyCrimson.withValues(alpha: 0.35)),
                ),
                child: Icon(Icons.alarm_on_rounded, color: sem.emergencyCrimson, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LA HORA DORADA SALVA VIDAS',
                      style: TextStyle(
                        color: sem.emergencyCrimson,
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      'No se debe esperar 24 horas',
                      style: TextStyle(
                        color: sem.textPrimary,
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Existe el mito doloroso de que para denunciar una desaparición se debe aguardar 24 o 48 horas. La ley peruana y el sentido común dictan lo contrario: los primeros minutos son decisivos.\n\nEsta plataforma nace para que cualquier familia pueda generar de inmediato un afiche oficial de difusión masiva, activar los códigos de emergencia y poner en alerta a la comunidad y a la policía antes de que se pierda la pista.',
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImpactPillars(AppSemanticTheme sem, bool isDark) {
    return Column(
      children: [
        _buildPillarTile(
          sem: sem,
          isDark: isDark,
          icon: Icons.notifications_active_rounded,
          color: sem.goldAccent,
          title: 'Difusión Inmediata Alerta Amber',
          description:
              'Prioridad de máxima urgencia para menores de edad y mujeres en situación de riesgo según el D.L. N° 1428.',
        ),
        const SizedBox(height: 10),
        _buildPillarTile(
          sem: sem,
          isDark: isDark,
          icon: Icons.badge_rounded,
          color: sem.actionPrimary,
          title: 'Kit Digital "Mi Familia Segura"',
          description:
              'Carnets SOS de bolsillo con foto de alta resolución y código QR para actuar de inmediato si un hijo o adulto mayor se extravía.',
        ),
        const SizedBox(height: 10),
        _buildPillarTile(
          sem: sem,
          isDark: isDark,
          icon: Icons.shield_rounded,
          color: sem.foundEmerald,
          title: 'Cercanía Policial en Todo el País',
          description:
              'Geolocalización en tiempo real de más de 1,300 comisarías PNP y centros CEM del MIMP para auxilio presencial inmediato.',
        ),
      ],
    );
  }

  Widget _buildPillarTile({
    required AppSemanticTheme sem,
    required bool isDark,
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: color.withValues(alpha: 0.35), width: AppBorders.hairline),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Imagen 2: Policía y Comunidad Unidos
  Widget _buildCommunityImageCard(AppSemanticTheme sem, bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.elevated(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.heroRadius,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9.5,
              child: Image.asset(
                AppAssets.imageComunidadEsperanza,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: sem.surfaceSubtle,
                    child: Center(
                      child: Icon(Icons.people_alt_rounded, color: sem.textMuted, size: 48),
                    ),
                  );
                },
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      AppColors.obsidianNavy.withValues(alpha: 0.2),
                      AppColors.obsidianNavy.withValues(alpha: 0.88),
                    ],
                    stops: const [0.4, 0.65, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: AppSpacing.sm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primaryColor,
                      borderRadius: BorderRadius.circular(AppRadii.xs),
                      border: Border.all(color: AppColors.goldSoftBorder),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.handshake_rounded, color: AppColors.goldLight, size: 11),
                        SizedBox(width: AppSpacing.xxs),
                        Text(
                          'FUERZA COLECTIVA',
                          style: TextStyle(
                            color: AppColors.surfaceWhite,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '“Cuando la policía y la ciudadanía caminan de la mano con empatía y tecnología, la esperanza de volver a casa nunca se apaga.”',
                    style: TextStyle(
                      color: AppColors.surfaceWhite,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      shadows: [
                        Shadow(color: AppColors.obsidianNavy, blurRadius: 4),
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

  /// ÚNICA Sección Institucional y Elegante para los Integrantes
  Widget _buildFoundersTeamCard(bool isDark) {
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
      child: ClipRRect(
        borderRadius: AppRadii.heroRadius,
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -20,
              child: Opacity(
                opacity: 0.05,
                child: Image.asset(
                  AppAssets.iconAppPolice,
                  width: 160,
                  height: 160,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: AppColors.accentColor.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.goldSoftBorder),
                        ),
                        child: const Icon(
                          Icons.diversity_3_rounded,
                          color: AppColors.goldLight,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'QUIÉNES INTEGRAN ESTA INICIATIVA',
                              style: TextStyle(
                                color: AppColors.goldLight,
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                            Text(
                              'Equipo Fundador & Vocación',
                              style: TextStyle(
                                color: AppColors.surfaceWhite,
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  const Text(
                    'Esta plataforma es impulsada por miembros de la Policía Nacional del Perú que unieron tecnología, empatía y convicción cívica para poner una herramienta moderna en manos de las familias peruanas:',
                    style: TextStyle(
                      color: AppColors.sidebarMutedFg,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  _buildMemberRow(
                    gradoYNombre: 'S2 PNP Shamir Deyvis HUERTA CCARHUAS',
                    rol: 'Creador & Desarrollo Tecnológico',
                    detalle:
                        'Suboficial de la Policía Nacional del Perú. Diseñador de la arquitectura tecnológica, georreferenciación y digitalización preventiva al servicio de la ciudadanía.',
                    icon: Icons.code_rounded,
                    accentColor: AppColors.goldLight,
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: AppColors.sidebarDivider, height: 1),
                  ),

                  _buildMemberRow(
                    gradoYNombre: 'S2 PNP Noé HURTADO CCARHUAS',
                    rol: 'Coordinación & Enlace Comunitario',
                    detalle:
                        'Suboficial de la Policía Nacional del Perú. Responsable de la articulación con redes de apoyo social, sensibilización comunitaria y difusión solidaria.',
                    icon: Icons.campaign_rounded,
                    accentColor: AppColors.successColor,
                  ),

                  const SizedBox(height: 14),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite.withValues(alpha: 0.06),
                      borderRadius: AppRadii.inputRadius,
                      border: Border.all(color: AppColors.sidebarBorder),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on_rounded, color: AppColors.goldLight, size: 14),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Concebido en Andahuaylas, Apurímac — Al servicio de todo el Perú',
                            style: TextStyle(
                              color: AppColors.sidebarMutedFg,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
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

  Widget _buildMemberRow({
    required String gradoYNombre,
    required String rol,
    required String detalle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.16),
            borderRadius: AppRadii.tileRadius,
            border: Border.all(color: accentColor.withValues(alpha: 0.4)),
          ),
          child: Icon(icon, color: accentColor, size: 20),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gradoYNombre,
                style: const TextStyle(
                  color: AppColors.surfaceWhite,
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                ),
                child: Text(
                  rol,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                detalle,
                style: const TextStyle(
                  color: AppColors.sidebarMutedFg,
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIndependenceNoticeCard(AppSemanticTheme sem, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.execNoteBg,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: sem.execNoteBorder,
          width: AppBorders.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_rounded, color: sem.goldAccent, size: 16),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Aviso Cívico e Independencia Institucional',
                style: TextStyle(
                  color: sem.textPrimary,
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'AVISO IMPORTANTE: Esta aplicación es una iniciativa tecnológica ciudadana independiente y sin fines de lucro. NO representa ni es una aplicación oficial de la Policía Nacional del Perú (PNP) ni de ninguna entidad gubernamental.\n\nLos casos mostrados toman como referencia información pública del Registro Nacional de Personas Desaparecidas (desaparecidosenperu.policia.gob.pe) y aportes solidarios de la comunidad.\n\nPara interponer una denuncia formal, acude presencialmente a la comisaría más cercana o llama gratis a la Línea 114 / Central 105.',
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse('https://pnpalerta.web.app/privacidad.html'),
                  mode: LaunchMode.externalApplication,
                ),
                icon: Icon(Icons.privacy_tip_outlined, size: 15, color: sem.actionPrimary),
                label: Text(
                  'Política de Privacidad',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sem.actionPrimary),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse('https://pnpalerta.web.app/terminos.html'),
                  mode: LaunchMode.externalApplication,
                ),
                icon: Icon(Icons.description_outlined, size: 15, color: sem.actionPrimary),
                label: Text(
                  'Términos de Uso',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sem.actionPrimary),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse('https://pnpalerta.web.app/eliminar-cuenta.html'),
                  mode: LaunchMode.externalApplication,
                ),
                icon: Icon(Icons.person_remove_outlined, size: 15, color: sem.emergencyCrimson),
                label: Text(
                  'Eliminar Cuenta (Web)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sem.emergencyCrimson),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSolidarityActionFooter() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: AppSpacing.buttonMinHeight,
          child: ElevatedButton.icon(
            onPressed: _compartirApp,
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text(
              'COMPARTIR ESTA INICIATIVA SOLIDARIA',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            style: AppButtonStyles.goldButtonStyle,
          ),
        ),

        const SizedBox(height: 10),

        SizedBox(
          width: double.infinity,
          height: AppSpacing.buttonMinHeight,
          child: OutlinedButton.icon(
            onPressed: _llamarLinea114,
            icon: const Icon(Icons.phone_in_talk_rounded, size: 18, color: AppColors.errorColor),
            label: const Text(
              'LLAMAR A LÍNEA 114 PNP (GRATUITA 24H)',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: AppColors.errorColor,
                letterSpacing: 0.3,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.errorColor.withValues(alpha: 0.55), width: 1.4),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
              backgroundColor: AppColors.errorColor.withValues(alpha: 0.08),
            ),
          ),
        ),
      ],
    );
  }
}
