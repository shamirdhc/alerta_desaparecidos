import 'package:flutter/material.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';

/// Elemento individual de navegación para Sidebar (PC) / Drawer (Móvil).
class CommandNavItem {
  final String id;
  final String label;
  final IconData icon;
  final bool isSelected;
  final String? badgeText;
  final Color? badgeColor;
  final VoidCallback onTap;
  final bool isDestructive;

  const CommandNavItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.isSelected = false,
    this.badgeText,
    this.badgeColor,
    this.isDestructive = false,
  });
}

/// Agrupación semántica de ítems en el menú institucional.
class CommandNavSection {
  final String title;
  final List<CommandNavItem> items;

  const CommandNavSection({
    required this.title,
    required this.items,
  });
}

/// Shell adaptativo que separa la experiencia Desktop PC (Sidebar Navy colapsable + Topbar)
/// de la experiencia Móvil (Topbar + Drawer + Bottom Navigation Bar limpia),
/// replicando el estándar editorial institucional de SINTRAP-PNP.
class AdaptiveCommandScaffold extends StatefulWidget {
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final String eyebrow;
  final String pageTitle;
  final String brandTitle;
  final String brandSubtitle;
  final List<CommandNavSection> navSections;
  final Widget? sidebarHeaderWidget;
  final Widget? sidebarFooterWidget;
  final List<Widget> topBarActions;
  final Widget? profileChip;
  final Widget? topBanner;
  final Widget body;
  final Widget? mobileDrawer;
  final Widget? mobileBottomBar;
  final Widget? mobileFloatingActionButton;
  final FloatingActionButtonLocation? mobileFloatingActionButtonLocation;
  final String securityNoticeTitle;
  final String securityNoticeSubtitle;

  const AdaptiveCommandScaffold({
    super.key,
    this.scaffoldKey,
    required this.eyebrow,
    required this.pageTitle,
    required this.brandTitle,
    required this.brandSubtitle,
    required this.navSections,
    required this.body,
    this.sidebarHeaderWidget,
    this.sidebarFooterWidget,
    this.topBarActions = const [],
    this.profileChip,
    this.topBanner,
    this.mobileDrawer,
    this.mobileBottomBar,
    this.mobileFloatingActionButton,
    this.mobileFloatingActionButtonLocation,
    this.securityNoticeTitle = 'Información protegida',
    this.securityNoticeSubtitle = 'Plataforma ciudadana con cifrado activo.',
  });

  static bool isDesktopViewport(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 900.0;

  @override
  State<AdaptiveCommandScaffold> createState() =>
      _AdaptiveCommandScaffoldState();
}

class _AdaptiveCommandScaffoldState extends State<AdaptiveCommandScaffold> {
  bool _isSidebarCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final isDesktop = AdaptiveCommandScaffold.isDesktopViewport(context);
    final sem = context.semantic;

    if (isDesktop) {
      return Scaffold(
        key: widget.scaffoldKey,
        backgroundColor: sem.canvasBg,
        body: Row(
          children: [
            _buildDesktopSidebar(context),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(context, isDesktop: true),
                  if (widget.topBanner != null) widget.topBanner!,
                  Expanded(child: widget.body),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      key: widget.scaffoldKey,
      backgroundColor: sem.canvasBg,
      drawer: widget.mobileDrawer ?? _buildMobileDrawer(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(context, isDesktop: false),
            if (widget.topBanner != null) widget.topBanner!,
            Expanded(child: widget.body),
          ],
        ),
      ),
      bottomNavigationBar: widget.mobileBottomBar,
      floatingActionButton: widget.mobileFloatingActionButton,
      floatingActionButtonLocation: widget.mobileFloatingActionButtonLocation,
    );
  }

  Widget _buildTopBar(BuildContext context, {required bool isDesktop}) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: isDesktop
          ? AppSpacing.topbarDesktopHeight
          : AppSpacing.topbarMobileHeight,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? AppSpacing.xl : 10,
      ),
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(
          bottom: BorderSide(
            color: sem.topbarBorder,
            width: AppBorders.hairline,
          ),
        ),
        boxShadow: AppShadows.topBar(isDark: isDark),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: isDesktop ? 'Contraer menú lateral' : 'Abrir menú lateral',
            child: InkWell(
              onTap: () {
                if (isDesktop) {
                  setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
                } else {
                  widget.scaffoldKey?.currentState?.openDrawer();
                }
              },
              borderRadius: AppRadii.tileRadius,
              child: Container(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                alignment: Alignment.center,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(
                      color: sem.borderHairline,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Icon(
                    isDesktop && _isSidebarCollapsed
                        ? Icons.menu_open_rounded
                        : Icons.menu_rounded,
                    color: sem.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: isDesktop ? AppSpacing.xs : 4),
          if (!isDesktop) ...[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: sem.goldAccent.withValues(alpha: 0.75),
                  width: 1.2,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/icons/icon_police.png',
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.shield_rounded,
                    color: sem.goldAccent,
                    size: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: isDesktop ? 16 : 12,
                      height: AppBorders.kpiTopStripe,
                      decoration: BoxDecoration(
                        color: sem.eyebrowGold,
                        borderRadius: AppRadii.pillRadius,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        widget.eyebrow.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isDesktop ? 10 : 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: isDesktop ? 1.3 : 0.9,
                          color: sem.eyebrowGold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  widget.pageTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: isDesktop ? 19 : 16,
                    fontWeight: FontWeight.w800,
                    color: sem.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          ...widget.topBarActions,
          if (widget.profileChip != null) ...[
            const SizedBox(width: 6),
            widget.profileChip!,
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(BuildContext context) {
    final sem = context.semantic;
    final width = _isSidebarCollapsed
        ? AppSpacing.sidebarCollapsedWidth
        : AppSpacing.sidebarExpandedWidth;
    return AnimatedContainer(
      duration: AppDurations.normal,
      curve: AppDurations.easeStandard,
      width: width,
      decoration: BoxDecoration(
        gradient: AppColors.sidebarGradient,
        border: Border(
          right: BorderSide(color: sem.sidebarBorder, width: AppBorders.hairline),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            _buildSidebarBrand(compact: _isSidebarCollapsed),
            if (!_isSidebarCollapsed && widget.sidebarHeaderWidget != null)
              widget.sidebarHeaderWidget!,
            const Divider(color: AppColors.sidebarDivider, height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.xs,
                  horizontal: AppSpacing.xs,
                ),
                children: [
                  for (final section in widget.navSections) ...[
                    if (!_isSidebarCollapsed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                        child: Text(
                          section.title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: sem.sidebarItemMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.15,
                          ),
                        ),
                      ),
                    for (final item in section.items)
                      _buildNavTile(
                        item,
                        collapsed: _isSidebarCollapsed,
                        closeDrawerOnTap: false,
                      ),
                  ],
                ],
              ),
            ),
            if (widget.sidebarFooterWidget != null && !_isSidebarCollapsed)
              widget.sidebarFooterWidget!,
            _buildSecurityFooter(compact: _isSidebarCollapsed),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDrawer(BuildContext context) {
    final sem = context.semantic;
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Drawer(
      width: screenWidth * 0.82 > 316 ? 316 : screenWidth * 0.82,
      backgroundColor: sem.sidebarBottom,
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.sidebarGradient),
        child: SafeArea(
          child: Column(
            children: [
              _buildSidebarBrand(compact: false),
              if (widget.sidebarHeaderWidget != null) widget.sidebarHeaderWidget!,
              const Divider(color: AppColors.sidebarDivider, height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.xs,
                    horizontal: 10,
                  ),
                  children: [
                    for (final section in widget.navSections) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                        child: Text(
                          section.title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: sem.sidebarItemMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.15,
                          ),
                        ),
                      ),
                      for (final item in section.items)
                        _buildNavTile(
                          item,
                          collapsed: false,
                          closeDrawerOnTap: true,
                        ),
                    ],
                  ],
                ),
              ),
              if (widget.sidebarFooterWidget != null) widget.sidebarFooterWidget!,
              _buildSecurityFooter(compact: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarBrand({required bool compact}) {
    final sem = context.semantic;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        mainAxisAlignment:
            compact ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: sem.sidebarHoverBg,
              border: Border.all(color: sem.sidebarAccentStripe, width: 1.4),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/icons/icon_police.png',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.shield_rounded,
                  color: sem.sidebarAccentStripe,
                  size: 20,
                ),
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.brandTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  Text(
                    widget.brandSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sem.sidebarItemMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNavTile(
    CommandNavItem item, {
    required bool collapsed,
    required bool closeDrawerOnTap,
  }) {
    final sem = context.semantic;
    final fgColor = item.isDestructive
        ? AppColors.emergencyLight
        : (item.isSelected
            ? sem.sidebarActiveText
            : sem.sidebarItemText);
    final isEmergencyBadge = item.badgeColor == AppColors.errorColor;
    final badgeBg = isEmergencyBadge
        ? sem.emergencyCrimson.withValues(alpha: 0.22)
        : sem.sidebarAccentStripe.withValues(alpha: 0.18);
    final badgeFg =
        isEmergencyBadge ? AppColors.emergencyLight : sem.sidebarActiveText;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Tooltip(
        message: collapsed ? item.label : '',
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadii.navItemRadius,
          child: Ink(
            decoration: BoxDecoration(
              gradient: item.isSelected ? AppColors.sidebarActivePillGradient : null,
              color: item.isSelected
                  ? null
                  : (item.isDestructive
                      ? sem.emergencyCrimson.withValues(alpha: 0.14)
                      : Colors.transparent),
              borderRadius: AppRadii.navItemRadius,
              border: item.isSelected
                  ? Border.all(
                      color: sem.sidebarAccentStripe.withValues(alpha: 0.28),
                      width: AppBorders.hairline,
                    )
                  : null,
              boxShadow: item.isSelected ? AppShadows.sidebarActivePill() : null,
            ),
            child: InkWell(
              borderRadius: AppRadii.navItemRadius,
              hoverColor: sem.sidebarHoverBg,
              onTap: () {
                if (closeDrawerOnTap && Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
                item.onTap();
              },
              child: Container(
                height: 44,
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 10),
                child: Row(
                  mainAxisAlignment:
                      collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    if (item.isSelected && !collapsed)
                      Container(
                        width: AppBorders.activeStripe,
                        height: 22,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: sem.sidebarAccentStripe,
                          borderRadius: AppRadii.pillRadius,
                        ),
                      ),
                    Icon(item.icon, size: 19, color: fgColor),
                    if (!collapsed) ...[
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fgColor,
                            fontSize: 13,
                            fontWeight:
                                item.isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (item.badgeText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(
                              color: badgeFg.withValues(alpha: 0.25),
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Text(
                            item.badgeText!,
                            style: TextStyle(
                              color: badgeFg,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityFooter({required bool compact}) {
    final sem = context.semantic;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Icon(
          Icons.lock_outline_rounded,
          color: sem.sidebarAccentStripe,
          size: 18,
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: sem.sidebarBorder, width: AppBorders.hairline),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_rounded, color: sem.sidebarAccentStripe, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.securityNoticeTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  widget.securityNoticeSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sem.sidebarItemMuted,
                    fontSize: 10,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
