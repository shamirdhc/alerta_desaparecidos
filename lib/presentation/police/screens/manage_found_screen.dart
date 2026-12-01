import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../view_models/manage_found_view_model.dart';
import '../../../domain/entities/desaparecido.dart';
import 'found_details_screen.dart';
import '../../../common/state_enum.dart';
import '../../../common/styles/styles.dart';
import '../../../helpers/share_helper.dart';
import '../../common_widgets/theme_sun_moon_toggle.dart';
import '../../citizen/screens/full_screen_image_screen.dart';

class ManageFoundScreen extends StatefulWidget {
  const ManageFoundScreen({super.key});

  @override
  State<ManageFoundScreen> createState() => _ManageFoundScreenState();
}

class _ManageFoundScreenState extends State<ManageFoundScreen>
    with TickerProviderStateMixin {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _fadeController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<ManageFoundViewModel>(
        context,
        listen: false,
      );
      if (viewModel.state != RequestState.Loaded &&
          viewModel.state != RequestState.Loading) {
        viewModel.getFoundPeople(forceRefresh: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    Provider.of<ManageFoundViewModel>(
      context,
      listen: false,
    ).searchFoundPeople(_searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = Provider.of<ManageFoundViewModel>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    final bgColor = sem.canvasBg;
    final textColor = sem.textPrimary;
    final subtitleColor = sem.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              children: [
                _buildModernAppBar(isDark, textColor, subtitleColor),
                _buildStatsHeader(viewModel, isDark),
                _buildTacticalChipsBar(viewModel, isDark),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: _buildFoundList(viewModel, isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _buildFloatingActionButton(isDark),
    );
  }

  Widget _buildModernAppBar(bool isDark, Color textColor, Color subtitleColor) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(
          bottom: BorderSide(
            color: sem.topbarBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: FaIcon(
                  FontAwesomeIcons.arrowLeft,
                  color: sem.brandNavy,
                  size: 18,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: sem.surfaceSubtle,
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
                    Text(
                      'PERSONAS UBICADAS',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'Casos resueltos y registrados en la plataforma',
                      style: TextStyle(
                        color: subtitleColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const ThemeSunMoonToggle(),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                onPressed: () {
                  setState(() {
                    _isSearching = !_isSearching;
                    if (!_isSearching) {
                      _searchController.clear();
                      Provider.of<ManageFoundViewModel>(
                        context,
                        listen: false,
                      ).searchFoundPeople('');
                    }
                  });
                },
                icon: FaIcon(
                  _isSearching
                      ? FontAwesomeIcons.xmark
                      : FontAwesomeIcons.magnifyingGlass,
                  color: sem.foundEmerald,
                  size: 16,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: sem.foundEmerald.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.tileRadius,
                  ),
                ),
              ),
            ],
          ),
          if (_isSearching) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: sem.inputFill,
                borderRadius: AppRadii.inputRadius,
                border: Border.all(
                  color: sem.foundEmerald.withValues(alpha: 0.45),
                  width: AppBorders.focus,
                ),
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(
                  color: sem.textPrimary,
                  fontSize: 14,
                ),
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, apellidos o DNI...',
                  hintStyle: TextStyle(
                    color: sem.textMuted,
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: sem.foundEmerald,
                    size: 20,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            Provider.of<ManageFoundViewModel>(
                              context,
                              listen: false,
                            ).searchFoundPeople('');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsHeader(ManageFoundViewModel viewModel, bool isDark) {
    final count = viewModel.encontrados.length;
    final conFichaCount = viewModel.encontrados
        .where((e) => e.imagenFichaUrl != null && e.imagenFichaUrl!.isNotEmpty)
        .length;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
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
              color: AppColors.successColor.withValues(alpha: 0.18),
              borderRadius: AppRadii.tileRadius,
              border: Border.all(
                color: AppColors.successColor.withValues(alpha: 0.45),
              ),
            ),
            child: const FaIcon(
              FontAwesomeIcons.circleCheck,
              color: AppColors.goldLight,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successColor.withValues(alpha: 0.22),
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(
                          color: AppColors.successColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        'LOCALIZADOS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Casos resueltos ($conFichaCount con Ficha HD)',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacticalChipsBar(ManageFoundViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    return Container(
      height: 42,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildFilterChip(
            label: 'Todos (${viewModel.encontrados.length})',
            isSelected: !viewModel.filterOnlyWithFicha &&
                !viewModel.filterOnlyMinors &&
                viewModel.selectedDepartamento == null,
            onTap: () {
              if (viewModel.filterOnlyWithFicha) viewModel.toggleOnlyWithFicha();
              if (viewModel.filterOnlyMinors) viewModel.toggleOnlyMinors();
              viewModel.setSelectedDepartamento(null);
            },
            isDark: isDark,
            icon: FontAwesomeIcons.users,
          ),
          const SizedBox(width: AppSpacing.xs),
          _buildFilterChip(
            label: 'Con Ficha HD',
            isSelected: viewModel.filterOnlyWithFicha,
            onTap: () => viewModel.toggleOnlyWithFicha(),
            isDark: isDark,
            icon: FontAwesomeIcons.fileImage,
            badgeColor: sem.actionPrimary,
          ),
          const SizedBox(width: AppSpacing.xs),
          _buildFilterChip(
            label: 'Menores de Edad',
            isSelected: viewModel.filterOnlyMinors,
            onTap: () => viewModel.toggleOnlyMinors(),
            isDark: isDark,
            icon: FontAwesomeIcons.child,
            badgeColor: sem.goldAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    required IconData icon,
    Color? badgeColor,
  }) {
    final sem = context.semantic;
    final activeColor = badgeColor ?? sem.foundEmerald;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.pillRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.16)
              : sem.surfaceCard,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(
            color: isSelected ? activeColor : sem.borderHairline,
            width: isSelected ? AppBorders.focus : AppBorders.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(
              icon,
              size: 13,
              color: isSelected ? activeColor : sem.textSecondary,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : sem.textPrimary,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoundList(ManageFoundViewModel viewModel, bool isDark) {
    final sem = context.semantic;
    if (viewModel.state == RequestState.Loading &&
        viewModel.encontrados.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(sem.foundEmerald),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Cargando personas ubicadas...',
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (viewModel.state == RequestState.Error &&
        viewModel.encontrados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(
                FontAwesomeIcons.triangleExclamation,
                color: sem.emergencyCrimson,
                size: 44,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'No se pudo cargar el listado',
                style: TextStyle(
                  color: sem.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                viewModel.message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: sem.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton.icon(
                onPressed: () => viewModel.refresh(),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Reintentar'),
                style: AppButtonStyles.primaryButtonStyle,
              ),
            ],
          ),
        ),
      );
    }

    final displayList = viewModel.filteredEncontrados;

    if (displayList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: sem.foundEmerald.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: FaIcon(
                  FontAwesomeIcons.userCheck,
                  color: sem.foundEmerald,
                  size: 48,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'No se encontraron personas ubicadas',
                style: TextStyle(
                  color: sem.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Prueba ajustando los filtros tácticos o el término de búsqueda.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: sem.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (notification is ScrollEndNotification &&
            !viewModel.isLoadingMore &&
            viewModel.hasMoreData &&
            notification.metrics.extentAfter < 300) {
          viewModel.loadMoreFoundPeople();
        }
        return false;
      },
      child: RefreshIndicator(
        color: sem.foundEmerald,
        onRefresh: () async => viewModel.refresh(),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            80,
          ),
          itemCount: displayList.length +
              (viewModel.hasMoreData && viewModel.isLoadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index >= displayList.length) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(sem.foundEmerald),
                  ),
                ),
              );
            }

            final encontrado = displayList[index];
            return _buildFoundCard(encontrado, isDark);
          },
        ),
      ),
    );
  }

  Widget _buildFoundCard(Desaparecido encontrado, bool isDark) {
    final sem = context.semantic;
    final cardBg = sem.surfaceCard;
    final cardBorder = sem.borderHairline;
    final textPrimary = sem.textPrimary;
    final textSecondary = sem.textSecondary;
    final hasFicha = encontrado.imagenFichaUrl != null &&
        encontrado.imagenFichaUrl!.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: cardBorder, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: InkWell(
        borderRadius: AppRadii.heroRadius,
        onTap: () => _navigateToDetails(encontrado),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Foto con badge de éxito
                  Stack(
                    children: [
                      Container(
                        width: 76,
                        height: 96,
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle,
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(
                            color: sem.foundEmerald.withValues(alpha: 0.5),
                            width: AppBorders.focus,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: AppRadii.inputRadius,
                          child: encontrado.fotoUrl != null &&
                                  encontrado.fotoUrl!.isNotEmpty
                              ? Image.network(
                                  encontrado.fotoUrl!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 300,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Center(
                                      child: FaIcon(
                                        FontAwesomeIcons.user,
                                        color: sem.foundEmerald,
                                        size: 32,
                                      ),
                                    );
                                  },
                                )
                              : Center(
                                  child: FaIcon(
                                    FontAwesomeIcons.user,
                                    color: sem.foundEmerald,
                                    size: 32,
                                  ),
                                ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.xxs),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald,
                            shape: BoxShape.circle,
                          ),
                          child: const FaIcon(
                            FontAwesomeIcons.check,
                            color: Colors.white,
                            size: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),

                  // Información central
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: sem.foundEmerald.withValues(alpha: 0.14),
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: Text(
                                'UBICADO',
                                style: TextStyle(
                                  color: sem.foundEmerald,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            if (encontrado.edadCalculada != null && encontrado.edadCalculada! > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                '${encontrado.edadCalculada} años',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${encontrado.nombres} ${encontrado.apellidos}',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.xxs),

                        if (encontrado.dni != null &&
                            encontrado.dni!.isNotEmpty)
                          _buildDetailRow(
                            FontAwesomeIcons.idCard,
                            'DNI: ${encontrado.dni}',
                            textSecondary,
                          ),

                        if (encontrado.fechaEncontrado != null)
                          _buildDetailRow(
                            FontAwesomeIcons.calendarCheck,
                            'Ubicado: ${DateFormat('dd/MM/yyyy').format(encontrado.fechaEncontrado!)}',
                            sem.foundEmerald,
                          ),

                        if (encontrado.departamento != null &&
                            encontrado.departamento!.isNotEmpty)
                          _buildDetailRow(
                            FontAwesomeIcons.locationDot,
                            '${encontrado.departamento}${encontrado.provincia != null ? ' - ${encontrado.provincia}' : ''}',
                            textSecondary,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 6),
                  FaIcon(
                    FontAwesomeIcons.chevronRight,
                    color: sem.textMuted,
                    size: 14,
                  ),
                ],
              ),

              // Barra de acciones inferiores tácticas (Ficha HD + Compartir)
              const SizedBox(height: 10),
              Divider(
                color: sem.borderHairline,
                height: 1,
              ),
              const SizedBox(height: AppSpacing.xs),

              Row(
                children: [
                  if (hasFicha)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FullScreenImageScreen(
                                imageUrl: encontrado.imagenFichaUrl!,
                              ),
                            ),
                          );
                        },
                        icon: FaIcon(
                          FontAwesomeIcons.fileImage,
                          size: 13,
                          color: sem.actionPrimary,
                        ),
                        label: Text(
                          'Ver Ficha HD',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: sem.actionPrimary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                          side: BorderSide(
                            color: sem.actionPrimary.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.badgeRadius,
                          ),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Text(
                        'Expediente archivado en sede',
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.xs),

                  IconButton(
                    onPressed: () => _shareFoundCase(context, encontrado),
                    icon: FaIcon(
                      FontAwesomeIcons.shareNodes,
                      size: 14,
                      color: sem.foundEmerald,
                    ),
                    tooltip: 'Compartir reporte de caso resuelto',
                    style: IconButton.styleFrom(
                      backgroundColor: sem.foundEmerald.withValues(alpha: 0.12),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.badgeRadius,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          FaIcon(icon, size: 10, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton(bool isDark) {
    return FloatingActionButton.extended(
      onPressed: () {
        Provider.of<ManageFoundViewModel>(context, listen: false).refresh();
      },
      backgroundColor: AppColors.sidebarTop,
      foregroundColor: AppColors.goldLight,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.heroRadius,
        side: const BorderSide(color: AppColors.goldSoftBorder),
      ),
      icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 15),
      label: const Text(
        'Actualizar',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
    );
  }

  void _navigateToDetails(Desaparecido encontrado) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FoundDetailsScreen(encontrado: encontrado),
      ),
    );
  }

  Future<void> _shareFoundCase(
      BuildContext context, Desaparecido encontrado) async {
    final fullName =
        '${encontrado.nombres} ${encontrado.apellidos}'.trim();
    final dniText = (encontrado.dni != null && encontrado.dni!.isNotEmpty)
        ? '(DNI: ${encontrado.dni}) '
        : '';
    final message =
        '🟢 *PERSONA UBICADA - CASO RESUELTO*\n\n'
        'La Policía Nacional del Perú comunica con satisfacción que *$fullName* $dniText'
        'ha sido *UBICADO(A)* y se encuentra a buen recaudo con sus familiares.\n\n'
        'Agradecemos a la ciudadanía y a los medios de comunicación por su valiosa colaboración.';

    final String? notaUrl = (encontrado.imagenFichaUrl?.isNotEmpty == true)
        ? encontrado.imagenFichaUrl
        : (encontrado.fotoUrl?.isNotEmpty == true ? encontrado.fotoUrl : null);

    await ShareHelper.shareCase(
      context: context,
      message: message,
      subject: 'Persona Ubicada: $fullName',
      imageUrl: notaUrl,
    );
  }
}