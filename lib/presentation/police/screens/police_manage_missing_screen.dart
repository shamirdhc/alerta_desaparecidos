import '../../../services/gps_location_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../helpers/database_helpers.dart';
import '../../../helpers/share_helper.dart';
import '../../../common/state_enum.dart';
import '../../../common/styles/styles.dart';
import '../../../domain/entities/desaparecido.dart';
import '../view_models/police_manage_missing_view_model.dart';
import '../../../domain/enums.dart';
import 'missing_details_screen.dart';
import 'report_desaparecido_screen.dart';
import '../../citizen/screens/full_screen_image_screen.dart';
import '../../common_widgets/theme_sun_moon_toggle.dart';
import '../../common_widgets/app_cached_image.dart';

class PoliceManageMissingScreen extends StatefulWidget {
  const PoliceManageMissingScreen({super.key});

  @override
  State<PoliceManageMissingScreen> createState() =>
      _PoliceManageMissingScreenState();
}

class _PoliceManageMissingScreenState extends State<PoliceManageMissingScreen>
    with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  // Filtros
  String? _selectedDepartamento;
  List<Map<String, dynamic>> _departamentos = [];

  // Dashboard
  bool _showDashboard = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _fadeController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeScreen();
    });
  }

  Future<void> _initializeScreen() async {
    await _loadDepartamentos();
    if (!mounted) return;
    await _getPoliceDepartamento();
    if (!mounted) return;
    final viewModel = Provider.of<PoliceManageMissingViewModel>(
      context,
      listen: false,
    );
    viewModel.loadMissingCases(forceRefresh: true);
  }

  Future<void> _loadDepartamentos() async {
    try {
      final dbHelper = DatabaseHelper();
      final data = await dbHelper.getDepartamentos();

      if (!mounted) return;
      setState(() {
        _departamentos = [
          {'name': 'TODOS LOS DEPARTAMENTOS'},
          ...data.map((d) => {'name': d['name'].toString().toUpperCase()}),
        ];
      });
    } catch (e) {
      debugPrint('Error loading departamentos: $e');
    }
  }

  Future<void> _getPoliceDepartamento() async {
    try {
      String? departamento;
      final loc = await GpsLocationService.getSavedLocation();
      if (loc != null) {
        departamento = loc.departamento;
      }

      final user = FirebaseAuth.instance.currentUser;
      if ((departamento == null || departamento.isEmpty) && user != null) {
        final doc = await FirebaseFirestore.instance.collection('policias').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          departamento = doc.data()!['departamento'] as String?;
        }

        if ((departamento == null || departamento.isEmpty) && user.phoneNumber != null) {
          final policeDoc = await FirebaseFirestore.instance
              .collection('policias')
              .where('telefono', isEqualTo: user.phoneNumber)
              .limit(1)
              .get();
          if (policeDoc.docs.isNotEmpty) {
            departamento = policeDoc.docs.first.data()['departamento'] as String?;
          }
        }
      }

      if (departamento != null && _departamentos.isNotEmpty) {
        final match = _departamentos.firstWhere(
          (d) => GpsLocationService.matches(d['name']?.toString() ?? '', departamento!),
          orElse: () => {'name': 'TODOS LOS DEPARTAMENTOS'},
        );

        if (match['name'] != 'TODOS LOS DEPARTAMENTOS') {
          if (!mounted) return;
          setState(() {
            _selectedDepartamento = match['name'];
          });

          final viewModel = Provider.of<PoliceManageMissingViewModel>(
            context,
            listen: false,
          );
          viewModel.setDepartamentoFilter(match['name']);
          return;
        }
      }
    } catch (e) {
      debugPrint('Error getting police departamento: $e');
    }

    if (_selectedDepartamento == null && _departamentos.isNotEmpty) {
      setState(() {
        _selectedDepartamento = 'TODOS LOS DEPARTAMENTOS';
      });
    }
  }

  void _onSearchChanged() {
    final viewModel = Provider.of<PoliceManageMissingViewModel>(
      context,
      listen: false,
    );
    viewModel.searchCases(_searchController.text);
  }

  int? _calculateAge(DateTime? fechaNacimiento) {
    if (fechaNacimiento == null) return null;
    final now = DateTime.now();
    int age = now.year - fechaNacimiento.year;
    if (now.month < fechaNacimiento.month ||
        (now.month == fechaNacimiento.month && now.day < fechaNacimiento.day)) {
      age--;
    }
    return age;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    return Consumer<PoliceManageMissingViewModel>(
      builder: (context, viewModel, child) {
        return Scaffold(
          backgroundColor: sem.canvasBg,
          body: Container(
            color: sem.canvasBg,
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    children: [
                      _buildAppBar(viewModel, isDark),
                      if (_showDashboard) _buildDashboard(viewModel, isDark),
                      _buildSearchAndFilters(viewModel, isDark),
                      _buildQuickFilterChips(viewModel, isDark),
                      Expanded(child: _buildCasesList(viewModel, isDark)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          floatingActionButton: _buildFloatingActionButton(isDark),
        );
      },
    );
  }

  Widget _buildAppBar(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: const Border(
          bottom: BorderSide(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                tooltip: 'Regresar',
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'GESTIÓN DE CASOS PNP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Base Nacional • Notas de Alerta & Fichas HD',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const ThemeSunMoonToggle(compact: true),
              IconButton(
                onPressed: () {
                  setState(() {
                    _showDashboard = !_showDashboard;
                  });
                },
                icon: Icon(
                  _showDashboard
                      ? Icons.insights_rounded
                      : Icons.insights_outlined,
                  color: _showDashboard ? AppColors.goldLight : Colors.white,
                  size: 22,
                ),
                tooltip: 'Estadísticas del Mando',
              ),
              if (viewModel.isMultiSelectMode)
                IconButton(
                  onPressed: () => viewModel.disableMultiSelectMode(),
                  icon: const Icon(Icons.close, color: Colors.white),
                  tooltip: 'Cancelar Selección',
                ),
            ],
          ),
          if (viewModel.isMultiSelectMode) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: AppRadii.heroRadius,
                border: Border.all(color: AppColors.goldSoftBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${viewModel.selectedCasesCount} casos seleccionados',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: viewModel.hasSelectedCases
                            ? () => viewModel.selectAllVisibleCases()
                            : null,
                        icon: const Icon(
                          Icons.select_all_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: const Text(
                          'Todos',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ElevatedButton.icon(
                        onPressed: viewModel.hasSelectedCases
                            ? () => _showMarkAsFoundDialog(viewModel, isDark)
                            : null,
                        icon: const Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                        ),
                        label: const Text(
                          'Ubicados',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: sem.foundEmerald,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.buttonRadius,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDashboard(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    final conFicha = viewModel.filteredDesaparecidos
        .where((d) => d.imagenFichaUrl != null && d.imagenFichaUrl!.trim().isNotEmpty)
        .length;
    final menores = viewModel.filteredDesaparecidos.where((d) {
      final a = _calculateAge(d.fechaNacimiento);
      return a != null && a < 18;
    }).length;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(color: sem.borderHairline),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart_rounded, color: sem.brandNavy, size: 20),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'RESUMEN TÁCTICO DE FILTRADO',
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Total Visibles',
                    '${viewModel.filteredDesaparecidos.length}',
                    Icons.groups_rounded,
                    sem.actionPrimary,
                    isDark,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _buildStatItem(
                    'Menores',
                    '$menores',
                    Icons.child_care_rounded,
                    sem.emergencyCrimson,
                    isDark,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _buildStatItem(
                    'Con Ficha HD',
                    '$conFicha',
                    Icons.verified_rounded,
                    sem.foundEmerald,
                    isDark,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color, bool isDark) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: AppRadii.tileRadius,
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: AppBorders.hairline,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: sem.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: sem.borderHairline),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: sem.textPrimary),
              decoration: InputDecoration(
                hintText: 'Buscar por nombres, apellidos o DNI...',
                hintStyle: TextStyle(
                  color: sem.textMuted,
                  fontSize: 13,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: sem.brandNavy,
                  size: 20,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          viewModel.searchCases('');
                        },
                        icon: Icon(Icons.clear, color: sem.textSecondary, size: 18),
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(child: _buildDepartmentFilter(viewModel, isDark)),
              const SizedBox(width: AppSpacing.xs),
              _buildSortButton(viewModel, isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterChips(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: Row(
        children: [
          _buildFilterChip(
            label: 'Todos',
            icon: Icons.all_inclusive_rounded,
            isSelected: !viewModel.soloConFichaFilter && !viewModel.soloMenoresFilter && !viewModel.soloConPistasFilter,
            color: sem.actionPrimary,
            isDark: isDark,
            onTap: () {
              viewModel.clearFilters();
              if (_selectedDepartamento != null && _selectedDepartamento != 'TODOS LOS DEPARTAMENTOS') {
                viewModel.setDepartamentoFilter(_selectedDepartamento);
              }
            },
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: 'Con Nota de Alerta HD',
            icon: Icons.verified_rounded,
            isSelected: viewModel.soloConFichaFilter,
            color: sem.brandNavy,
            isDark: isDark,
            onTap: () => viewModel.toggleSoloConFichaFilter(),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: 'Menores de Edad',
            icon: Icons.child_care_rounded,
            isSelected: viewModel.soloMenoresFilter,
            color: sem.emergencyCrimson,
            isDark: isDark,
            onTap: () => viewModel.toggleSoloMenoresFilter(),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: 'Con Pistas',
            icon: Icons.comment_rounded,
            isSelected: viewModel.soloConPistasFilter,
            color: sem.goldAccent,
            isDark: isDark,
            onTap: () => viewModel.toggleSoloConPistasFilter(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.pillRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: isDark ? 0.3 : 0.16)
                : sem.surfaceCard,
            borderRadius: AppRadii.pillRadius,
            border: Border.all(
              color: isSelected ? color : sem.borderHairline,
              width: isSelected ? AppBorders.focus : AppBorders.hairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isSelected ? color : sem.textSecondary),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? (isDark ? Colors.white : color)
                      : sem.textSecondary,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDepartmentFilter(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.tileRadius,
        border: Border.all(color: sem.borderHairline),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedDepartamento,
          isExpanded: true,
          hint: Text(
            'Departamento',
            style: TextStyle(color: sem.textSecondary, fontSize: 12),
          ),
          icon: Icon(Icons.arrow_drop_down, color: sem.textSecondary),
          dropdownColor: sem.surfaceCard,
          style: TextStyle(color: sem.textPrimary, fontSize: 12),
          items: _departamentos.map((dept) {
            return DropdownMenuItem<String>(
              value: dept['name'],
              child: Text(
                dept['name'],
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedDepartamento = value;
            });
            final departamentoParaFiltrar =
                value == 'TODOS LOS DEPARTAMENTOS' ? null : value;
            viewModel.setDepartamentoFilter(departamentoParaFiltrar);
          },
        ),
      ),
    );
  }

  Widget _buildSortButton(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return Container(
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.tileRadius,
        border: Border.all(color: sem.borderHairline),
      ),
      child: PopupMenuButton<SortOption>(
        color: sem.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.tileRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sort_rounded, color: sem.brandNavy, size: 16),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                'Ordenar',
                style: TextStyle(
                  color: sem.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        onSelected: (SortOption option) {
          viewModel.setSortOption(option);
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: SortOption.newest,
            child: Text('Más recientes'),
          ),
          const PopupMenuItem(
            value: SortOption.oldest,
            child: Text('Más antiguos'),
          ),
          const PopupMenuItem(
            value: SortOption.priority,
            child: Text('Menores de edad primero'),
          ),
          const PopupMenuItem(
            value: SortOption.alphabetical,
            child: Text('Alfabético'),
          ),
        ],
      ),
    );
  }

  Widget _buildCasesList(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    if (viewModel.state == RequestState.Loading && viewModel.filteredDesaparecidos.isEmpty) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(sem.brandNavy),
        ),
      );
    }

    if (viewModel.state == RequestState.Error) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, color: sem.emergencyCrimson, size: 48),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Error al cargar casos policiales',
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              viewModel.message,
              style: TextStyle(color: sem.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton.icon(
              onPressed: () => viewModel.loadMissingCases(forceRefresh: true),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reintentar'),
              style: AppButtonStyles.primaryButtonStyle,
            ),
          ],
        ),
      );
    }

    if (viewModel.state == RequestState.Empty || viewModel.filteredDesaparecidos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              color: sem.textMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No se encontraron casos',
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Intente con otro filtro de departamento o término de búsqueda',
              style: TextStyle(color: sem.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification scrollInfo) {
        if (!viewModel.isLoadingMore &&
            viewModel.hasMoreData &&
            scrollInfo.metrics.pixels == scrollInfo.metrics.maxScrollExtent) {
          viewModel.loadMoreCases();
        }
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        itemCount: viewModel.filteredDesaparecidos.length + (viewModel.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= viewModel.filteredDesaparecidos.length) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }

          final desaparecido = viewModel.filteredDesaparecidos[index];
          return _buildCaseCard(desaparecido, viewModel, isDark);
        },
      ),
    );
  }

  Widget _buildCaseCard(
    Desaparecido desaparecido,
    PoliceManageMissingViewModel viewModel,
    bool isDark,
  ) {
    final sem = context.semantic;
    final isSelected = viewModel.selectedCaseIds.contains(desaparecido.id);
    final isFound = desaparecido.estado == 'encontrado';

    final age = _calculateAge(desaparecido.fechaNacimiento);
    final isMinor = age != null && age < 18;
    final hasFichaOficial = desaparecido.imagenFichaUrl != null && desaparecido.imagenFichaUrl!.trim().isNotEmpty;
    final commentsCount = viewModel.getCommentsCount(desaparecido.id ?? '');

    Color priorityColor;
    String priorityText;

    if (isFound) {
      priorityColor = sem.foundEmerald;
      priorityText = 'UBICADO';
    } else if (isMinor) {
      priorityColor = sem.emergencyCrimson;
      priorityText = 'MENOR DE EDAD';
    } else {
      priorityColor = sem.actionPrimary;
      priorityText = 'ADULTO';
    }

    // Identificar si desapareció hace menos de 72 horas
    final bool isCritical = desaparecido.fechaDesaparicion != null &&
        DateTime.now().difference(desaparecido.fechaDesaparicion!).inHours >= 0 &&
        DateTime.now().difference(desaparecido.fechaDesaparicion!).inHours < 72;

    // Foto preferente con fallback a la ficha oficial
    final primaryImg = (desaparecido.fotoUrl != null && desaparecido.fotoUrl!.isNotEmpty)
        ? desaparecido.fotoUrl!
        : (hasFichaOficial ? desaparecido.imagenFichaUrl! : '');

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: AppRadii.modalRadius,
          border: Border.all(
            color: isSelected ? sem.goldAccent : sem.borderHairline,
            width: isSelected ? AppBorders.focus : AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadii.modalRadius,
            onTap: () {
              if (viewModel.isMultiSelectMode) {
                viewModel.toggleCaseSelection(desaparecido.id!);
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MissingDetailsScreen(desaparecido: desaparecido),
                  ),
                );
              }
            },
            onLongPress: () {
              if (!viewModel.isMultiSelectMode) {
                viewModel.enableMultiSelectMode();
                viewModel.toggleCaseSelection(desaparecido.id!);
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: Nombre y Badges
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (viewModel.isMultiSelectMode)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: Icon(
                            isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                            color: isSelected ? sem.foundEmerald : sem.textMuted,
                            size: 22,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          '${desaparecido.nombres} ${desaparecido.apellidos}',
                          style: TextStyle(
                            color: sem.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.12),
                          borderRadius: AppRadii.badgeRadius,
                          border: Border.all(color: priorityColor.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          priorityText,
                          style: TextStyle(
                            color: priorityColor,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (isCritical) ...[
                        const SizedBox(width: AppSpacing.xxs),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson,
                            borderRadius: AppRadii.badgeRadius,
                          ),
                          child: const Text(
                            '< 72h',
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Contenido: Foto y Detalles
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Imagen / Foto con soporte para Zoom
                      Stack(
                        children: [
                          Container(
                            width: 90,
                            height: 110,
                            decoration: BoxDecoration(
                              color: sem.surfaceSubtle,
                              borderRadius: AppRadii.tileRadius,
                              border: Border.all(
                                color: priorityColor.withValues(alpha: 0.45),
                                width: AppBorders.focus,
                              ),
                            ),
                            child: primaryImg.isNotEmpty
                                ? AppCachedImage(
                                    imageUrl: primaryImg,
                                    fallbackImageUrl: hasFichaOficial ? desaparecido.imagenFichaUrl : null,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 300,
                                    memCacheHeight: 400,
                                    borderRadius: AppRadii.inputRadius,
                                    errorWidget: _buildPlaceholderPhoto(),
                                  )
                                : _buildPlaceholderPhoto(),
                          ),
                          if (primaryImg.isNotEmpty)
                            Positioned(
                              bottom: 4,
                              right: 4,
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => FullScreenImageScreen(
                                        imageUrl: primaryImg,
                                        heroTag: 'img_${desaparecido.id}',
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(AppSpacing.xxs),
                                  decoration: BoxDecoration(
                                    color: AppColors.obsidianNavy.withValues(alpha: 0.72),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 14),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Datos Operativos
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildDetailRow(
                              Icons.badge_rounded,
                              'DNI: ${desaparecido.dni?.isNotEmpty == true ? desaparecido.dni : 'No registrado'}',
                              isDark,
                            ),
                            const SizedBox(height: 3),
                            _buildDetailRow(
                              Icons.cake_rounded,
                              'Edad: ${age != null ? '$age años' : 'No especificada'}',
                              isDark,
                            ),
                            const SizedBox(height: 3),
                            _buildDetailRow(
                              Icons.calendar_today_rounded,
                              'Fecha: ${_formatDate(desaparecido.fechaDesaparicion)}',
                              isDark,
                            ),
                            const SizedBox(height: 3),
                            _buildDetailRow(
                              Icons.location_on_rounded,
                              '${desaparecido.departamento ?? ''} • ${desaparecido.provincia ?? ''}',
                              isDark,
                            ),
                            if (commentsCount > 0) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: sem.foundEmerald.withValues(alpha: 0.14),
                                  borderRadius: AppRadii.badgeRadius,
                                  border: Border.all(
                                    color: sem.foundEmerald,
                                    width: AppBorders.hairline,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.comment_rounded, color: sem.foundEmerald, size: 12),
                                    const SizedBox(width: AppSpacing.xxs),
                                    Text(
                                      '$commentsCount pistas ciudadanas',
                                      style: TextStyle(
                                        color: sem.foundEmerald,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // BARRA ESPECIAL: NOTA DE ALERTA OFICIAL HD & COMPARTIR
                  if (hasFichaOficial) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: sem.execNoteBg,
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(color: sem.execNoteBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_rounded, color: sem.goldAccent, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'FICHA DE BÚSQUEDA HD',
                                  style: TextStyle(
                                    color: sem.brandNavy,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                Text(
                                  'Afiche informativo registrado para difusión solidaria',
                                  style: TextStyle(fontSize: 10, color: sem.textMuted),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FullScreenImageScreen(
                                    imageUrl: desaparecido.imagenFichaUrl!,
                                    heroTag: 'ficha_${desaparecido.id}',
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.sidebarTop,
                                borderRadius: AppRadii.badgeRadius,
                                border: Border.all(color: AppColors.goldSoftBorder),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.picture_as_pdf_rounded,
                                    color: AppColors.goldLight,
                                    size: 12,
                                  ),
                                  SizedBox(width: AppSpacing.xxs),
                                  Text(
                                    'Ver Afiche',
                                    style: TextStyle(
                                      color: AppColors.goldLight,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _shareOfficialCase(desaparecido),
                            icon: Icon(Icons.share_rounded, color: sem.brandNavy, size: 18),
                            tooltip: 'Compartir Nota de Alerta',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],

                  // Botón para acceder al expediente
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MissingDetailsScreen(desaparecido: desaparecido),
                            ),
                          );
                        },
                        icon: const Icon(Icons.folder_open_rounded, size: 16),
                        label: const Text('Ver Expediente Completo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(
                          foregroundColor: sem.actionPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholderPhoto() {
    final sem = context.semantic;
    return Container(
      color: sem.surfaceSubtle,
      child: Center(
        child: Icon(Icons.person, color: sem.textMuted, size: 40),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String text, bool isDark) {
    final sem = context.semantic;
    return Row(
      children: [
        Icon(icon, color: sem.textSecondary, size: 13),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: sem.textPrimary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildFloatingActionButton(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: AppColors.goldSoftBorder),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: FloatingActionButton(
        tooltip: 'Registrar Caso Policial',
        onPressed: () async {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (context) => const ReportDesaparecidoScreen()),
          );
          if (result == true && mounted) {
            final viewModel = Provider.of<PoliceManageMissingViewModel>(
              context,
              listen: false,
            );
            viewModel.loadMissingCases(forceRefresh: true);
          }
        },
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: const Icon(
          Icons.person_add_alt_1_rounded,
          color: AppColors.goldLight,
          size: 26,
        ),
      ),
    );
  }

  void _shareOfficialCase(Desaparecido d) async {
    final String fullName = '${d.nombres} ${d.apellidos}'.trim();
    final String location = '${d.distrito ?? ''}, ${d.provincia ?? ''}, ${d.departamento ?? ''}'.replaceAll(RegExp(r'^[,\s]+|[,\s]+$'), '');
    final String dateStr = d.fechaDesaparicion != null ? '${d.fechaDesaparicion!.day}/${d.fechaDesaparicion!.month}/${d.fechaDesaparicion!.year}' : 'Reciente';

    final String message =
        '🚨 *ALERTA CIUDADANA: PERSONA DESAPARECIDA* 🚨\n\n'
        '• Nombre: $fullName\n'
        '• DNI: ${d.dni?.isNotEmpty == true ? d.dni : 'En proceso'}\n'
        '• Lugar: $location\n'
        '• Fecha de Desaparición: $dateStr\n\n'
        '📌 Se adjunta la ficha informativa de difusión pública.\n'
        'Si cuentas con alguna información sobre su paradero, comunícate gratis a la *Línea 114* (o Central 105) o acércate a la Comisaría más cercana.\n\n'
        '¡Su colaboración es vital para salvar vidas!';

    final String? notaUrl = d.imagenFichaUrl?.isNotEmpty == true
        ? d.imagenFichaUrl
        : (d.fotoUrl?.isNotEmpty == true ? d.fotoUrl : null);

    await ShareHelper.shareCase(
      context: context,
      message: message,
      subject: 'Alerta de Búsqueda: $fullName',
      imageUrl: notaUrl,
    );
  }

  void _showMarkAsFoundDialog(PoliceManageMissingViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.heroRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Text(
          'Marcar como Ubicados',
          style: TextStyle(color: sem.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Está seguro de marcar ${viewModel.selectedCasesCount} casos seleccionados como personas ubicadas?',
          style: TextStyle(color: sem.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              viewModel.markSelectedCasesAsFound(
                'Marcado como encontrado por autoridad policial en lote',
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: sem.foundEmerald,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
            ),
            child: const Text('Confirmar Ubicación'),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'No especificada';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _fadeController.dispose();
    super.dispose();
  }
}
