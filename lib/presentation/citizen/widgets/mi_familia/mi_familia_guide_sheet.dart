import 'package:flutter/material.dart';
import '../../../../common/styles/app_colors.dart';
import '../../../../common/styles/app_theme.dart';
import '../../../../common/styles/app_tokens.dart';
import '../../../../services/mi_familia_pdf_service.dart';
import '../../../../services/mi_familia_service.dart';
import '../afiche_visual_preview_widget.dart';
import '../carnet_visual_preview_widget.dart';

/// Modales pedagógicos y de vista previa interactiva desacoplados de MiFamiliaScreen.
class MiFamiliaGuideModals {
  MiFamiliaGuideModals._();

  static void showProteccionFamiliarGuide(
    BuildContext context, {
    required VoidCallback onCreateNow,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.modal + 4),
          ),
          border: Border(
            top: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
          ),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: sem.borderHairline,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: sem.goldAccent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: sem.goldAccent.withValues(alpha: 0.45),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Icon(
                    Icons.shield_outlined,
                    color: sem.eyebrowGold,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Guía de Protección Familiar',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: sem.textPrimary,
                        ),
                      ),
                      Text(
                        '¿Por qué este kit es indispensable para tu hogar?',
                        style: TextStyle(fontSize: 12, color: sem.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        gradient: AppColors.policeHeroGradient,
                        borderRadius: AppRadii.heroRadius,
                        boxShadow: AppShadows.hero(isDark: isDark),
                        border: Border.all(
                          color: sem.goldAccent.withValues(alpha: 0.55),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xs),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: sem.goldAccent,
                                ),
                                child: const Icon(
                                  Icons.stars_rounded,
                                  color: AppColors.primaryDark,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '¿CÓMO SE VE EL PRODUCTO FINAL?',
                                      style: TextStyle(
                                        fontFamily: AppTheme.displayFontFamily,
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      'Muestra real del Kit para Niño, Adolescente y Adulto',
                                      style: TextStyle(
                                        color: AppColors.sidebarActiveFg,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Descubre el resultado exacto que obtendrás al registrar a tu ser querido: Credencial Horizontal (billetera), Portafotocheck Vertical (cuello) y Afiche de Búsqueda A4.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                showDemostracionKitModal(
                                  context,
                                  onCreateNow: onCreateNow,
                                );
                              },
                              icon: const Icon(
                                Icons.remove_red_eye_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'VER MUESTRA DEL KIT COMPLETO',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                              style: AppButtonStyles.goldButtonStyle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.auto_awesome_rounded,
                      color: sem.actionPrimary,
                      title: '1. Diseños Adaptativos según la Edad',
                      description:
                          '• Niños (0-11 años): Diseño "Pequeño Protegido", tierno y protector.\n• Jóvenes y Adolescentes (12-17 años): Estilo "ID Juvenil / Tecnológico" moderno y discreto para que no les dé vergüenza portarlo en su mochila o billetera.\n• Adultos / Adultos Mayores (18+ años): Formato formal con datos médicos, tipo de sangre y contactos destacados.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.camera_alt_outlined,
                      color: sem.emergencyCrimson,
                      title: '2. Foto Obligatoria para Búsqueda Inmediata',
                      description:
                          '• Una búsqueda es infructuosa sin una fotografía nítida y reciente.\n• La aplicación exige foto para garantizar que tanto el Carnet SOS como el Afiche Policial tengan validez visual inmediata ante las autoridades.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.flash_on_rounded,
                      color: sem.eyebrowGold,
                      title: '3. Generación Automática al Guardar',
                      description:
                          '• No tienes que configurar nada complejo: ni bien completas y guardas la ficha preventiva, el carnet adaptado a su edad se crea de forma automática y se abre en pantalla.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.qr_code_scanner_rounded,
                      color: sem.foundEmerald,
                      title: '4. Código QR Inteligente de WhatsApp',
                      description:
                          '• Quien auxilie a tu familiar extraviado (policía, serenazgo o ciudadano) solo debe escanear el QR con la cámara de su teléfono para enviarte un mensaje directo con la ubicación.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.share_rounded,
                      color: sem.kpiSteelBlue,
                      title: '5. Visualización y Compartición 100% Digital',
                      description:
                          '• Puedes ver el documento interactivo en pantalla con zoom de alta fidelidad o compartirlo en segundos por WhatsApp con profesores, cuidadores o brigadas de búsqueda.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildGuiaCard(
                      ctx,
                      icon: Icons.lock_outline_rounded,
                      color: sem.kpiSlateNavy,
                      title: '6. Privacidad 100% Garantizada (Offline-First)',
                      description:
                          '• Las fotos y datos de tus seres queridos se guardan cifrados ÚNICAMENTE en la memoria interna de tu dispositivo.\n• Nada se sube a internet ni a bases de datos públicas a menos que tú decidas compartir voluntariamente.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: sem.execNoteBg,
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(color: sem.execNoteBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.volunteer_activism_rounded,
                            color: sem.eyebrowGold,
                            size: 24,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Un padre o madre prevenido vale por dos. ¡Recomienda este kit a tus familiares y vecinos para que juntos protejamos a quienes más amamos!',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                                color: sem.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      showDemostracionKitModal(
                        context,
                        onCreateNow: onCreateNow,
                      );
                    },
                    icon: const Icon(Icons.remove_red_eye_rounded, size: 16),
                    label: const Text(
                      'Ver Muestra del Kit',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                    style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: isDark
                        ? AppButtonStyles.goldButtonStyle
                        : AppButtonStyles.primaryButtonStyle,
                    child: const Text('¡Entendido!'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static void showDemostracionKitModal(
    BuildContext context, {
    required VoidCallback onCreateNow,
  }) {
    final List<FamiliarProfile> ejemplos = [
      FamiliarProfile(
        id: 'demo_nino',
        nombreCompleto: 'Lucas Gael Quispe Torres',
        parentesco: 'Hijo/a',
        edad: 8,
        dni: '73928104',
        telefonoContacto: '948269740',
        tipoSangre: 'O+',
        condicionEspecial: 'Ninguna',
        estatura: '1.25 m',
        contextura: 'Delgada',
        colorPiel: 'Trigueña',
        colorCabello: 'Negro',
        senasParticulares: 'Pecosas en la nariz y lunar en mejilla izquierda',
        datosMedicos: 'Alérgico a la penicilina y picaduras',
        ropaDelDia: 'Buzo escolar azul marino con zapatillas negras',
      ),
      FamiliarProfile(
        id: 'demo_joven',
        nombreCompleto: 'Mateo Alejandro Flores Vega',
        parentesco: 'Hijo/a',
        edad: 15,
        dni: '71829402',
        telefonoContacto: '987654321',
        tipoSangre: 'A+',
        condicionEspecial: 'Usa lentes / Dificultad visual',
        estatura: '1.68 m',
        contextura: 'Atlética',
        colorPiel: 'Clara',
        colorCabello: 'Castaño oscuro',
        senasParticulares: 'Cicatriz pequeña en ceja izquierda',
        datosMedicos: 'Miopía leve (usa anteojos de marco negro)',
        ropaDelDia: 'Casaca deportiva negra, jean azul y zapatillas blancas',
      ),
      FamiliarProfile(
        id: 'demo_adulto',
        nombreCompleto: 'Alberto Mendoza Huamán',
        parentesco: 'Abuelo/a',
        edad: 68,
        dni: '09817264',
        telefonoContacto: '948269740',
        tipoSangre: 'B+',
        condicionEspecial: 'Alzheimer / Pérdida de memoria',
        estatura: '1.65 m',
        contextura: 'Regular',
        colorPiel: 'Morena',
        colorCabello: 'Canoso',
        senasParticulares: 'Bigote canoso y lunar en cuello',
        datosMedicos:
            'Hipertensión arterial - Requiere Losartán 50mg cada mañana',
        ropaDelDia:
            'Chompa de lana gris, pantalón de vestir marrón y gorra azul',
      ),
    ];

    int personaIndex = 0;
    int tipoProducto = 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDemoState) {
          final sem = ctx.semantic;
          final perfilActual = ejemplos[personaIndex];

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.90,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.modal + 4),
              ),
              border: Border(
                top: BorderSide(
                  color: sem.borderHairline,
                  width: AppBorders.hairline,
                ),
              ),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sem.brandNavy,
                        border: Border.all(color: sem.goldAccent, width: 1.5),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/icons/icon_police.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Muestra del Producto Final (Kit Familiar)',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: sem.textPrimary,
                            ),
                          ),
                          Text(
                            'Así es exactamente como se verá tu familiar tras llenar el formulario:',
                            style: TextStyle(
                              fontSize: 11,
                              color: sem.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      color: sem.textSecondary,
                      tooltip: 'Cerrar vista previa',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildPersonaChip(
                        ctx,
                        label: '🧒 Niño (8 años) - Lucas',
                        sublabel: 'Pequeño Protegido',
                        active: personaIndex == 0,
                        onTap: () => setDemoState(() => personaIndex = 0),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _buildPersonaChip(
                        ctx,
                        label: '🧑 Adolescente (15 años) - Mateo',
                        sublabel: 'ID Estudiantil Tech',
                        active: personaIndex == 1,
                        onTap: () => setDemoState(() => personaIndex = 1),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _buildPersonaChip(
                        ctx,
                        label: '👴 Adulto Mayor (68 años) - Don Alberto',
                        sublabel: 'Credencial Médica SOS',
                        active: personaIndex == 2,
                        onTap: () => setDemoState(() => personaIndex = 2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(
                      color: sem.borderHairline,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildFormatoPill(
                          ctx,
                          label: '📿 Cuello (Vertical)',
                          active: tipoProducto == 0,
                          onTap: () => setDemoState(() => tipoProducto = 0),
                        ),
                      ),
                      Expanded(
                        child: _buildFormatoPill(
                          ctx,
                          label: '💳 Billetera (Horizontal)',
                          active: tipoProducto == 1,
                          onTap: () => setDemoState(() => tipoProducto = 1),
                        ),
                      ),
                      Expanded(
                        child: _buildFormatoPill(
                          ctx,
                          label: '📢 Afiche Búsqueda A4',
                          active: tipoProducto == 2,
                          onTap: () => setDemoState(() => tipoProducto = 2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(
                        color: sem.borderHairline,
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: AppRadii.cardRadius,
                      child: tipoProducto == 0
                          ? CarnetVisualPreviewWidget(
                              familiar: perfilActual,
                              inicialOrientacion: CarnetOrientacion.vertical,
                            )
                          : (tipoProducto == 1
                              ? CarnetVisualPreviewWidget(
                                  familiar: perfilActual,
                                  inicialOrientacion:
                                      CarnetOrientacion.horizontal,
                                )
                              : AficheVisualPreviewWidget(
                                  familiar: perfilActual,
                                  ultimaUbicacion: 'Lima, Perú',
                                )),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onCreateNow();
                    },
                    icon: const Icon(Icons.rocket_launch_rounded, size: 20),
                    label: const Text(
                      '¡ME ANIMO! CREAR KIT PARA MI FAMILIAR AHORA',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    style: AppButtonStyles.goldButtonStyle,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static Widget _buildPersonaChip(
    BuildContext context, {
    required String label,
    required String sublabel,
    required bool active,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = active
        ? (isDark ? sem.bottomNavActivePill : sem.brandNavy)
        : sem.surfaceSubtle;
    final borderColor = active ? sem.goldAccent : sem.borderHairline;
    final titleColor = active ? AppColors.sidebarActiveFg : sem.textPrimary;
    final subtitleColor =
        active ? Colors.white.withValues(alpha: 0.78) : sem.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.inputRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: AppRadii.inputRadius,
          border: Border.all(
            color: borderColor,
            width: active ? 1.4 : AppBorders.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            Text(
              sublabel,
              style: TextStyle(
                fontSize: 9.5,
                color: subtitleColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildFormatoPill(
    BuildContext context, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = active
        ? (isDark ? sem.bottomNavActivePill : sem.surfaceCard)
        : Colors.transparent;
    final activeText = isDark ? sem.goldAccent : sem.brandNavy;
    final inactiveText = sem.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.badgeRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: activeBg,
          borderRadius: AppRadii.badgeRadius,
          boxShadow: active ? AppShadows.card(isDark: isDark) : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? activeText : inactiveText,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  static Widget _buildGuiaCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: color.withValues(alpha: 0.25),
          width: AppBorders.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: sem.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: sem.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
