import 'package:flutter/material.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_tokens.dart';
import 'scale_on_tap.dart';

class AlToqueNavItem {
  final String label;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final Color activeColor;
  final bool isSpecialAction;

  const AlToqueNavItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.activeColor,
    this.isSpecialAction = false,
  });
}

/// Barra inferior flotante estilo cápsula SINTRAP-PNP (moderna, curva y juvenil).
/// En reposo luce sobre cápsula Azul Noche ejecutivo y, al seleccionar un módulo,
/// alterna fluidamente a un pill dorado SINTRAP (o carmesí en AMBER) sin bordes cuadrados.
class AlToqueElevatedBottomNav extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback? onMenuTap;
  final List<AlToqueNavItem> items;

  const AlToqueElevatedBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.onMenuTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ColoredBox(
      color: sem.canvasBg,
      child: SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.xxs,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.sidebarTop,
                  AppColors.sidebarMid,
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: isDark
                    ? AppColors.goldSoftBorder.withValues(alpha: 0.72)
                    : AppColors.sidebarBorder.withValues(alpha: 0.85),
                width: AppBorders.hairline,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.obsidianNavy.withValues(alpha: isDark ? 0.55 : 0.22),
                  blurRadius: 18,
                  spreadRadius: 0,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: AppColors.goldBrass.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, -1),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final isActive = selectedIndex == index;
                final isEmergency = item.activeColor == AppColors.errorColor;

                final Gradient? activeGradient = isActive
                    ? (isEmergency
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.errorColor, AppColors.dangerDark],
                          )
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.goldLight, AppColors.goldBrass],
                          ))
                    : null;

                final Color activeFg = isEmergency
                    ? AppColors.surfaceWhite
                    : AppColors.obsidianNavy;
                final Color inactiveFg = AppColors.sidebarItemFg.withValues(alpha: 0.78);

                return Expanded(
                  flex: isActive ? 11 : 10,
                  child: Semantics(
                    button: true,
                    selected: isActive,
                    label: item.label,
                    child: ScaleOnTap(
                      scaleFactor: 0.94,
                      onTap: () {
                        if (item.isSpecialAction && onMenuTap != null) {
                          onMenuTap!();
                        } else {
                          onItemSelected(index);
                        }
                      },
                      child: AnimatedContainer(
                        duration: AppDurations.fast,
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          gradient: activeGradient,
                          borderRadius: BorderRadius.circular(21),
                          border: isActive
                              ? Border.all(
                                  color: isEmergency
                                      ? AppColors.surfaceWhite.withValues(alpha: 0.28)
                                      : AppColors.surfaceWhite.withValues(alpha: 0.45),
                                  width: 0.9,
                                )
                              : null,
                          boxShadow: isActive
                              ? [
                                  BoxShadow(
                                    color: (isEmergency
                                            ? AppColors.errorColor
                                            : AppColors.goldBrass)
                                        .withValues(alpha: 0.34),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: ExcludeSemantics(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: isActive ? 1.08 : 0.96,
                                duration: AppDurations.fast,
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  isActive ? item.activeIcon : item.inactiveIcon,
                                  size: 20,
                                  color: isActive ? activeFg : inactiveFg,
                                ),
                              ),
                              const SizedBox(height: 2.5),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: isActive ? activeFg : inactiveFg,
                                    fontSize: isActive ? 10.5 : 9.8,
                                    letterSpacing: isActive ? 0.15 : 0.0,
                                    fontWeight: isActive ? FontWeight.w900 : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
