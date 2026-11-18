import '../../../services/gps_location_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_missing_view_model.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';
import 'package:alerta_desaparecidos/common/state_enum.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:alerta_desaparecidos/helpers/share_helper.dart';
import 'missing_person_details_screen.dart';
import '../../../common/assets/app_assets.dart';
import 'full_screen_image_screen.dart';
import 'package:alerta_desaparecidos/common/constants/peru_locations.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import 'package:alerta_desaparecidos/common/localization/app_strings.dart';
import 'package:alerta_desaparecidos/presentation/common/widgets/branded_loading_dialog.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/app_cached_image.dart';


enum MissingQuickFilter {
  todos,
  menores,      // Menores de Edad (Notas de Alerta)
  mujeres,      // Mujeres (Notas de Alerta)
  hombres,      // Hombres (Notas de Alerta)
  recientes48h, // Últimas 48 Horas (Fase Crítica)
  miProvincia,
  miDepartamento,
}

class ViewMissingScreen extends StatefulWidget {
  final MissingQuickFilter initialFilter;
  const ViewMissingScreen({
    super.key,
    this.initialFilter = MissingQuickFilter.todos,
  });

  @override
  State<ViewMissingScreen> createState() => _ViewMissingScreenState();
}

class _ViewMissingScreenState extends State<ViewMissingScreen>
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
  String? _userProvincia;
  final String _fixedStatus = 'DESAPARECIDOS';

  late MissingQuickFilter _currentQuickFilter;

  // Variables de memoización para filtrado O(1) de alto rendimiento
  List<Desaparecido>? _cachedFilteredList;
  List<Desaparecido>? _lastRawList;
  String? _lastSelectedDepartamento;
  String? _lastSelectedProvincia;
  MissingQuickFilter? _lastQuickFilter;
  String? _lastUserProvincia;
  String _lastSearchText = '';

  @override
  void initState() {
    super.initState();
    _currentQuickFilter = widget.initialFilter;
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _initializeScreen();
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
    _animationController.forward();
  }

  Future<void> _initializeScreen() async {
    await _loadDepartamentos();
    if (mounted) {
      await _determineInitialDepartamento();
    }
  }

  Future<void> _determineInitialDepartamento() async {
    String? departamentoDelUsuario;
    String? provinciaDelUsuario;

    try {
      // 1. SharedPreferences primero (inmediato, sin esperar red)
      final prefs = await SharedPreferences.getInstance();
      departamentoDelUsuario = prefs.getString('user_departamento') ??
          prefs.getString('user_department') ??
          prefs.getString(GpsLocationService.keyUserDept);
      provinciaDelUsuario = prefs.getString('user_provincia') ??
          prefs.getString(GpsLocationService.keyUserProv);

      // 2. Si el departamento está vacío pero tenemos provincia, deducir departamento de PeruLocations
      if ((departamentoDelUsuario == null || departamentoDelUsuario.trim().isEmpty) &&
          provinciaDelUsuario != null &&
          provinciaDelUsuario.trim().isNotEmpty) {
        final provClean = provinciaDelUsuario.toUpperCase().trim();
        for (final entry in PeruLocations.departamentosYProvincias.entries) {
          if (entry.value.any((p) => p.toUpperCase().trim() == provClean)) {
            departamentoDelUsuario = entry.key;
            break;
          }
        }
      }

      // 3. Fallback a GpsLocationService
      if (departamentoDelUsuario == null || departamentoDelUsuario.trim().isEmpty) {
        final loc = await GpsLocationService.getSavedLocation();
        if (loc != null) {
          departamentoDelUsuario = loc.departamento;
          provinciaDelUsuario ??= loc.provincia;
        }
      }

      // 4. Fallback a Firestore si sigue vacío
      final user = FirebaseAuth.instance.currentUser;
      final bool needsDeptFromFirestore = departamentoDelUsuario == null || departamentoDelUsuario.trim().isEmpty;
      if (needsDeptFromFirestore && user != null) {
        var userDoc = await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(user.uid)
            .get();

        if (!userDoc.exists || userDoc.data() == null) {
          userDoc = await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(user.uid)
              .get();
        }

        if (userDoc.exists && userDoc.data() != null) {
          final userData = userDoc.data()!;
          if (userData['departamento'] != null) {
            departamentoDelUsuario = userData['departamento'] as String?;
          }
          if (userData['provincia'] != null) {
            provinciaDelUsuario ??= userData['provincia'] as String?;
          }
        }
      }

      // 5. Segunda deducción por provincia si vino de Firestore
      if ((departamentoDelUsuario == null || departamentoDelUsuario.trim().isEmpty) &&
          provinciaDelUsuario != null &&
          provinciaDelUsuario.trim().isNotEmpty) {
        final provClean = provinciaDelUsuario.toUpperCase().trim();
        for (final entry in PeruLocations.departamentosYProvincias.entries) {
          if (entry.value.any((p) => p.toUpperCase().trim() == provClean)) {
            departamentoDelUsuario = entry.key;
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('[USER] Error al obtener departamento y provincia: $e');
    }

    if (!mounted) return;

    _userProvincia = provinciaDelUsuario;
    bool departamentoFueEstablecido = false;

    // Normalizar y fijar el departamento del usuario como seleccionado por defecto
    if (departamentoDelUsuario != null && departamentoDelUsuario.trim().isNotEmpty) {
      final canon = PeruLocations.canonicalDepartment(departamentoDelUsuario);
      String canonDept = canon ?? departamentoDelUsuario.trim().toUpperCase();

      setState(() {
        _selectedDepartamento = canonDept;
        _selectedProvincia = null; // "Todas las provincias" por defecto al inicio
        _currentQuickFilter = widget.initialFilter;
        _cachedFilteredList = null;
      });
      departamentoFueEstablecido = true;
    }

    if (!departamentoFueEstablecido) {
      setState(() {
        _selectedDepartamento = 'Todos los departamentos';
        _selectedProvincia = null;
        _currentQuickFilter = widget.initialFilter;
        _cachedFilteredList = null;
      });
    }

    _fetchDataWithCurrentFilters();
  }

  @override
  void dispose() {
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
      Provider.of<ViewMissingViewModel>(
        context,
        listen: false,
      ).loadMoreMissingPeople();
    }
  }

  void _fetchDataWithCurrentFilters() {
    final cleanDept = _selectedDepartamento?.trim();
    final String? departamentoParaFiltrar =
        (cleanDept == null ||
         cleanDept.isEmpty ||
         cleanDept.toLowerCase() == 'todos' ||
         cleanDept.toLowerCase() == 'todos los departamentos')
            ? null
            : cleanDept;

    final cleanProv = _selectedProvincia?.trim();
    final String? provinciaParaFiltrar =
        (cleanProv == null ||
         cleanProv.isEmpty ||
         cleanProv.toLowerCase() == 'todas' ||
         cleanProv.toLowerCase() == 'todas las provincias')
            ? (_currentQuickFilter == MissingQuickFilter.miProvincia ? _userProvincia : null)
            : cleanProv;

    final String? searchQuery =
        _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim();

    Provider.of<ViewMissingViewModel>(context, listen: false).getMissingPeople(
      forceRefresh: true,
      searchQuery: searchQuery,
      departamento: departamentoParaFiltrar,
      provincia: provinciaParaFiltrar,
      status: _fixedStatus == 'DESAPARECIDOS' ? 'activo' : 'encontrado',
    );
  }

  void _onSearchChanged() {
    final currentQuery = _searchController.text.trim();
    _debounceTimer?.cancel();

    if (mounted) {
      setState(() {
        _isSearching = currentQuery.isNotEmpty;
        _cachedFilteredList = null; // Filtrado instantáneo en vivo
      });
    }

    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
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
        _cachedFilteredList = null;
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
      _selectedProvincia = null; // Al cambiar departamento, siempre selecciona "Todas las provincias"
      _currentQuickFilter = MissingQuickFilter.todos;
      _cachedFilteredList = null;
    });
    _fetchDataWithCurrentFilters();
  }

  void _showDepartmentPickerModal() {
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

            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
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
                            color: AppColors.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.map_rounded,
                            color: AppColors.primaryColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Seleccionar Departamento',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.policeNavy,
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
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Buscar departamento...',
                        hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : Colors.grey.shade400,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 20,
                          color: isDark ? Colors.white54 : Colors.grey.shade600,
                        ),
                        filled: true,
                        fillColor: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          searchDept = val;
                        });
                      },
                    ),
                  ),
                  Divider(height: 1, color: isDark ? Colors.white12 : Colors.grey.shade200),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filteredDeptos.length,
                      separatorBuilder:
                          (_, __) => Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: isDark ? Colors.white12 : Colors.grey.shade200,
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
                                : Icons.location_on_outlined,
                            color:
                                isSelected
                                    ? (isDark ? AppColors.accentColor : AppColors.primaryColor)
                                    : (isDark ? Colors.white60 : Colors.grey.shade600),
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
                                      ? (isDark ? AppColors.accentColor : AppColors.primaryColor)
                                      : (isDark ? Colors.white : Colors.grey.shade800),
                            ),
                          ),
                          trailing:
                              isSelected
                                  ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primaryColor,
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

  Future<void> _callEmergencyLine() async {
    final uri = Uri.parse('tel:114');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Línea 114 disponible 24/7')),
        );
      }
    }
  }

  Future<void> _shareMissingPerson(Desaparecido d) async {
    final fullName = '${d.nombres} ${d.apellidos}'.trim();
    final location = '${d.distrito ?? ''}, ${d.departamento ?? ''}'.trim();
    final message =
        '🚨 *ALERTA DE BÚSQUEDA - PERSONA DESAPARECIDA* 🚨\n\n'
        '• Nombre: $fullName\n'
        '• Lugar: $location\n'
        '• Fecha: ${d.fechaDesaparicion != null ? '${d.fechaDesaparicion!.day}/${d.fechaDesaparicion!.month}/${d.fechaDesaparicion!.year}' : 'Reciente'}\n\n'
        'Si tienes alguna pista o información sobre su paradero, comunícate de inmediato a la *Línea Gratuita 114* o a través de la plataforma Alerta Desaparecidos Perú.\n\n'
        '¡Tu ayuda puede salvar una vida!';

    final bool isRealFicha = d.imagenFichaUrl?.isNotEmpty == true &&
        !d.imagenFichaUrl!.contains('/archivos/sistema_denuncias/imagenes/') &&
        !d.imagenFichaUrl!.contains('/archivos/fotos_desaparecidos/');
    final String? notaAlertaUrl = isRealFicha
        ? d.imagenFichaUrl
        : (d.fotoUrl?.isNotEmpty == true ? d.fotoUrl : null);

    await ShareHelper.shareCase(
      context: context,
      message: message,
      subject: 'Alerta de Búsqueda: $fullName',
      imageUrl: notaAlertaUrl,
    );
  }

  String _calculateElapsedDays(DateTime? date) {
    if (date == null) return 'Fecha no especificada';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(date.year, date.month, date.day);
    final difference = today.difference(targetDate).inDays;

    if (difference <= 0) {
      return 'Desapareció hoy';
    } else if (difference == 1) {
      return 'Desapareció hace 1 día';
    } else {
      return 'Desapareció hace $difference días';
    }
  }

  int? _calculateAge(DateTime? birthDate) {
    if (birthDate == null) return null;
    final now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return (age > 0 && age <= 120) ? age : null;
  }

  /// Calcula y memoriza el ordenamiento y filtrado de desaparecidos.
  /// Si la lista original y los filtros no han cambiado, retorna la lista en caché en O(1)
  /// eliminando el consumo de CPU durante el scroll y las animaciones.
  List<Desaparecido> _computeFilteredList(List<Desaparecido> rawList) {
    final currentSearch = _searchController.text.trim();
    if (_cachedFilteredList != null &&
        identical(rawList, _lastRawList) &&
        _selectedDepartamento == _lastSelectedDepartamento &&
        _selectedProvincia == _lastSelectedProvincia &&
        _currentQuickFilter == _lastQuickFilter &&
        _userProvincia == _lastUserProvincia &&
        currentSearch == _lastSearchText) {
      return _cachedFilteredList!;
    }

    _lastRawList = rawList;
    _lastSelectedDepartamento = _selectedDepartamento;
    _lastSelectedProvincia = _selectedProvincia;
    _lastQuickFilter = _currentQuickFilter;
    _lastUserProvincia = _userProvincia;
    _lastSearchText = currentSearch;

    List<Desaparecido> listToDisplay = List.from(rawList);

    // ⚡ 0. FILTRADO INMEDIATO POR BÚSQUEDA (Nombres, apellidos o partes de los nombres/apellidos)
    if (currentSearch.isNotEmpty) {
      final queryTokens = PeruLocations.normalize(currentSearch)
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();

      listToDisplay = listToDisplay.where((d) {
        final candidate = PeruLocations.normalize(
          '${d.nombres} ${d.apellidos}',
        ).toLowerCase();
        return queryTokens.every((token) => candidate.contains(token));
      }).toList();
    }

    // 🏛️ 1. FILTRADO ESTRICTO POR DEPARTAMENTO
    if (_selectedDepartamento != null &&
        _selectedDepartamento!.isNotEmpty &&
        _selectedDepartamento != 'Todos los departamentos' &&
        _selectedDepartamento != 'Todos') {
      listToDisplay = listToDisplay.where((d) {
        return PeruLocations.matchesDepartment(
          caseDept: d.departamento,
          targetDept: _selectedDepartamento!,
          caseProv: d.provincia,
          caseDist: d.distrito,
        );
      }).toList();
    }

    // 🏙️ 2. FILTRADO POR PROVINCIA ESPECÍFICA SELECCIONADA
    if (_selectedProvincia != null &&
        _selectedProvincia!.isNotEmpty &&
        _selectedProvincia != 'Todas las provincias' &&
        _selectedProvincia != 'Todas') {
      listToDisplay = listToDisplay.where((d) {
        return PeruLocations.matchesProvince(
          caseProv: d.provincia,
          caseDist: d.distrito,
          caseDetalles: d.detallesAdicionales,
          targetProv: _selectedProvincia!,
        );
      }).toList();
    }

    // ⚡ 3. FILTROS RÁPIDOS
    if (_currentQuickFilter == MissingQuickFilter.miProvincia &&
        _userProvincia != null &&
        _userProvincia!.isNotEmpty) {
      listToDisplay = listToDisplay.where((d) {
        return PeruLocations.matchesProvince(
          caseProv: d.provincia,
          caseDist: d.distrito,
          caseDetalles: d.detallesAdicionales,
          targetProv: _userProvincia!,
        );
      }).toList();
    } else if (_currentQuickFilter == MissingQuickFilter.menores) {
      listToDisplay = listToDisplay.where((d) {
        final age = d.edadCalculada ?? _calculateAge(d.fechaNacimiento);
        return age != null && age > 0 && age < 18;
      }).toList();
    } else if (_currentQuickFilter == MissingQuickFilter.mujeres) {
      listToDisplay = listToDisplay.where((d) {
        final s = (d.sexo ?? '').trim().toLowerCase();
        return s == 'femenino' || s == 'f' || s == 'mujer';
      }).toList();
    } else if (_currentQuickFilter == MissingQuickFilter.hombres) {
      listToDisplay = listToDisplay.where((d) {
        final s = (d.sexo ?? '').trim().toLowerCase();
        return s == 'masculino' || s == 'm' || s == 'hombre';
      }).toList();
    } else if (_currentQuickFilter == MissingQuickFilter.recientes48h) {
      final now = DateTime.now();
      listToDisplay = listToDisplay.where((d) {
        if (d.fechaDesaparicion == null) return false;
        return now.difference(d.fechaDesaparicion!).inHours <= 48;
      }).toList();
    }

    // 🛡️ 4. DEDUPLICACIÓN DEFENSIVA GARANTIZADA (CERO DUPLICADOS EN PANTALLA)
    final Set<String> seenIds = <String>{};
    final Set<String> seenDnis = <String>{};
    final Set<String> seenKeys = <String>{};
    final List<Desaparecido> deduplicated = [];

    for (final d in listToDisplay) {
      final id = d.id?.trim();
      final dni = d.dni?.trim();
      final normName = PeruLocations.normalize('${d.nombres} ${d.apellidos}');
      final normDept = PeruLocations.normalize(d.departamento ?? '');
      final key = '$normName|$normDept';

      if (id != null && id.isNotEmpty && !seenIds.add(id)) continue;
      if (dni != null && dni.isNotEmpty && dni.length >= 8 && !seenDnis.add(dni)) continue;
      if (normName.isNotEmpty && !seenKeys.add(key)) continue;

      deduplicated.add(d);
    }
    listToDisplay = deduplicated;

    // 🚨 5. PRIORIDAD ABSOLUTA: Casos más recientes siempre al inicio (orden cronológico descendente)
    listToDisplay.sort((a, b) {
      final dateA = a.fechaDesaparicion ?? DateTime(2000);
      final dateB = b.fechaDesaparicion ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });

    _cachedFilteredList = listToDisplay;
    return listToDisplay;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final bgColor = isDark ? const Color(0xFF090D16) : AppColors.backgroundColor;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              // 🔴 HEADER DE EMERGENCIA POLICIAL CON BOTÓN 114
              _buildTopEmergencyHeader(strings),

              // 🎛️ PANEL DE CONTROL FIJO Y FILTROS DOCK (DIFERENCIADO DEL ÁREA DESPLAZABLE)
              _buildDockedControlPanel(isDark, strings),

              // 📋 LISTA DE TARJETAS DE PERSONAS DESAPARECIDAS (ALTO IMPACTO)
              Expanded(
                child: Consumer<ViewMissingViewModel>(
                  builder: (context, vm, child) {
                    if (vm.state == RequestState.Loading &&
                        vm.desaparecidos.isEmpty) {
                      return const Center(
                        child: BrandedLoadingWidget(
                          message: 'Consultando base de datos de alertas...',
                          submessage: 'Sincronizando alertas oficiales en tiempo real',
                          size: 64,
                        ),
                      );
                    }

                    if (vm.state == RequestState.Error) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.all(20.0),
                          padding: const EdgeInsets.all(20.0),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(16.0),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: Colors.red.shade700,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Error al cargar: ${vm.message}',
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _fetchDataWithCurrentFilters,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Reintentar'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.shade600,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    // Aplicar filtro rápido y de provincia con caché O(1) memoizada
                    final List<Desaparecido> listToDisplay = _computeFilteredList(vm.desaparecidos);
                    if (listToDisplay.length < 8 &&
                        vm.hasMoreData &&
                        !vm.isLoadingMore &&
                        vm.state == RequestState.Loaded) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) vm.loadMoreMissingPeople();
                      });
                    }

                    if (listToDisplay.isEmpty &&
                        vm.state != RequestState.Loading) {
                      return AppAssets.emptyStateView(
                        title: strings.noActiveCasesFound,
                        subtitle: _searchController.text.isNotEmpty
                            ? (strings.isQuechua
                                ? 'Manam kaywan kuskachasqa kanchu: "${_searchController.text}".'
                                : 'No hay registros coincidentes con "${_searchController.text}". Intenta con otro término o limpia los filtros.')
                            : strings.noActiveCasesFilter,
                        illustrationPath: AppAssets.illustrationSinResultados,
                        actionLabel: _searchController.text.isNotEmpty ? 'Limpiar Búsqueda' : null,
                        onAction: _searchController.text.isNotEmpty ? _clearSearch : null,
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isDesktop = constraints.maxWidth > 700;
                        if (isDesktop) {
                          return Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1200),
                              child: GridView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 540,
                                  mainAxisExtent: 440,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                ),
                                itemCount:
                                    listToDisplay.length + (vm.isLoadingMore ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == listToDisplay.length) {
                                    return Center(
                                      child: CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.red.shade600,
                                        ),
                                        strokeWidth: 2.5,
                                      ),
                                    );
                                  }

                                  final desaparecido = listToDisplay[index];
                                  return _buildUrgentMissingPersonCard(
                                    desaparecido,
                                    index + 1,
                                    listToDisplay.length,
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
                                  listToDisplay.length + (vm.isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == listToDisplay.length) {
                                  return Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.red.shade600,
                                        ),
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  );
                                }

                                final desaparecido = listToDisplay[index];
                                return _buildUrgentMissingPersonCard(
                                  desaparecido,
                                  index + 1,
                                  listToDisplay.length,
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

  /// 🔴 Header Táctico y Ultra-Compacto: Red Nacional de Búsqueda PNP
  Widget _buildTopEmergencyHeader(AppStrings strings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [
                        Color(0xFF0F172A),
                        Color(0xFF1E293B),
                        Color(0xFF1E3A8A),
                      ]
                    : const [
                        Color(0xFF0F2027),
                        Color(0xFF1E3A8A),
                        Color(0xFF1E40AF),
                      ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.15 : 0.20),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFFDE68A)],
                    ),
                  ),
                  child: const Icon(
                    Icons.radar_rounded,
                    color: Color(0xFF0F172A),
                    size: 13,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          strings.isQuechua ? 'SUYUPI MASKAY LLIKA' : 'RED NACIONAL DE BÚSQUEDA',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 11.5,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'PNP 24H',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _callEmergencyLine,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: Colors.black87, size: 10),
                        SizedBox(width: 3),
                        Text(
                          '114 PNP',
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 🎛️ Panel de Control Pinned / Docked (Filtros, Búsqueda y Región)
  Widget _buildDockedControlPanel(bool isDark, AppStrings strings) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        border: Border(
          bottom: BorderSide(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          // Fila de Búsqueda y Selector de Departamento
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.12) : AppColors.borderSubtle,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: _isSearching
                        ? AppColors.primaryColor
                        : (isDark ? Colors.white60 : Colors.grey.shade500),
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      inputFormatters: [UpperCaseTextFormatter()],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFF8FAFC) : AppColors.policeNavy,
                      ),
                      decoration: InputDecoration(
                        hintText: strings.searchHint,
                        hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : Colors.grey.shade400,
                          fontSize: 12,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      color: isDark ? Colors.white60 : Colors.grey.shade500,
                      onPressed: _clearSearch,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  const SizedBox(width: 6),
                  // Botón Departamento
                  InkWell(
                    onTap: _showDepartmentPickerModal,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : AppColors.primaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.15)
                              : AppColors.primaryColor.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 13,
                            color: isDark ? AppColors.accentColor : AppColors.primaryColor,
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
                                color: isDark ? Colors.white : AppColors.primaryColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 16,
                            color: isDark ? Colors.white70 : AppColors.primaryColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),



          // Chips de Provincia si hay departamento seleccionado
          if (_selectedDepartamento != null &&
              _selectedDepartamento != 'Todos los departamentos' &&
              _selectedDepartamento != 'Todos') ...[
            Builder(
              builder: (context) {
                final provincias = PeruLocations.getProvincias(_selectedDepartamento!);
                if (provincias.isEmpty) return const SizedBox.shrink();

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        _buildFilterChip(
                          label: strings.allProvinces,
                          icon: Icons.done_all_rounded,
                          isActive: _selectedProvincia == null ||
                              _selectedProvincia == 'Todas las provincias' ||
                              _selectedProvincia == 'Todas',
                          onTap: () {
                            setState(() {
                              _selectedProvincia = null;
                              _cachedFilteredList = null;
                            });
                            _fetchDataWithCurrentFilters();
                          },
                        ),
                        const SizedBox(width: 6),
                        ...provincias.map((prov) {
                          final isSelected = _selectedProvincia != null &&
                              PeruLocations.normalize(_selectedProvincia!) ==
                                  PeruLocations.normalize(prov);
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _buildFilterChip(
                              label: prov,
                              icon: null,
                              isActive: isSelected,
                              badgeColor: isDark ? AppColors.accentColor : AppColors.policeNavy,
                              onTap: () {
                                setState(() {
                                  _selectedProvincia = isSelected ? null : prov;
                                  _cachedFilteredList = null;
                                });
                                _fetchDataWithCurrentFilters();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    ),
  ),
);
  }

  Widget _buildFilterChip({
    required String label,
    IconData? icon,
    Widget? customLeading,
    required bool isActive,
    required VoidCallback onTap,
    Color? badgeColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = badgeColor ?? (isDark ? AppColors.accentColor : AppColors.primaryColor);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              isActive
                  ? activeColor.withValues(alpha: isDark ? 0.25 : 0.15)
                  : (isDark ? const Color(0xFF1E293B).withValues(alpha: 0.8) : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isActive
                    ? activeColor
                    : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.grey.shade300),
            width: isActive ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (customLeading != null) ...[
              customLeading,
              const SizedBox(width: 5),
            ] else if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: isActive ? activeColor : (isDark ? Colors.white60 : Colors.grey.shade600),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? activeColor : (isDark ? Colors.white70 : Colors.grey.shade700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 🔴 TARJETA ADAPTADA ESTILO ALERTA AMBER PARA PERSONAS DESAPARECIDAS (FOTO VERTICAL COMPLETA 3:4)
  Widget _buildUrgentMissingPersonCard(
    Desaparecido desaparecido,
    int currentIndex,
    int totalCount, {
    bool isGrid = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final int? edad = desaparecido.edadCalculada ?? _calculateAge(desaparecido.fechaNacimiento);
    final bool isMinor = edad != null && edad > 0 && edad < 18;
    final String fullName =
        '${desaparecido.nombres} ${desaparecido.apellidos}'.trim().toUpperCase();

    final ubicacion = [
      if (desaparecido.distrito != null && desaparecido.distrito!.trim().isNotEmpty)
        desaparecido.distrito!.trim().toUpperCase(),
      if (desaparecido.provincia != null && desaparecido.provincia!.trim().isNotEmpty)
        desaparecido.provincia!.trim().toUpperCase(),
      if (desaparecido.departamento != null && desaparecido.departamento!.trim().isNotEmpty)
        desaparecido.departamento!.trim().toUpperCase(),
    ].join(', ');

    final String fechaStr = desaparecido.fechaDesaparicion != null
        ? '${desaparecido.fechaDesaparicion!.day.toString().padLeft(2, '0')}/${desaparecido.fechaDesaparicion!.month.toString().padLeft(2, '0')}/${desaparecido.fechaDesaparicion!.year}'
        : 'Reciente';

    // Extraer vestimenta y señas de detallesAdicionales si existen
    String vestimenta = '';
    String senas = '';
    if (desaparecido.detallesAdicionales != null && desaparecido.detallesAdicionales!.isNotEmpty) {
      final text = desaparecido.detallesAdicionales!;
      final matchVest = RegExp(r'Vestimenta:\s*([^.\n]+)', caseSensitive: false).firstMatch(text);
      if (matchVest != null) vestimenta = matchVest.group(1)!.trim();

      final matchSenas = RegExp(r'Señas(?:\s*particulares)?:\s*([^.\n]+)', caseSensitive: false).firstMatch(text);
      if (matchSenas != null) senas = matchSenas.group(1)!.trim();

      if (vestimenta.isEmpty && !text.toLowerCase().contains('edad:')) {
        vestimenta = text;
      }
    }

    void openDetailsScreen({bool autoPista = false}) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MissingPersonDetailsScreen(
            desaparecido: desaparecido,
            autoOpenPista: autoPista,
          ),
        ),
      );
    }

    final isMujer = (desaparecido.sexo ?? '').trim().toUpperCase() == 'FEMENINO';
    final isVaron = (desaparecido.sexo ?? '').trim().toUpperCase() == 'MASCULINO';
    final cardBorderColor = isMinor
        ? const Color(0xFFF59E0B)
        : (isMujer
            ? const Color(0xFFE11D48)
            : const Color(0xFF0284C7));

    final cardGlowColor = isMinor
        ? const Color(0xFFF59E0B)
        : (isMujer ? const Color(0xFFE11D48) : const Color(0xFF0284C7));

    final photoUrl = (desaparecido.fotoUrl != null && desaparecido.fotoUrl!.isNotEmpty)
        ? desaparecido.fotoUrl!
        : (desaparecido.imagenFichaUrl ?? '');

    return RepaintBoundary(
      child: Container(
        margin: EdgeInsets.only(bottom: isGrid ? 0 : 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cardBorderColor,
            width: isMinor ? 1.8 : 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: cardGlowColor.withValues(alpha: isDark ? 0.22 : 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Barra Superior Institucional
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isMinor
                      ? const [Color(0xFFB91C1C), Color(0xFFDC2626), Color(0xFFD97706)]
                      : (isMujer
                          ? const [Color(0xFF9F1239), Color(0xFFBE123C), Color(0xFFE11D48)]
                          : const [Color(0xFF1E3A8A), Color(0xFF1D4ED8), Color(0xFF0284C7)]),
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                ),
              ),
              child: Row(
                children: [
                  if (isMinor)
                    Image.asset(AppAssets.badgeHoraDorada, width: 17, height: 17)
                  else
                    const Icon(Icons.shield_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isMinor
                          ? (strings.isQuechua ? 'ERQE WILLAY • NOTA DE ALERTA' : 'NOTA DE ALERTA PNP • MENOR DE EDAD')
                          : (strings.isQuechua ? 'UTQAY WILLAY • CASO ACTIVO' : 'NOTA DE ALERTA PNP • CASO ACTIVO'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Tag de categoría
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isMinor ? const Color(0xFFFDE68A) : Colors.white70,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      isMinor
                          ? 'MENOR'
                          : (isMujer ? 'MUJER' : (isVaron ? 'VARÓN' : 'ADULTO')),
                      style: TextStyle(
                        color: isMinor ? const Color(0xFFFDE68A) : Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Tiempo transcurrido
                  Text(
                    _calculateElapsedDays(desaparecido.fechaDesaparicion),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            // 2. Contenido Principal: Fotografía Vertical 3:4 a la Izquierda + Datos Clave a la Derecha
            Padding(
              padding: const EdgeInsets.all(14.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Fotografía Vertical Prominente (Aspect Ratio 3:4: 110 x 145)
                  GestureDetector(
                    onTap: () {
                      if (photoUrl.isNotEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FullScreenImageScreen(
                              imageUrl: photoUrl,
                              fallbackImageUrl: desaparecido.imagenFichaUrl,
                              heroTag: 'missing_photo_${desaparecido.id}',
                            ),
                          ),
                        );
                      } else {
                        openDetailsScreen();
                      }
                    },
                    child: Container(
                      width: 110,
                      height: 145,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: cardBorderColor,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppCachedImage(
                            imageUrl: desaparecido.fotoUrl,
                            fallbackImageUrl: desaparecido.imagenFichaUrl,
                            width: 110,
                            height: 145,
                            fit: BoxFit.cover,
                            memCacheWidth: 400,
                            memCacheHeight: 400,
                            placeholder: Container(
                              color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: cardBorderColor,
                                  ),
                                ),
                              ),
                            ),
                            errorWidget: _buildCardPhotoPlaceholder(desaparecido, isDark),
                          ),
                          // Badge flotante para ampliar foto
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.zoom_in, color: Colors.white, size: 13),
                            ),
                          ),
                          // Sello oficial PNP verificado en esquina superior
                          Positioned(
                            top: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Image.asset(AppAssets.badgeVerificadoOficial, width: 13, height: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 14),

                  // Columna Derecha con Información Esencial
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nombre Completo
                        InkWell(
                          onTap: () => openDetailsScreen(),
                          child: Text(
                            fullName,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: isDark ? const Color(0xFFFCA5A5) : AppColors.policeNavy,
                              letterSpacing: -0.2,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Fila de Edad y Fecha de Desaparición
                        Row(
                          children: [
                            if (edad != null && edad > 0) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? (isMinor
                                          ? const Color(0xFFD97706).withValues(alpha: 0.25)
                                          : const Color(0xFF0284C7).withValues(alpha: 0.25))
                                      : (isMinor ? const Color(0xFFFEF3C7) : const Color(0xFFE0F2FE)),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isMinor ? const Color(0xFFF59E0B) : const Color(0xFF0284C7),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '$edad AÑOS',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: isDark
                                        ? (isMinor ? const Color(0xFFFBBF24) : const Color(0xFF38BDF8))
                                        : (isMinor ? const Color(0xFF92400E) : const Color(0xFF0369A1)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                'Desap: $fechaStr',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Ubicación Territorial
                        if (ubicacion.isNotEmpty) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFFEF4444)),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  ubicacion,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                        ],

                        // Vestimenta o Señas Particulares
                        if (vestimenta.isNotEmpty || senas.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B).withValues(alpha: 0.8)
                                  : const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white12
                                    : (isMinor ? const Color(0xFFFDE68A) : const Color(0xFFCBD5E1)),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (vestimenta.isNotEmpty)
                                  Text(
                                    'VESTIMENTA: $vestimenta',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                                      height: 1.2,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (senas.isNotEmpty) ...[
                                  if (vestimenta.isNotEmpty) const SizedBox(height: 2),
                                  Text(
                                    'SEÑAS: $senas',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ] else ...[
                          // Si no hay vestimenta, mostrar chip de Sexo y Verificado
                          Row(
                            children: [
                              if (desaparecido.sexo != null && desaparecido.sexo!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    desaparecido.sexo!.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.tealAccent.shade200 : const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              Text(
                                strings.caseIndexCounter(currentIndex, totalCount),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white54 : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2.5 Franja Táctica de Reporte Rápido Línea 114 PNP
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.red.withValues(alpha: isDark ? 0.35 : 0.25),
                ),
              ),
              child: Row(
                children: [
                  Image.asset(AppAssets.iconLinea114, width: 16, height: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.isQuechua
                          ? '¿Rikurqankichu? Waqyay 114 PNP (Mana qollqellapaq)'
                          : '¿Tienes información? Llama gratis al 114 PNP (24h)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _callEmergencyLine,
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 11),
                          SizedBox(width: 3),
                          Text(
                            'LLAMAR',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Fila Oficial de Botones de Acción
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              child: Row(
                children: [
                  // 1. Botón Principal: Ver Ficha / Aportar Pista
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: ElevatedButton.icon(
                        onPressed: () => openDetailsScreen(),
                        icon: const Icon(Icons.remove_red_eye_rounded, size: 15, color: Colors.white),
                        label: Text(
                          strings.isQuechua ? 'Willakuy / Qaway' : 'Aportar Pista',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isMinor
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 2. Botón Secundario: Nota Oficial de Alerta
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final aficheUrl = (desaparecido.imagenFichaUrl != null && desaparecido.imagenFichaUrl!.isNotEmpty)
                              ? desaparecido.imagenFichaUrl
                              : desaparecido.fotoUrl;
                          if (aficheUrl != null && aficheUrl.isNotEmpty) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenImageScreen(
                                  imageUrl: aficheUrl,
                                  fallbackImageUrl: desaparecido.fotoUrl,
                                  heroTag: 'missing_nota_${desaparecido.id}',
                                ),
                              ),
                            );
                          } else {
                            openDetailsScreen();
                          }
                        },
                        icon: const Icon(Icons.description_rounded, size: 15, color: Color(0xFFDC2626)),
                        label: const Text(
                          'Nota Oficial',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: const BorderSide(color: Color(0xFFDC2626), width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 3. Botón Cuadrado: Compartir
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? Colors.white12 : Colors.grey.shade300,
                        width: 1,
                      ),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _shareMissingPerson(desaparecido),
                      icon: Icon(
                        Icons.share_rounded,
                        size: 16,
                        color: isDark ? Colors.white : AppColors.policeNavy,
                      ),
                      tooltip: strings.share,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardPhotoPlaceholder(Desaparecido desaparecido, bool isDark) {
    final int? edad = desaparecido.edadCalculada ?? _calculateAge(desaparecido.fechaNacimiento);
    final bool isMinor = edad != null && edad > 0 && edad < 18;
    return Container(
      color: isDark ? const Color(0xFF0F172A) : Colors.grey.shade100,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade200,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isMinor ? Icons.child_care_rounded : Icons.person_rounded,
                size: 48,
                color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Foto no disponible',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
              ),
            ),
          ],
        ),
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

