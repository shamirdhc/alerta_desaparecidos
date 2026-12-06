import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../common/assets/app_assets.dart';
import '../common/constants/peru_locations.dart';
import '../data/data_sources/desaparecido_local_data_source.dart';
import 'gps_location_service.dart';
import 'session_service.dart';

class PeruPuzzlePiece {
  final String id;
  final String key;
  final String label;
  final Offset center;
  final double minY;
  final List<List<Offset>> rings;

  const PeruPuzzlePiece({
    required this.id,
    required this.key,
    required this.label,
    required this.center,
    required this.minY,
    required this.rings,
  });
}

class PeruPuzzleGeometry {
  final double viewBoxWidth;
  final double viewBoxHeight;
  final List<PeruPuzzlePiece> pieces;
  final Map<String, PeruPuzzlePiece> byKey;

  PeruPuzzleGeometry({
    required this.viewBoxWidth,
    required this.viewBoxHeight,
    required this.pieces,
  }) : byKey = {for (final p in pieces) p.key: p};
}

class DepartmentCaseStats {
  final String key;
  final String label;
  final int activos;
  final int ubicadosAnio;
  final int ubicadosTotal;
  final int amberActivos;
  final int nuevos7d;

  const DepartmentCaseStats({
    required this.key,
    required this.label,
    this.activos = 0,
    this.ubicadosAnio = 0,
    this.ubicadosTotal = 0,
    this.amberActivos = 0,
    this.nuevos7d = 0,
  });

  int get totalPeriodo => activos + ubicadosAnio;

  int get tasaResolucionAnioPct {
    final denom = activos + ubicadosAnio;
    if (denom <= 0) return 0;
    return ((ubicadosAnio / denom) * 100).round().clamp(0, 100);
  }
}

class PeruStatsSnapshot {
  final int anioActual;
  final String source;
  final String? fechaHora;
  final DepartmentCaseStats nacional;
  final Map<String, DepartmentCaseStats> departamentos;

  const PeruStatsSnapshot({
    required this.anioActual,
    required this.source,
    this.fechaHora,
    required this.nacional,
    required this.departamentos,
  });

  DepartmentCaseStats statsFor(String? canonicalDept) {
    if (canonicalDept == null || canonicalDept.isEmpty) {
      return nacional;
    }
    return departamentos[canonicalDept] ??
        DepartmentCaseStats(
          key: canonicalDept,
          label: PeruDepartmentStatsService.displayLabelFor(canonicalDept),
        );
  }

  int get maxDeptActivos {
    int maxVal = 1;
    for (final s in departamentos.values) {
      if (s.activos > maxVal) maxVal = s.activos;
    }
    return maxVal;
  }
}

class UserDepartmentResolution {
  final String? detectedDepartment;
  final String initialSelection;
  final bool isVerifiedLocation;

  const UserDepartmentResolution({
    required this.detectedDepartment,
    required this.initialSelection,
    required this.isVerifiedLocation,
  });
}

Map<String, dynamic> _decodeJsonMapIsolate(String raw) {
  return jsonDecode(raw) as Map<String, dynamic>;
}

class PeruDepartmentStatsService {
  static Future<PeruPuzzleGeometry>? _geometryFuture;
  static PeruPuzzleGeometry? _cachedGeometry;
  static Future<PeruStatsSnapshot>? _seedFuture;
  static PeruStatsSnapshot? _cachedSeed;

  static PeruPuzzleGeometry? get cachedGeometry => _cachedGeometry;
  static PeruStatsSnapshot? get cachedSeed => _cachedSeed;

  static const String _nationalKey = 'NACIONAL';

  static String displayLabelFor(String canonicalKey) {
    switch (canonicalKey) {
      case 'AMAZONAS':
        return 'Amazonas';
      case 'ÁNCASH':
        return 'Áncash';
      case 'APURÍMAC':
        return 'Apurímac';
      case 'AREQUIPA':
        return 'Arequipa';
      case 'AYACUCHO':
        return 'Ayacucho';
      case 'CAJAMARCA':
        return 'Cajamarca';
      case 'CALLAO':
        return 'Callao';
      case 'CUSCO':
        return 'Cusco';
      case 'HUANCAVELICA':
        return 'Huancavelica';
      case 'HUÁNUCO':
        return 'Huánuco';
      case 'ICA':
        return 'Ica';
      case 'JUNÍN':
        return 'Junín';
      case 'LA LIBERTAD':
        return 'La Libertad';
      case 'LAMBAYEQUE':
        return 'Lambayeque';
      case 'LIMA':
        return 'Lima';
      case 'LORETO':
        return 'Loreto';
      case 'MADRE DE DIOS':
        return 'Madre de Dios';
      case 'MOQUEGUA':
        return 'Moquegua';
      case 'PASCO':
        return 'Pasco';
      case 'PIURA':
        return 'Piura';
      case 'PUNO':
        return 'Puno';
      case 'SAN MARTÍN':
        return 'San Martín';
      case 'TACNA':
        return 'Tacna';
      case 'TUMBES':
        return 'Tumbes';
      case 'UCAYALI':
        return 'Ucayali';
      default:
        return canonicalKey;
    }
  }

  /// Carga y parsea la geometría oficial de los 24 departamentos + Callao en isolate
  static Future<PeruPuzzleGeometry> loadPuzzleGeometry() async {
    _geometryFuture ??= _loadGeometryInternal();
    try {
      return await _geometryFuture!;
    } catch (_) {
      _geometryFuture = null;
      rethrow;
    }
  }

  static Future<PeruPuzzleGeometry> _loadGeometryInternal() async {
    final raw = await rootBundle.loadString(AppAssets.peruPuzzleJson);
    final decoded = _decodeJsonMapIsolate(raw);
    final viewBox = (decoded['viewBox'] as List<dynamic>? ?? [1000.0, 1463.7]);
    final vbW = (viewBox[0] as num).toDouble();
    final vbH = (viewBox[1] as num).toDouble();

    final rawDepts = decoded['departments'] as List<dynamic>? ?? const [];
    final pieces = <PeruPuzzlePiece>[];

    for (final item in rawDepts) {
      final m = item as Map<String, dynamic>;
      final centerRaw = m['center'] as List<dynamic>? ?? [0.0, 0.0];
      final ringsRaw = m['rings'] as List<dynamic>? ?? const [];
      final rings = <List<Offset>>[];

      for (final flatRing in ringsRaw) {
        final flat = flatRing as List<dynamic>;
        final pts = <Offset>[];
        for (int i = 0; i + 1 < flat.length; i += 2) {
          pts.add(
            Offset(
              (flat[i] as num).toDouble(),
              (flat[i + 1] as num).toDouble(),
            ),
          );
        }
        if (pts.length >= 3) {
          rings.add(pts);
        }
      }

      final key = (m['key'] ?? '').toString();
      pieces.add(
        PeruPuzzlePiece(
          id: (m['id'] ?? '').toString(),
          key: key,
          label: (m['label'] ?? displayLabelFor(key)).toString(),
          center: Offset(
            (centerRaw[0] as num).toDouble(),
            (centerRaw[1] as num).toDouble(),
          ),
          minY: (m['minY'] as num?)?.toDouble() ?? 0.0,
          rings: rings,
        ),
      );
    }

    final geo = PeruPuzzleGeometry(
      viewBoxWidth: vbW,
      viewBoxHeight: vbH,
      pieces: pieces,
    );
    _cachedGeometry = geo;
    return geo;
  }

  /// Carga instantánea del snapshot base empaquetado (respaldo Web/cold-start sin mostrar 0)
  static Future<PeruStatsSnapshot> loadSeedBaseline() async {
    _seedFuture ??= _loadSeedInternal();
    try {
      return await _seedFuture!;
    } catch (_) {
      _seedFuture = null;
      return emptySnapshot();
    }
  }

  static Future<PeruStatsSnapshot> _loadSeedInternal() async {
    final raw = await rootBundle.loadString(AppAssets.peruStatsSeedJson);
    final decoded = _decodeJsonMapIsolate(raw);
    final snap = fromFirestoreMap(decoded, fallbackSource: 'seed_baseline');
    _cachedSeed = snap;
    return snap;
  }

  static PeruStatsSnapshot emptySnapshot({int? year}) {
    final y = year ?? DateTime.now().year;
    final emptyDepts = {
      for (final key in PeruLocations.departamentos)
        key: DepartmentCaseStats(key: key, label: displayLabelFor(key)),
    };
    return PeruStatsSnapshot(
      anioActual: y,
      source: 'empty',
      nacional: const DepartmentCaseStats(
        key: _nationalKey,
        label: 'Todo el Perú',
      ),
      departamentos: emptyDepts,
    );
  }

  /// Carga estadísticas reales por departamento desde SQLite local en Android/iOS
  static Future<PeruStatsSnapshot?> loadLocalSqliteStats(
    DesaparecidoLocalDataSource localSource, {
    int? year,
  }) async {
    if (kIsWeb) return null;
    final targetYear = year ?? DateTime.now().year;
    try {
      final rows = await localSource.getDepartmentRawAggregates(year: targetYear);
      if (rows.isEmpty) return null;

      final accum = <String, _MutableBucket>{
        for (final key in PeruLocations.departamentos) key: _MutableBucket(),
      };

      for (final row in rows) {
        final rawDep = (row['dep'] ?? '').toString();
        final canon = normalizeToCanonical(rawDep) ?? 'LIMA';
        final bucket = accum.putIfAbsent(canon, () => _MutableBucket());
        bucket.activos += (row['activos'] as num?)?.toInt() ?? 0;
        bucket.ubicadosAnio += (row['ubicados_anio'] as num?)?.toInt() ?? 0;
        bucket.ubicadosTotal += (row['ubicados_total'] as num?)?.toInt() ?? 0;
        bucket.nuevos7d += (row['nuevos_7d'] as num?)?.toInt() ?? 0;
      }

      return _buildSnapshot(
        accum: accum,
        anioActual: targetYear,
        source: 'sqlite_local',
      );
    } catch (_) {
      return null;
    }
  }

  /// Convierte `system_status/estadisticas_departamentos` o JSON equivalente en snapshot tipado
  static PeruStatsSnapshot fromFirestoreMap(
    Map<String, dynamic> data, {
    String fallbackSource = 'firestore_live',
  }) {
    final anio = (data['anio_actual'] as num?)?.toInt() ?? DateTime.now().year;
    final source = (data['source'] ?? fallbackSource).toString();
    final fechaHora = data['fecha_hora']?.toString();
    final rawDeps = data['departamentos'] as Map<String, dynamic>? ?? const {};

    final accum = <String, _MutableBucket>{
      for (final key in PeruLocations.departamentos) key: _MutableBucket(),
    };

    rawDeps.forEach((rawKey, val) {
      if (val is! Map) return;
      final canon = normalizeToCanonical(rawKey);
      if (canon == null) return;
      final bucket = accum.putIfAbsent(canon, () => _MutableBucket());
      final m = Map<String, dynamic>.from(val);
      bucket.activos += (m['activos'] as num?)?.toInt() ?? 0;
      bucket.ubicadosAnio +=
          (m['ubicados_anio'] as num?)?.toInt() ??
          (m['ubicados_2026'] as num?)?.toInt() ??
          0;
      bucket.ubicadosTotal += (m['ubicados_total'] as num?)?.toInt() ?? 0;
      bucket.amberActivos += (m['amber_activos'] as num?)?.toInt() ?? 0;
      bucket.nuevos7d += (m['nuevos_7d'] as num?)?.toInt() ?? 0;
    });

    final rawNat = data['nacional'] as Map<String, dynamic>?;
    return _buildSnapshot(
      accum: accum,
      anioActual: anio,
      source: source,
      fechaHora: fechaHora,
      explicitNacional: rawNat,
    );
  }

  static const String _cachePrefKey = 'peru_dept_stats_cache_v1';

  /// Conserva conteos AMBER conocidos cuando el snapshot proviene únicamente de SQLite local
  static PeruStatsSnapshot mergeAmberFromBaseline(
    PeruStatsSnapshot base,
    PeruStatsSnapshot? baseline,
  ) {
    if (baseline == null || baseline.nacional.amberActivos <= 0) {
      return base;
    }
    final mergedDepts = <String, DepartmentCaseStats>{};
    int totalAmber = 0;
    base.departamentos.forEach((key, st) {
      final amber = st.amberActivos > 0
          ? st.amberActivos
          : (baseline.departamentos[key]?.amberActivos ?? 0);
      totalAmber += amber;
      mergedDepts[key] = DepartmentCaseStats(
        key: st.key,
        label: st.label,
        activos: st.activos,
        ubicadosAnio: st.ubicadosAnio,
        ubicadosTotal: st.ubicadosTotal,
        amberActivos: amber,
        nuevos7d: st.nuevos7d,
      );
    });
    return PeruStatsSnapshot(
      anioActual: base.anioActual,
      source: base.source,
      fechaHora: base.fechaHora ?? baseline.fechaHora,
      nacional: DepartmentCaseStats(
        key: base.nacional.key,
        label: base.nacional.label,
        activos: base.nacional.activos,
        ubicadosAnio: base.nacional.ubicadosAnio,
        ubicadosTotal: base.nacional.ubicadosTotal,
        amberActivos: totalAmber > 0 ? totalAmber : baseline.nacional.amberActivos,
        nuevos7d: base.nacional.nuevos7d,
      ),
      departamentos: mergedDepts,
    );
  }

  /// Guarda el último snapshot consolidado de Firestore en SharedPreferences (offline)
  static Future<void> saveCachedFirestoreStats(Map<String, dynamic> data) async {
    try {
      final sanitized = <String, dynamic>{
        'anio_actual': data['anio_actual'],
        'fecha_hora': data['fecha_hora'],
        'source': 'cached_firestore',
        'nacional': data['nacional'],
        'departamentos': data['departamentos'],
      };
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachePrefKey, jsonEncode(sanitized));
    } catch (_) {}
  }

  /// Carga el último snapshot de Firestore cacheado localmente
  static Future<PeruStatsSnapshot?> loadCachedFirestoreStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachePrefKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return fromFirestoreMap(decoded, fallbackSource: 'cached_firestore');
    } catch (_) {
      return null;
    }
  }

  /// Combina caché persistido de Firestore, SQLite local y semilla base sin perder alertas AMBER
  static Future<PeruStatsSnapshot> loadBestInstantBaseline(
    DesaparecidoLocalDataSource localSource,
  ) async {
    final seedFuture = loadSeedBaseline();
    final cachedFuture = loadCachedFirestoreStats();
    final localFuture = loadLocalSqliteStats(localSource);

    final cached = await cachedFuture;
    final seed = await seedFuture;
    if (cached != null && cached.nacional.activos > 0) {
      return cached;
    }

    final localStats = await localFuture;
    if (localStats != null) {
      return mergeAmberFromBaseline(localStats, seed);
    }
    return seed;
  }

  /// Suscripción en vivo a `system_status/estadisticas_departamentos` con persistencia offline
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>
      listenDepartmentStats(void Function(PeruStatsSnapshot snapshot) onData) {
    return FirebaseFirestore.instance
        .collection('system_status')
        .doc('estadisticas_departamentos')
        .snapshots()
        .listen(
          (snap) {
            final data = snap.data();
            if (data != null) {
              unawaited(saveCachedFirestoreStats(data));
              onData(fromFirestoreMap(data));
            }
          },
          onError: (_) {},
        );
  }

  /// Combina un snapshot base (ej. AMBER o totales) si el stream global `sync_pnp` aporta totales más recientes
  static PeruStatsSnapshot mergeSyncStatusFallback(
    PeruStatsSnapshot current,
    Map<String, dynamic>? syncPnpData,
  ) {
    if (syncPnpData == null) return current;
    final nat = current.nacional;
    if (nat.activos > 0 || nat.ubicadosAnio > 0) return current;

    final totalFs = (syncPnpData['total_firestore_actual'] as num?)?.toInt() ?? 0;
    final totalUb = (syncPnpData['total_ubicados_portal'] as num?)?.toInt() ?? 0;
    final nuevos = (syncPnpData['casos_nuevos'] as num?)?.toInt() ?? 0;
    final activos = totalFs > totalUb && totalUb > 0 ? totalFs - totalUb : totalFs;
    if (activos <= 0 && totalUb <= 0) return current;

    return PeruStatsSnapshot(
      anioActual: current.anioActual,
      source: 'sync_pnp_summary',
      fechaHora: syncPnpData['fecha_hora']?.toString() ?? current.fechaHora,
      nacional: DepartmentCaseStats(
        key: _nationalKey,
        label: 'Todo el Perú',
        activos: activos,
        ubicadosAnio: totalUb,
        ubicadosTotal: totalUb,
        nuevos7d: nuevos,
      ),
      departamentos: current.departamentos,
    );
  }

  static String? normalizeToCanonical(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final upperNoAccents = PeruLocations.normalize(raw);
    if (upperNoAccents.contains('CALLAO')) return 'CALLAO';
    if (upperNoAccents == 'CUZCO') return 'CUSCO';
    return PeruLocations.canonicalDepartment(raw);
  }

  /// Resuelve el departamento predeterminado del usuario (Sesión -> GPS silencioso -> Perfil Firestore -> Lima)
  static Future<UserDepartmentResolution> resolveDefaultUserDepartment({
    bool promptGpsIfNeeded = false,
  }) async {
    try {
      final session = await SessionService.getUserSession();
      final sessionDept = normalizeToCanonical(session?['departamento']?.toString());
      if (sessionDept != null) {
        return UserDepartmentResolution(
          detectedDepartment: sessionDept,
          initialSelection: sessionDept,
          isVerifiedLocation: true,
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final prefDept = normalizeToCanonical(
        prefs.getString(GpsLocationService.keyUserDept) ??
            prefs.getString('user_departamento') ??
            prefs.getString('user_department') ??
            prefs.getString('gps_departamento'),
      );
      if (prefDept != null) {
        return UserDepartmentResolution(
          detectedDepartment: prefDept,
          initialSelection: prefDept,
          isVerifiedLocation: true,
        );
      }

      // Intentar lectura silenciosa (o interactiva si el usuario pulsó "Detectar GPS")
      final gpsResult = await GpsLocationService.getCurrentLocation(
        requestPermission: promptGpsIfNeeded,
      );
      if (gpsResult != null && gpsResult.source != LocationSource.nationalDefault) {
        final gpsDept = normalizeToCanonical(gpsResult.departamento);
        if (gpsDept != null) {
          return UserDepartmentResolution(
            detectedDepartment: gpsDept,
            initialSelection: gpsDept,
            isVerifiedLocation: true,
          );
        }
      }

      // Revisar perfil en Firestore si existe sesión autenticada con documento
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final docDept = normalizeToCanonical(doc.data()?['departamento']?.toString());
          if (docDept != null) {
            await prefs.setString(GpsLocationService.keyUserDept, docDept);
            return UserDepartmentResolution(
              detectedDepartment: docDept,
              initialSelection: docDept,
              isVerifiedLocation: true,
            );
          }
        }
      }
    } catch (_) {}

    // Fallback seguro cuando el usuario aún no ha compartido ubicación ni perfil
    return const UserDepartmentResolution(
      detectedDepartment: null,
      initialSelection: 'LIMA',
      isVerifiedLocation: false,
    );
  }

  static PeruStatsSnapshot _buildSnapshot({
    required Map<String, _MutableBucket> accum,
    required int anioActual,
    required String source,
    String? fechaHora,
    Map<String, dynamic>? explicitNacional,
  }) {
    final deptStats = <String, DepartmentCaseStats>{};
    int sumActivos = 0;
    int sumUbicadosAnio = 0;
    int sumUbicadosTotal = 0;
    int sumAmber = 0;
    int sumNuevos = 0;

    for (final key in PeruLocations.departamentos) {
      final b = accum[key] ?? _MutableBucket();
      deptStats[key] = DepartmentCaseStats(
        key: key,
        label: displayLabelFor(key),
        activos: b.activos,
        ubicadosAnio: b.ubicadosAnio,
        ubicadosTotal: b.ubicadosTotal,
        amberActivos: b.amberActivos,
        nuevos7d: b.nuevos7d,
      );
      sumActivos += b.activos;
      sumUbicadosAnio += b.ubicadosAnio;
      sumUbicadosTotal += b.ubicadosTotal;
      sumAmber += b.amberActivos;
      sumNuevos += b.nuevos7d;
    }

    final nat = explicitNacional != null
        ? DepartmentCaseStats(
            key: _nationalKey,
            label: 'Todo el Perú',
            activos: (explicitNacional['activos'] as num?)?.toInt() ?? sumActivos,
            ubicadosAnio:
                (explicitNacional['ubicados_anio'] as num?)?.toInt() ??
                (explicitNacional['ubicados_2026'] as num?)?.toInt() ??
                sumUbicadosAnio,
            ubicadosTotal:
                (explicitNacional['ubicados_total'] as num?)?.toInt() ??
                sumUbicadosTotal,
            amberActivos:
                (explicitNacional['amber_activos'] as num?)?.toInt() ?? sumAmber,
            nuevos7d:
                (explicitNacional['nuevos_7d'] as num?)?.toInt() ?? sumNuevos,
          )
        : DepartmentCaseStats(
            key: _nationalKey,
            label: 'Todo el Perú',
            activos: math.max(0, sumActivos),
            ubicadosAnio: math.max(0, sumUbicadosAnio),
            ubicadosTotal: math.max(0, sumUbicadosTotal),
            amberActivos: math.max(0, sumAmber),
            nuevos7d: math.max(0, sumNuevos),
          );

    return PeruStatsSnapshot(
      anioActual: anioActual,
      source: source,
      fechaHora: fechaHora,
      nacional: nat,
      departamentos: deptStats,
    );
  }
}

class _MutableBucket {
  int activos = 0;
  int ubicadosAnio = 0;
  int ubicadosTotal = 0;
  int amberActivos = 0;
  int nuevos7d = 0;
}
