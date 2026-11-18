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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
    final bgColor = isDark ? const Color(0xFF0A0F1D) : const Color(0xFFF8FAFC);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: _isLoading
                  ? _buildLoadingState(isDark)
                  : _errorMessage != null
                      ? _buildErrorState(isDark)
                      : _buildContenido(isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContenido(bool isDark) {
    return Column(
      children: [
        // 🎛️ FILTROS Y BÚSQUEDA COMPACTOS FIJOS (Sticky en la parte superior)
        _buildFiltrosCompactos(isDark),

        const SizedBox(height: 4),

        // 📋 LISTA DESPLAZABLE DE TARJETAS CEM (Espacio maximizado)
        Expanded(
          child: RefreshIndicator(
            onRefresh: _cargarDirectorio,
            color: const Color(0xFFEC4899),
            backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
            child: _cemsFiltrados.isEmpty
                ? _buildEmptyState(isDark)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 60),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    itemCount: _cemsFiltrados.length,
                    itemBuilder: (context, index) {
                      return _buildCemCard(_cemsFiltrados[index], isDark);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  /// Panel Fijo de Búsqueda y Filtros Territoriales CEM
  Widget _buildFiltrosCompactos(bool isDark) {
    final bool tieneFiltrosActivos = _departamentoSeleccionado != null ||
        _provinciaSeleccionada != null ||
        _searchController.text.isNotEmpty;

    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final inputBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    const accentPink = Color(0xFFEC4899);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF160D24) : const Color(0xFFFDF2F8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentPink.withValues(alpha: isDark ? 0.35 : 0.40),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: isDark ? 0.12 : 0.05,
              child: Image.asset(
                AppAssets.textureTacticalDots,
                fit: BoxFit.cover,
                repeat: ImageRepeat.repeat,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Barra de Búsqueda de Centros CEM
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF111827) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? const Color(0xFF374151) : const Color(0xFFCBD5E1),
                      width: 1.1,
                    ),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => _onSearchChanged(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Buscar centro CEM por nombre, distrito o dirección...',
                      hintStyle: TextStyle(
                        color: isDark ? const Color(0xFF6B7280) : const Color(0xFF94A3B8),
                        fontSize: 12,
                      ),
                      prefixIcon: const Icon(Icons.search_rounded, color: accentPink, size: 19),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.cancel_rounded, size: 17),
                              color: isDark ? const Color(0xFF9CA3AF) : const Color(0xFF94A3B8),
                              onPressed: () {
                                _searchController.clear();
                                _aplicarFiltros();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // 2. Fila de Filtros de Departamento y Provincia
                Row(
                  children: [
                    // Selector Departamento
                    Expanded(
                      flex: 6,
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: _departamentoSeleccionado != null
                              ? const Color(0xFF831843)
                              : inputBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _departamentoSeleccionado != null ? accentPink : borderColor,
                            width: _departamentoSeleccionado != null ? 1.4 : 1,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _departamentoSeleccionado,
                            hint: Row(
                              children: [
                                const Icon(Icons.location_on_rounded, size: 14, color: accentPink),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Todo el Perú (240)',
                                    style: TextStyle(
                                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            isExpanded: true,
                            dropdownColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                            icon: const Icon(Icons.arrow_drop_down_rounded, color: accentPink, size: 20),
                            items: [
                              DropdownMenuItem<String>(
                                value: null,
                                child: Text(
                                  'Todo el Perú (240 sedes)',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    fontSize: 12,
                                    fontWeight: _departamentoSeleccionado == null ? FontWeight.bold : FontWeight.normal,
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
                                                ? accentPink
                                                : (isDark ? Colors.white : const Color(0xFF0F172A)),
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
                                          color: isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          '$count',
                                          style: TextStyle(
                                            color: isDark ? Colors.white70 : const Color(0xFF475569),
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
                    const SizedBox(width: 8),

                    // Selector Provincia
                    Expanded(
                      flex: 5,
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: _provinciaSeleccionada != null
                              ? const Color(0xFF9D174D)
                              : (_departamentoSeleccionado == null
                                  ? (isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC))
                                  : inputBg),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _provinciaSeleccionada != null
                                ? accentPink
                                : (_departamentoSeleccionado == null
                                    ? (isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E8F0))
                                    : borderColor),
                            width: _provinciaSeleccionada != null ? 1.4 : 1,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _provinciaSeleccionada,
                            hint: Text(
                              _departamentoSeleccionado == null ? 'Provincia' : 'Todas prov.',
                              style: TextStyle(
                                color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                                fontSize: 11.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            isExpanded: true,
                            dropdownColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                            icon: Icon(
                              Icons.arrow_drop_down_rounded,
                              color: _departamentoSeleccionado == null
                                  ? (isDark ? Colors.white24 : const Color(0xFFCBD5E1))
                                  : accentPink,
                              size: 20,
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: null,
                                child: Text(
                                  'Todas las provincias',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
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
                                          ? accentPink
                                          : (isDark ? Colors.white : const Color(0xFF0F172A)),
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

                const SizedBox(height: 6),

                // 3. Fila de Conteo y Limpiar Filtros
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: accentPink,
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
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (tieneFiltrosActivos)
                      InkWell(
                        onTap: _limpiarFiltros,
                        child: const Text(
                          'Limpiar filtros',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accentPink,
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

  /// Tarjeta CEM con Mockup / Textura Guilloché Oficial y Marca de Agua
  Widget _buildCemCard(CemModel cem, bool isDark) {
    final tieneCelular = cem.tieneCelular;
    final celular = cem.primerCelular;

    final cardGradient = isDark
        ? const [Color(0xFF1E1030), Color(0xFF120820)]
        : const [Color(0xFFFFFFFF), Color(0xFFFDF2F8)];
    const cardBorderColor = Color(0xFFEC4899);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: cardGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cardBorderColor.withValues(alpha: isDark ? 0.35 : 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEC4899).withValues(alpha: isDark ? 0.14 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            // 🎨 Textura Guilloché Mockup de Seguridad en el Fondo
            Positioned.fill(
              child: Opacity(
                opacity: isDark ? 0.07 : 0.035,
                child: Image.asset(
                  AppAssets.textureGuilloche,
                  repeat: ImageRepeat.repeat,
                  fit: BoxFit.cover,
                ),
              ),
            ),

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
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Tira Superior Aurora MIMP
                Container(
                  height: 3.5,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFEC4899), Color(0xFF9333EA)],
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                              color: const Color(0xFF9333EA).withValues(alpha: isDark ? 0.20 : 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF9333EA).withValues(alpha: 0.5), width: 1.0),
                            ),
                            child: const Icon(
                              Icons.health_and_safety_rounded,
                              color: Color(0xFFEC4899),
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
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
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
                                        color: const Color(0xFFEC4899).withValues(alpha: isDark ? 0.20 : 0.12),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: const Color(0xFFEC4899).withValues(alpha: 0.4),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: const Text(
                                        'CEM REGULAR • PROGRAMA AURORA',
                                        style: TextStyle(
                                          color: Color(0xFFF472B6),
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
                              color: isDark ? Colors.white60 : const Color(0xFF64748B),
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
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.4) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (cem.direccion.isNotEmpty) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.location_on_rounded, size: 13, color: Color(0xFFEC4899)),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      '${cem.direccion} • ${(cem.distrito.isNotEmpty ? cem.distrito : cem.provincia).toUpperCase()}',
                                      style: TextStyle(
                                        color: isDark ? Colors.white70 : const Color(0xFF334155),
                                        fontSize: 11,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => _abrirEnlace(cem.googleMapsUrl),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0284C7).withValues(alpha: isDark ? 0.25 : 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.5), width: 0.8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.directions, size: 10, color: Color(0xFF0284C7)),
                                          SizedBox(width: 3),
                                          Text('Mapa', style: TextStyle(color: Color(0xFF0284C7), fontSize: 9.5, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (cem.coordinador.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.person_rounded,
                                    size: 12,
                                    color: isDark ? Colors.white.withValues(alpha: 0.4) : const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Coordinador/a: ${cem.coordinador}',
                                      style: TextStyle(
                                        color: isDark ? Colors.white.withValues(alpha: 0.6) : const Color(0xFF64748B),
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

                      const SizedBox(height: 8),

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
                                  icon: const Icon(Icons.call_rounded, size: 14),
                                  label: Text(
                                    'Llamar: ${cem.telefonoPrincipal}',
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    elevation: 2,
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
                                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                                  size: 14,
                                ),
                                tooltip: 'Copiar teléfono',
                                padding: EdgeInsets.zero,
                                style: IconButton.styleFrom(
                                  backgroundColor: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  side: BorderSide(
                                    color: isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFCBD5E1),
                                    width: 0.8,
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
                                  icon: const FaIcon(
                                    FontAwesomeIcons.whatsapp,
                                    color: Color(0xFF25D366),
                                    size: 16,
                                  ),
                                  tooltip: 'WhatsApp',
                                  padding: EdgeInsets.zero,
                                  style: IconButton.styleFrom(
                                    backgroundColor: const Color(0xFF25D366).withValues(alpha: isDark ? 0.18 : 0.12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    side: BorderSide(color: const Color(0xFF25D366).withValues(alpha: 0.5), width: 0.8),
                                  ),
                                  onPressed: () => _abrirWhatsApp(celular, cem.nombre),
                                ),
                              ),
                          ] else ...[
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.phone_disabled_rounded,
                                      size: 13,
                                      color: isDark ? Colors.white.withValues(alpha: 0.4) : const Color(0xFF94A3B8),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Sin teléfono local registrado',
                                      style: TextStyle(
                                        color: isDark ? Colors.white.withValues(alpha: 0.45) : const Color(0xFF94A3B8),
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
                                backgroundColor: const Color(0xFFE11D48).withValues(alpha: isDark ? 0.25 : 0.12),
                                foregroundColor: const Color(0xFFE11D48),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: const BorderSide(color: Color(0xFFE11D48), width: 1),
                                ),
                                elevation: 0,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.phone_in_talk_rounded, size: 13, color: Color(0xFFE11D48)),
                                  SizedBox(width: 4),
                                  Text('100', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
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
                          runSpacing: 4,
                          children: cem.telefonos.skip(1).map((tel) {
                            return InkWell(
                              onTap: () => _llamarNumero(tel),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.phone_in_talk,
                                      size: 10,
                                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Alt: $tel',
                                      style: TextStyle(
                                        color: isDark ? Colors.white70 : const Color(0xFF334155),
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
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.search_off_rounded,
              size: 40,
              color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No se encontraron sedes CEM',
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Intenta seleccionando otro departamento o provincia para encontrar sedes de atención.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white.withOpacity(0.6) : const Color(0xFF64748B),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _limpiarFiltros,
            icon: const Icon(Icons.clear_all_rounded, size: 16),
            label: const Text('Restablecer Filtros', style: TextStyle(fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEC4899),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFFEC4899)),
          const SizedBox(height: 16),
          Text(
            'Cargando Directorio CEM...',
            style: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xFF475569),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Color(0xFFF43F5E), size: 44),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Ocurrió un error inesperado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF0F172A),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _cargarDirectorio,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reintentar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEC4899),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
