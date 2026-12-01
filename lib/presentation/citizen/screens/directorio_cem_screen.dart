import '../../../common/assets/app_assets.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/models/cem_model.dart';
import '../../../services/cem_service.dart';
import '../../../services/gps_location_service.dart';
import '../../../services/session_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../common/constants/peru_locations.dart';
import '../../../common/styles/styles.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class DirectorioCemScreen extends StatefulWidget {
  const DirectorioCemScreen({super.key});

  @override
  State<DirectorioCemScreen> createState() => _DirectorioCemScreenState();
}

class _DirectorioCemScreenState extends State<DirectorioCemScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  List<CemModel> _cemsFiltrados = [];
  List<String> _departamentos = [];
  Map<String, int> _conteoPorDepartamento = {};

  String? _departamentoSeleccionado;
  String? _provinciaSeleccionada;
  List<String> _provinciasDisponibles = [];

  String? _departamentoPerfil;
  String? _provinciaPerfil;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _cargarDirectorio();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted) {
        _aplicarFiltros();
      }
    });
  }

  Future<void> _cargarDirectorio() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await CemService.getTodos();
      final depts = await CemService.getDepartamentos();
      final conteos = await CemService.getConteosPorDepartamento();

      _departamentos = depts;
      _conteoPorDepartamento = conteos;

      // 1. Obtener la ubicación declarada en el perfil del ciudadano desde múltiples fuentes sincronizadas
      String? deptPerfil;
      String? provPerfil;

      // Fuente 1: SharedPreferences (inmediato en caché local)
      try {
        final prefs = await SharedPreferences.getInstance();
        deptPerfil = prefs.getString('user_departamento') ?? prefs.getString('user_department');
        provPerfil = prefs.getString('user_provincia');
      } catch (_) {}

      // Fuente 2: SessionService
      if (deptPerfil == null || deptPerfil.isEmpty) {
        try {
          final session = await SessionService.getUserSession();
          if (session != null && session['departamento'] != null && (session['departamento'] as String).isNotEmpty) {
            deptPerfil = session['departamento'];
            provPerfil = session['provincia'];
          }
        } catch (_) {}
      }

      // Fuente 3: GpsLocationService
      if (deptPerfil == null || deptPerfil.isEmpty) {
        try {
          final userProfile = await GpsLocationService.getSavedLocation();
          if (userProfile != null && userProfile.departamento.isNotEmpty) {
            deptPerfil = userProfile.departamento;
            provPerfil = userProfile.provincia;
          }
        } catch (_) {}
      }

      // Fuente 4: Firestore (fuente viva si el usuario está autenticado)
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(user.uid)
              .get()
              .timeout(const Duration(seconds: 3));
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            final fsDept = data['departamento'] as String?;
            if (fsDept != null && fsDept.trim().isNotEmpty) {
              deptPerfil = fsDept.trim();
              final fsProv = data['provincia'] as String?;
              if (fsProv != null && fsProv.trim().isNotEmpty) {
                provPerfil = fsProv.trim();
              }
            }
          }
        } catch (_) {}
      }

      String? initialDept;
      String? initialProv;

      if (deptPerfil != null && deptPerfil.trim().isNotEmpty) {
        final cleanDept = deptPerfil.trim();
        _departamentoPerfil = cleanDept;
        _provinciaPerfil = provPerfil?.trim();

        // Buscar coincidencia tolerante a tildes (ej. Áncash -> ANCASH, San Martín -> SAN MARTIN)
        initialDept = depts.firstWhere(
          (d) => GpsLocationService.matches(d, cleanDept),
          orElse: () => depts.firstWhere(
            (d) => PeruLocations.normalize(d) == PeruLocations.normalize(cleanDept),
            orElse: () => '',
          ),
        );

        if (initialDept.isNotEmpty) {
          final provs = await CemService.getProvincias(initialDept);
          _provinciasDisponibles = provs;

          if (provPerfil != null && provPerfil.trim().isNotEmpty && provs.isNotEmpty) {
            final cleanProv = provPerfil.trim();
            initialProv = provs.firstWhere(
              (p) => GpsLocationService.matches(p, cleanProv),
              orElse: () => provs.firstWhere(
                (p) => PeruLocations.normalize(p) == PeruLocations.normalize(cleanProv),
                orElse: () => '',
              ),
            );
            if (initialProv.isEmpty) initialProv = null;
          }
        } else {
          initialDept = null;
        }
      }

      _departamentoSeleccionado = initialDept;
      _provinciaSeleccionada = initialProv;

      _aplicarFiltros();
    } catch (e) {
      debugPrint('⚠️ [CEM] Error inicializando directorio CEM: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo cargar el directorio de Centros Emergencia Mujer.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _onDepartamentoChanged(String? nuevoDept) async {
    List<String> nuevasProvs = [];
    if (nuevoDept != null && nuevoDept.isNotEmpty) {
      nuevasProvs = await CemService.getProvincias(nuevoDept);
    }

    setState(() {
      _departamentoSeleccionado = (nuevoDept != null && nuevoDept.isNotEmpty) ? nuevoDept : null;
      _provinciaSeleccionada = null;
      _provinciasDisponibles = nuevasProvs;
    });

    _aplicarFiltros();
  }

  void _onProvinciaChanged(String? nuevaProv) {
    setState(() {
      _provinciaSeleccionada = (nuevaProv != null && nuevaProv.isNotEmpty) ? nuevaProv : null;
    });
    _aplicarFiltros();
  }

  void _limpiarFiltros() {
    setState(() {
      _departamentoSeleccionado = null;
      _provinciaSeleccionada = null;
      _provinciasDisponibles = [];
      _searchController.clear();
    });
    _aplicarFiltros();
  }

  Future<void> _aplicarFiltros() async {
    final rawQuery = _searchController.text.trim();
    final filtrados = await CemService.buscar(
      query: rawQuery.isEmpty ? null : rawQuery,
      departamento: _departamentoSeleccionado,
      provincia: _provinciaSeleccionada,
    );

    if (mounted) {
      setState(() {
        _cemsFiltrados = filtrados;
        _isLoading = false;
      });
    }
  }

  Future<void> _llamarNumero(String numero) async {
    final cleaned = numero.replaceAll(RegExp(r'\D'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _mostrarMensaje('No se pudo abrir la app de llamadas para: $numero');
    }
  }

  Future<void> _abrirWhatsApp(String numero, String nombreCem) async {
    final cleaned = numero.replaceAll(RegExp(r'\D'), '');
    if (cleaned.length != 9) return;
    final mensaje = 'Hola, me comunico con $nombreCem para solicitar orientación y asistencia.';
    final uri = Uri.parse('https://wa.me/51$cleaned?text=${Uri.encodeComponent(mensaje)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _mostrarMensaje('No se pudo abrir WhatsApp');
    }
  }

  Future<void> _abrirEnlace(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _mostrarMensaje('No se pudo abrir el mapa.');
    }
  }

  void _copiarTexto(String texto, String descripcion) {
    Clipboard.setData(ClipboardData(text: texto));
    _mostrarMensaje('📋 $descripcion copiado al portapapeles');
  }

  void _mostrarMensaje(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 13),
        ),
        backgroundColor: AppColors.sidebarTop,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
      ),
    );
  }

  Future<void> _compartirCem(CemModel cem) async {
    await Share.share(
      cem.mensajeCompartir,
      subject: 'Información de ${cem.nombre} - MIMP',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    final Color scrollWellBg =
        isDark ? AppColors.obsidianNavy : AppColors.canvasSubtleRefined;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: scrollWellBg,
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: _isLoading
                  ? _buildLoadingState(sem)
                  : _errorMessage != null
                      ? _buildErrorState(sem)
                      : _buildContenido(sem, isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContenido(AppSemanticTheme sem, bool isDark) {
    return Column(
      children: [
        // 🎛️ FILTROS Y BÚSQUEDA COMPACTOS FIJOS (Sticky en la parte superior)
        _buildFiltrosCompactos(sem, isDark),

        const SizedBox(height: AppSpacing.xxs),

        // 📋 LISTA DESPLAZABLE DE TARJETAS CEM (Espacio maximizado)
        Expanded(
          child: RefreshIndicator(
            onRefresh: _cargarDirectorio,
            color: sem.goldAccent,
            backgroundColor: sem.surfaceCard,
            child: _cemsFiltrados.isEmpty
                ? _buildEmptyState(sem)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, AppSpacing.xxs, 14, 60),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    itemCount: _cemsFiltrados.length,
                    itemBuilder: (context, index) {
                      return _buildCemCard(_cemsFiltrados[index], sem, isDark);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  /// Panel Fijo de Búsqueda y Filtros Territoriales CEM (Zona Estática Oscura diferenciada)
  Widget _buildFiltrosCompactos(AppSemanticTheme sem, bool isDark) {
    final bool tieneFiltrosActivos = _departamentoSeleccionado != null ||
        _provinciaSeleccionada != null ||
        _searchController.text.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 2),
          decoration: BoxDecoration(
            gradient: isDark ? AppColors.policeCardGradient : AppColors.policeHeroGradient,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(
              color: AppColors.goldAmber.withValues(alpha: 0.68),
              width: 1.2,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Barra de Búsqueda de Centros CEM (Alto contraste sobre dock oscuro)
                Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.obsidianNavy : AppColors.surfaceWhite,
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(
                      color: AppColors.goldAmber.withValues(alpha: 0.55),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => _onSearchChanged(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: sem.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Buscar centro CEM por nombre, distrito o dirección...',
                      hintStyle: TextStyle(
                        color: sem.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: isDark ? AppColors.goldLight : AppColors.goldDark,
                        size: 19,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.cancel_rounded, size: 17),
                              color: sem.textMuted,
                              onPressed: () {
                                _searchController.clear();
                                _aplicarFiltros();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.xs),

                // 2. Fila de Filtros de Departamento y Provincia (Crema Dorado activo / Cristal translúcido)
                Row(
                  children: [
                    // Selector Departamento
                    Expanded(
                      flex: 6,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: _departamentoSeleccionado != null
                              ? AppColors.goldLight
                              : Colors.white.withValues(alpha: 0.11),
                          borderRadius: AppRadii.inputRadius,
                          border: Border.all(
                            color: _departamentoSeleccionado != null
                                ? AppColors.goldAmber
                                : Colors.white.withValues(alpha: 0.22),
                            width: _departamentoSeleccionado != null ? 1.2 : AppBorders.hairline,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _departamentoSeleccionado,
                            hint: const Row(
                              children: [
                                Icon(Icons.location_on_rounded, size: 14, color: AppColors.goldAmber),
                                SizedBox(width: AppSpacing.xxs),
                                Expanded(
                                  child: Text(
                                    'Todo el Perú (240)',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            isExpanded: true,
                            dropdownColor: sem.surfaceCard,
                            selectedItemBuilder: (context) => [
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Todo el Perú (240)',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ..._departamentos.map(
                                (d) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    d,
                                    style: const TextStyle(
                                      color: AppColors.obsidianNavy,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            icon: Icon(
                              Icons.arrow_drop_down_rounded,
                              color: _departamentoSeleccionado != null
                                  ? AppColors.obsidianNavy
                                  : Colors.white.withValues(alpha: 0.85),
                              size: 20,
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: null,
                                child: Text(
                                  'Todo el Perú (240 sedes)',
                                  style: TextStyle(
                                    color: sem.textPrimary,
                                    fontSize: 12,
                                    fontWeight: _departamentoSeleccionado == null
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                              ..._departamentos.map((d) {
                                final count = _conteoPorDepartamento[d] ?? 0;
                                final esMiDepto = _departamentoPerfil != null &&
                                    GpsLocationService.matches(d, _departamentoPerfil!);

                                return DropdownMenuItem<String>(
                                  value: d,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          d,
                                          style: TextStyle(
                                            color: d == _departamentoSeleccionado
                                                ? sem.actionPrimary
                                                : sem.textPrimary,
                                            fontWeight: (d == _departamentoSeleccionado || esMiDepto)
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            fontSize: 12,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: sem.surfaceSubtle,
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          '$count',
                                          style: TextStyle(
                                            color: sem.textSecondary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                            onChanged: _onDepartamentoChanged,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),

                    // Selector Provincia
                    Expanded(
                      flex: 5,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: _provinciaSeleccionada != null
                              ? AppColors.goldLight
                              : (_departamentoSeleccionado == null
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.white.withValues(alpha: 0.11)),
                          borderRadius: AppRadii.inputRadius,
                          border: Border.all(
                            color: _provinciaSeleccionada != null
                                ? AppColors.goldAmber
                                : (_departamentoSeleccionado == null
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : Colors.white.withValues(alpha: 0.22)),
                            width: _provinciaSeleccionada != null ? 1.2 : AppBorders.hairline,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _provinciaSeleccionada,
                            hint: Text(
                              _departamentoSeleccionado == null ? 'Provincia' : 'Todas prov.',
                              style: TextStyle(
                                color: _departamentoSeleccionado == null
                                    ? Colors.white.withValues(alpha: 0.45)
                                    : Colors.white.withValues(alpha: 0.90),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            isExpanded: true,
                            dropdownColor: sem.surfaceCard,
                            selectedItemBuilder: (context) => [
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Todas prov.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ..._provinciasDisponibles.map(
                                (p) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    p,
                                    style: const TextStyle(
                                      color: AppColors.obsidianNavy,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            icon: Icon(
                              Icons.arrow_drop_down_rounded,
                              color: _departamentoSeleccionado == null
                                  ? Colors.white.withValues(alpha: 0.35)
                                  : (_provinciaSeleccionada != null
                                      ? AppColors.obsidianNavy
                                      : Colors.white.withValues(alpha: 0.85)),
                              size: 20,
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: null,
                                child: Text(
                                  'Todas las provincias',
                                  style: TextStyle(
                                    color: sem.textPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              ..._provinciasDisponibles.map((p) {
                                final esMiProv = _provinciaPerfil != null &&
                                    GpsLocationService.matches(p, _provinciaPerfil!);

                                return DropdownMenuItem<String>(
                                  value: p,
                                  child: Text(
                                    p,
                                    style: TextStyle(
                                      color: p == _provinciaSeleccionada
                                          ? sem.actionPrimary
                                          : sem.textPrimary,
                                      fontWeight: (p == _provinciaSeleccionada || esMiProv)
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 12,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                            ],
                            onChanged: _departamentoSeleccionado == null ? null : _onProvinciaChanged,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        // Cabecera clara del espacio desplazable (fuera del panel estático)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, AppSpacing.md, 2),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: sem.foundEmerald,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${_cemsFiltrados.length} ${_cemsFiltrados.length == 1 ? "sede encontrada" : "sedes encontradas"}'
                  '${_departamentoSeleccionado != null ? " en $_departamentoSeleccionado" : " a nivel nacional"}'
                  '${_provinciaSeleccionada != null ? " › $_provinciaSeleccionada" : ""}',
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (tieneFiltrosActivos)
                InkWell(
                  onTap: _limpiarFiltros,
                  borderRadius: AppRadii.pillRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.goldAmber.withValues(alpha: 0.16)
                          : AppColors.goldBadgeBg,
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: AppColors.goldAmber.withValues(alpha: 0.6),
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Text(
                      'Limpiar filtros',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.goldLight : AppColors.goldDark,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Tarjeta CEM con acabado ejecutivo SINTRAP + Textura Guilloché Oficial
  Widget _buildCemCard(CemModel cem, AppSemanticTheme sem, bool isDark) {
    final tieneCelular = cem.tieneCelular;
    final celular = cem.primerCelular;
    final auroraBadgeColor = isDark ? AppColors.goldLight : sem.kpiMutedPurple;

    return SintrapTexturedCard(
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
      borderRadius: AppRadii.heroRadius,
      crownColors: [AppColors.sidebarTop, sem.kpiMutedPurple, AppColors.goldBrass],
      child: Stack(
        children: [
          // 🌸 Marca de Agua Oficial Línea 100 / MIMP en el Fondo
          Positioned(
            right: -10,
            top: -10,
            child: Opacity(
              opacity: isDark ? 0.06 : 0.03,
              child: Image.asset(
                AppAssets.iconLinea100,
                width: 100,
                height: 100,
              ),
            ),
          ),

          // Contenido de la Tarjeta CEM
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 10, AppSpacing.sm, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                      // Cabecera: Nombre y Badge
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: sem.kpiMutedPurple.withValues(alpha: isDark ? 0.24 : 0.10),
                              borderRadius: AppRadii.inputRadius,
                              border: Border.all(
                                color: sem.kpiMutedPurple.withValues(alpha: 0.35),
                                width: AppBorders.hairline,
                              ),
                            ),
                            child: Icon(
                              Icons.health_and_safety_rounded,
                              color: auroraBadgeColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cem.nombre,
                                  style: TextStyle(
                                    color: sem.textPrimary,
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: sem.kpiMutedPurple.withValues(alpha: isDark ? 0.22 : 0.10),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: sem.kpiMutedPurple.withValues(alpha: 0.35),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        'CEM REGULAR • PROGRAMA AURORA',
                                        style: TextStyle(
                                          color: auroraBadgeColor,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.share_rounded,
                              color: sem.textSecondary,
                              size: 18,
                            ),
                            tooltip: 'Compartir sede',
                            onPressed: () => _compartirCem(cem),
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),

                      // Bloque de datos de la sede (Solo Lectura)
                      Container(
                        margin: const EdgeInsets.only(top: AppSpacing.xs),
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle.withValues(alpha: isDark ? 0.62 : 0.78),
                          borderRadius: AppRadii.inputRadius,
                          border: Border.all(
                            color: Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.5)!,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (cem.direccion.isNotEmpty) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.location_on_rounded, size: 13, color: sem.goldAccent),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      '${cem.direccion} • ${(cem.distrito.isNotEmpty ? cem.distrito : cem.provincia).toUpperCase()}',
                                      style: TextStyle(
                                        color: sem.textSecondary,
                                        fontSize: 11,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => _abrirEnlace(cem.googleMapsUrl),
                                    borderRadius: BorderRadius.circular(AppRadii.xs),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.goldAmber.withValues(alpha: 0.16)
                                            : AppColors.goldBadgeBg,
                                        borderRadius: BorderRadius.circular(AppRadii.xs),
                                        border: Border.all(
                                          color: AppColors.goldAmber.withValues(alpha: 0.6),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.directions,
                                            size: 10,
                                            color: isDark ? AppColors.goldLight : AppColors.goldDark,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'Mapa',
                                            style: TextStyle(
                                              color: isDark ? AppColors.goldLight : AppColors.goldDark,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (cem.coordinador.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xxs),
                              Row(
                                children: [
                                  Icon(
                                    Icons.person_rounded,
                                    size: 12,
                                    color: sem.textMuted,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Coordinador/a: ${cem.coordinador}',
                                      style: TextStyle(
                                        color: sem.textSecondary,
                                        fontSize: 10.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xs),

                      // Teléfonos y Botonera de Acción
                      Row(
                        children: [
                          // Botón de llamada principal
                          if (cem.tieneTelefono) ...[
                            Expanded(
                              child: SizedBox(
                                height: 34,
                                child: ElevatedButton.icon(
                                  onPressed: () => _llamarNumero(cem.telefonoPrincipal),
                                  icon: const Icon(Icons.call_rounded, size: 14, color: Colors.white),
                                  label: Text(
                                    'Llamar: ${cem.telefonoPrincipal}',
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: sem.foundEmerald,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: AppRadii.inputRadius,
                                    ),
                                    elevation: 0,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),

                            // Botón copiar teléfono
                            SizedBox(
                              width: 34,
                              height: 34,
                              child: IconButton(
                                icon: Icon(
                                  Icons.copy_rounded,
                                  color: sem.textSecondary,
                                  size: 14,
                                ),
                                tooltip: 'Copiar teléfono',
                                padding: EdgeInsets.zero,
                                style: IconButton.styleFrom(
                                  backgroundColor: sem.inputFill,
                                  shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                                  side: BorderSide(
                                    color: sem.borderHairline,
                                    width: AppBorders.hairline,
                                  ),
                                ),
                                onPressed: () => _copiarTexto(cem.telefonoPrincipal, 'Teléfono de ${cem.nombre}'),
                              ),
                            ),
                            const SizedBox(width: 6),

                            // Botón WhatsApp si es celular
                            if (tieneCelular)
                              SizedBox(
                                width: 34,
                                height: 34,
                                child: IconButton(
                                  icon: FaIcon(
                                    FontAwesomeIcons.whatsapp,
                                    color: sem.foundEmerald,
                                    size: 16,
                                  ),
                                  tooltip: 'WhatsApp',
                                  padding: EdgeInsets.zero,
                                  style: IconButton.styleFrom(
                                    backgroundColor: sem.foundEmerald.withValues(alpha: 0.12),
                                    shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                                    side: BorderSide(
                                      color: sem.foundEmerald.withValues(alpha: 0.45),
                                      width: 0.8,
                                    ),
                                  ),
                                  onPressed: () => _abrirWhatsApp(celular, cem.nombre),
                                ),
                              ),
                          ] else ...[
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.xs,
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: sem.surfaceSubtle,
                                  borderRadius: AppRadii.inputRadius,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.phone_disabled_rounded,
                                      size: 13,
                                      color: sem.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Sin teléfono local registrado',
                                      style: TextStyle(
                                        color: sem.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(width: 6),
                          // Botón rápido de emergencia 100
                          SizedBox(
                            height: 34,
                            child: ElevatedButton(
                              onPressed: () => _llamarNumero('100'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: sem.emergencyCrimson.withValues(alpha: 0.12),
                                foregroundColor: sem.emergencyCrimson,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadii.inputRadius,
                                  side: BorderSide(
                                    color: sem.emergencyCrimson,
                                    width: AppBorders.hairline,
                                  ),
                                ),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.phone_in_talk_rounded, size: 13, color: sem.emergencyCrimson),
                                  const SizedBox(width: AppSpacing.xxs),
                                  const Text('100', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Teléfonos alternativos si existen
                      if (cem.telefonos.length > 1) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: AppSpacing.xxs,
                          children: cem.telefonos.skip(1).map((tel) {
                            return InkWell(
                              onTap: () => _llamarNumero(tel),
                              borderRadius: BorderRadius.circular(AppRadii.xs),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: sem.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(AppRadii.xs),
                                  border: Border.all(color: sem.borderHairline),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.phone_in_talk,
                                      size: 10,
                                      color: sem.textMuted,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Alt: $tel',
                                      style: TextStyle(
                                        color: sem.textSecondary,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
          ],
        ),
    );
  }

  Widget _buildEmptyState(AppSemanticTheme sem) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: AppSpacing.lg),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: sem.surfaceSubtle,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.search_off_rounded,
              size: 40,
              color: sem.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No se encontraron sedes CEM',
            style: TextStyle(
              color: sem.textPrimary,
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Intenta seleccionando otro departamento o provincia para encontrar sedes de atención.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton.icon(
            onPressed: _limpiarFiltros,
            icon: const Icon(Icons.clear_all_rounded, size: 16),
            label: const Text('Restablecer Filtros', style: TextStyle(fontSize: 12)),
            style: AppButtonStyles.primaryButtonStyle,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(AppSemanticTheme sem) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: sem.goldAccent),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Cargando Directorio CEM...',
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(AppSemanticTheme sem) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, color: sem.emergencyCrimson, size: 44),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _errorMessage ?? 'Ocurrió un error inesperado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton.icon(
              onPressed: _cargarDirectorio,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reintentar'),
              style: AppButtonStyles.primaryButtonStyle,
            ),
          ],
        ),
      ),
    );
  }
}
