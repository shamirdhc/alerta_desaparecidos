import 'package:alerta_desaparecidos/common/constants/peru_locations.dart';
import '../../../services/gps_location_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_found_view_model.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';
import 'package:alerta_desaparecidos/common/state_enum.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:alerta_desaparecidos/helpers/share_helper.dart';
import 'found_person_details_screen.dart';
import '../../../common/assets/app_assets.dart';
import 'full_screen_image_screen.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import 'package:alerta_desaparecidos/common/styles/app_tokens.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/scale_on_tap.dart';
import 'package:alerta_desaparecidos/common/localization/app_strings.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/app_cached_image.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/sintrap_textured_card.dart';

class ViewFoundScreen extends StatefulWidget {
  /// Permite pre-filtrar desde el mapa interactivo del Dashboard
  static final ValueNotifier<String?> externalDepartmentFilter =
      ValueNotifier<String?>(null);

  const ViewFoundScreen({super.key});

  @override
  State<ViewFoundScreen> createState() => _ViewFoundScreenState();
}

class _ViewFoundScreenState extends State<ViewFoundScreen>
    with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  Timer? _debounceTimer;
  bool _isSearching = false;
  String _lastSearchQuery = '';

  List<Map<String, dynamic>> _departamentosData = [];
  String? _selectedDepartamento;
  String? _selectedProvincia;
  String? _userDepartamento;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _initializeScreen();
    ViewFoundScreen.externalDepartmentFilter.addListener(_onExternalDepartmentFilter);
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
    _animationController.forward();
  }

  void _onExternalDepartmentFilter() {
    final ext = ViewFoundScreen.externalDepartmentFilter.value;
    if (ext == null || !mounted) return;
    ViewFoundScreen.externalDepartmentFilter.value = null;

    setState(() {
      if (ext == '__ALL__') {
        _selectedDepartamento = 'Todos los departamentos';
      } else {
        _selectedDepartamento = PeruLocations.canonicalDepartment(ext) ?? ext;
      }
      _selectedProvincia = null;
    });
    _fetchDataWithCurrentFilters();
  }

  Future<void> _initializeScreen() async {
    await _loadDepartamentos();
    if (mounted) {
      await _determineInitialDepartamento();
    }
  }

  Future<void> _determineInitialDepartamento() async {
    String? departamentoDelUsuario;

    try {
      // 1. SharedPreferences primero (inmediato)
      final prefs = await SharedPreferences.getInstance();
      departamentoDelUsuario = prefs.getString('user_departamento') ??
          prefs.getString('user_department') ??
          prefs.getString(GpsLocationService.keyUserDept);

      // 2. Fallback a GpsLocationService
      if (departamentoDelUsuario == null || departamentoDelUsuario.isEmpty) {
        final loc = await GpsLocationService.getSavedLocation();
        if (loc != null) {
          departamentoDelUsuario = loc.departamento;
        }
      }

      // 3. Fallback a Firestore
      final user = FirebaseAuth.instance.currentUser;
      final bool needsDeptFromFirestore = departamentoDelUsuario == null || departamentoDelUsuario.isEmpty;
      if (needsDeptFromFirestore && user != null) {
        final userDoc =
            await FirebaseFirestore.instance
                .collection('ciudadanos')
                .doc(user.uid)
                .get();

        if (userDoc.exists) {
          final userData = userDoc.data();
          departamentoDelUsuario = userData?['departamento'] as String?;
        }
      }
    } catch (e) {
      debugPrint('[USER] Error al obtener departamento: $e');
    }

    if (!mounted) return;

    final pendingExt = ViewFoundScreen.externalDepartmentFilter.value;
    if (pendingExt != null) {
      ViewFoundScreen.externalDepartmentFilter.value = null;
      departamentoDelUsuario = pendingExt == '__ALL__' ? null : pendingExt;
    }

    _userDepartamento = departamentoDelUsuario;

    if (departamentoDelUsuario != null && _departamentosData.isNotEmpty) {
      final departamentosReales =
          _departamentosData
              .where((d) => d['name'] != 'Todos los departamentos')
              .toList();

      final match = departamentosReales.firstWhere(
        (d) => GpsLocationService.matches(
          d['name']?.toString() ?? '',
          departamentoDelUsuario!,
        ),
        orElse: () => <String, dynamic>{},
      );

      if (match.isNotEmpty && match['name'] != null) {
        setState(() {
          _selectedDepartamento = match['name'] as String;
        });
      } else {
        setState(() {
          _selectedDepartamento = 'Todos los departamentos';
        });
      }
    } else {
      setState(() {
        _selectedDepartamento = 'Todos los departamentos';
      });
    }

    _fetchDataWithCurrentFilters();
  }

  @override
  void dispose() {
    ViewFoundScreen.externalDepartmentFilter.removeListener(_onExternalDepartmentFilter);
    _debounceTimer?.cancel();
    _animationController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      Provider.of<ViewFoundViewModel>(
        context,
        listen: false,
      ).loadMoreFoundPeople();
    }
  }

  void _fetchDataWithCurrentFilters() {
    final String? departamentoParaFiltrar =
        (_selectedDepartamento == null ||
         _selectedDepartamento == 'Todos los departamentos' ||
         _selectedDepartamento == 'TODOS LOS DEPARTAMENTOS' ||
         _selectedDepartamento == 'Todos')
            ? null
            : _selectedDepartamento;

    final String? searchQuery =
        _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim();

    final cleanProv = _selectedProvincia?.trim();
    final String? provinciaParaFiltrar =
        (cleanProv == null ||
         cleanProv.isEmpty ||
         cleanProv.toLowerCase() == 'todas' ||
         cleanProv.toLowerCase() == 'todas las provincias')
            ? null
            : cleanProv;

    Provider.of<ViewFoundViewModel>(context, listen: false).getFoundPeople(
      forceRefresh: true,
      searchQuery: searchQuery,
      departamento: departamentoParaFiltrar,
      provincia: provinciaParaFiltrar,
    );
  }

  void _onSearchChanged() {
    final currentQuery = _searchController.text.trim();
    _debounceTimer?.cancel();

    if (mounted) {
      setState(() {
        _isSearching = currentQuery.isNotEmpty;
      });
    }

    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted && _lastSearchQuery != currentQuery) {
        _lastSearchQuery = currentQuery;
        _fetchDataWithCurrentFilters();
      }
    });
  }

  void _clearSearch() {
    _searchController.clear();
    if (mounted) {
      setState(() {
        _isSearching = false;
        _lastSearchQuery = '';
      });
    }
    _fetchDataWithCurrentFilters();
  }

  Future<void> _loadDepartamentos() async {
    final List<Map<String, dynamic>> allDeptos = [
      {'name': 'Todos los departamentos'},
      ...PeruLocations.departamentos.map((dept) => {'name': dept}),
    ];
    if (mounted) {
      setState(() {
        _departamentosData = allDeptos;
      });
    }
  }

  void _onDepartamentoChanged(String? newValue) {
    setState(() {
      _selectedDepartamento = newValue;
      _selectedProvincia = null;
    });
    _fetchDataWithCurrentFilters();
  }

  void _showDepartmentPickerModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        String searchDept = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredDeptos =
                _departamentosData.where((d) {
                  final name = (d['name'] as String? ?? '').toLowerCase();
                  return name.contains(searchDept.toLowerCase());
                }).toList();

            final sem = context.semantic;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald.withValues(alpha: isDark ? 0.22 : 0.12),
                            borderRadius: AppRadii.buttonRadius,
                          ),
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: sem.foundEmerald,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Casos Resueltos por Región',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: sem.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: TextField(
                      style: TextStyle(
                        color: sem.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Buscar departamento...',
                        hintStyle: TextStyle(
                          color: sem.textMuted,
                          fontSize: 13.5,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 20,
                          color: sem.textMuted,
                        ),
                        filled: true,
                        fillColor: sem.inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.inputRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadii.inputRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          searchDept = val;
                        });
                      },
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: sem.borderHairline,
                  ),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filteredDeptos.length,
                      separatorBuilder:
                          (_, __) => Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.grey.shade200,
                          ),
                      itemBuilder: (context, idx) {
                        final item = filteredDeptos[idx];
                        final name = item['name'] as String? ?? '';
                        final isSelected = _selectedDepartamento == name;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: Icon(
                            name == 'Todos los departamentos'
                                ? Icons.public
                                : Icons.place_rounded,
                            color:
                                isSelected
                                    ? sem.foundEmerald
                                    : sem.textMuted,
                          ),
                          title: Text(
                            name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                              color:
                                  isSelected
                                      ? sem.foundEmerald
                                      : sem.textPrimary,
                            ),
                          ),
                          trailing:
                              isSelected
                                  ? Icon(
                                    Icons.check_circle_rounded,
                                    color: sem.foundEmerald,
                                  )
                                  : null,
                          onTap: () {
                            Navigator.pop(context);
                            _onDepartamentoChanged(name);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _shareFoundPerson(Desaparecido d) async {
    final fullName = '${d.nombres} ${d.apellidos}'.trim();
    final location = '${d.distrito ?? ''}, ${d.departamento ?? ''}'.trim();
    final message =
        '💚 *¡GRAN NOTICIA! PERSONA LOCALIZADA Y A SALVO* 💚\n\n'
        '• Nombre: $fullName\n'
        '• Región: $location\n\n'
        'Gracias al apoyo solidario de la comunidad, el caso ha sido resuelto favorablemente.\n\n'
        '¡Celebramos cada reencuentro familiar!';

    await ShareHelper.shareCase(
      context: context,
      message: message,
      subject: 'Persona Localizada: $fullName',
    );
  }

  int? _calculateAge(DateTime? birthDate) {
    if (birthDate == null) return null;
    final now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final sem = context.semantic;
    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              _buildTopCelebrationHeader(isDark, strings),
              _buildDockedControlPanel(isDark, strings),
              Expanded(
                child: Consumer<ViewFoundViewModel>(
                  builder: (context, vm, child) {
                    if (vm.state == RequestState.Loading &&
                        vm.desaparecidos.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                sem.foundEmerald,
                              ),
                              strokeWidth: 3.0,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Cargando casos resueltos...',
                              style: TextStyle(
                                color: sem.textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    if (vm.state == RequestState.Error) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.all(20.0),
                          padding: const EdgeInsets.all(20.0),
                          decoration: BoxDecoration(
                            color: sem.surfaceCard,
                            borderRadius: AppRadii.cardRadius,
                            border: Border.all(color: sem.borderHairline),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: sem.emergencyCrimson,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Error al cargar: ${vm.message}',
                                style: TextStyle(
                                  color: sem.textSecondary,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _fetchDataWithCurrentFilters,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Reintentar'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: sem.foundEmerald,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (vm.desaparecidos.isEmpty &&
                        vm.state != RequestState.Loading) {
                      return AppAssets.emptyStateView(
                        title: strings.noFoundPersonsFound,
                        subtitle: _searchController.text.isNotEmpty
                            ? (strings.isQuechua
                                ? 'Manam kaywan kuskachasqa kanchu: "${_searchController.text}".'
                                : 'No hay registros coincidentes con "${_searchController.text}".')
                            : strings.noActiveCasesFilter,
                        illustrationPath: AppAssets.illustrationCasoResuelto,
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isDesktop = constraints.maxWidth > 700;
                        if (isDesktop) {
                          return Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1400),
                              child: GridView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 440,
                                  mainAxisExtent: 510,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                ),
                                itemCount:
                                    vm.desaparecidos.length + (vm.isLoadingMore ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == vm.desaparecidos.length) {
                                    return Center(
                                      child: CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          sem.foundEmerald,
                                        ),
                                        strokeWidth: 2.5,
                                      ),
                                    );
                                  }

                                  final desaparecido = vm.desaparecidos[index];
                                  return _buildJoyfulFoundPersonCard(
                                    desaparecido,
                                    index + 1,
                                    vm.desaparecidos.length,
                                    isGrid: true,
                                  );
                                },
                              ),
                            ),
                          );
                        }

                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 600),
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
                              itemCount:
                                  vm.desaparecidos.length + (vm.isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == vm.desaparecidos.length) {
                                  return Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          sem.foundEmerald,
                                        ),
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  );
                                }

                                final desaparecido = vm.desaparecidos[index];
                                return _buildJoyfulFoundPersonCard(
                                  desaparecido,
                                  index + 1,
                                  vm.desaparecidos.length,
                                  isGrid: false,
                                );
                              },
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 🟢 1. HEADER TRIUNFAL ADORNADO (Celebración y alivio)
  Widget _buildTopCelebrationHeader(bool isDark, AppStrings strings) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.sidebarTop,
                  AppColors.successColor,
                ],
              ),
              borderRadius: AppRadii.heroRadius,
              border: Border.all(
                color: AppColors.goldSoftBorder,
                width: AppBorders.hairline,
              ),
              boxShadow: AppShadows.hero(isDark: isDark),
            ),
            child: ClipRRect(
              borderRadius: AppRadii.heroRadius,
              child: Stack(
                children: [
                  Positioned(
                    right: -15,
                    top: -15,
                    child: Opacity(
                      opacity: 0.12,
                      child: Image.asset(
                        AppAssets.badgeLocalizadoExito,
                        width: 140,
                        height: 140,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.successColor,
                                borderRadius: AppRadii.pillRadius,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified_rounded, color: Colors.white, size: 12),
                                  SizedBox(width: 4),
                                  Text(
                                    'PERSONAS UBICADAS',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.35),
                                borderRadius: AppRadii.badgeRadius,
                                border: Border.all(color: AppColors.goldSoftBorder, width: 0.8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.volunteer_activism_rounded, color: AppColors.goldLight, size: 11),
                                  SizedBox(width: 4),
                                  Text(
                                    'Esperanza & Alivio',
                                    style: TextStyle(
                                      color: AppColors.goldLight,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.sidebarTop,
                                border: Border.all(color: AppColors.accentColor, width: 1.5),
                              ),
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.sidebarTop,
                                ),
                                padding: const EdgeInsets.all(4),
                                child: Image.asset(AppAssets.badgeLocalizadoExito, fit: BoxFit.contain),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.isQuechua ? 'TARISQA HINASPA ALLINLLA RUNAKUNA' : '¡PERSONAS LOCALIZADAS!',
                                    style: const TextStyle(
                                      fontFamily: AppTheme.displayFontFamily,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18.0,
                                      color: Colors.white,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    strings.isQuechua
                                        ? 'Ayllunkuwan kuska kashanku • Kusisqa willakuy'
                                        : 'Celebrando familias reunidas y esperanza cumplida',
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      color: Colors.white.withValues(alpha: 0.88),
                                      height: 1.25,
                                    ),
                                  ),
                                ],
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
          ),
        ),
      ),
    );
  }

  // 🎛️ 2. PANEL DE CONTROL FIJO (DOCK SUPERIOR)
  Widget _buildDockedControlPanel(bool isDark, AppStrings strings) {
    final sem = context.semantic;
    return Container(
      width: double.infinity,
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
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: sem.inputFill,
                borderRadius: AppRadii.inputRadius,
                border: Border.all(
                  color: sem.inputBorder,
                  width: AppBorders.hairline,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: _isSearching ? sem.foundEmerald : sem.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      inputFormatters: [UpperCaseTextFormatter()],
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: sem.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: strings.searchHint,
                        hintStyle: TextStyle(
                          color: sem.textMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      color: sem.textMuted,
                      onPressed: _clearSearch,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: _showDepartmentPickerModal,
                    borderRadius: AppRadii.buttonRadius,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: AppRadii.buttonRadius,
                        border: Border.all(
                          color: sem.foundEmerald.withValues(alpha: 0.35),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 14,
                            color: sem.foundEmerald,
                          ),
                          const SizedBox(width: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 85),
                            child: Text(
                              _selectedDepartamento == null ||
                                      _selectedDepartamento == 'Todos los departamentos'
                                  ? strings.allOption
                                  : _selectedDepartamento!.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: sem.foundEmerald,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 16,
                            color: sem.foundEmerald,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_userDepartamento != null && _userDepartamento!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Row(
                children: [
                  ScaleOnTap(
                    onTap: () {
                      _onDepartamentoChanged(
                        _selectedDepartamento?.toUpperCase() ==
                                _userDepartamento!.toUpperCase()
                            ? 'Todos los departamentos'
                            : _userDepartamento,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: _selectedDepartamento?.toUpperCase() ==
                                _userDepartamento!.toUpperCase()
                            ? sem.foundEmerald.withValues(alpha: isDark ? 0.24 : 0.14)
                            : sem.surfaceSubtle,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: _selectedDepartamento?.toUpperCase() ==
                                  _userDepartamento!.toUpperCase()
                              ? sem.foundEmerald
                              : sem.borderHairline,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.place_rounded,
                            size: 13,
                            color: _selectedDepartamento?.toUpperCase() ==
                                    _userDepartamento!.toUpperCase()
                                ? sem.foundEmerald
                                : sem.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            strings.myRegionLabel(_userDepartamento!.toUpperCase()),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: _selectedDepartamento?.toUpperCase() ==
                                      _userDepartamento!.toUpperCase()
                                  ? sem.foundEmerald
                                  : sem.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Consumer<ViewFoundViewModel>(
            builder: (context, vm, _) {
              final count = vm.totalCount > 0 ? vm.totalCount : vm.desaparecidos.length;
              final deptLabel = (_selectedDepartamento == null || _selectedDepartamento == 'Todos los departamentos')
                  ? (strings.isQuechua ? 'Perú suyuntinpi' : 'en todo el país')
                  : (strings.isQuechua ? '${_selectedDepartamento!.toUpperCase()} suyupi' : 'en ${_selectedDepartamento!.toUpperCase()}');
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(
                          color: sem.foundEmerald.withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle, size: 13, color: sem.foundEmerald),
                          const SizedBox(width: 5),
                          Text(
                            strings.isQuechua ? '$count tarisqa runakuna ($deptLabel)' : '$count personas ubicadas $deptLabel',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sem.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: sem.foundEmerald,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Ficha Resuelta',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: sem.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3.5),
            color: sem.foundEmerald.withValues(alpha: isDark ? 0.14 : 0.08),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.arrow_downward_rounded,
                  size: 11,
                  color: sem.foundEmerald,
                ),
                const SizedBox(width: 5),
                Text(
                  '${strings.fixedFilterPanel} • ${strings.swipeDownToSeeFound}',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: sem.foundEmerald,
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

  // 💚 TARJETA CELEBRATORIA DE PERSONA LOCALIZADA (ALEGRÍA Y ALIVIO)
  Widget _buildJoyfulFoundPersonCard(
    Desaparecido desaparecido,
    int currentIndex,
    int totalCount, {
    bool isGrid = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final int? edad = _calculateAge(desaparecido.fechaNacimiento);
    final String fullName =
        '${desaparecido.nombres} ${desaparecido.apellidos}'.trim().toUpperCase();
    final String location =
        '${desaparecido.distrito ?? ''}, ${desaparecido.departamento ?? ''}'
            .replaceAll(RegExp(r'^,\s*|,\s*$'), '')
            .toUpperCase();

    final sem = context.semantic;
    return SintrapTexturedCard(
      margin: isGrid ? EdgeInsets.zero : const EdgeInsets.only(bottom: 16),
      showCrownStripe: false,
      borderColor: sem.foundEmerald.withValues(alpha: 0.35),
      borderWidth: AppBorders.hairline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  AppColors.sidebarTop,
                  AppColors.successColor,
                ],
              ),
              border: Border(
                bottom: BorderSide(
                  color: AppColors.goldAmber.withValues(alpha: 0.7),
                  width: 1.8,
                ),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.goldLight,
                  size: 15,
                ),
                const SizedBox(width: 7),
                Text(
                  strings.isQuechua ? '¡ALLINLLAM TARISQA KASHAN!' : '¡LOCALIZADO(A) SANO Y SALVO!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                if (desaparecido.fechaEncontrado != null)
                  Text(
                    '${desaparecido.fechaEncontrado!.day}/${desaparecido.fechaEncontrado!.month}/${desaparecido.fechaEncontrado!.year}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),

          // 2. Foto con insignia de caso cerrado favorablemente
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => FoundPersonDetailsScreen(
                        desaparecido: desaparecido,
                      ),
                ),
              );
            },
            child: Stack(
              children: [
                Container(
                  height: 200,
                  width: double.infinity,
                  color: sem.surfaceSubtle,
                  child: AppCachedImage(
                    imageUrl: desaparecido.fotoUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 600,
                    memCacheHeight: 450,
                    errorWidget: Center(
                      child: Icon(
                        Icons.person,
                        size: 60,
                        color: sem.foundEmerald,
                      ),
                    ),
                  ),
                ),

                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 50,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.5),
                        ],
                      ),
                    ),
                  ),
                ),

                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.sidebarTop.withValues(alpha: 0.88),
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: AppColors.goldLight,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.favorite,
                          color: AppColors.goldLight,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.badgeASalvo,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Botón de ampliar foto
                Positioned(
                  top: 10,
                  right: 10,
                  child: InkWell(
                    onTap: () {
                      if (desaparecido.fotoUrl != null &&
                          desaparecido.fotoUrl!.isNotEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (context) => FullScreenImageScreen(
                                  imageUrl: desaparecido.fotoUrl!,
                                  heroTag: 'found_${desaparecido.id}',
                                ),
                          ),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.fullscreen_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),

                // Contador de índice
                Positioned(
                  bottom: 8,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      strings.caseIndexCounter(currentIndex, totalCount),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Contenido de la persona (Estructura Clara: Título con indicación, Datos en bloque Expediente, Botones de Acción táctiles)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Nombre completo con affordance de pulsar
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => FoundPersonDetailsScreen(
                          desaparecido: desaparecido,
                        ),
                      ),
                    );
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          fullName,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: sem.textPrimary,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: sem.foundEmerald.withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: AppRadii.badgeRadius,
                          border: Border.all(
                            color: sem.foundEmerald.withValues(alpha: 0.35),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              strings.viewFile,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: sem.foundEmerald,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 9,
                              color: sem.foundEmerald,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(
                      color: sem.borderHairline,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            size: 12,
                            color: sem.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'EXPEDIENTE DE LOCALIZACIÓN',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: sem.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (edad != null)
                            _buildSuccessChip(
                              icon: Icons.cake_rounded,
                              text: '$edad ${strings.ageYears.toUpperCase()}',
                              isDark: isDark,
                            ),
                          if (desaparecido.sexo != null &&
                              desaparecido.sexo!.isNotEmpty)
                            _buildSuccessChip(
                              icon: Icons.person_outline_rounded,
                              text: desaparecido.sexo!.toUpperCase(),
                              isDark: isDark,
                            ),
                          if (location.isNotEmpty)
                            _buildSuccessChip(
                              icon: Icons.place_rounded,
                              text: location,
                              isDark: isDark,
                            ),
                        ],
                      ),
                      if (desaparecido.encontradoDetalles != null &&
                          desaparecido.encontradoDetalles!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald.withValues(alpha: isDark ? 0.16 : 0.08),
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(
                              color: sem.foundEmerald.withValues(alpha: 0.3),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.celebration_rounded,
                                size: 14,
                                color: sem.foundEmerald,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  desaparecido.encontradoDetalles!,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: sem.foundEmerald,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: ScaleOnTap(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FoundPersonDetailsScreen(
                                desaparecido: desaparecido,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald,
                            borderRadius: AppRadii.buttonRadius,
                            boxShadow: AppShadows.card(isDark: isDark),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.assignment_turned_in_rounded, size: 16, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                strings.viewFullFile,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    ScaleOnTap(
                      onTap: () => _shareFoundPerson(desaparecido),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: sem.surfaceCard,
                          borderRadius: AppRadii.buttonRadius,
                          border: Border.all(
                            color: sem.foundEmerald.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.share_rounded,
                              size: 15,
                              color: sem.foundEmerald,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              strings.share,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: sem.foundEmerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
}

  Widget _buildSuccessChip({
    required IconData icon,
    required String text,
    bool isDark = false,
  }) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: sem.foundEmerald.withValues(alpha: isDark ? 0.20 : 0.10),
        borderRadius: AppRadii.badgeRadius,
        border: Border.all(
          color: sem.foundEmerald.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: sem.foundEmerald,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: sem.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
