import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../common/styles/styles.dart';
import '../view_models/tutorial_view_model.dart';
import 'pdf_viewer_screen.dart';

class TutorialLibraryScreen extends StatelessWidget {
  const TutorialLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return ChangeNotifierProvider(
      create: (_) => TutorialViewModel(),
      child: Scaffold(
        backgroundColor: sem.canvasBg,
        body: Column(
          children: [
            _buildPoliceAppBar(context),
            Expanded(
              child: _buildBody(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPoliceAppBar(BuildContext context) {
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PROTOCOLOS OPERATIVOS',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      'Manuales y Procedimientos PNP',
                      style: TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Consumer<TutorialViewModel>(
                builder: (context, viewModel, child) {
                  return InkWell(
                    onTap: viewModel.toggleShowOnlyRequired,
                    borderRadius: AppRadii.inputRadius,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: viewModel.showOnlyRequired
                            ? AppColors.goldLight.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.1),
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(
                          color: viewModel.showOnlyRequired
                              ? AppColors.goldLight
                              : Colors.white.withValues(alpha: 0.2),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: FaIcon(
                        viewModel.showOnlyRequired
                            ? FontAwesomeIcons.solidStar
                            : FontAwesomeIcons.star,
                        color: viewModel.showOnlyRequired
                            ? AppColors.goldLight
                            : Colors.white,
                        size: 16,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return Consumer<TutorialViewModel>(
      builder: (context, viewModel, child) {
        if (viewModel.tutorials.isEmpty) {
          return _buildEmptyState(context);
        }

        return _buildTutorialList(viewModel);
      },
    );
  }

  Widget _buildTutorialList(TutorialViewModel viewModel) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView.builder(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: viewModel.tutorials.length,
          itemBuilder: (context, index) {
            final tutorial = viewModel.tutorials[index];
            return _buildTutorialCard(context, tutorial);
          },
        ),
      ),
    );
  }

  Widget _buildTutorialCard(BuildContext context, tutorial) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: tutorial.isRequired ? AppColors.goldSoftBorder : sem.borderHairline,
          width: tutorial.isRequired ? 1.6 : AppBorders.hairline,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openPdfViewer(context, tutorial),
          borderRadius: AppRadii.cardRadius,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        gradient: tutorial.isRequired
                            ? AppColors.loginGoldButtonGradient
                            : AppColors.policeCardGradient,
                        borderRadius: AppRadii.tileRadius,
                      ),
                      child: FaIcon(
                        _getIconForTutorial(tutorial),
                        color: tutorial.isRequired ? AppColors.sidebarTop : Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tutorial.title.toUpperCase(),
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: sem.textPrimary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tutorial.category.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              color: sem.eyebrowGold,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (tutorial.isRequired)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldLight,
                          borderRadius: AppRadii.badgeRadius,
                        ),
                        child: const Text(
                          'OBLIGATORIO',
                          style: TextStyle(
                            color: AppColors.sidebarTop,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  tutorial.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: sem.textSecondary,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _buildInfoChip(
                      context,
                      icon: FontAwesomeIcons.clock,
                      label: '${tutorial.estimatedReadTime} MIN',
                      color: AppColors.kpiSteelBlue,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _buildInfoChip(
                      context,
                      icon: FontAwesomeIcons.calendarAlt,
                      label: _formatDate(tutorial.lastUpdated),
                      color: AppColors.kpiSlateNavy,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: sem.actionSoftBg,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: sem.actionPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
  }) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(
            icon,
            size: 10,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: sem.textPrimary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final sem = context.semantic;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: sem.actionSoftBg,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: sem.borderHairline),
            ),
            child: Icon(
              Icons.folder_open_rounded,
              size: 48,
              color: sem.actionPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'NO HAY PROTOCOLOS DISPONIBLES',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: sem.textPrimary,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Contacte con el administrador del sistema',
            style: TextStyle(
              fontSize: 12.5,
              color: sem.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconForTutorial(tutorial) {
    switch (tutorial.iconName) {
      case 'gavel':
        return FontAwesomeIcons.gavel;
      case 'update':
        return FontAwesomeIcons.sync;
      case 'warning':
        return FontAwesomeIcons.exclamationTriangle;
      case 'computer':
        return FontAwesomeIcons.desktop;
      case 'people':
        return FontAwesomeIcons.users;
      default:
        return FontAwesomeIcons.fileAlt;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _openPdfViewer(BuildContext context, tutorial) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(tutorial: tutorial),
      ),
    );
  }
}