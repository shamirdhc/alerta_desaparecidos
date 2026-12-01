import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:url_launcher/url_launcher.dart';

import 'package:alerta_desaparecidos/common/styles/styles.dart';
import 'package:alerta_desaparecidos/data/models/mininter_comisaria_model.dart';
import 'package:alerta_desaparecidos/helpers/share_helper.dart';
import 'package:alerta_desaparecidos/services/mininter_geoservice.dart';
import 'package:alerta_desaparecidos/services/gps_location_service.dart';
import 'package:alerta_desaparecidos/services/comisaria_matcher_service.dart';
import 'package:alerta_desaparecidos/common/constants/peru_locations.dart';
import 'package:alerta_desaparecidos/core/performance/adaptive_performance_service.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class ComisariasScreen extends StatefulWidget {
  final bool isActive;
  final String? initialSearchQuery;
  final String? initialDepartamento;
  final String? initialDistrito;

  const ComisariasScreen({
    super.key,
    this.isActive = true,
    this.initialSearchQuery,
    this.initialDepartamento,
    this.initialDistrito,
  });

  @override
  State<ComisariasScreen> createState() => _ComisariasScreenState();
}

class _ComisariasScreenState extends State<ComisariasScreen>
    with TickerProviderStateMixin {
  // Controladores
  final MapController _mapController = MapController();
  final PageController _pageController = PageController(viewportFraction: 0.88);
  final TextEditingController _searchController = TextEditingController();

  // Animaciones de radar y pulso
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _radarRotateController;

  // Estado de ubicación y mapa
  LatLng? _userLocation;
  bool _isLoading = true;
  bool _viewAsList = false;
  String _mapStyle = 'streets'; // 'streets' | 'satellite' | 'dark'
  StreamSubscription<Position>? _posStreamSub;
  bool _actualizandoGps = false;
  String _ubicacionLabel = 'Detectando ubicación...';
  LocationSource _locationSource = LocationSource.nationalDefault;
  LatLng? _centroMapaActual;

  // Datos
  List<MininterComisariaModel> _comisarias = [];
  MininterComisariaModel? _selectedComisaria;
  double _radioMetros = 5000; // 5 km por defecto
  TipoComisaria? _filtroTipo;
  bool _isCardMinimized = false; // Control de tarjeta minimizada flotante

  // Variables de ruteo callejero real (OSRM - recorridos reales por calles y curvas)
  List<LatLng> _puntosRutaCallejera = [];
  bool _calculandoRuta = false;
  bool _modoRutaAuto = true; // true: auto, false: peatonal
  RutaCallejeraModel? _rutaActual;
  int _rutaRequestId = 0;



  // Matriz de color para convertir OpenStreetMap a modo táctico azul medianoche / ciberpolicía sin marcas de agua ni API key
  static const List<double> _darkTacticalMatrix = <double>[
    -0.45,  0.00,  0.00, 0.0, 115.0,
     0.00, -0.65,  0.00, 0.0, 166.0,
     0.00,  0.00, -0.85, 0.0, 237.0,
     0.00,  0.00,  0.00, 1.0,   0.0,
  ];

  // Ubicación por defecto de Perú (Plaza Mayor de Lima / Centro Histórico)
  static const LatLng _defaultPeruLocation = LatLng(-12.046374, -77.042793);



  @override
  void initState() {
    super.initState();

    // Pulso constante para la baliza del usuario (adaptado a gama del equipo)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    AdaptivePerformanceService.repeatIfAmbient(_pulseController, reverse: true, restValue: 0.4);
    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );

    // Rotación del escáner de radar en carga
    _radarRotateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    AdaptivePerformanceService.repeatIfAmbient(_radarRotateController);

    _inicializarUbicacionYComisarias();
  }

  @override
  void dispose() {
    _posStreamSub?.cancel();
    _pulseController.dispose();
    _radarRotateController.dispose();
    _mapController.dispose();
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ComisariasScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // El GPS ya NO se actualiza automáticamente al cambiar de pestaña;
    // la actualización del recorrido y posición es 100% manual a petición del usuario.
  }

  /// Obtiene o refresca coordenadas con jerarquía robusta (GPS Sensor -> Perfil Guardado -> Selección Manual -> Centroide Nacional)
  Future<void> _refrescarUbicacionGpsReal({
    bool centrarMapa = true,
    bool forceCenter = true,
    bool mostrarFeedback = false,
  }) async {
    if (_actualizandoGps) return;
    setState(() => _actualizandoGps = true);

    LatLng? nuevaCoord;
    bool gpsConseguido = false;
    String label = _ubicacionLabel;
    LocationSource source = _locationSource;

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      LocationPermission permission = await Geolocator.checkPermission();

      if (!serviceEnabled && mostrarFeedback) {
        _mostrarDialogoPermiso(
          titulo: 'Servicio de GPS Desactivado',
          mensaje:
              'El sensor de ubicación está apagado en tu dispositivo. Puedes activarlo o seleccionar tu ciudad manualmente sin necesidad de GPS.',
          esServicioDesactivado: true,
        );
      } else if (permission == LocationPermission.deniedForever && mostrarFeedback) {
        _mostrarDialogoPermiso(
          titulo: 'Permiso de Ubicación Bloqueado',
          mensaje:
              'El navegador o dispositivo tiene bloqueado el permiso de ubicación. Puedes habilitarlo en ajustes o seleccionar tu ciudad manualmente.',
          esBloqueoPermanente: true,
        );
      } else {
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }

        if (permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always) {
          // Intento 1: Alta precisión en vivo con timeout de 6 segundos
          try {
            final position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 6),
              ),
            );
            nuevaCoord = LatLng(position.latitude, position.longitude);
            gpsConseguido = true;
            source = LocationSource.gpsSensor;
            label = 'GPS en vivo';
          } catch (_) {
            // Intento 2: Última posición registrada por el sensor
            final lastPos = await Geolocator.getLastKnownPosition();
            if (lastPos != null) {
              nuevaCoord = LatLng(lastPos.latitude, lastPos.longitude);
              gpsConseguido = true;
              source = LocationSource.gpsSensor;
              label = 'GPS (Última conocida)';
            }
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ [GPS] Error consultando sensor de ubicación: $e');
    }

    // Fallback jerárquico inteligente si no hubo señal GPS
    if (!gpsConseguido) {
      final saved = await GpsLocationService.getSavedLocation();
      if (saved != null &&
          saved.departamento.trim().isNotEmpty &&
          saved.departamento != 'TODOS' &&
          saved.departamento != 'TODAS') {
        nuevaCoord = LatLng(saved.latitude, saved.longitude);
        source = saved.source;
        label = saved.provincia.isNotEmpty
            ? '${saved.provincia}, ${saved.departamento}'
            : saved.departamento;
      } else {
        nuevaCoord = _defaultPeruLocation;
        source = LocationSource.nationalDefault;
        label = 'Lima Centro (Predeterminada)';
      }
    }

    final coordDefinitiva = nuevaCoord ?? _userLocation ?? _defaultPeruLocation;

    // Actualizar perfil de ubicación si obtuvimos GPS real
    if (gpsConseguido && nuevaCoord != null) {
      GpsLocationService.saveCoordinates(
        latitud: nuevaCoord.latitude,
        longitud: nuevaCoord.longitude,
      );
    }

    if (mounted) {
      setState(() {
        _userLocation = coordDefinitiva;
        _actualizandoGps = false;
        _ubicacionLabel = label;
        _locationSource = source;
      });

      if (centrarMapa || forceCenter) {
        try {
          _mapController.move(coordDefinitiva, 15.2);
        } catch (_) {}
      }

      if (mostrarFeedback && mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  gpsConseguido ? Icons.gps_fixed_rounded : Icons.location_city_rounded,
                  color: gpsConseguido ? AppColors.successColor : AppColors.goldLight,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    gpsConseguido
                        ? 'Ubicación GPS precisa actualizada'
                        : 'Mostrando comisarías en: $label',
                    style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.sidebarTop,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.tileRadius,
              side: BorderSide(
                color: gpsConseguido ? AppColors.successColor : AppColors.goldSoftBorder,
                width: AppBorders.hairline,
              ),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }

    await _cargarComisarias(lat: coordDefinitiva.latitude, lng: coordDefinitiva.longitude);
    if (gpsConseguido) _iniciarSeguimientoGpsAutomatico();
  }

  void _iniciarSeguimientoGpsAutomatico() {
    _posStreamSub?.cancel();
    try {
      _posStreamSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 25,
        ),
      ).listen((pos) {
        if (!mounted) return;
        final nuevaCoord = LatLng(pos.latitude, pos.longitude);
        final movio = _userLocation == null ||
            const Distance().as(LengthUnit.Meter, _userLocation!, nuevaCoord) >= 25;
        if (movio) {
          setState(() {
            _userLocation = nuevaCoord;
          });
          if (_comisarias.isNotEmpty) {
            final masCercana = _selectedComisaria ?? _comisarias.first;
            _trazarRutaA(masCercana);
          }
        }
      });
    } catch (_) {}
  }

  /// Diálogo pedagógico cuando el GPS está apagado o bloqueado
  void _mostrarDialogoPermiso({
    required String titulo,
    required String mensaje,
    bool esServicioDesactivado = false,
    bool esBloqueoPermanente = false,
  }) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.sidebarTop,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: const BorderSide(color: AppColors.goldSoftBorder, width: 1.2),
        ),
        title: Row(
          children: [
            const Icon(Icons.location_disabled_rounded, color: AppColors.goldLight, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  color: AppColors.surfaceWhite,
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: AppColors.sidebarMutedFg, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _mostrarSelectorCiudad();
            },
            child: const Text(
              'Elegir ciudad manual',
              style: TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogCtx);
              if (esServicioDesactivado) {
                await Geolocator.openLocationSettings();
              } else if (esBloqueoPermanente) {
                await Geolocator.openAppSettings();
              }
            },
            style: AppButtonStyles.goldButtonStyle,
            child: const Text('Abrir Ajustes'),
          ),
        ],
      ),
    );
  }

  /// Modal para seleccionar Departamento y Provincia manualmente sin depender del GPS
  void _mostrarSelectorCiudad() {
    String tempDept = _ubicacionLabel.contains(',')
        ? _ubicacionLabel.split(',').last.trim()
        : 'LIMA';
    final normalizedTempDept = PeruLocations.departamentos.firstWhere(
      (d) => PeruLocations.normalize(d) == PeruLocations.normalize(tempDept),
      orElse: () => 'LIMA',
    );
    String selectedDept = normalizedTempDept;
    List<String> provincias = PeruLocations.getProvincias(selectedDept);
    String selectedProv = provincias.isNotEmpty ? provincias.first : 'Lima';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
              child: Container(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
                decoration: const BoxDecoration(
                  color: AppColors.sidebarTop,
                  border: Border(top: BorderSide(color: AppColors.goldSoftBorder, width: 1.5)),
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
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.sidebarBorder,
                            borderRadius: AppRadii.pillRadius,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppColors.accentColor.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.goldSoftBorder),
                            ),
                            child: const Icon(Icons.location_city_rounded, color: AppColors.goldLight, size: 20),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Seleccionar Ciudad o Región',
                                  style: TextStyle(
                                    color: AppColors.surfaceWhite,
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Ubica comisarías y dependencias sin necesidad de GPS',
                                  style: TextStyle(color: AppColors.sidebarMutedFg, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'DEPARTAMENTO',
                        style: TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.sidebarMid,
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(color: AppColors.sidebarBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: selectedDept,
                            isExpanded: true,
                            dropdownColor: AppColors.sidebarMid,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.goldLight),
                            items: PeruLocations.departamentos.map((d) {
                              return DropdownMenuItem(
                                value: d,
                                child: Text(d, style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 14)),
                              );
                            }).toList(),
                            onChanged: (newDept) {
                              if (newDept != null) {
                                setModalState(() {
                                  selectedDept = newDept;
                                  provincias = PeruLocations.getProvincias(newDept);
                                  selectedProv = provincias.isNotEmpty ? provincias.first : 'Lima';
                                });
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'PROVINCIA',
                        style: TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.sidebarMid,
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(color: AppColors.sidebarBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: selectedProv,
                            isExpanded: true,
                            dropdownColor: AppColors.sidebarMid,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.goldLight),
                            items: provincias.map((p) {
                              return DropdownMenuItem(
                                value: p,
                                child: Text(p, style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 14)),
                              );
                            }).toList(),
                            onChanged: (newProv) {
                              if (newProv != null) {
                                setModalState(() => selectedProv = newProv);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                final manualResult = GpsLocationService.fromManualSelection(selectedDept, selectedProv);
                                await GpsLocationService.saveLocation(manualResult.departamento, manualResult.provincia);
                                if (mounted) {
                                  setState(() {
                                    _userLocation = LatLng(manualResult.latitude, manualResult.longitude);
                                    _locationSource = LocationSource.manualSelection;
                                    _ubicacionLabel = '${manualResult.provincia}, ${manualResult.departamento}';
                                  });
                                  try {
                                    _mapController.move(_userLocation!, 15.0);
                                  } catch (_) {}
                                  await _cargarComisarias(lat: _userLocation!.latitude, lng: _userLocation!.longitude);
                                }
                              },
                              icon: const Icon(Icons.search_rounded, size: 18),
                              label: const Text('Ver comisarías en esta zona', style: TextStyle(fontWeight: FontWeight.bold)),
                              style: AppButtonStyles.goldButtonStyle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }



  /// Inicialización de arranque
  Future<void> _inicializarUbicacionYComisarias() async {
    await _refrescarUbicacionGpsReal(forceCenter: true);
    if (widget.initialSearchQuery != null && widget.initialSearchQuery!.trim().isNotEmpty) {
      final q = widget.initialSearchQuery!.trim();
      _searchController.text = q;
      await _ejecutarBusquedaTexto(q);
    }
  }

  /// Consulta dependencias policiales cercanas en tiempo real.
  /// Comienza buscando en 5 km; si no encuentra ninguna comisaría, amplía 5 km más (10 km, 15 km...)
  /// sucesivamente hasta encontrar las dependencias policiales más cercanas.
  Future<void> _cargarComisarias({
    required double lat,
    required double lng,
  }) async {
    setState(() => _isLoading = true);

    try {
      double radioActual = 5000; // Comenzar en radio inicial de 5 km
      const double radioPaso = 5000; // Ampliar de 5 km en 5 km
      const double radioMaximo = 60000; // Máximo alcance: 60 km
      List<MininterComisariaModel> listaFiltrada = [];

      while (radioActual <= radioMaximo) {
        final lista = await MininterGeoservice.getComisariasCercanas(
          lat: lat,
          lng: lng,
          radioMetros: radioActual,
          filtroTipo: null,
        );

        // Excluimos tránsito y otras unidades: solo comisaría, depincri y familia
        listaFiltrada = lista.where((c) =>
          c.tipo == TipoComisaria.comisaria ||
          c.tipo == TipoComisaria.depincri ||
          c.tipo == TipoComisaria.familia
        ).toList();

        // Si encontramos comisarías en este radio, nos quedamos con este radio y salimos
        if (listaFiltrada.isNotEmpty) {
          debugPrint('✅ [ComisariasScreen] Se encontraron ${listaFiltrada.length} dependencias en radio de ${(radioActual / 1000).round()} km');
          break;
        }

        debugPrint('🔍 [ComisariasScreen] Sin comisarías en ${(radioActual / 1000).round()} km. Ampliando 5 km más...');
        radioActual += radioPaso;
      }

      // Si aún estuviera vacío tras el bucle, buscar las más cercanas en catálogo nacional offline
      if (listaFiltrada.isEmpty) {
        await ComisariaMatcherService.inicializar();
        final masCercanas = await ComisariaMatcherService.buscarComisariasMasCercanas(
          userLat: lat,
          userLng: lng,
          limit: 5,
        );
        if (masCercanas.isNotEmpty) {
          listaFiltrada = masCercanas.map((c) {
            final upperNom = c.nombre.toUpperCase();
            TipoComisaria tipo = TipoComisaria.comisaria;
            if (upperNom.contains('FAMILIA')) tipo = TipoComisaria.familia;
            if (upperNom.contains('DEPINCRI')) tipo = TipoComisaria.depincri;
            return MininterComisariaModel(
              id: 'local_${c.id}',
              nombre: c.nombre,
              tipo: tipo,
              departamento: c.departamento,
              provincia: c.provincia,
              distrito: c.distrito,
              latitud: c.latitud ?? lat,
              longitud: c.longitud ?? lng,
              telefono: c.telefono.isNotEmpty ? c.telefono : '105',
              direccion: c.direccion.isNotEmpty ? c.direccion : '${c.distrito}, ${c.provincia}',
              distanciaMetros: c.distanciaMetros,
            );
          }).toList();
          if (listaFiltrada.isNotEmpty && listaFiltrada.first.distanciaMetros != null) {
            radioActual = listaFiltrada.first.distanciaMetros!;
          }
        }
      }

      if (mounted) {
        setState(() {
          _radioMetros = radioActual;
          _isLoading = false;
          if (_filtroTipo == null) {
            _comisarias = MininterGeoservice.deduplicarPorProximidadEspacial(listaFiltrada);
          } else {
            final filtradasPorTipo = listaFiltrada.where((c) => c.tipo == _filtroTipo).toList();
            _comisarias = MininterGeoservice.deduplicarPorProximidadEspacial(filtradasPorTipo);
          }

          if (_comisarias.isNotEmpty) {
            _selectedComisaria = _comisarias.first;
          } else {
            _selectedComisaria = null;
            _puntosRutaCallejera = [];
            _rutaActual = null;
          }
        });

        // Traza automáticamente la ruta por calles hacia la dependencia policial más cercana
        if (_comisarias.isNotEmpty && !_viewAsList) {
          _trazarRutaA(_comisarias.first);
        }
      }
    } catch (e) {
      debugPrint('❌ Error cargando comisarías: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Búsqueda por texto directo (nombre o distrito)
  Future<void> _ejecutarBusquedaTexto(String query) async {
    if (query.trim().isEmpty) {
      if (_userLocation != null) {
        await _cargarComisarias(
          lat: _userLocation!.latitude,
          lng: _userLocation!.longitude,
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    final results = await MininterGeoservice.buscarPorTexto(
      query,
      departamento: widget.initialDepartamento,
      distrito: widget.initialDistrito,
      userLat: _userLocation?.latitude,
      userLng: _userLocation?.longitude,
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        _comisarias = MininterGeoservice.deduplicarPorProximidadEspacial(results);
        if (results.isNotEmpty) {
          _selectedComisaria = results.first;
        } else {
          _selectedComisaria = null;
          _puntosRutaCallejera = [];
          _rutaActual = null;
        }
      });
      if (results.isNotEmpty && !_viewAsList) {
        // Centrar de inmediato en la comisaría encontrada
        _mapController.move(
          LatLng(results.first.latitud, results.first.longitud),
          15.0,
        );
        _trazarRutaA(results.first);
      }
    }
  }



  /// Selecciona una comisaría, anima el carrusel y traza su ruta por calles
  void _seleccionarComisaria(MininterComisariaModel c, {int? pageIndex}) {
    setState(() => _selectedComisaria = c);

    if (pageIndex != null && _pageController.hasClients) {
      if (_pageController.page?.round() != pageIndex) {
        _pageController.animateToPage(
          pageIndex,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOutCubic,
        );
      }
    } else {
      final idx = _comisarias.indexOf(c);
      if (idx >= 0 && _pageController.hasClients && _pageController.page?.round() != idx) {
        _pageController.animateToPage(
          idx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOutCubic,
        );
      }
    }

    _trazarRutaA(c);
  }

  /// Evento cuando el usuario desliza una tarjeta en el carrusel
  void _onCarouselPageChanged(int index) {
    if (index >= 0 && index < _comisarias.length) {
      final c = _comisarias[index];
      setState(() => _selectedComisaria = c);
      _trazarRutaA(c);
    }
  }

  /// Traza la ruta real por calles, esquinas y avenidas (OSRM)
  Future<void> _trazarRutaA(MininterComisariaModel c) async {
    final currentRequestId = ++_rutaRequestId;
    setState(() {
      _selectedComisaria = c;
      _calculandoRuta = true;
    });

    final LatLng origen = _userLocation ?? _centroMapaActual ?? _defaultPeruLocation;

    final ruta = await MininterGeoservice.obtenerRutaPorCalles(
      latOrigen: origen.latitude,
      lngOrigen: origen.longitude,
      latDestino: c.latitud,
      lngDestino: c.longitud,
      modoAuto: _modoRutaAuto,
    );

    if (currentRequestId != _rutaRequestId || !mounted) return;

    setState(() {
      _calculandoRuta = false;
      if (ruta != null && ruta.puntos.isNotEmpty) {
        _puntosRutaCallejera = ruta.puntos;
        _rutaActual = ruta;
      } else {
        _puntosRutaCallejera = [
          origen,
          LatLng(c.latitud, c.longitud),
        ];
        _rutaActual = null;
      }
    });

    // Ajustar cámara para mostrar toda la ruta por calles con máximo espacio vertical para el mapa
    if (_puntosRutaCallejera.isNotEmpty) {
      final bounds = LatLngBounds.fromPoints(_puntosRutaCallejera);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.only(
            top: 122,
            bottom: 132,
            left: 48,
            right: 48,
          ),
        ),
      );
    }
  }

  /// Lanza navegación externa paso a paso (Google Maps / Waze)
  Future<void> _lanzarNavegacionGps(MininterComisariaModel c) async {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.sidebarTop,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentColor.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.goldSoftBorder),
                    ),
                    child: const Icon(
                      Icons.navigation_rounded,
                      color: AppColors.goldLight,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Iniciar Navegación GPS',
                          style: TextStyle(
                            color: AppColors.surfaceWhite,
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          c.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.sidebarMutedFg,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                tileColor: AppColors.sidebarMid,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.cardRadius,
                  side: const BorderSide(color: AppColors.sidebarBorder),
                ),
                leading: const FaIcon(
                  FontAwesomeIcons.google,
                  color: AppColors.goldLight,
                  size: 24,
                ),
                title: const Text(
                  'Google Maps (Voz paso a paso)',
                  style: TextStyle(
                    color: AppColors.surfaceWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Estimado: ${c.formattedTiempoAuto} en auto',
                  style: const TextStyle(color: AppColors.sidebarMutedFg, fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.sidebarMutedFg, size: 16),
                onTap: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(c.googleMapsUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                tileColor: AppColors.sidebarMid,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.cardRadius,
                  side: const BorderSide(color: AppColors.sidebarBorder),
                ),
                leading: const FaIcon(
                  FontAwesomeIcons.waze,
                  color: AppColors.actionBlue,
                  size: 24,
                ),
                title: const Text(
                  'Waze (Tráfico en tiempo real)',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Evitar congestiones viales',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded,
                    color: Colors.white38, size: 16),
                onTap: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(c.wazeUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Llamada directa de emergencia 105 o central
  Future<void> _llamarEmergencia([String numero = '105']) async {
    final uri = Uri(scheme: 'tel', path: numero);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// Compartir comisaría y coordenadas por WhatsApp o redes
  Future<void> _compartirComisaria(MininterComisariaModel c) async {
    final mensaje = '🚨 *COMISARÍA CERCANA*\n\n'
        '🏢 *${c.nombre}*\n'
        '📍 *Ubicación:* ${c.direccion ?? "${c.distrito}, ${c.departamento}"}\n'
        '📏 *Distancia:* ${c.formattedDistancia}\n'
        '⏱️ *Tiempo estimado:* ${c.formattedTiempoAuto} (auto) / ${c.formattedTiempoPie} (a pie)\n'
        '🗺️ *Ruta Google Maps:* ${c.googleMapsUrl}\n'
        '📞 *Central de Emergencias:* 105';

    await ShareHelper.shareCase(
      context: context,
      message: mensaje,
      subject: 'Comisaría Cercana - Alerta Desaparecidos',
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return Scaffold(
      backgroundColor: _viewAsList ? sem.canvasBg : AppColors.sidebarTop,
      body: Stack(
        children: [
          if (!_viewAsList) _buildTacticalMap(),
          if (_viewAsList) _buildVerticalListView(),
          _buildTopFloatingHUD(),
          if (!_viewAsList && _comisarias.isNotEmpty)
            _buildBottomCarousel(),
          if (_isLoading) _buildTacticalLoadingOverlay(),
        ],
      ),
    );
  }

  /// Construye el mapa táctico interactivo con OpenStreetMap
  Widget _buildTacticalMap() {
    final centerPos = _userLocation ?? _defaultPeruLocation;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: centerPos,
        initialZoom: 15.2,
        minZoom: 4,
        maxZoom: 20.0,
        onPositionChanged: (camera, hasGesture) {
          if (hasGesture) {
            _centroMapaActual = camera.center;
          }
        },
        onTap: (_, __) {},
      ),
      children: [
        TileLayer(
          urlTemplate: _mapStyle == 'satellite'
              ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.alertadesaparecidos.app',
          maxNativeZoom: 19,
          maxZoom: 20,
          tileBuilder: (context, tileWidget, tile) {
            if (_mapStyle == 'dark') {
              return ColorFiltered(
                colorFilter: const ColorFilter.matrix(_darkTacticalMatrix),
                child: tileWidget,
              );
            }
            return tileWidget;
          },
        ),

        if (_userLocation != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: _userLocation!,
                radius: _radioMetros,
                useRadiusInMeter: true,
                color: AppColors.actionBlue.withValues(alpha: 0.08),
                borderColor: AppColors.actionBlue.withValues(alpha: 0.4),
                borderStrokeWidth: 1.5,
              ),
              CircleMarker(
                point: _userLocation!,
                radius: 120,
                useRadiusInMeter: true,
                color: AppColors.accentColor.withValues(alpha: 0.14),
                borderColor: AppColors.goldLight.withValues(alpha: 0.7),
                borderStrokeWidth: 1.0,
              ),
            ],
          ),

        if (_userLocation != null && _selectedComisaria != null && _puntosRutaCallejera.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: _puntosRutaCallejera,
                strokeWidth: 8.0,
                color: AppColors.goldLight.withValues(alpha: 0.35),
              ),
              Polyline(
                points: _puntosRutaCallejera,
                strokeWidth: 4.5,
                color: AppColors.actionBlue,
              ),
            ],
          ),

        MarkerLayer(
          markers: [
            if (_userLocation != null)
              Marker(
                point: _userLocation!,
                width: 60,
                height: 60,
                child: _buildUserLocationMarker(),
              ),

            ..._comisarias.map((c) {
              final isSelected = _selectedComisaria?.id == c.id;
              return Marker(
                point: LatLng(c.latitud, c.longitud),
                width: isSelected ? 58 : 46,
                height: isSelected ? 66 : 52,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => _seleccionarComisaria(c),
                  child: _buildPolicePin(c, isSelected),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  /// Baliza táctica de ubicación del usuario
  Widget _buildUserLocationMarker() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 32 + (20 * _pulseAnimation.value),
              height: 32 + (20 * _pulseAnimation.value),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.goldLight
                    .withValues(alpha: 0.28 * (1.1 - _pulseAnimation.value)),
                border: Border.all(
                  color: AppColors.goldLight.withValues(alpha: 0.65),
                  width: 1.5,
                ),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.actionBlue,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surfaceWhite, width: 3),
                boxShadow: AppShadows.card(isDark: true),
              ),
            ),
          ],
        );
      },
    );
  }

  Color _pinColor(TipoComisaria tipo) {
    switch (tipo) {
      case TipoComisaria.comisaria:
        return AppColors.successColor;
      case TipoComisaria.depincri:
        return AppColors.kpiTerracotta;
      case TipoComisaria.familia:
        return AppColors.kpiMutedPurple;
      case TipoComisaria.transito:
        return AppColors.goldBrass;
      case TipoComisaria.otras:
        return AppColors.kpiSlateNavy;
    }
  }

  IconData _pinIcon(TipoComisaria tipo) {
    switch (tipo) {
      case TipoComisaria.comisaria:
        return Icons.local_police_rounded;
      case TipoComisaria.depincri:
        return Icons.security_rounded;
      case TipoComisaria.familia:
        return Icons.family_restroom_rounded;
      case TipoComisaria.transito:
        return Icons.traffic_rounded;
      case TipoComisaria.otras:
        return Icons.emergency_rounded;
    }
  }

  /// Pin táctico de Comisaría o Dependencia Policial
  Widget _buildPolicePin(MininterComisariaModel c, bool isSelected) {
    final primaryColor = _pinColor(c.tipo);
    final accentBg = AppColors.sidebarTop;
    final icon = _pinIcon(c.tipo);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isSelected && c.formattedDistancia != '--')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            margin: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(
              color: AppColors.sidebarTop,
              borderRadius: AppRadii.inputRadius,
              border: Border.all(color: AppColors.goldLight, width: 1.2),
              boxShadow: AppShadows.card(isDark: true),
            ),
            child: Text(
              c.formattedDistancia,
              style: const TextStyle(
                color: AppColors.goldLight,
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ).animate().scale(duration: 200.ms),

        Container(
          width: isSelected ? 44 : 36,
          height: isSelected ? 44 : 36,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [primaryColor, accentBg],
              center: Alignment.topLeft,
            ),
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? AppColors.goldLight : AppColors.surfaceWhite,
              width: isSelected ? 2.5 : 2.0,
            ),
            boxShadow: AppShadows.card(isDark: true),
          ),
          child: Center(
            child: Icon(
              icon,
              size: isSelected ? 23 : 19,
              color: AppColors.surfaceWhite,
            ),
          ),
        ),

        CustomPaint(
          size: Size(isSelected ? 10 : 8, isSelected ? 6 : 5),
          painter: _TrianglePainter(
            color: isSelected ? AppColors.goldLight : accentBg,
          ),
        ),
      ],
    );
  }

  /// HUD Superior Flotante: Estilos de Mapa y Alternar Vista
  Widget _buildTopFloatingHUD() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (Navigator.of(context).canPop()) ...[
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.sidebarTop.withValues(alpha: 0.94),
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(color: AppColors.sidebarBorder),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.surfaceWhite, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.sidebarTop.withValues(alpha: 0.94),
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                    boxShadow: AppShadows.elevated(isDark: true),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMapStyleItem(
                        id: 'streets',
                        icon: Icons.map_rounded,
                        label: 'Urbano',
                        color: AppColors.goldLight,
                      ),
                      _buildMapStyleItem(
                        id: 'satellite',
                        icon: Icons.satellite_alt_rounded,
                        label: 'Satélite',
                        color: AppColors.goldLight,
                      ),
                      _buildMapStyleItem(
                        id: 'dark',
                        icon: Icons.dark_mode_rounded,
                        label: 'Noche',
                        color: AppColors.goldLight,
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.sidebarTop.withValues(alpha: 0.94),
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: AppColors.goldSoftBorder),
                  ),
                  child: IconButton(
                    tooltip: _viewAsList ? 'Ver en Mapa' : 'Ver en Lista',
                    icon: Icon(
                      _viewAsList ? Icons.map_rounded : Icons.format_list_bulleted_rounded,
                      color: AppColors.goldLight,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _viewAsList = !_viewAsList),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),

            if (!_viewAsList && (_calculandoRuta || _rutaActual != null))
              _buildRouteStatusBanner(),
          ],
        ),
      ),
    );
  }

  Widget _buildMapStyleItem({
    required String id,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    final isSelected = _mapStyle == id;
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _mapStyle = id);
      },
      borderRadius: AppRadii.inputRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
        decoration: BoxDecoration(
          gradient: isSelected ? AppColors.sidebarActivePillGradient : null,
          borderRadius: AppRadii.inputRadius,
          border: isSelected ? Border.all(color: AppColors.goldSoftBorder) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? color : AppColors.sidebarMutedFg),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppColors.surfaceWhite : AppColors.sidebarMutedFg,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Banner flotante de estado de la ruta por calles
  Widget _buildRouteStatusBanner() {
    if (_calculandoRuta) {
      return Container(
        margin: const EdgeInsets.only(top: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.sidebarTop.withValues(alpha: 0.94),
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: true),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.goldLight,
              ),
            ),
            SizedBox(width: AppSpacing.xs),
            Text(
              'Trazando recorrido más cercano por calles...',
              style: TextStyle(
                color: AppColors.goldLight,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (_rutaActual != null && _selectedComisaria != null) {
      return Container(
        margin: const EdgeInsets.only(top: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.sidebarTop.withValues(alpha: 0.94),
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: true),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _modoRutaAuto
                  ? Icons.directions_car_rounded
                  : Icons.directions_walk_rounded,
              size: 15,
              color: AppColors.goldLight,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${_rutaActual!.formattedDistancia} (${_rutaActual!.formattedDuracion})${_rutaActual!.viasPrincipales.isNotEmpty ? " vía ${_rutaActual!.viasPrincipales}" : ""}',
                style: const TextStyle(
                  color: AppColors.surfaceWhite,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_rutaActual!.pasos.isNotEmpty) ...[
              const SizedBox(width: AppSpacing.xs),
              InkWell(
                onTap: _mostrarModalPasosRuta,
                borderRadius: AppRadii.badgeRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accentColor.withValues(alpha: 0.18),
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(
                      color: AppColors.goldSoftBorder,
                      width: 0.8,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.turn_right_rounded, size: 12, color: AppColors.goldLight),
                      SizedBox(width: 3),
                      Text(
                        'Ver giros',
                        style: TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  /// Modal interactivo con los giros y calles paso a paso
  void _mostrarModalPasosRuta() {
    if (_rutaActual == null || _selectedComisaria == null) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.sidebarTop,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
      ),
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.sidebarBorder,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentColor.withValues(alpha: 0.18),
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(color: AppColors.goldSoftBorder, width: 1.2),
                    ),
                    child: Icon(
                      _modoRutaAuto ? Icons.directions_car_rounded : Icons.directions_walk_rounded,
                      color: AppColors.goldLight,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recorrido hacia ${_selectedComisaria!.nombre}',
                          style: const TextStyle(
                            color: AppColors.surfaceWhite,
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Distancia: ${_rutaActual!.formattedDistancia} • Tiempo: ${_rutaActual!.formattedDuracion}',
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.md),
              const Divider(color: AppColors.sidebarDivider),
              const SizedBox(height: AppSpacing.xs),

              Text(
                'INDICACIONES POR CALLES (${_rutaActual!.pasos.length} tramos)',
                style: const TextStyle(
                  color: AppColors.sidebarMutedFg,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),

              Expanded(
                child: _rutaActual!.pasos.isEmpty
                    ? const Center(
                        child: Text(
                          'Sigue la línea azul trazada en el mapa por las calles principales.',
                          style: TextStyle(color: AppColors.sidebarMutedFg, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _rutaActual!.pasos.length,
                        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, i) {
                          final paso = _rutaActual!.pasos[i];
                          final isLast = i == _rutaActual!.pasos.length - 1;
                          final isFirst = i == 0;

                          IconData iconData = Icons.straight_rounded;
                          Color iconColor = AppColors.sidebarMutedFg;

                          if (isFirst) {
                            iconData = Icons.trip_origin_rounded;
                            iconColor = AppColors.goldLight;
                          } else if (isLast) {
                            iconData = Icons.location_on_rounded;
                            iconColor = AppColors.successColor;
                          } else if (paso.instruccion.toLowerCase().contains('izquierda')) {
                            iconData = Icons.turn_left_rounded;
                            iconColor = AppColors.actionBlue;
                          } else if (paso.instruccion.toLowerCase().contains('derecha')) {
                            iconData = Icons.turn_right_rounded;
                            iconColor = AppColors.actionBlue;
                          } else if (paso.instruccion.toLowerCase().contains('rotonda')) {
                            iconData = Icons.roundabout_right_rounded;
                            iconColor = AppColors.goldLight;
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.sidebarMid,
                              borderRadius: AppRadii.tileRadius,
                              border: Border.all(
                                color: isLast
                                    ? AppColors.successColor.withValues(alpha: 0.45)
                                    : AppColors.sidebarBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: iconColor.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(iconData, size: 18, color: iconColor),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        paso.instruccion,
                                        style: TextStyle(
                                          color: isLast ? AppColors.successColor : AppColors.surfaceWhite,
                                          fontSize: 13,
                                          fontWeight: isLast ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                      if (paso.distanciaMetros > 5 && !isLast)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            'Durante ${paso.formattedDistancia}',
                                            style: const TextStyle(
                                              color: AppColors.sidebarMutedFg,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _lanzarNavegacionGps(_selectedComisaria!);
                  },
                  icon: const Icon(Icons.navigation_rounded, size: 18),
                  label: const Text('Abrir Navegación Turn-by-Turn en GPS'),
                  style: AppButtonStyles.goldButtonStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _recargarConParametros() {
    if (_userLocation != null) {
      _cargarComisarias(
        lat: _userLocation!.latitude,
        lng: _userLocation!.longitude,
      );
    }
  }

  /// Carrusel Flotante Inferior de Comisarías (casi pegado al menú inferior para maximizar el mapa)
  Widget _buildBottomCarousel() {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomOffset = safeBottom + 8.0;

    if (_isCardMinimized) {
      final c = _selectedComisaria ?? (_comisarias.isNotEmpty ? _comisarias.first : null);
      if (c == null) return const SizedBox.shrink();

      final badgeColor = _pinColor(c.tipo);
      final badgeIcon = _pinIcon(c.tipo);

      return Positioned(
        left: AppSpacing.sm,
        right: AppSpacing.sm,
        bottom: bottomOffset,
        height: 48,
        child: GestureDetector(
          onTap: () => setState(() => _isCardMinimized = false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.sidebarTop.withValues(alpha: 0.96),
              borderRadius: AppRadii.heroRadius,
              border: Border.all(
                color: AppColors.goldSoftBorder,
                width: 1.2,
              ),
              boxShadow: AppShadows.elevated(isDark: true),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.18),
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(color: badgeColor, width: 1),
                  ),
                  child: Icon(badgeIcon, color: badgeColor, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.surfaceWhite,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${_rutaActual != null ? _rutaActual!.formattedDistancia : c.formattedDistancia} • ${c.tipoSubtitulo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.accentColor.withValues(alpha: 0.16),
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(color: AppColors.goldSoftBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Expandir',
                        style: TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: AppColors.goldLight,
                        size: 16,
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

    return Positioned(
      left: 0,
      right: 0,
      bottom: bottomOffset,
      height: 100,
      child: PageView.builder(
        controller: _pageController,
        itemCount: _comisarias.length,
        onPageChanged: _onCarouselPageChanged,
        itemBuilder: (context, index) {
          final c = _comisarias[index];
          final isSelected = _selectedComisaria?.id == c.id;
          return _buildComisariaCard(c, isSelected);
        },
      ),
    );
  }

  /// Tarjeta de Comisaría o Dependencia Policial en Carrusel
  Widget _buildComisariaCard(MininterComisariaModel c, bool isSelected) {
    final badgeColor = _pinColor(c.tipo);
    final badgeIcon = _pinIcon(c.tipo);

    return SintrapTexturedCard(
      tone: SintrapCardTone.navySolid,
      fillHeight: true,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      borderRadius: AppRadii.heroRadius,
      borderColor: isSelected ? AppColors.goldLight : AppColors.sidebarBorder,
      borderWidth: isSelected ? 1.6 : AppBorders.hairline,
      crownStripeHeight: 2.5,
      crownColors: const [
        AppColors.sidebarTop,
        AppColors.goldAmber,
        AppColors.goldBrass,
      ],
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xxs),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.2),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: badgeColor, width: 1),
                ),
                child: Icon(badgeIcon, color: badgeColor, size: 14),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.surfaceWhite,
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${c.tipoSubtitulo}${c.distrito.isNotEmpty ? " • ${c.distrito}" : ""}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.sidebarMutedFg,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accentColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.near_me_rounded, size: 10, color: AppColors.goldLight),
                    const SizedBox(width: 3),
                    Text(
                      isSelected && _rutaActual != null
                          ? _rutaActual!.formattedDistancia
                          : c.formattedDistancia,
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => setState(() => _isCardMinimized = true),
                borderRadius: AppRadii.badgeRadius,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.sidebarMid,
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(color: AppColors.sidebarBorder),
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: AppColors.sidebarMutedFg,
                  ),
                ),
              ),
            ],
          ),

          Row(
            children: [
              InkWell(
                onTap: () {
                  setState(() => _modoRutaAuto = !_modoRutaAuto);
                  _trazarRutaA(c);
                },
                borderRadius: AppRadii.badgeRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  decoration: BoxDecoration(
                    color: AppColors.sidebarMid,
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(color: AppColors.sidebarBorder, width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _modoRutaAuto ? Icons.directions_car_rounded : Icons.directions_walk_rounded,
                        size: 13,
                        color: AppColors.goldLight,
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        _rutaActual != null && isSelected
                            ? _rutaActual!.formattedDuracion
                            : (_modoRutaAuto ? c.formattedTiempoAuto : c.formattedTiempoPie),
                        style: const TextStyle(
                          color: AppColors.surfaceWhite,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),

              Expanded(
                child: SizedBox(
                  height: 30,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (isSelected && _rutaActual != null && _rutaActual!.pasos.isNotEmpty) {
                        _mostrarModalPasosRuta();
                      } else {
                        _trazarRutaA(c);
                      }
                    },
                    icon: _calculandoRuta && isSelected
                        ? const SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.obsidianNavy),
                          )
                        : Icon(
                            isSelected && _rutaActual != null
                                ? Icons.turn_right_rounded
                                : Icons.alt_route_rounded,
                            size: 13,
                          ),
                    label: Text(
                      _calculandoRuta && isSelected
                          ? 'Calculando...'
                          : (isSelected && _rutaActual != null ? 'Giros' : 'Trazar'),
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.goldLight,
                      foregroundColor: AppColors.obsidianNavy,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.badgeRadius),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              SizedBox(
                height: 30,
                child: OutlinedButton.icon(
                  onPressed: () => _llamarEmergencia((c.telefono != null && c.telefono!.isNotEmpty) ? c.telefono! : '105'),
                  icon: const Icon(Icons.phone_in_talk_rounded, size: 12, color: AppColors.successColor),
                  label: const Text(
                    'Llamar',
                    style: TextStyle(fontSize: 10.5, color: AppColors.successColor, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.successColor, width: 1),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.badgeRadius),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              SizedBox(
                width: 32,
                height: 30,
                child: ElevatedButton(
                  onPressed: () => _lanzarNavegacionGps(c),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sidebarMid,
                    foregroundColor: AppColors.surfaceWhite,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.badgeRadius,
                      side: const BorderSide(color: AppColors.sidebarBorder),
                    ),
                    elevation: 0,
                  ),
                  child: const Icon(Icons.navigation_rounded, size: 14),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),

              SizedBox(
                width: 32,
                height: 30,
                child: ElevatedButton(
                  onPressed: () => _compartirComisaria(c),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sidebarMid,
                    foregroundColor: AppColors.surfaceWhite,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.badgeRadius,
                      side: const BorderSide(color: AppColors.sidebarBorder),
                    ),
                    elevation: 0,
                  ),
                  child: const Icon(Icons.share_rounded, size: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Vista Vertical de Lista de Comisarías
  Widget _buildVerticalListView() {
    final sem = context.semantic;
    return Container(
      color: sem.canvasBg,
      padding: const EdgeInsets.only(top: 130),
      child: _comisarias.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_off_rounded, size: 64, color: sem.textMuted),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'No se encontraron comisarías en este radio',
                    style: TextStyle(color: sem.textSecondary, fontSize: 16),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ElevatedButton(
                    onPressed: () {
                      if (_userLocation != null) {
                        _recargarConParametros();
                      } else {
                        _refrescarUbicacionGpsReal(centrarMapa: true, mostrarFeedback: true);
                      }
                    },
                    style: AppButtonStyles.goldButtonStyle,
                    child: const Text('Reintentar búsqueda de cercanas'),
                  ),
                ],
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
                  itemCount: _comisarias.length,
                  itemBuilder: (context, index) {
                    final c = _comisarias[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _buildComisariaCard(c, _selectedComisaria?.id == c.id),
                    );
                  },
                ),
              ),
            ),
    );
  }

  /// Overlay de Carga Táctico con Radar Animado
  Widget _buildTacticalLoadingOverlay() {
    return Container(
      color: AppColors.sidebarTop.withValues(alpha: 0.88),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RotationTransition(
              turns: _radarRotateController,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.goldSoftBorder,
                    width: 2,
                  ),
                  gradient: SweepGradient(
                    colors: [
                      Colors.transparent,
                      AppColors.goldLight.withValues(alpha: 0.45),
                    ],
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.local_police_rounded,
                    color: AppColors.goldLight,
                    size: 38,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const Text(
              'CONECTANDO CON DIRECTORIO...',
              style: TextStyle(
                color: AppColors.goldLight,
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Rastreando comisarías activas y comisarías de familia',
              style: TextStyle(
                color: AppColors.sidebarMutedFg,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dibuja el vértice triangular inferior del pin policial
class _TrianglePainter extends CustomPainter {
  final Color color;

  _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
