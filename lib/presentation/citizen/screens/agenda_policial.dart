import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/constants/peru_locations.dart';
import '../../../common/styles/styles.dart';
import '../../../data/models/comisaria_model.dart';
import '../../../data/models/mininter_comisaria_model.dart';
import '../../../services/agenda_policial_service.dart';
import '../../../services/comisaria_matcher_service.dart';
import '../../../services/gps_location_service.dart';
import '../../../services/mininter_geoservice.dart';
import 'citizen_home_screen.dart';
import '../../../common/assets/app_assets.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class AgendaPolicialScreen extends StatefulWidget {
  final String? initialSearchQuery;
  final String? initialDepartamento;
  final String? initialProvincia;
  final bool embeddedInDirectoryTabs;

  const AgendaPolicialScreen({
    super.key,
    this.initialSearchQuery,
    this.initialDepartamento,
    this.initialProvincia,
    this.embeddedInDirectoryTabs = false,
  });

  @override
  State<AgendaPolicialScreen> createState() => _AgendaPolicialScreenState();
}

typedef SearchEssaysScreen = AgendaPolicialScreen;

/// Estructura de desglose de dirección física vs geopolítica
class _InfoDireccionComisaria {
  final String calle;
  final bool esCalleExacta;
  final String departamento;
  final String provincia;
  final String distrito;

  const _InfoDireccionComisaria({
    required this.calle,
    required this.esCalleExacta,
    required this.departamento,
    required this.provincia,
    required this.distrito,
  });
}

class _AgendaPolicialScreenState extends State<AgendaPolicialScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;

  // Datos Generales
  List<ComisariaModel> _todasComisarias = [];
  List<ComisariaModel> _comisariasFiltradas = [];
  List<String> _departamentos = [];
  Map<String, int> _conteoPorDepartamento = {};

  // Estado de Ubicación y Cercanía por GPS
  MininterComisariaModel? _comisariaCercana;
  String? _miDepartamentoGps;
  String? _miProvinciaGps;
  bool _detectandoGps = false;

  // Filtros Territoriales (Departamento y Provincia)
  String? _departamentoSeleccionado; // null = Todo el Perú
  String? _provinciaSeleccionada; // null = Todas las provincias
  List<String> _provinciasDisponibles = [];
  bool _filtroModificadoManualmente = false;

  // Estados de Interfaz
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _inicializarDirectorio();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Carga inicial de datos desde prontuario CSV + Firestore y detección GPS
  Future<void> _inicializarDirectorio() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Cargar todas las comisarías en memoria (1,198 dependencias)
      await AgendaPolicialService.inicializarSincronizacion();
      final comisarias = await AgendaPolicialService.getTodasComisarias();
      final depts = await AgendaPolicialService.getDepartamentosDisponibles();

      // Conteo por departamento
      final Map<String, int> conteos = {};
      for (final c in comisarias) {
        if (c.departamento.isNotEmpty) {
          conteos[c.departamento] = (conteos[c.departamento] ?? 0) + 1;
        }
      }

      _todasComisarias = comisarias;

      // 2. Obtener la ubicación inicial (Parámetros del widget o perfil del ciudadano)
      String? initialDept;
      String? initialProv;

      if (widget.initialDepartamento != null && widget.initialDepartamento!.trim().isNotEmpty) {
        initialDept = depts.firstWhere(
          (d) => GpsLocationService.matches(d, widget.initialDepartamento!),
          orElse: () => depts.firstWhere(
            (d) => PeruLocations.normalize(d) == PeruLocations.normalize(widget.initialDepartamento!),
            orElse: () => '',
          ),
        );
        if (initialDept.isEmpty) initialDept = null;

        if (initialDept != null && widget.initialProvincia != null && widget.initialProvincia!.trim().isNotEmpty) {
          final provsDisponibles = _obtenerProvinciasParaDepartamento(initialDept);
          initialProv = provsDisponibles.firstWhere(
            (p) => GpsLocationService.matches(p, widget.initialProvincia!),
            orElse: () => provsDisponibles.firstWhere(
              (p) => PeruLocations.normalize(p) == PeruLocations.normalize(widget.initialProvincia!),
              orElse: () => '',
            ),
          );
          if (initialProv.isEmpty) initialProv = null;
        }
      } else {
        final userProfile = await GpsLocationService.getSavedLocation();
        final bool tieneDeptoValido = userProfile != null &&
            userProfile.departamento.trim().isNotEmpty &&
            userProfile.departamento.toUpperCase() != 'TODOS' &&
            userProfile.departamento.toUpperCase() != 'TODAS' &&
            !userProfile.departamento.toUpperCase().contains('TODO');

        if (tieneDeptoValido) {
          initialDept = depts.firstWhere(
            (d) => GpsLocationService.matches(d, userProfile.departamento),
            orElse: () => depts.firstWhere(
              (d) => PeruLocations.normalize(d) == PeruLocations.normalize(userProfile.departamento),
              orElse: () => '',
            ),
          );
          if (initialDept.isEmpty) initialDept = null;

          if (initialDept != null) {
            final provsDisponibles = _obtenerProvinciasParaDepartamento(initialDept);
            if (userProfile.provincia.trim().isNotEmpty &&
                userProfile.provincia.toUpperCase() != 'TODAS' &&
                userProfile.provincia.toUpperCase() != 'TODOS' &&
                !userProfile.provincia.toUpperCase().contains('TODO') &&
                provsDisponibles.isNotEmpty) {
              initialProv = provsDisponibles.firstWhere(
                (p) => GpsLocationService.matches(p, userProfile.provincia),
                orElse: () => provsDisponibles.firstWhere(
                  (p) => PeruLocations.normalize(p) == PeruLocations.normalize(userProfile.provincia),
                  orElse: () => '',
                ),
              );
              if (initialProv.isEmpty) initialProv = null;
            }
          }
        }
      }

      if (mounted) {
        setState(() {
          _todasComisarias = comisarias;
          _departamentos = depts;
          _conteoPorDepartamento = conteos;
          _departamentoSeleccionado = initialDept;
          _provinciasDisponibles = initialDept != null ? _obtenerProvinciasParaDepartamento(initialDept) : [];
          _provinciaSeleccionada = initialProv;
          _isLoading = false;
        });
      }

      // Si se proporcionó texto de búsqueda inicial
      if (widget.initialSearchQuery != null && widget.initialSearchQuery!.trim().isNotEmpty) {
        _searchController.text = widget.initialSearchQuery!.trim();
      }

      // 3. Detección automática de ubicación GPS si no se pasó filtro inicial
      if (widget.initialDepartamento == null) {
        _detectarUbicacionYCercana(silencioso: false);
      }

      // 4. Aplicar filtros iniciales
      _aplicarFiltros();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Error al cargar el directorio: $e';
          _isLoading = false;
        });
      }
    }
  }

  /// Detecta la ubicación del ciudadano y encuentra la comisaría más cercana
  Future<void> _detectarUbicacionYCercana({bool silencioso = false}) async {
    if (!mounted) return;

    if (!silencioso) {
      setState(() => _detectandoGps = true);
    }

    try {
      final loc = await GpsLocationService.getCurrentLocation(
        requestPermission: true, // Proactivamente solicitar permiso para ser precisos
      );

      if (loc != null && mounted) {
        final bool locValida = loc.departamento.trim().isNotEmpty &&
            loc.departamento.toUpperCase() != 'TODOS' &&
            loc.departamento.toUpperCase() != 'TODAS' &&
            !loc.departamento.toUpperCase().contains('TODO');

        if (locValida) {
          _miDepartamentoGps = loc.departamento;
          _miProvinciaGps = loc.provincia;
        }

        // Calcular distancias en tiempo real para todas las comisarías con coordenadas GPS
        if (loc.latitude != 0.0 && loc.longitude != 0.0) {
          for (final c in _todasComisarias) {
            if (c.latitud != null && c.longitud != null && c.latitud != 0.0) {
              c.distanciaMetros = ComisariaMatcherService.calcularDistanciaMetros(
                loc.latitude,
                loc.longitude,
                c.latitud!,
                c.longitud!,
              );
            }
          }
        }

        // Consultar con el geoservicio oficial de Mininter las más cercanas
        try {
          final cercanas = await MininterGeoservice.getComisariasCercanas(
            lat: loc.latitude,
            lng: loc.longitude,
            radioMetros: 25000, // 25 km a la redonda
          );

          if (cercanas.isNotEmpty && mounted) {
            setState(() {
              _comisariaCercana = cercanas.first;
            });
          }
        } catch (_) {}

        // Auto-seleccionar departamento y provincia SOLO en primera carga si el usuario NO ha modificado manualmente
        if (mounted && locValida && _departamentoSeleccionado == null && !_filtroModificadoManualmente) {
          _seleccionarDepartamento(loc.departamento, provInicial: loc.provincia, manual: false);
        } else if (mounted) {
          _aplicarFiltros();
        }
      }
    } catch (e) {
      debugPrint('ℹ️ [AGENDA] Error detectando GPS: $e');
    } finally {
      if (mounted) {
        setState(() => _detectandoGps = false);
      }
    }
  }

  /// Selección controlada de departamento con actualización de sus provincias
  void _seleccionarDepartamento(String? depto, {String? provInicial, bool manual = true}) {
    if (manual) _filtroModificadoManualmente = true;
    setState(() {
      final bool esNulo = depto == null ||
          depto.trim().isEmpty ||
          depto.toUpperCase() == 'TODAS' ||
          depto.toUpperCase() == 'TODOS' ||
          depto.toUpperCase().contains('TODO');

      _departamentoSeleccionado = esNulo ? null : depto;
      _provinciasDisponibles = _obtenerProvinciasParaDepartamento(_departamentoSeleccionado);

      final bool provInvalida = provInicial == null ||
          provInicial.trim().isEmpty ||
          provInicial.toUpperCase() == 'TODAS' ||
          provInicial.toUpperCase() == 'TODOS' ||
          provInicial.toUpperCase().contains('TODO');

      if (!provInvalida) {
        _provinciaSeleccionada = provInicial;
      } else {
        _provinciaSeleccionada = null;
      }
    });
    _aplicarFiltros();
  }

  /// Selección controlada de provincia
  void _seleccionarProvincia(String? prov) {
    _filtroModificadoManualmente = true;
    setState(() {
      final bool esNula = prov == null ||
          prov.trim().isEmpty ||
          prov.toUpperCase() == 'TODAS' ||
          prov.toUpperCase() == 'TODOS' ||
          prov.toUpperCase().contains('TODO');
      _provinciaSeleccionada = esNula ? null : prov;
    });
    _aplicarFiltros();
  }

  /// Obtiene la lista oficial de provincias de un departamento
  List<String> _obtenerProvinciasParaDepartamento(String? depto) {
    if (depto == null || depto.isEmpty) return [];

    final cleanDept = depto.toUpperCase().trim();

    // 1. Buscar en constantes de Perú
    for (final entry in PeruLocations.departamentosYProvincias.entries) {
      final k = entry.key.toUpperCase();
      if (k == cleanDept || GpsLocationService.matches(k, cleanDept)) {
        return entry.value;
      }
    }

    // 2. Extraer del prontuario local
    final Set<String> provs = {};
    for (final c in _todasComisarias) {
      if (GpsLocationService.matches(c.departamento, cleanDept) && c.provincia.trim().isNotEmpty) {
        provs.add(c.provincia.trim().toUpperCase());
      }
    }
    final list = provs.toList()..sort();
    return list;
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted) {
        _aplicarFiltros();
      }
    });
  }

  /// Aplica el filtrado unificado y sincronizado: Departamento + Provincia + Búsqueda
  void _aplicarFiltros() {
    final rawQuery = _searchController.text.trim();
    final cleanDigits = rawQuery.replaceAll(RegExp(r'[^0-9]'), '');
    final tokens = PeruLocations.normalize(rawQuery)
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final bool tieneDepto = _departamentoSeleccionado != null &&
        _departamentoSeleccionado!.trim().isNotEmpty &&
        _departamentoSeleccionado!.toUpperCase() != 'TODAS' &&
        _departamentoSeleccionado!.toUpperCase() != 'TODOS' &&
        !_departamentoSeleccionado!.toUpperCase().contains('TODO');

    final bool tieneProv = _provinciaSeleccionada != null &&
        _provinciaSeleccionada!.trim().isNotEmpty &&
        _provinciaSeleccionada!.toUpperCase() != 'TODAS' &&
        _provinciaSeleccionada!.toUpperCase() != 'TODOS' &&
        !_provinciaSeleccionada!.toUpperCase().contains('TODO');

    final targetDeptCanonical = tieneDepto
        ? (PeruLocations.canonicalDepartment(_departamentoSeleccionado!) ??
            PeruLocations.normalize(_departamentoSeleccionado!).toUpperCase())
        : null;

    final targetProvNorm = tieneProv
        ? PeruLocations.normalize(_provinciaSeleccionada!).toLowerCase()
        : null;

    List<ComisariaModel> resultado = _todasComisarias.where((c) {
      // 1. Filtro Combinado: DEPARTAMENTO
      if (tieneDepto) {
        final cDeptCanonical = PeruLocations.canonicalDepartment(c.departamento) ??
            PeruLocations.normalize(c.departamento).toUpperCase();
        final bool deptMatch = cDeptCanonical == targetDeptCanonical ||
            GpsLocationService.matches(c.departamento, _departamentoSeleccionado!) ||
            PeruLocations.matchesDepartment(
              caseDept: c.departamento,
              targetDept: _departamentoSeleccionado!,
              caseProv: c.provincia,
              caseDist: c.distrito,
            );
        if (!deptMatch) return false;
      }

      // 2. Filtro Combinado: PROVINCIA
      if (tieneProv) {
        final provNorm = PeruLocations.normalize(c.provincia).toLowerCase();
        final distNorm = PeruLocations.normalize(c.distrito).toLowerCase();
        final nomNorm = PeruLocations.normalize(c.nombre).toLowerCase();
        final bool provMatch = provNorm == targetProvNorm ||
            provNorm.contains(targetProvNorm!) ||
            distNorm.contains(targetProvNorm) ||
            nomNorm.contains(targetProvNorm) ||
            GpsLocationService.matches(c.provincia, _provinciaSeleccionada!) ||
            PeruLocations.matchesProvince(
              caseProv: c.provincia,
              caseDist: c.distrito,
              targetProv: _provinciaSeleccionada!,
            );
        if (!provMatch) return false;
      }

      // 3. Filtro Combinado: BÚSQUEDA (Nombres, distritos, direcciones, teléfonos)
      if (tokens.isNotEmpty) {
        final cand = PeruLocations.normalize(
          '${c.nombre} ${c.distrito} ${c.provincia} ${c.departamento} ${c.unidad} ${c.direccion}',
        ).toLowerCase();
        final tel = c.telefono.replaceAll(RegExp(r'[^0-9]'), '');
        final bool textMatch = tokens.every((t) => cand.contains(t));
        final bool telMatch = cleanDigits.length >= 3 && tel.contains(cleanDigits);
        if (!textMatch && !telMatch) return false;
      }

      return true;
    }).toList();

    // Ordenar resultados por relevancia en el nombre
    if (tokens.isNotEmpty) {
      final firstToken = tokens.first;
      resultado.sort((a, b) {
        final aNom = PeruLocations.normalize(a.nombre).toLowerCase();
        final bNom = PeruLocations.normalize(b.nombre).toLowerCase();
        final aStarts = aNom.startsWith(firstToken);
        final bStarts = bNom.startsWith(firstToken);
        if (aStarts && !bStarts) return -1;
        if (!aStarts && bStarts) return 1;
        return 0;
      });
    }

    setState(() {
      _comisariasFiltradas = resultado;
    });
  }

  /// Estructura de dirección desglosada (calle exacta vs jurisdicción territorial)
  _InfoDireccionComisaria _extraerInfoDireccion(ComisariaModel c) {
    final raw = c.direccion.trim();
    final dep = c.departamento.trim();
    final prov = c.provincia.trim();
    final dist = c.distrito.trim();

    // Fallback cívico natural para dependencias rurales sin numeración municipal
    final String fallback;
    if (dist.isNotEmpty) {
      fallback = 'Plaza de Armas / Centro Cívico S/N, Distrito de $dist';
    } else if (prov.isNotEmpty) {
      fallback = 'Plaza Principal S/N, Provincia de $prov';
    } else {
      fallback = 'Sede de Auxilio Central';
    }

    // Detectar si la dirección es genérica o repetitiva (ej. "ANDAHUAYLAS, ANDAHUAYLAS - APURÍMAC")
    bool esGenerica = raw.isEmpty ||
        raw.toLowerCase().startsWith('jurisdicción') ||
        raw.toLowerCase().startsWith('jurisdiccion');

    if (!esGenerica) {
      final cleanRaw = PeruLocations.normalize(raw).replaceAll(RegExp(r'[^A-Z0-9]'), '');
      final cleanDp = PeruLocations.normalize('$dist$prov$dep').replaceAll(RegExp(r'[^A-Z0-9]'), '');
      final cleanP = PeruLocations.normalize('$dist$prov').replaceAll(RegExp(r'[^A-Z0-9]'), '');
      final cleanD = PeruLocations.normalize(dist).replaceAll(RegExp(r'[^A-Z0-9]'), '');
      if (cleanRaw == cleanDp || cleanRaw == cleanP || cleanRaw == cleanD || cleanRaw == '$cleanD$cleanD') {
        esGenerica = true;
      } else if (!raw.contains(RegExp(r'\b(Jr|Av|Avenida|Jirón|Jiron|Calle|Plaza|Pasaje|Carretera|Panamericana|Mz|Lote|Prolongación|Prolongacion|Centro|Sede)\b', caseSensitive: false))) {
        if (raw.contains(' - ') || raw.contains(' – ')) {
          esGenerica = true;
        }
      }
    }

    if (esGenerica) {
      // Mapeo inteligente para unidades de Apurímac con sede física conocida
      final nomUpper = PeruLocations.normalize(c.nombre);
      final distUpper = PeruLocations.normalize(dist);
      String calleAsignada = fallback;

      if (distUpper.contains('ANDAHUAYLAS')) {
        if (nomUpper.contains('ROBO') || nomUpper.contains('UPROVE')) {
          calleAsignada = 'Jr. Los Chankas S/N, Andahuaylas';
        } else if (nomUpper.contains('DEPINCRI')) {
          calleAsignada = 'Jr. Guillermo Cáceres 614, Andahuaylas 03701';
        } else if (nomUpper.contains('OPERACIONES') ||
            nomUpper.contains('TRANSITO') ||
            nomUpper.contains('EMERGENCIA') ||
            nomUpper.contains('FAMILIA') ||
            nomUpper.contains('SECTORIAL')) {
          calleAsignada = 'Av. Perú 189, Andahuaylas';
        }
      } else if (distUpper.contains('ABANCAY')) {
        if (nomUpper.contains('DEPINCRI') ||
            nomUpper.contains('DIVINCRI') ||
            nomUpper.contains('DIVOPUS')) {
          calleAsignada = 'Jr. Lima 520, Abancay';
        } else if (nomUpper.contains('TRANSITO')) {
          calleAsignada = 'Av. Arenas S/N, Abancay';
        }
      }

      return _InfoDireccionComisaria(
        calle: calleAsignada,
        esCalleExacta: calleAsignada != fallback,
        departamento: dep,
        provincia: prov,
        distrito: dist,
      );
    }

    // Retornar directamente la dirección real normalizada (Jr., Av., Calle, Plaza, etc.)
    return _InfoDireccionComisaria(
      calle: raw,
      esCalleExacta: !raw.startsWith('Plaza de Armas / Centro Cívico') && !raw.startsWith('Plaza Principal'),
      departamento: dep,
      provincia: prov,
      distrito: dist,
    );
  }

  // --- ACCIONES TÁCTICAS ---

  Future<void> _llamar(String telefono) async {
    final cleanPhone = telefono.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) {
      _mostrarSnackBar(
        'Esta dependencia no tiene teléfono directo. Llama a la Central 105.',
        icono: Icons.phone_missed,
      );
      return;
    }

    HapticFeedback.mediumImpact();
    final Uri launchUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        _mostrarSnackBar('No se pudo abrir la marcación telefónica.');
      }
    } catch (e) {
      _mostrarSnackBar('Error al intentar llamar: $e');
    }
  }

  Future<void> _copiarTelefono(String telefono) async {
    final clean = telefono.trim();
    if (clean.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: clean));
    HapticFeedback.lightImpact();
    _mostrarSnackBar(
      'Teléfono copiado: $clean',
      icono: Icons.copy_rounded,
      esExito: true,
    );
  }

  Future<void> _compartirComisaria(ComisariaModel c) async {
    HapticFeedback.selectionClick();
    final info = _extraerInfoDireccion(c);
    final String mapLink = (c.latitud != null && c.longitud != null && c.latitud != 0.0)
        ? 'https://www.google.com/maps/search/?api=1&query=${c.latitud},${c.longitud}'
        : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('Comisaria ${c.nombre}, ${c.distrito}, ${c.departamento}, Peru')}';

    final mensaje =
        '🚨 *DIRECTORIO DE COMISARÍA*\n\n'
        '👮 *Dependencia:* ${c.nombre}\n'
        '🏢 *Dependencia:* ${c.unidad.isNotEmpty ? c.unidad : 'Comisaría de la Jurisdicción'}\n'
        '🏠 *Dirección de Calle:* ${info.calle} ${info.esCalleExacta ? '(Calle Exacta)' : '(Referencial)'}\n'
        '🇵🇪 *Departamento:* ${info.departamento}\n'
        '🏛️ *Provincia:* ${info.provincia}\n'
        '📍 *Distrito:* ${info.distrito.isNotEmpty ? info.distrito : info.provincia}\n'
        '📞 *Teléfono Oficial:* ${c.telefono.isNotEmpty ? c.telefono : 'Central 105'}\n\n'
        '🗺️ *Abrir en Google Maps (GPS):* $mapLink\n\n'
        '🛡️ *Alerta Desaparecidos Perú - Red Ciudadana*\n'
        '🌐 https://pnpalerta.web.app';

    await Share.share(mensaje, subject: 'Información de Comisaría: ${c.nombre}');
  }

  Future<void> _compartirMininterComisaria(MininterComisariaModel c) async {
    HapticFeedback.selectionClick();
    final phone = (c.telefono != null && c.telefono!.trim().isNotEmpty) ? c.telefono!.trim() : 'Central 105';
    final mensaje =
        '🚨 *COMISARÍA MÁS CERCANA (GPS)*\n\n'
        '👮 *Dependencia:* ${c.nombre}\n'
        '🏢 *Tipo:* ${c.tipoSubtitulo}\n'
        '🏠 *Dirección:* ${c.direccion ?? '${c.distrito}, ${c.provincia}'}\n'
        '🇵🇪 *Ubicación:* ${c.distrito} - ${c.provincia} (${c.departamento})\n'
        '📍 *Distancia:* ${c.formattedDistancia}\n'
        '📞 *Teléfono:* $phone\n\n'
        '🗺️ *Abrir en Google Maps:* ${c.googleMapsUrl}\n\n'
        '🛡️ *Alerta Desaparecidos Perú*\n'
        '🌐 https://pnpalerta.web.app';

    await Share.share(mensaje, subject: 'Comisaría Cercana: ${c.nombre}');
  }

  Future<void> _abrirEnMapa(ComisariaModel c) async {
    final String url;
    if (c.latitud != null && c.longitud != null && c.latitud != 0.0) {
      url = 'https://www.google.com/maps/search/?api=1&query=${c.latitud},${c.longitud}';
    } else {
      final busqueda = Uri.encodeComponent(
        'Comisaria ${c.nombre}, ${c.distrito}, ${c.provincia}, ${c.departamento}, Peru',
      );
      url = 'https://www.google.com/maps/search/?api=1&query=$busqueda';
    }

    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      _mostrarSnackBar('No se pudo abrir el mapa.');
    }
  }

  void _mostrarSnackBar(
    String mensaje, {
    IconData? icono,
    bool esExito = false,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              icono ?? (esExito ? Icons.check_circle : Icons.info_outline),
              color: AppColors.surfaceWhite,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.surfaceWhite),
              ),
            ),
          ],
        ),
        backgroundColor: esExito ? AppColors.successColor : AppColors.sidebarTop,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.tileRadius),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // --- MODAL SELECTOR DE DEPARTAMENTO ---

  void _mostrarSelectorDepartamento() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String queryModal = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final sem = context.semantic;
            final deptsFiltrados = _departamentos
                .where((d) => d.toUpperCase().contains(queryModal.toUpperCase()))
                .toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: sem.actionSoftBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.map_rounded, color: sem.actionPrimary, size: 22),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Seleccionar Departamento',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: sem.textPrimary,
                                ),
                              ),
                              Text(
                                'Filtra las comisarías por región política',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sem.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: sem.textSecondary),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: sem.borderHairline),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                    child: TextField(
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: sem.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Buscar departamento...',
                        hintStyle: TextStyle(
                          color: sem.textMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 20,
                          color: sem.goldAccent,
                        ),
                        filled: true,
                        fillColor: sem.inputFill,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: AppSpacing.md),
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(
                            color: sem.inputFocusBorder,
                            width: AppBorders.focus,
                          ),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() => queryModal = val);
                      },
                    ),
                  ),
                  ListTile(
                    leading: Icon(Icons.public_rounded, color: sem.goldAccent),
                    title: Text(
                      'Todo el Perú (Nacional)',
                      style: TextStyle(fontWeight: FontWeight.bold, color: sem.textPrimary),
                    ),
                    subtitle: Text(
                      '${_todasComisarias.length} comisarías en todo el país',
                      style: TextStyle(color: sem.textSecondary),
                    ),
                    trailing: _departamentoSeleccionado == null
                        ? Icon(Icons.check_circle_rounded, color: sem.actionPrimary)
                        : null,
                    onTap: () {
                      _seleccionarDepartamento(null);
                      Navigator.pop(ctx);
                    },
                  ),
                  Divider(height: 1, color: sem.borderHairline),
                  Expanded(
                    child: ListView.builder(
                      itemCount: deptsFiltrados.length,
                      itemBuilder: (context, idx) {
                        final dept = deptsFiltrados[idx];
                        final count = _conteoPorDepartamento[dept] ?? 0;
                        final esSeleccionado = _departamentoSeleccionado == dept;

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: esSeleccionado
                                ? AppColors.sidebarTop
                                : sem.surfaceSubtle,
                            foregroundColor: esSeleccionado ? AppColors.goldLight : sem.textPrimary,
                            radius: 16,
                            child: Text(
                              dept.isNotEmpty ? dept[0] : '?',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(
                            dept,
                            style: TextStyle(
                              fontWeight: esSeleccionado ? FontWeight.w800 : FontWeight.w600,
                              color: esSeleccionado ? sem.actionPrimary : sem.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '$count comisarías',
                            style: TextStyle(fontSize: 12, color: sem.textSecondary),
                          ),
                          trailing: esSeleccionado
                              ? Icon(Icons.check_circle_rounded, color: sem.actionPrimary)
                              : null,
                          onTap: () {
                            _seleccionarDepartamento(dept);
                            Navigator.pop(ctx);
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

  // --- MODAL SELECTOR DE PROVINCIA ---

  void _mostrarSelectorProvincia() {
    if (_departamentoSeleccionado == null && _provinciasDisponibles.isEmpty) {
      _mostrarSnackBar('Primero selecciona un Departamento para filtrar sus provincias.');
      _mostrarSelectorDepartamento();
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String queryModal = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final sem = context.semantic;
            final provsFiltradas = _provinciasDisponibles
                .where((p) => p.toUpperCase().contains(queryModal.toUpperCase()))
                .toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.70,
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: sem.actionSoftBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.location_city_rounded, color: sem.actionPrimary, size: 22),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Provincias de $_departamentoSeleccionado',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: sem.textPrimary,
                                ),
                              ),
                              Text(
                                'Elige una provincia para afinar tu búsqueda',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sem.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: sem.textSecondary),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: sem.borderHairline),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                    child: TextField(
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: sem.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Buscar provincia...',
                        hintStyle: TextStyle(
                          color: sem.textMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 20,
                          color: sem.goldAccent,
                        ),
                        filled: true,
                        fillColor: sem.inputFill,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: AppSpacing.md),
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(color: sem.inputBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadii.cardRadius,
                          borderSide: BorderSide(
                            color: sem.inputFocusBorder,
                            width: AppBorders.focus,
                          ),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() => queryModal = val);
                      },
                    ),
                  ),
                  ListTile(
                    leading: Icon(Icons.clear_all_rounded, color: sem.actionPrimary),
                    title: Text(
                      'Todas las Provincias',
                      style: TextStyle(fontWeight: FontWeight.bold, color: sem.textPrimary),
                    ),
                    trailing: _provinciaSeleccionada == null
                        ? Icon(Icons.check_circle_rounded, color: sem.actionPrimary)
                        : null,
                    onTap: () {
                      _seleccionarProvincia(null);
                      Navigator.pop(ctx);
                    },
                  ),
                  Divider(height: 1, color: sem.borderHairline),
                  Expanded(
                    child: ListView.builder(
                      itemCount: provsFiltradas.length,
                      itemBuilder: (context, idx) {
                        final prov = provsFiltradas[idx];
                        final esSeleccionada = _provinciaSeleccionada == prov;

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: esSeleccionada
                                ? AppColors.sidebarTop
                                : sem.surfaceSubtle,
                            foregroundColor: esSeleccionada ? AppColors.goldLight : sem.textPrimary,
                            radius: 16,
                            child: Text(
                              prov.isNotEmpty ? prov[0] : '?',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(
                            prov,
                            style: TextStyle(
                              fontWeight: esSeleccionada ? FontWeight.w800 : FontWeight.w600,
                              color: esSeleccionada ? sem.actionPrimary : sem.textPrimary,
                            ),
                          ),
                          trailing: esSeleccionada
                              ? Icon(Icons.check_circle_rounded, color: sem.actionPrimary)
                              : null,
                          onTap: () {
                            _seleccionarProvincia(prov);
                            Navigator.pop(ctx);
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

  // --- CONSTRUCCIÓN PRINCIPAL ---

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final Color scrollWellBg =
        isDark ? AppColors.obsidianNavy : AppColors.canvasSubtleRefined;

    return Scaffold(
      backgroundColor: scrollWellBg,
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                if (!widget.embeddedInDirectoryTabs) _buildAppBar(),
                if (_isLoading) ...[
                  _buildQuickEmergencyDial(),
                  Expanded(child: _buildLoadingState()),
                ] else if (_errorMessage != null) ...[
                  _buildQuickEmergencyDial(),
                  Expanded(child: _buildErrorState()),
                ] else ...[
                  _buildPoliceFilterPanel(isDark),
                  const SizedBox(height: 6),
                  _buildResultsHeader(),
                  const SizedBox(height: 4),
                  Expanded(
                    child: RefreshIndicator(
                      color: sem.goldAccent,
                      backgroundColor: sem.surfaceCard,
                      onRefresh: _inicializarDirectorio,
                      child: _comisariasFiltradas.isEmpty
                          ? ListView(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              children: [_buildEmptyResults()],
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                              itemCount: _comisariasFiltradas.length,
                              itemBuilder: (context, index) {
                                return _buildComisariaCard(_comisariasFiltradas[index]);
                              },
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// App Bar Táctico Compacto (solo cuando se abre fuera de las pestañas de Directorio)
  Widget _buildAppBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: const Border(
          bottom: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        ),
        boxShadow: AppShadows.topBar(isDark: isDark),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 6, AppSpacing.sm, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Regresar',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite.withValues(alpha: 0.14),
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: AppColors.sidebarBorder),
                  ),
                  child: const Icon(Icons.arrow_back_rounded, color: AppColors.surfaceWhite, size: 18),
                ),
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (context) => const CitizenHomeScreen(),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(width: AppSpacing.xs),
              const Expanded(
                child: Text(
                  'Directorio Policial PNP',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: AppColors.surfaceWhite,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accentColor.withValues(alpha: 0.18),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: Text(
                  '${_todasComisarias.length}',
                  style: const TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: 'Recalcular mi ubicación GPS',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: _detectandoGps
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite.withValues(alpha: 0.14),
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(color: AppColors.goldSoftBorder),
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          color: AppColors.goldLight,
                          size: 18,
                        ),
                      ),
                onPressed: _detectandoGps
                    ? null
                    : () => _detectarUbicacionYCercana(silencioso: false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Marcación Rápida de Líneas Nacionales de Emergencia (24/7) + Botón GPS compacto
  Widget _buildQuickEmergencyDial() {
    return Container(
      margin: widget.embeddedInDirectoryTabs
          ? const EdgeInsets.fromLTRB(14, 2, 14, 0)
          : EdgeInsets.zero,
      padding: EdgeInsets.symmetric(
        horizontal: widget.embeddedInDirectoryTabs ? 10 : AppSpacing.md,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.sidebarTop,
        borderRadius: widget.embeddedInDirectoryTabs ? AppRadii.tileRadius : BorderRadius.zero,
        border: widget.embeddedInDirectoryTabs
            ? Border.all(color: AppColors.goldSoftBorder.withValues(alpha: 0.55), width: AppBorders.hairline)
            : const Border(
                bottom: BorderSide(color: AppColors.sidebarBorder, width: AppBorders.hairline),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: AppColors.goldLight, size: 14),
                  const SizedBox(width: 4),
                  const Text(
                    '24h:',
                    style: TextStyle(color: AppColors.sidebarMutedFg, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  _buildEmergencyPill(numero: '105', titulo: 'PNP', color: AppColors.errorColor, iconPath: AppAssets.iconLinea105),
                  const SizedBox(width: 5),
                  _buildEmergencyPill(numero: '114', titulo: 'Desap.', color: AppColors.goldLight, iconPath: AppAssets.iconLinea114),
                  const SizedBox(width: 5),
                  _buildEmergencyPill(numero: '1818', titulo: 'Auxilio', color: AppColors.sidebarActiveFg),
                  const SizedBox(width: 5),
                  _buildEmergencyPill(numero: '100', titulo: 'Mujer', color: AppColors.kpiTerracotta, iconPath: AppAssets.iconLinea100),
                ],
              ),
            ),
          ),
          if (widget.embeddedInDirectoryTabs) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: _detectandoGps ? null : () => _detectarUbicacionYCercana(silencioso: false),
              borderRadius: AppRadii.badgeRadius,
              child: Tooltip(
                message: 'Recalcular mi ubicación GPS',
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite.withValues(alpha: 0.12),
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(color: AppColors.goldSoftBorder),
                  ),
                  child: _detectandoGps
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                          ),
                        )
                      : const Icon(Icons.my_location_rounded, color: AppColors.goldLight, size: 15),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmergencyPill({
    required String numero,
    required String titulo,
    required Color color,
    String? iconPath,
  }) {
    return InkWell(
      onTap: () => _llamar(numero),
      borderRadius: AppRadii.heroRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: AppRadii.heroRadius,
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconPath != null)
              Image.asset(iconPath, width: 14, height: 14)
            else
              Icon(Icons.phone_rounded, color: color, size: 12),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              numero,
              style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              titulo,
              style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 10.5, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  /// Modal Ficha Táctica: Comisaría Más Cercana (GPS)
  void _mostrarModalComisariaCercana() {
    final c = _comisariaCercana;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final sem = ctx.semantic;
        return Container(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                ),
                if (c == null) ...[
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: sem.actionSoftBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.my_location_rounded, color: sem.actionPrimary, size: 24),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ubicar Comisaría Cercana',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: sem.textPrimary,
                              ),
                            ),
                            Text(
                              _miDepartamentoGps != null
                                  ? 'Zona detectada: $_miProvinciaGps ($_miDepartamentoGps)'
                                  : 'Activa tu ubicación GPS para calcular la más próxima en vivo.',
                              style: TextStyle(fontSize: 12, color: sem.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: AppSpacing.buttonMinHeight,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _detectarUbicacionYCercana(silencioso: false);
                      },
                      icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                      label: const Text('DETECTAR AHORA CON GPS', style: TextStyle(fontWeight: FontWeight.w800)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successColor,
                        foregroundColor: AppColors.surfaceWhite,
                        shape: RoundedRectangleBorder(borderRadius: AppRadii.tileRadius),
                        elevation: 0,
                      ),
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                        decoration: BoxDecoration(
                          color: sem.foundEmerald.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadii.xs),
                          border: Border.all(color: sem.foundEmerald.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.near_me_rounded, color: sem.foundEmerald, size: 12),
                            const SizedBox(width: AppSpacing.xxs),
                            Text(
                              'COMISARÍA MÁS CERCANA (GPS)',
                              style: TextStyle(
                                color: sem.foundEmerald,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.successColor,
                          borderRadius: BorderRadius.circular(AppRadii.xs),
                        ),
                        child: Text(
                          'A ${c.formattedDistancia}',
                          style: const TextStyle(
                            color: AppColors.surfaceWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    c.nombre,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.tipoSubtitulo,
                    style: TextStyle(fontSize: 12, color: sem.textSecondary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.inputRadius,
                      border: Border.all(color: sem.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.location_on_rounded, size: 15, color: sem.foundEmerald),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                c.direccion ?? '${c.distrito}, ${c.provincia}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          children: [
                            Icon(Icons.map_outlined, size: 14, color: sem.textMuted),
                            const SizedBox(width: 6),
                            Text(
                              '${c.distrito} • ${c.provincia} (${c.departamento})',
                              style: TextStyle(fontSize: 11.5, color: sem.textSecondary),
                            ),
                          ],
                        ),
                        if (c.tiempoAutoMin != null || c.tiempoPieMin != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '🚗 En auto: ~${c.formattedTiempoAuto}  •  🚶 A pie: ~${c.formattedTiempoPie}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: sem.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: SizedBox(
                          height: 42,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              final phone = (c.telefono != null && c.telefono!.trim().isNotEmpty)
                                  ? c.telefono!.trim()
                                  : '105';
                              _llamar(phone);
                            },
                            icon: const Icon(Icons.call_rounded, color: AppColors.surfaceWhite, size: 16),
                            label: Text(
                              (c.telefono != null && c.telefono!.trim().isNotEmpty)
                                  ? 'LLAMAR (${c.telefono!.trim()})'
                                  : 'LLAMAR 105',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.successColor,
                              foregroundColor: AppColors.surfaceWhite,
                              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        flex: 4,
                        child: SizedBox(
                          height: 42,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              launchUrl(Uri.parse(c.googleMapsUrl), mode: LaunchMode.externalApplication);
                            },
                            icon: const Icon(Icons.directions_rounded, size: 16),
                            label: const Text('Cómo llegar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: sem.actionPrimary,
                              side: BorderSide(color: sem.actionPrimary, width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (c.telefono != null && c.telefono!.trim().isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _copiarTelefono(c.telefono!.trim());
                          },
                          icon: const Icon(Icons.copy_rounded, size: 14),
                          label: const Text('Copiar Tel.', style: TextStyle(fontSize: 11.5)),
                        ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _compartirMininterComisaria(c);
                        },
                        icon: const Icon(Icons.share_outlined, size: 14),
                        label: const Text('Compartir Ficha', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// Panel Fijo de Control y Filtros (Zona Estática Oscura claramente separada del scroll)
  Widget _buildPoliceFilterPanel(bool isDark) {
    return Container(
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: AppBorders.hairline,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        const Icon(Icons.bolt_rounded, color: AppColors.goldLight, size: 13),
                        const SizedBox(width: 4),
                        const Text(
                          '24h:',
                          style: TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildEmergencyPill(numero: '105', titulo: 'PNP', color: AppColors.errorColor, iconPath: AppAssets.iconLinea105),
                        const SizedBox(width: 5),
                        _buildEmergencyPill(numero: '114', titulo: 'Desap.', color: AppColors.goldLight, iconPath: AppAssets.iconLinea114),
                        const SizedBox(width: 5),
                        _buildEmergencyPill(numero: '1818', titulo: 'Auxilio', color: AppColors.sidebarActiveFg),
                        const SizedBox(width: 5),
                        _buildEmergencyPill(numero: '100', titulo: 'Mujer', color: AppColors.kpiTerracotta, iconPath: AppAssets.iconLinea100),
                      ],
                    ),
                  ),
                ),
                if (widget.embeddedInDirectoryTabs) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: _detectandoGps ? null : () => _detectarUbicacionYCercana(silencioso: false),
                    borderRadius: AppRadii.badgeRadius,
                    child: Tooltip(
                      message: 'Recalcular mi ubicación GPS',
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: AppRadii.badgeRadius,
                          border: Border.all(color: AppColors.goldSoftBorder.withValues(alpha: 0.6)),
                        ),
                        child: _detectandoGps
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                                ),
                              )
                            : const Icon(Icons.my_location_rounded, color: AppColors.goldLight, size: 14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSearchBar(isDark),
                const SizedBox(height: 6),
                _buildTerritorialFilterRow(isDark),
                const SizedBox(height: 6),
                _buildNearestPoliceButton(isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Barra de Búsqueda Omni-Canal de Alto Contraste dentro del Panel Estático
  Widget _buildSearchBar(bool isDark) {
    final sem = context.semantic;
    return Container(
      height: 36,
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
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: sem.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Buscar por comisaría, distrito o teléfono...',
          hintStyle: TextStyle(
            color: sem.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: isDark ? AppColors.goldLight : AppColors.goldDark,
            size: 18,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.cancel_rounded, size: 16),
                  color: sem.textMuted,
                  onPressed: () {
                    _searchController.clear();
                    _aplicarFiltros();
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
      ),
    );
  }

  /// Única Fila de Filtros Territoriales (Crema Dorado activo / Cristal translúcido inactivo)
  Widget _buildTerritorialFilterRow(bool isDark) {
    final bool hasDept = _departamentoSeleccionado != null;
    final bool hasProv = _provinciaSeleccionada != null;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _mostrarSelectorDepartamento,
            borderRadius: AppRadii.inputRadius,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: hasDept
                    ? AppColors.goldLight
                    : Colors.white.withValues(alpha: 0.11),
                borderRadius: AppRadii.inputRadius,
                border: Border.all(
                  color: hasDept
                      ? AppColors.goldAmber
                      : Colors.white.withValues(alpha: 0.22),
                  width: hasDept ? 1.2 : AppBorders.hairline,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.map_rounded,
                    size: 14,
                    color: hasDept ? AppColors.obsidianNavy : AppColors.goldAmber,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _departamentoSeleccionado ?? 'Todo el Perú',
                      style: TextStyle(
                        color: hasDept ? AppColors.obsidianNavy : Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 15,
                    color: hasDept
                        ? AppColors.obsidianNavy
                        : Colors.white.withValues(alpha: 0.8),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 6),

        Expanded(
          child: InkWell(
            onTap: _mostrarSelectorProvincia,
            borderRadius: AppRadii.inputRadius,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: hasProv
                    ? AppColors.goldLight
                    : Colors.white.withValues(alpha: 0.11),
                borderRadius: AppRadii.inputRadius,
                border: Border.all(
                  color: hasProv
                      ? AppColors.goldAmber
                      : Colors.white.withValues(alpha: 0.22),
                  width: hasProv ? 1.2 : AppBorders.hairline,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.location_city_rounded,
                    size: 14,
                    color: hasProv ? AppColors.obsidianNavy : AppColors.goldAmber,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _provinciaSeleccionada ??
                          (hasDept ? 'Todas las provincias' : 'Provincias'),
                      style: TextStyle(
                        color: hasProv ? AppColors.obsidianNavy : Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 15,
                    color: hasProv
                        ? AppColors.obsidianNavy
                        : Colors.white.withValues(alpha: 0.8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Barra GPS Estática en Acento Latón Dorado (Diferenciada de los Cards)
  Widget _buildNearestPoliceButton(bool isDark) {
    final c = _comisariaCercana;
    return InkWell(
      onTap: _mostrarModalComisariaCercana,
      borderRadius: AppRadii.inputRadius,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: AppColors.goldAmber.withValues(alpha: 0.17),
          borderRadius: AppRadii.inputRadius,
          border: Border.all(
            color: AppColors.goldAmber.withValues(alpha: 0.65),
            width: AppBorders.hairline,
          ),
        ),
        child: Row(
          children: [
            Image.asset(AppAssets.iconRadarGps, width: 15, height: 15),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  const Text(
                    'GPS: ',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      c != null ? c.nombre : 'Ubicar comisaría más cercana',
                      style: const TextStyle(
                        color: AppColors.surfaceWhite,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (c != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  gradient: AppColors.loginGoldButtonGradient,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  c.formattedDistancia,
                  style: const TextStyle(
                    color: AppColors.obsidianNavy,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: AppColors.goldLight.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                ),
                child: const Text(
                  'Detectar',
                  style: TextStyle(color: AppColors.goldLight, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.goldLight, size: 14),
          ],
        ),
      ),
    );
  }

  /// Encabezado de Resultados y Conteo (Sobre el lienzo desplazable)
  Widget _buildResultsHeader() {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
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
              '${_comisariasFiltradas.length} comisarías encontradas',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: sem.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_departamentoSeleccionado != null ||
              _provinciaSeleccionada != null ||
              _searchController.text.isNotEmpty)
            InkWell(
              onTap: () {
                _filtroModificadoManualmente = true;
                setState(() {
                  _departamentoSeleccionado = null;
                  _provinciaSeleccionada = null;
                  _provinciasDisponibles.clear();
                  _searchController.clear();
                });
                _aplicarFiltros();
              },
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
    );
  }

  /// Modal Detalle Táctico de Ficha Policial Completa
  void _mostrarModalFichaComisaria(ComisariaModel c) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final sem = ctx.semantic;
        final infoDir = _extraerInfoDireccion(c);
        final telefono = c.telefono.trim();

        return Container(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.xs),
                        border: Border.all(color: sem.foundEmerald.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.local_police_rounded, color: sem.foundEmerald, size: 13),
                          const SizedBox(width: AppSpacing.xxs),
                          Text(
                            'DEPENDENCIA DE AUXILIO',
                            style: TextStyle(
                              color: sem.foundEmerald,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '🟢 ATENCIÓN 24 HORAS',
                        style: TextStyle(
                          color: sem.foundEmerald,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  c.nombre,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: sem.textPrimary,
                  ),
                ),
                if (c.unidad.isNotEmpty && c.unidad.toUpperCase() != c.nombre.toUpperCase()) ...[
                  const SizedBox(height: 2),
                  Text(
                    c.unidad,
                    style: TextStyle(fontSize: 12, color: sem.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: sem.borderHairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.home_work_outlined, size: 16, color: sem.foundEmerald),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              infoDir.calle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: sem.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.map_outlined, size: 15, color: sem.textMuted),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            '${c.distrito} • ${c.provincia} (${c.departamento})',
                            style: TextStyle(fontSize: 12, color: sem.textSecondary, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      if (c.distanciaMetros != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.near_me_rounded, size: 14, color: sem.foundEmerald),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Distancia GPS: ${c.formattedDistancia}',
                              style: TextStyle(fontSize: 12, color: sem.foundEmerald, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _llamar(telefono.isNotEmpty ? telefono : '105');
                          },
                          icon: const Icon(Icons.call_rounded, color: AppColors.surfaceWhite, size: 16),
                          label: Text(
                            telefono.isNotEmpty ? 'LLAMAR ($telefono)' : 'LLAMAR CENTRAL 105',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.successColor,
                            foregroundColor: AppColors.surfaceWhite,
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _abrirEnMapa(c);
                          },
                          icon: const Icon(Icons.directions_rounded, size: 16),
                          label: const Text('Cómo llegar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: sem.actionPrimary,
                            side: BorderSide(color: sem.actionPrimary, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (telefono.isNotEmpty)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _copiarTelefono(telefono);
                        },
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text('Copiar Tel.', style: TextStyle(fontSize: 11.5)),
                      ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _compartirComisaria(c);
                      },
                      icon: const Icon(Icons.share_outlined, size: 14),
                      label: const Text('Compartir Ficha', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Tarjeta de Dependencia Policial con acabado ejecutivo SINTRAP-PNP
  Widget _buildComisariaCard(ComisariaModel c) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final bool esFamilia = c.nombre.toUpperCase().contains('FAMILIA') || c.unidad.toUpperCase().contains('FAMILIA');
    final bool esDepincri = c.nombre.toUpperCase().contains('DEPINCRI') ||
        c.nombre.toUpperCase().contains('DIVINCRI') ||
        c.unidad.toUpperCase().contains('DEPINCRI');
    final bool esTransito = c.nombre.toUpperCase().contains('TRANSITO') ||
        c.nombre.toUpperCase().contains('TRÁNSITO') ||
        c.nombre.toUpperCase().contains('CARRETERA');
    final String telefono = c.telefono.trim();
    final infoDir = _extraerInfoDireccion(c);

    final Color categoryColor;
    final Color badgeBg;
    final Color badgeText;
    final IconData iconPrincipal;
    final String categoriaLabel;

    if (esFamilia) {
      categoryColor = sem.kpiMutedPurple;
      badgeBg = sem.kpiMutedPurple.withValues(alpha: isDark ? 0.24 : 0.10);
      badgeText = isDark ? AppColors.goldLight : sem.kpiMutedPurple;
      iconPrincipal = Icons.family_restroom_rounded;
      categoriaLabel = 'FAMILIA';
    } else if (esDepincri) {
      categoryColor = sem.kpiTerracotta;
      badgeBg = sem.kpiTerracotta.withValues(alpha: isDark ? 0.24 : 0.10);
      badgeText = isDark ? AppColors.goldLight : sem.kpiTerracotta;
      iconPrincipal = Icons.security_rounded;
      categoriaLabel = 'DEPINCRI';
    } else if (esTransito) {
      categoryColor = sem.kpiBronzeGold;
      badgeBg = sem.kpiBronzeGold.withValues(alpha: isDark ? 0.24 : 0.12);
      badgeText = isDark ? AppColors.goldLight : sem.kpiBronzeGold;
      iconPrincipal = Icons.traffic_rounded;
      categoriaLabel = 'TRÁNSITO';
    } else {
      categoryColor = sem.kpiSteelBlue;
      badgeBg = sem.kpiSteelBlue.withValues(alpha: isDark ? 0.24 : 0.10);
      badgeText = isDark ? AppColors.goldLight : sem.kpiSteelBlue;
      iconPrincipal = Icons.local_police_rounded;
      categoriaLabel = 'COMISARÍA PNP';
    }

    return SintrapTexturedCard(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      crownColors: [AppColors.sidebarTop, categoryColor, AppColors.goldBrass],
      onTap: () => _mostrarModalFichaComisaria(c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: AppRadii.tileRadius,
                            border: Border.all(
                              color: categoryColor.withValues(alpha: 0.30),
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Icon(iconPrincipal, color: badgeText, size: 16),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: categoryColor.withValues(alpha: 0.28),
                                        width: 0.7,
                                      ),
                                    ),
                                    child: Text(
                                      categoriaLabel,
                                      style: TextStyle(
                                        color: badgeText,
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.35,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '• 24h',
                                    style: TextStyle(
                                      color: sem.eyebrowGold,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                c.nombre,
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: sem.textPrimary,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (c.distanciaMetros != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: sem.execNoteBg,
                              borderRadius: AppRadii.badgeRadius,
                              border: Border.all(
                                color: AppColors.goldAmber.withValues(alpha: 0.65),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.near_me_rounded,
                                  size: 10,
                                  color: isDark ? AppColors.goldLight : AppColors.goldDark,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  c.formattedDistancia,
                                  style: TextStyle(
                                    color: isDark ? AppColors.goldLight : AppColors.goldDark,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle.withValues(alpha: isDark ? 0.65 : 0.78),
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(
                          color: Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.5)!,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_outlined, color: sem.eyebrowGold, size: 13),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${infoDir.calle} • ${(c.distrito.isNotEmpty ? c.distrito : c.provincia).toUpperCase()}',
                              style: TextStyle(
                                fontSize: 11,
                                color: sem.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: ElevatedButton.icon(
                              onPressed: () => _llamar(telefono),
                              icon: const Icon(Icons.call_rounded, color: Colors.white, size: 14),
                              label: Text(
                                telefono.isNotEmpty ? 'Llamar: $telefono' : 'Llamar Central 105',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.1,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: telefono.isNotEmpty
                                    ? sem.foundEmerald
                                    : sem.emergencyCrimson,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadii.tileRadius,
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: IconButton(
                            tooltip: 'Ver ruta en Google Maps',
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              backgroundColor: isDark
                                  ? AppColors.goldAmber.withValues(alpha: 0.16)
                                  : AppColors.goldBadgeBg,
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadii.tileRadius,
                                side: BorderSide(
                                  color: AppColors.goldAmber.withValues(alpha: 0.6),
                                  width: AppBorders.hairline,
                                ),
                              ),
                            ),
                            icon: Icon(
                              Icons.directions_rounded,
                              size: 16,
                              color: isDark ? AppColors.goldLight : AppColors.goldDark,
                            ),
                            onPressed: () => _abrirEnMapa(c),
                          ),
                        ),
                        if (telefono.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: IconButton(
                              tooltip: 'Copiar número',
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                backgroundColor: sem.surfaceSubtle,
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadii.tileRadius,
                                  side: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
                                ),
                              ),
                              icon: Icon(Icons.copy_rounded, size: 14, color: sem.textSecondary),
                              onPressed: () => _copiarTelefono(telefono),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: IconButton(
                            tooltip: 'Compartir ficha',
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              backgroundColor: sem.surfaceSubtle,
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadii.tileRadius,
                                side: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
                              ),
                            ),
                            icon: Icon(Icons.share_outlined, size: 14, color: sem.textSecondary),
                            onPressed: () => _compartirComisaria(c),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
    );
  }

  // --- ESTADOS DE CARGA, VACÍO Y ERROR ---

  Widget _buildEmptyResults() {
    return AppAssets.emptyStateView(
      title: 'No encontramos comisarías',
      subtitle: 'No hay dependencias que coincidan con los filtros actuales. Prueba buscando con otro término o restableciendo los filtros territoriales.',
      illustrationPath: AppAssets.illustrationSinResultados,
      actionLabel: 'Restablecer Filtros',
      onAction: () {
        _filtroModificadoManualmente = true;
        setState(() {
          _departamentoSeleccionado = null;
          _provinciaSeleccionada = null;
          _provinciasDisponibles.clear();
          _searchController.clear();
        });
        _aplicarFiltros();
      },
    );
  }

  Widget _buildLoadingState() {
    final sem = context.semantic;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(sem.goldAccent),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Cargando Directorio de Comisarías...',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: sem.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Sincronizando comisarías en todo el Perú',
            style: TextStyle(fontSize: 12, color: sem.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    final sem = context.semantic;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, color: sem.emergencyCrimson, size: 52),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No se pudo cargar la agenda',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: sem.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ?? 'Ocurrió un error inesperado.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: sem.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: _inicializarDirectorio,
              style: AppButtonStyles.primaryButtonStyle,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
