import 'package:alerta_desaparecidos/common/styles/styles.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/theme_sun_moon_toggle.dart';

class TutorialMainScreen extends StatefulWidget {
  const TutorialMainScreen({super.key});

  @override
  State<TutorialMainScreen> createState() => _TutorialMainScreenState();
}

class _TutorialMainScreenState extends State<TutorialMainScreen> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text(
            'PROTOCOLOS TÁCTICOS PNP',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16,
              letterSpacing: 1.1,
            ),
          ),
          backgroundColor: AppColors.sidebarTop,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.goldLight),
          centerTitle: true,
          actions: const [
            ThemeSunMoonToggle(compact: true),
            SizedBox(width: AppSpacing.xs),
          ],
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.lg,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Banner Hero Institucional
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      gradient: AppColors.policeHeroGradient,
                      borderRadius: AppRadii.modalRadius,
                      border: Border.all(
                        color: AppColors.goldSoftBorder,
                        width: AppBorders.hairline,
                      ),
                      boxShadow: AppShadows.hero(isDark: isDark),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.goldLight.withValues(alpha: 0.14),
                            borderRadius: AppRadii.heroRadius,
                            border: Border.all(color: AppColors.goldSoftBorder),
                          ),
                          child: const FaIcon(
                            FontAwesomeIcons.scaleBalanced,
                            color: AppColors.goldLight,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.goldBrass.withValues(alpha: 0.25),
                                  borderRadius: AppRadii.badgeRadius,
                                  border: Border.all(
                                    color: AppColors.goldSoftBorder,
                                  ),
                                ),
                                child: const Text(
                                  'MARCO LEGAL OFICIAL',
                                  style: TextStyle(
                                    color: AppColors.goldLight,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              const Text(
                                'Decreto Legislativo N° 1428',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Atención inmediata en comisarías, geolocalización en flagrancia y difusión de notas de alerta.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xl),

                  Text(
                    'GUÍAS OPERATIVAS & PROCEDIMIENTOS',
                    style: TextStyle(
                      color: sem.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Protocolo 1: Recepción Inmediata
                  _buildProtocolCard(
                    context,
                    title: '1. Recepción Inmediata de Denuncias',
                    subtitle: 'Prohibición absoluta de esperar 24 o 48 horas',
                    badgeText: 'OBLIGATORIO NACIONAL',
                    badgeColor: sem.emergencyCrimson,
                    icon: FontAwesomeIcons.fileShield,
                    accentColor: sem.emergencyCrimson,
                    isDark: isDark,
                    summary:
                        'Cualquier efectivo policial está obligado por ley a registrar la denuncia en el acto, sin importar la jurisdicción.',
                    details: [
                      '• Prohibido exigir plazos de espera (24h/48h). El registro es instantáneo.',
                      '• Si la persona es menor de edad, mujer víctima de violencia o adulto mayor, califica como Población Vulnerable de Muy Alto Riesgo.',
                      '• El efectivo debe generar la Nota de Alerta y notificar a la DIVIBPD de inmediato.',
                      '• La omisión de este procedimiento genera responsabilidad penal y disciplinaria.',
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Protocolo 2: Geolocalización en Flagrancia
                  _buildProtocolCard(
                    context,
                    title: '2. Geolocalización Inmediata (Art. 13)',
                    subtitle: 'Localización celular en flagrancia sin orden judicial previa',
                    badgeText: 'URGENCIA TÁCTICA',
                    badgeColor: AppColors.goldBrass,
                    icon: FontAwesomeIcons.satelliteDish,
                    accentColor: AppColors.goldBrass,
                    isDark: isDark,
                    summary:
                        'Procedimiento de triangulación de antenas ante operadoras cuando la vida de la persona desaparecida corre peligro inminente.',
                    details: [
                      '• Aplica para víctimas de secuestro, menores o peligro inminente contra la vida.',
                      '• La unidad policial remite el requerimiento formal a las operadoras telefónicas (Claro, Movistar, Entel, Bitel).',
                      '• Las operadoras están obligadas a entregar la ubicación de la celda de inmediato.',
                      '• Debe notificarse simultáneamente al Fiscal Provincial de turno.',
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Protocolo 3: Escaneo con Gemini OCR
                  _buildProtocolCard(
                    context,
                    title: '3. Escaneo y Extracción con Gemini IA',
                    subtitle: 'Digitalización automática de denuncias en 10 segundos',
                    badgeText: 'TECNOLOGÍA POLICIAL',
                    badgeColor: sem.actionPrimary,
                    icon: FontAwesomeIcons.brain,
                    accentColor: sem.actionPrimary,
                    isDark: isDark,
                    summary:
                        'Aprovecha la cámara del dispositivo móvil para fotografiar el atestado en papel y auto-llenar el formulario de búsqueda.',
                    details: [
                      '• Ingresa al botón flotante (+) "Registrar Caso PNP".',
                      '• Pulsa "Escanear Denuncia con IA". Toma una fotografía nítida de la denuncia física.',
                      '• El motor OCR de Gemini detecta nombres, apellidos, DNI, fecha, lugar y señas particulares automáticamente.',
                      '• Corrige cualquier dato en pantalla y publica la Nota de Alerta con un solo toque.',
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Protocolo 4: Alertas de Emergencia y Difusión
                  _buildProtocolCard(
                    context,
                    title: '4. Difusión Masiva y Alertas Amber',
                    subtitle: 'Canales oficiales PNP, medios de comunicación y redes',
                    badgeText: 'DIFUSIÓN MASIVA',
                    badgeColor: sem.foundEmerald,
                    icon: FontAwesomeIcons.towerBroadcast,
                    accentColor: sem.foundEmerald,
                    isDark: isDark,
                    summary:
                        'Activación de la red nacional de afiches oficiales para que la ciudadanía aporte pistas y avistamientos en tiempo real.',
                    details: [
                      '• La Nota de Alerta generada se sincroniza en vivo con la app ciudadana.',
                      '• Los ciudadanos en el radio de búsqueda reciben notificaciones push prioritarias.',
                      '• Cualquier pista aportada se envía a la sección "Pistas Ciudadanas" para moderación del oficial a cargo.',
                      '• Al ubicar a la persona, se debe actualizar el estado a "Ubicado" para cerrar el expediente legalmente.',
                    ],
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProtocolCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String badgeText,
    required Color badgeColor,
    required IconData icon,
    required Color accentColor,
    required bool isDark,
    required String summary,
    required List<String> details,
  }) {
    final sem = context.semantic;
    return Container(
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.modalRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.modalRadius,
          onTap: () => _showProtocolModal(
            context,
            title,
            subtitle,
            icon,
            accentColor,
            summary,
            details,
            isDark,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: AppRadii.tileRadius,
                      ),
                      child: FaIcon(icon, color: accentColor, size: 20),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.14),
                                  borderRadius: AppRadii.badgeRadius,
                                ),
                                child: Text(
                                  badgeText,
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            title,
                            style: TextStyle(
                              color: sem.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: sem.textMuted,
                      size: 14,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  summary,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tocar para ver pasos y fundamentación legal →',
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showProtocolModal(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Color accentColor,
    String summary,
    List<String> details,
    bool isDark,
  ) {
    final sem = context.semantic;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppRadii.modal),
            topRight: Radius.circular(AppRadii.modal),
          ),
          border: Border.all(color: sem.borderHairline),
          boxShadow: AppShadows.hero(isDark: isDark),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: sem.textMuted.withValues(alpha: 0.4),
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: AppRadii.tileRadius,
                  ),
                  child: FaIcon(icon, color: accentColor, size: 22),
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
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              summary,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Divider(color: sem.borderHairline),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'INSTRUCCIONES OPERATIVAS:',
              style: TextStyle(
                color: accentColor,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            ...details.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  item,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: AppButtonStyles.primaryButtonStyle,
                child: const Text('Entendido, Conforme a Ley'),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}