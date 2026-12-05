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
import 'package:alerta_desaparecidos/common/styles/app_tokens.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/common/localization/app_strings.dart';
import 'package:alerta_desaparecidos/presentation/common/widgets/branded_loading_dialog.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/app_cached_image.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/sintrap_textured_card.dart';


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
  /// Permite que el mapa interactivo del Dashboard navegue a un departamento pre-filtrado
  static final ValueNotifier<String?> externalDepartmentFilter =
      ValueNotifier<String?>(null);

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
    ViewMissingScreen.externalDepartmentFilter.addListener(_onExternalDepartmentFilter);
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
    _animationController.forward();
  }

  void _onExternalDepartmentFilter() {
    final ext = ViewMissingScreen.externalDepartmentFilter.value;
    if (ext == null || !mounted) return;
    ViewMissingScreen.externalDepartmentFilter.value = null;

    setState(() {
      if (ext == '__ALL__') {
        _selectedDepartamento = 'Todos los departamentos';
      } else {
        _selectedDepartamento = PeruLocations.canonicalDepartment(ext) ?? ext;
      }
      _selectedProvincia = null;
      _currentQuickFilter = MissingQuickFilter.todos;
      _cachedFilteredList = null;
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

      // 4. Fallback a Firestore si sigue vacío (con timeout corto para no congelar la pantalla)
      final user = FirebaseAuth.instance.currentUser;
      final bool needsDeptFromFirestore = departamentoDelUsuario == null || departamentoDelUsuario.trim().isEmpty;
      if (needsDeptFromFirestore && user != null) {
        try {
          var userDoc = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(user.uid)
              .get()
              .timeout(const Duration(milliseconds: 1500));

          if (!userDoc.exists || userDoc.data() == null) {
            userDoc = await FirebaseFirestore.instance
                .collection('usuarios')
                .doc(user.uid)
                .get()
                .timeout(const Duration(milliseconds: 1500));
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
        } catch (_) {
          // Timeout o red lenta: proceder con fallback sin bloquear al usuario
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
    final pendingExt = ViewMissingScreen.externalDepartmentFilter.value;
    if (pendingExt != null) {
      ViewMissingScreen.externalDepartmentFilter.value = null;
      departamentoDelUsuario =
          pendingExt == '__ALL__' ? null : pendingExt;
    }
    bool departamentoFueEstablecido = false;

    // Normalizar y fijar el departamento del usuario como seleccionado por defecto
    if (departamentoDelUsuario != null && departamentoDelUsuario.trim().isNotEmpty) {
      final canon = PeruLocations.canonicalDepartment(departamentoDelUsuario);
      String canonDept = canon ?? departamentoDelUsuario.trim().toUpperCase();

      setState(() {
        _selectedDepartamento = canonDept;
        _selectedProvincia = null; // "Todas las provincias" por defecto al inicio
        _currentQuickFilter = pendingExt != null
            ? MissingQuickFilter.todos
            : widget.initialFilter;
        _cachedFilteredList = null;
      });
      departamentoFueEstablecido = true;
    }

    if (!departamentoFueEstablecido) {
      setState(() {
        _selectedDepartamento = 'Todos los departamentos';
        _selectedProvincia = null;
        _currentQuickFilter = pendingExt != null
            ? MissingQuickFilter.todos
            : widget.initialFilter;
        _cachedFilteredList = null;
      });
    }

    _fetchDataWithCurrentFilters();
  }

  @override
  void dispose() {
    ViewMissingScreen.externalDepartmentFilter.removeListener(_onExternalDepartmentFilter);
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
                            color: sem.actionSoftBg,
                            borderRadius: AppRadii.buttonRadius,
                          ),
                          child: Icon(
                            Icons.map_rounded,
                            color: sem.actionPrimary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Seleccionar Departamento',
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
                  Divider(height: 1, color: sem.borderHairline),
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
    if (date == null) return 'Reciente';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(date.year, date.month, date.day);
    final difference = today.difference(targetDate).inDays;

    if (difference <= 0) {
      return 'Hoy';
    } else if (difference == 1) {
      return 'Hace 1d';
    } else {
      return 'Hace ${difference}d';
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
    final sem = context.semantic;
    final bgColor = sem.canvasBg;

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
                                  mainAxisExtent: 310,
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
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              gradient: AppColors.policeHeroGradient,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(
                color: AppColors.goldSoftBorder,
                width: AppBorders.hairline,
              ),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.loginGoldButtonGradient,
                  ),
                  child: const Icon(
                    Icons.radar_rounded,
                    color: AppColors.obsidianNavy,
                    size: 13,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          strings.isQuechua ? 'SUYUPI MASKAY' : 'RED DE BÚSQUEDA',
                          style: const TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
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
                          color: sem.emergencyCrimson,
                          borderRadius: AppRadii.badgeRadius,
                        ),
                        child: const Text(
                          '24 HORAS',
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
                Semantics(
                  button: true,
                  label: strings.emergencyCall114Semantics,
                  child: InkWell(
                    onTap: _callEmergencyLine,
                    borderRadius: AppRadii.buttonRadius,
                    child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: AppColors.loginGoldButtonGradient,
                      borderRadius: AppRadii.buttonRadius,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: AppColors.obsidianNavy, size: 10),
                        SizedBox(width: 3),
                        Text(
                          'Línea 114',
                          style: TextStyle(
                            color: AppColors.obsidianNavy,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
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
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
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
                    color: _isSearching ? sem.actionPrimary : sem.textMuted,
                    size: 19,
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
    final sem = context.semantic;
    final activeColor = badgeColor ?? (isDark ? sem.goldAccent : sem.brandNavy);

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.pillRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? activeColor.withValues(alpha: isDark ? 0.24 : 0.12)
              : sem.surfaceSubtle,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(
            color: isActive ? activeColor : sem.borderHairline,
            width: isActive ? 1.4 : AppBorders.hairline,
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
                color: isActive ? activeColor : sem.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? activeColor : sem.textSecondary,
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

    final sem = context.semantic;
    final isMujer = (desaparecido.sexo ?? '').trim().toUpperCase() == 'FEMENINO';
    final isVaron = (desaparecido.sexo ?? '').trim().toUpperCase() == 'MASCULINO';
    final cardBorderColor = isMinor
        ? sem.emergencyCrimson.withValues(alpha: 0.6)
        : sem.borderHairline;

    final photoUrl = (desaparecido.fotoUrl != null && desaparecido.fotoUrl!.isNotEmpty)
        ? desaparecido.fotoUrl!
        : (desaparecido.imagenFichaUrl ?? '');

    return Semantics(
      container: true,
      label: strings.missingPersonCardSemantics(fullName, edad, ubicacion),
      child: SintrapTexturedCard(
        margin: EdgeInsets.only(bottom: isGrid ? 0 : 12),
        showCrownStripe: false,
        borderColor: isMinor
            ? cardBorderColor
            : Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.7),
        borderWidth: isMinor ? AppBorders.focus : AppBorders.hairline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Barra Superior Institucional bitono compacta y sin aglomeración
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5.5),
              decoration: BoxDecoration(
                gradient: isMinor
                    ? AppColors.emergencyCardGradient
                    : (isMujer
                        ? const LinearGradient(
                            colors: [AppColors.sidebarTop, AppColors.kpiTerracotta],
                          )
                        : AppColors.policeCardGradient),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.goldAmber.withValues(alpha: 0.7),
                    width: 1.6,
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (isMinor)
                    Image.asset(AppAssets.badgeHoraDorada, width: 15, height: 15)
                  else
                    const Icon(Icons.shield_rounded, color: AppColors.goldLight, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isMinor
                          ? (strings.isQuechua ? 'ERQE WILLAY' : 'ALERTA MENOR')
                          : (strings.isQuechua ? 'UTQAY WILLAY' : 'NOTA DE ALERTA'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    _calculateElapsedDays(desaparecido.fechaDesaparicion),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: AppRadii.badgeRadius,
                      border: Border.all(
                        color: AppColors.goldSoftBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      isMinor
                          ? 'MENOR'
                          : (isMujer ? 'MUJER' : (isVaron ? 'VARÓN' : 'ADULTO')),
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Contenido Principal compacto: Retrato 4:5 + Datos Clave
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                      width: 94,
                      height: 118,
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(
                          color: isMinor ? sem.emergencyCrimson : sem.goldAccent.withValues(alpha: 0.7),
                          width: 1.4,
                        ),
                        boxShadow: AppShadows.card(isDark: isDark),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppCachedImage(
                            imageUrl: desaparecido.fotoUrl,
                            fallbackImageUrl: desaparecido.imagenFichaUrl,
                            width: 94,
                            height: 118,
                            fit: BoxFit.cover,
                            memCacheWidth: 400,
                            memCacheHeight: 400,
                            placeholder: Container(
                              color: sem.surfaceSubtle,
                              child: Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: isMinor ? sem.emergencyCrimson : sem.actionPrimary,
                                  ),
                                ),
                              ),
                            ),
                            errorWidget: _buildCardPhotoPlaceholder(desaparecido, isDark),
                          ),
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.zoom_in, color: Colors.white, size: 12),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: Image.asset(AppAssets.badgeVerificadoOficial, width: 12, height: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 11),

                  // Columna Derecha con Información Esencial
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => openDetailsScreen(),
                          child: Text(
                            fullName,
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: isMinor ? sem.emergencyCrimson : sem.textPrimary,
                              letterSpacing: -0.2,
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 4),

                        Row(
                          children: [
                            if (edad != null && edad > 0) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isMinor ? sem.execNoteBg : sem.actionSoftBg,
                                  borderRadius: AppRadii.badgeRadius,
                                  border: Border.all(
                                    color: isMinor ? sem.goldAccent : sem.actionPrimary.withValues(alpha: 0.5),
                                    width: AppBorders.hairline,
                                  ),
                                ),
                                child: Text(
                                  '$edad AÑOS',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: sem.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                'Desap: $fechaStr',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),

                        if (ubicacion.isNotEmpty) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.location_on_rounded, size: 13, color: sem.emergencyCrimson),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  ubicacion,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: sem.textPrimary,
                                    height: 1.2,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],

                        if (vestimenta.isNotEmpty || senas.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                            decoration: BoxDecoration(
                              color: sem.execNoteBg,
                              borderRadius: AppRadii.badgeRadius,
                              border: Border.all(color: sem.execNoteBorder),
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
                                      color: sem.textPrimary,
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
                                      color: sem.eyebrowGold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              if (desaparecido.sexo != null && desaparecido.sexo!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: sem.surfaceSubtle,
                                    borderRadius: AppRadii.badgeRadius,
                                    border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                                  ),
                                  child: Text(
                                    desaparecido.sexo!.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: sem.textSecondary,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              Text(
                                strings.caseIndexCounter(currentIndex, totalCount),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textMuted,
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

            // 3. Fila Oficial de Botones de Acción (compacta)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle.withValues(alpha: isDark ? 0.56 : 0.72),
                border: Border(
                  top: BorderSide(
                    color: Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.55)!,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        onPressed: () => openDetailsScreen(),
                        icon: const Icon(Icons.remove_red_eye_rounded, size: 15, color: Colors.white),
                        label: Text(
                          strings.isQuechua ? 'Willakuy / Qaway' : 'Aportar Pista',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        style: (isMinor
                                ? AppButtonStyles.dangerButtonStyle
                                : AppButtonStyles.primaryButtonStyle)
                            .copyWith(
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 8),
                          ),
                          minimumSize: const WidgetStatePropertyAll(Size.zero),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    child: SizedBox(
                      height: 36,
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
                        icon: Icon(Icons.description_rounded, size: 15, color: sem.emergencyCrimson),
                        label: Text(
                          'Ver Ficha',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: sem.emergencyCrimson,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: BorderSide(color: sem.emergencyCrimson, width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: sem.surfaceCard,
                      borderRadius: AppRadii.buttonRadius,
                      border: Border.all(
                        color: sem.borderHairline,
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _shareMissingPerson(desaparecido),
                      icon: Icon(
                        Icons.share_rounded,
                        size: 16,
                        color: sem.textPrimary,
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
    final sem = context.semantic;
    final int? edad = desaparecido.edadCalculada ?? _calculateAge(desaparecido.fechaNacimiento);
    final bool isMinor = edad != null && edad > 0 && edad < 18;
    return Container(
      color: sem.surfaceSubtle,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isMinor ? Icons.child_care_rounded : Icons.person_rounded,
                size: 48,
                color: sem.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Foto no disponible',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sem.textMuted,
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

