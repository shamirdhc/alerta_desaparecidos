import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../common/styles/app_colors.dart';
import '../../../../common/styles/app_theme.dart';
import '../../../../common/styles/app_tokens.dart';
import '../../../../domain/entities/desaparecido.dart';
import '../../../common_widgets/app_cached_image.dart';

/// Afiche digital dinámico generado en tiempo real con los datos oficiales de
/// la persona desaparecida o ubicada. Reemplaza los antiguos mockups estáticos.
class DynamicAficheCard extends StatelessWidget {
  final Desaparecido desaparecido;
  final String locationLabel;
  final int? ageYears;
  final VoidCallback? onTap;
  final bool compact;

  const DynamicAficheCard({
    super.key,
    required this.desaparecido,
    required this.locationLabel,
    this.ageYears,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String estadoLower = (desaparecido.estado ?? '').trim().toLowerCase();
    final bool isFound =
        estadoLower == 'encontrado' || estadoLower == 'localizado';
    final String fullName =
        '${desaparecido.nombres} ${desaparecido.apellidos}'.trim().toUpperCase();
    final String? edadTxt = ageYears != null ? '$ageYears años' : null;
    final String? fechaTxt = desaparecido.fechaDesaparicion != null
        ? DateFormat('dd/MM/yyyy').format(desaparecido.fechaDesaparicion!)
        : null;
    final Color headerBg = isFound ? sem.foundEmerald : sem.emergencyCrimson;
    final String headerLabel = isFound
        ? 'PERSONA UBICADA CON ÉXITO'
        : (desaparecido.isAlertaAmber
            ? 'ALERTA AMBER PERÚ • D.L. 1428'
            : 'SE BUSCA • ALERTA CIUDADANA');
    final String photoUrl = (desaparecido.fotoUrl ?? '').trim().isNotEmpty
        ? desaparecido.fotoUrl!.trim()
        : (desaparecido.imagenFichaUrl ?? '').trim();

    if (compact) {
      return _buildCompactPreview(
        isDark: isDark,
        fullName: fullName,
        edadTxt: edadTxt,
        headerBg: headerBg,
        headerLabel: headerLabel,
        photoUrl: photoUrl,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.policeHeroGradient),
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: headerBg, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                color: headerBg,
                child: Text(
                  headerLabel,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Container(
                          width: 96,
                          height: 108,
                          decoration: BoxDecoration(
                            color: AppColors.actionSoftBg,
                            borderRadius: AppRadii.inputRadius,
                            border: Border.all(color: AppColors.borderMedium),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: photoUrl.isNotEmpty
                              ? AppCachedImage(
                                  imageUrl: photoUrl,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 400,
                                  memCacheHeight: 500,
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  size: 46,
                                  color: AppColors.textColorMuted,
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        flex: 0,
                        child: Text(
                          fullName.isEmpty ? 'PERSONA REPORTADA' : fullName,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: AppColors.primaryColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                      if (edadTxt != null || locationLabel.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (edadTxt != null) edadTxt,
                            if (locationLabel.isNotEmpty) locationLabel,
                          ].join(' • '),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textColorSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      if (fechaTxt != null)
                        Text(
                          'Desaparición: $fechaTxt',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textColorMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                color: AppColors.primaryColor,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.share_rounded,
                        color: AppColors.accentColor, size: 13),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'LÍNEA 114 • Toca para compartir Afiche',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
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

  Widget _buildCompactPreview({
    required bool isDark,
    required String fullName,
    required String? edadTxt,
    required Color headerBg,
    required String headerLabel,
    required String photoUrl,
  }) {
    return Container(
      height: 145,
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.accentColor.withValues(alpha: 0.45),
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 84,
              height: 108,
              decoration: BoxDecoration(
                color: AppColors.surfaceDarkSubtle,
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: headerBg, width: 1.8),
              ),
              clipBehavior: Clip.antiAlias,
              child: photoUrl.isNotEmpty
                  ? AppCachedImage(
                      imageUrl: photoUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 320,
                      memCacheHeight: 400,
                    )
                  : const Icon(
                      Icons.person_rounded,
                      size: 40,
                      color: AppColors.accentColor,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 220,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: headerBg,
                          borderRadius: AppRadii.badgeRadius,
                        ),
                        child: Text(
                          headerLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        fullName.isEmpty ? 'PERSONA REPORTADA' : fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (edadTxt != null) edadTxt,
                          if (locationLabel.isNotEmpty) locationLabel,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.sidebarItemFg,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Row(
                        children: [
                          Icon(Icons.verified_rounded,
                              color: AppColors.accentColor, size: 13),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Afiche Ciudadano • Línea 114 y QR activo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.accentColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
