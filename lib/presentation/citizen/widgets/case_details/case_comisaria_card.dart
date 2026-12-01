import 'package:flutter/material.dart';
import '../../../../common/localization/app_strings.dart';
import '../../../../common/styles/app_colors.dart';
import '../../../../common/styles/app_theme.dart';
import '../../../../common/styles/app_tokens.dart';
import '../../../../domain/entities/desaparecido.dart';
import '../../../../services/comisaria_matcher_service.dart';
import '../../../common_widgets/sintrap_textured_card.dart';

/// Tarjeta institucional de la Comisaría o Jurisdicción Policial a cargo del caso.
/// Soporta modo claro/oscuro, accesibilidad con etiquetas semánticas y bilingüismo ES/QU.
class CaseComisariaCard extends StatelessWidget {
  final Desaparecido desaparecido;
  final ComisariaMatchResult? comisariaInfo;
  final bool isLoadingComisaria;
  final VoidCallback onCallComisaria;
  final VoidCallback onOpenDirectorio;

  const CaseComisariaCard({
    super.key,
    required this.desaparecido,
    required this.comisariaInfo,
    required this.isLoadingComisaria,
    required this.onCallComisaria,
    required this.onOpenDirectorio,
  });

  static String resolveTerritorialFallback(Desaparecido desaparecido) {
    final dist = desaparecido.distrito;
    final prov = desaparecido.provincia;
    final String distFallback = (dist != null && dist.trim().isNotEmpty)
        ? 'COMISARÍA ${dist.trim().toUpperCase()}'
        : ((prov != null && prov.trim().isNotEmpty)
            ? 'COMISARÍA ${prov.trim().toUpperCase()}'
            : 'Comisaría de la Jurisdicción');

    final String rawUnidad = desaparecido.unidadACargo ?? '';
    final String uUp = rawUnidad.toUpperCase();
    final bool esInvalida = rawUnidad.trim().isEmpty ||
        uUp.contains('POLICÍA NACIONAL') ||
        uUp.contains('POLICIA NACIONAL') ||
        uUp.contains('DIVOPUS') ||
        uUp.contains('DIVPOL') ||
        uUp.contains('DIRITPTIM') ||
        uUp.contains('DIVINTRAP') ||
        uUp.contains('DIRCTPTIM') ||
        uUp.contains('DEPINCRI') ||
        uUp.contains('DIVINCRI') ||
        uUp.contains('SECINCRI') ||
        uUp.contains('DIVBUS') ||
        uUp.contains('DIRINCRI') ||
        uUp.contains('FAMILIA') ||
        uUp.contains('TRANSITO') ||
        uUp.contains('TRÁNSITO') ||
        uUp.contains('VIAL') ||
        uUp.contains('EMERGENCIA') ||
        uUp.contains('OPERACIONES') ||
        (uUp.contains('ROBO') && !uUp.contains('ALGARROBOS'));

    return esInvalida ? distFallback : rawUnidad;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String nombreComisaria = comisariaInfo?.nombreOficial ??
        resolveTerritorialFallback(desaparecido);

    final bool tieneTel =
        comisariaInfo != null && comisariaInfo!.tieneTelefonoDirecto;
    final String telefonoMostrar = tieneTel
        ? comisariaInfo!.telefono
        : 'Línea 114 / Central 105';

    final String? direccion = (comisariaInfo != null &&
            comisariaInfo!.direccion.trim().isNotEmpty)
        ? comisariaInfo!.direccion
        : null;

    return Semantics(
      container: true,
      label: 'Jurisdicción policial a cargo: $nombreComisaria. Teléfono: $telefonoMostrar',
      child: SintrapTexturedCard(
        margin: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.md),
        borderRadius: AppRadii.heroRadius,
        showCrownStripe: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                gradient: AppColors.policeHeroGradient,
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.goldAmber.withValues(alpha: 0.72),
                    width: 1.8,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_police_rounded,
                    color: sem.goldAccent,
                    size: 18,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      strings.isQuechua
                          ? 'POLISIYA WASI KAMACHIQ'
                          : 'COMISARÍA O JURISDICCIÓN',
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  if (isLoadingComisaria)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white70,
                      ),
                    )
                  else if (tieneTel)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: 11, color: Colors.white),
                          SizedBox(width: 3),
                          Text(
                            'Directorio',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombreComisaria,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: sem.textPrimary,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: tieneTel
                              ? sem.foundEmerald.withValues(alpha: 0.14)
                              : sem.surfaceSubtle,
                          borderRadius: AppRadii.badgeRadius,
                        ),
                        child: Icon(
                          Icons.phone_rounded,
                          size: 16,
                          color: tieneTel ? sem.foundEmerald : sem.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.isQuechua
                                  ? 'Kamachiqpa Tupanan'
                                  : (tieneTel
                                      ? 'Teléfono Directo de Guardia'
                                      : 'Contacto de Emergencia'),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: sem.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              telefonoMostrar,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: tieneTel
                                    ? sem.foundEmerald
                                    : sem.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (direccion != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: sem.surfaceSubtle,
                            borderRadius: AppRadii.badgeRadius,
                          ),
                          child: Icon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: sem.actionPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.isQuechua
                                    ? 'Tiyanan Maymi Kasqan'
                                    : 'Dirección Física',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: sem.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                direccion,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textPrimary,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(
                            Icons.phone_in_talk_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: Text(
                            strings.isQuechua
                                ? (tieneTel ? 'Kumisariyaman qayay' : '114-man qayay')
                                : (tieneTel
                                    ? 'Llamar a Comisaría'
                                    : 'Llamar Línea 114'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          style: (tieneTel
                                  ? ElevatedButton.styleFrom(
                                      backgroundColor: sem.foundEmerald,
                                      foregroundColor: Colors.white,
                                    )
                                  : AppButtonStyles.dangerButtonStyle)
                              .copyWith(
                            minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(vertical: 9),
                            ),
                          ),
                          onPressed: onCallComisaria,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: Icon(
                            Icons.menu_book_rounded,
                            size: 14,
                            color: isDark ? sem.goldAccent : sem.actionPrimary,
                          ),
                          label: Text(
                            strings.isQuechua
                                ? 'Willakuyninpi qhaway'
                                : 'Ver en Directorio',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? sem.goldAccent : sem.actionPrimary,
                            ),
                          ),
                          style: AppButtonStyles.secondaryButtonStyle(isDark: isDark)
                              .copyWith(
                            minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(vertical: 9),
                            ),
                          ),
                          onPressed: onOpenDirectorio,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
