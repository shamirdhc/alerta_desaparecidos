import 'package:flutter/material.dart';
import '../styles/styles.dart';

/// 🎨 BIBLIOTECA CENTRAL DE RECURSOS VISUALES (AppAssets)
/// Red Ciudadana de Búsqueda de Personas Desaparecidas ("Alerta Perú")
/// Provee acceso fuertemente tipado, centralizado y documentado a:
/// 1. Iconos y Emblemas Tácticos
/// 2. Distintivos de Estado (Badges Amber, Localizado, Hora Dorada)
/// 3. Texturas y Tramas Guilloché de Seguridad
/// 4. Ilustraciones y Pantallas de Estado Vacío
/// 5. Mockups 3D de Carnet SOS y Afiche de Búsqueda
/// 6. Miniaturas (Thumbnails) para Módulos de Emergencia
class AppAssets {
  AppAssets._();

  // ===========================================================================
  // 1. EMBLEMAS Y DISTINTIVOS DE ESTADO (Badges 512x512)
  // ===========================================================================
  static const String badgeAmberAlert = 'assets/icons/badges/badge_amber_alert.png';
  static const String badgeLocalizadoExito = 'assets/icons/badges/badge_localizado_exito.png';
  static const String badgeHoraDorada = 'assets/icons/badges/badge_hora_dorada.png';
  static const String badgeVerificadoOficial = 'assets/icons/badges/badge_verificado_oficial.png';

  // ===========================================================================
  // 2. ICONOS DE ACCIÓN Y CONTACTO (Icons 256x256)
  // ===========================================================================
  static const String iconLinea114 = 'assets/icons/icon_linea_114_emergencia.png';
  static const String iconLinea105 = 'assets/icons/icon_linea_105_policial.png';
  static const String iconLinea100 = 'assets/icons/icon_linea_100_cem.png';
  static const String iconRadarGps = 'assets/icons/icon_radar_gps_tactico.png';
  static const String iconCarnetSosFamilia = 'assets/icons/icon_carnet_sos_familia.png';
  static const String iconAppPolice = 'assets/icons/icon_police.png';
  static const String iconAppBase = 'assets/icons/icon.png';

  // ===========================================================================
  // 3. TEXTURAS Y TRAMAS DE SEGURIDAD (Textures)
  // ===========================================================================
  static const String textureGuilloche = 'assets/images/textures/texture_guilloche_security.png';
  static const String textureTacticalDots = 'assets/images/textures/texture_tactical_dots.png';
  static const String textureCarbonMesh = 'assets/images/textures/texture_carbon_mesh.png';
  static const String textureSecurityLines = 'assets/images/textures/texture_security_lines.png';

  // ===========================================================================
  // 4. ILUSTRACIONES Y ESTADOS VACÍOS (Illustrations 800x600)
  // ===========================================================================
  static const String illustrationSinResultados = 'assets/images/illustrations/illustration_sin_resultados.png';
  static const String illustrationCasoResuelto = 'assets/images/illustrations/illustration_caso_resuelto.png';

  // ===========================================================================
  // 5. MOCKUPS 3D Y FOTOGRAFÍA HUMANITARIA
  // ===========================================================================
  static const String mockupCarnetSos3D = 'assets/images/mockups/mockup_carnet_sos_3d.png';
  static const String mockupAficheDigital = 'assets/images/mockups/mockup_afiche_digital.png';
  static const String imageReencuentroFamiliar = 'assets/images/reencuentro_familiar_pnp.jpg';
  static const String imageComunidadEsperanza = 'assets/images/comunidad_esperanza_pnp.jpg';
  static const String imageWelcomeHeroWeb = 'assets/images/welcome_hero_pnp_web.jpg';

  // ===========================================================================
  // 6. MINIATURAS CATEGORIZADAS (Thumbnails 400x300)
  // ===========================================================================
  static const String thumbMenorEdad = 'assets/images/thumbnails/thumb_menor_edad.png';
  static const String thumbAdultoMayor = 'assets/images/thumbnails/thumb_adulto_mayor.png';
  static const String thumbComisariaGps = 'assets/images/thumbnails/thumb_comisaria_gps.png';
  static const String thumbPistasComunidad = 'assets/images/thumbnails/thumb_pistas_comunidad.png';

  // ===========================================================================
  // 6.5 DATOS VECTORIALES Y ESTADÍSTICAS DEL MAPA DEL PERÚ (25 JURISDICCIONES)
  // ===========================================================================
  static const String peruPuzzleJson = 'assets/data/peru_departamentos_puzzle.json';
  static const String peruStatsSeedJson = 'assets/data/peru_departamentos_stats_seed.json';

  // ===========================================================================
  // 7. COMPONENTES WIDGET HELPER PARA PANTALLAS
  // ===========================================================================

  /// Renderiza una insignia o distintivo oficial con sombra y radio curvo
  static Widget buildBadge(
    String badgePath, {
    double size = 48.0,
    VoidCallback? onTap,
    String? tooltip,
  }) {
    Widget badgeWidget = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.asset(
          badgePath,
          width: size,
          height: size,
          cacheWidth: (size * 3).round(),
          fit: BoxFit.contain,
        ),
      ),
    );

    if (tooltip != null) {
      badgeWidget = Tooltip(message: tooltip, child: badgeWidget);
    }

    if (onTap != null) {
      badgeWidget = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 2),
        child: badgeWidget,
      );
    }

    return badgeWidget;
  }

  /// Contenedor táctico estilizado con textura de micro-patrón repetible o de fondo
  static Widget tacticalCard({
    required Widget child,
    String texturePath = textureGuilloche,
    Color? overlayColor,
    BorderRadius? borderRadius,
    Border? border,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16.0),
    EdgeInsetsGeometry margin = EdgeInsets.zero,
    double opacity = 0.15,
  }) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(18);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: effectiveRadius,
        border: border ?? Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Capa de fondo base
          Positioned.fill(
            child: Container(
              color: overlayColor ?? AppColors.obsidianNavy,
            ),
          ),
          // Capa de textura
          Positioned.fill(
            child: Opacity(
              opacity: opacity,
              child: Image.asset(
                texturePath,
                fit: BoxFit.cover,
                repeat: ImageRepeat.repeat,
              ),
            ),
          ),
          // Contenido interactivo del widget
          Padding(
            padding: padding,
            child: child,
          ),
        ],
      ),
    );
  }

  /// Vista ilustrada reutilizable para estados vacíos de búsqueda o errores
  static Widget emptyStateView({
    required String title,
    required String subtitle,
    String illustrationPath = illustrationSinResultados,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340, maxHeight: 240),
              child: Image.asset(
                illustrationPath,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.sidebarMutedFg,
                  fontSize: 14,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(actionLabel),
                style: AppButtonStyles.primaryButtonStyle,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

