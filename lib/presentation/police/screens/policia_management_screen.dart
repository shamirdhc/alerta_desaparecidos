import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../common/state_enum.dart';
import '../../../common/styles/styles.dart';
import '../../../domain/entities/policia.dart';
import '../view_models/policia_management_view_model.dart';
import '../widgets/policia_form_dialog.dart';
import '../widgets/policia_card.dart';
import '../widgets/policia_stats_card.dart';
import '../../common_widgets/theme_sun_moon_toggle.dart';

class PoliciaManagementScreen extends StatefulWidget {
  const PoliciaManagementScreen({super.key});

  @override
  State<PoliciaManagementScreen> createState() =>
      _PoliciaManagementScreenState();
}

class _PoliciaManagementScreenState extends State<PoliciaManagementScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAdminAndLoad();
    });
  }

  Future<void> _checkAdminAndLoad() async {
    final viewModel = context.read<PoliciaManagementViewModel>();
    await viewModel.checkAdminStatus();

    if (!viewModel.isAdmin) {
      _showAccessDeniedDialog();
      return;
    }

    await viewModel.loadPolicias();
  }

  void _showAccessDeniedDialog() {
    final sem = context.semantic;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Row(
          children: [
            Icon(Icons.security, color: sem.emergencyCrimson, size: 26),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Acceso Restringido',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: sem.textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: sem.emergencyCrimson.withValues(alpha: 0.08),
                borderRadius: AppRadii.tileRadius,
                border: Border.all(
                  color: sem.emergencyCrimson.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 44,
                    color: sem.emergencyCrimson,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Privilegios Superadmin Requeridos',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Esta consola está reservada exclusivamente para directores y administradores de la Policía Nacional del Perú.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sem.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            style: AppButtonStyles.primaryButtonStyle,
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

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
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                children: [
                  _buildHeader(isDark, sem),
                  Expanded(
                    child: Consumer<PoliciaManagementViewModel>(
                      builder: (context, viewModel, child) {
                        if (viewModel.adminCheckState == RequestState.Loading) {
                          return Center(
                            child: CircularProgressIndicator(
                              color: sem.actionPrimary,
                            ),
                          );
                        }

                        if (!viewModel.isAdmin) {
                          return const SizedBox.shrink();
                        }

                        return Column(
                          children: [
                            _buildStatsSection(viewModel),
                            _buildSearchBar(viewModel, isDark, sem),
                            Expanded(
                              child: _buildPoliciasList(viewModel, sem),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: Consumer<PoliciaManagementViewModel>(
          builder: (context, viewModel, child) {
            if (!viewModel.isAdmin) return const SizedBox.shrink();

            return FloatingActionButton.extended(
              onPressed: () => _showPoliciaForm(context),
              backgroundColor: AppColors.sidebarTop,
              foregroundColor: AppColors.goldLight,
              elevation: 3,
              icon: const Icon(Icons.person_add, size: 20),
              label: const Text(
                'Nuevo Policía',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark, AppSemanticTheme sem) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(
          bottom: BorderSide(
            color: sem.topbarBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: FaIcon(
              FontAwesomeIcons.arrowLeft,
              color: isDark ? Colors.white : AppColors.sidebarTop,
              size: 18,
            ),
            style: IconButton.styleFrom(
              backgroundColor: sem.inputFill,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.tileRadius,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'CONSOLA SUPERADMIN',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: sem.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadii.xs),
                        border: Border.all(color: AppColors.goldSoftBorder),
                      ),
                      child: Text(
                        'PNP',
                        style: TextStyle(
                          color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Gestión y control de cuentas policiales autorizadas',
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const ThemeSunMoonToggle(),
        ],
      ),
    );
  }

  Widget _buildStatsSection(PoliciaManagementViewModel viewModel) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 6),
      child: Row(
        children: [
          Expanded(
            child: PoliciaStatsCard(
              title: 'Total Oficiales',
              value: viewModel.totalPolicias.toString(),
              icon: Icons.badge,
              color: AppColors.kpiSteelBlue,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: PoliciaStatsCard(
              title: 'Superadmins',
              value: viewModel.adminPolicias.toString(),
              icon: Icons.shield,
              color: AppColors.goldBrass,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: PoliciaStatsCard(
              title: 'Operativos',
              value: viewModel.regularPolicias.toString(),
              icon: Icons.local_police,
              color: AppColors.successColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(
    PoliciaManagementViewModel viewModel,
    bool isDark,
    AppSemanticTheme sem,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Container(
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: sem.borderHairline,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: TextField(
          controller: _searchController,
          onChanged: viewModel.searchPolicias,
          style: TextStyle(
            color: sem.textPrimary,
            fontSize: 14,
          ),
          decoration: InputDecoration(
            hintText: 'Buscar por nombre, CIP, unidad o teléfono...',
            hintStyle: TextStyle(
              color: sem.textMuted,
              fontSize: 13.5,
            ),
            prefixIcon: Icon(
              Icons.search,
              color: sem.actionPrimary,
              size: 20,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      viewModel.searchPolicias('');
                    },
                    icon: Icon(
                      Icons.clear,
                      size: 18,
                      color: sem.textSecondary,
                    ),
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          ),
        ),
      ),
    );
  }

  Widget _buildPoliciasList(
    PoliciaManagementViewModel viewModel,
    AppSemanticTheme sem,
  ) {
    if (viewModel.state == RequestState.Loading) {
      return Center(
        child: CircularProgressIndicator(color: sem.actionPrimary),
      );
    }

    if (viewModel.state == RequestState.Error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: sem.emergencyCrimson,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Error al cargar la nómina policial',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                viewModel.errorMessage,
                style: TextStyle(
                  color: sem.textSecondary,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton.icon(
                onPressed: viewModel.loadPolicias,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Reintentar'),
                style: AppButtonStyles.primaryButtonStyle,
              ),
            ],
          ),
        ),
      );
    }

    if (viewModel.policias.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: sem.actionSoftBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.people_outline,
                size: 48,
                color: sem.actionPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              viewModel.searchQuery.isEmpty
                  ? 'No hay oficiales registrados'
                  : 'Sin resultados de búsqueda',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                color: sem.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              viewModel.searchQuery.isEmpty
                  ? 'Agregue el primer oficial autorizado con el botón inferior.'
                  : 'Intente con otro término o número de CIP.',
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: sem.actionPrimary,
      onRefresh: () async => viewModel.loadPolicias(),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xxs, AppSpacing.md, 80),
        itemCount: viewModel.policias.length,
        itemBuilder: (context, index) {
          final policia = viewModel.policias[index];
          return PoliciaCard(
            policia: policia,
            onEdit: () => _showPoliciaForm(context, policia: policia),
            onDelete: () => _showDeleteConfirmation(context, policia),
          );
        },
      ),
    );
  }

  void _showPoliciaForm(BuildContext context, {Policia? policia}) {
    final viewModel = context.read<PoliciaManagementViewModel>();
    showDialog(
      context: context,
      builder: (context) =>
          PoliciaFormDialog(policia: policia, viewModel: viewModel),
    );
  }

  void _showDeleteConfirmation(BuildContext context, Policia policia) {
    final sem = context.semantic;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Text(
          'Confirmar Retiro de Cuenta',
          style: TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            color: sem.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, color: sem.emergencyCrimson, size: 44),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '¿Está seguro de que desea eliminar la cuenta policial de ${policia.nombreCompleto}?',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Esta acción revocará inmediatamente su acceso a los expedientes reservados.',
              style: TextStyle(color: sem.emergencyCrimson, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancelar',
              style: TextStyle(color: sem.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<PoliciaManagementViewModel>().deletePolicia(
                    policia.uid,
                  );
            },
            style: AppButtonStyles.dangerButtonStyle,
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
