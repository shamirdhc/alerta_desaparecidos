import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle, ByteData;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/desaparecido.dart';
import '../../domain/enums.dart';
import '../../services/gps_location_service.dart';

/// ============================================================================
/// 💾 DESAPARECIDO LOCAL DATA SOURCE: BASE DE DATOS Y CACHÉ OFFLINE-FIRST
/// ============================================================================
/// Administra el almacenamiento persistente en el dispositivo móvil:
/// 1. Motor SQLite nativo (sqflite) en Android/iOS con base de datos `desaparecidos_local.db`.
/// 2. Semilla Policial Precargada (Seed v3): Garantiza que incluso en zonas rurales sin internet
///    o en caso de caída de red, la ciudadanía y los efectivos puedan consultar los casos críticos.
/// 3. Estrategia de Sincronización Diferida: Descarga e indexa actualizaciones de Firestore
///    cuando se recupera la conectividad sin bloquear la experiencia del usuario.
class DesaparecidoLocalDataSource {
  static const String _dbName = 'desaparecidos_local.db';
  static const int _dbVersion = 1;
  static const String tableName = 'desaparecidos_local';
  static const String keyLastSync = 'desaparecidos_last_sync_timestamp';
  static const String keySeedVersion = 'desaparecidos_seed_version_v3';
  static const int currentSeedVersion = 3;

  static Database? _database;

  Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final Directory documentsDirectory = await getApplicationDocumentsDirectory();
    final String path = join(documentsDirectory.path, _dbName);
    final dbFile = File(path);

    final prefs = await SharedPreferences.getInstance();
    final int savedSeedVersion = prefs.getInt(keySeedVersion) ?? 0;

    final bool shouldSeed = !await dbFile.exists() || savedSeedVersion < currentSeedVersion;

    if (shouldSeed) {
      try {
        debugPrint('🚀 [LOCAL-DB] Instalando/Actualizando base de datos nacional SQLite precompilada (seed v$currentSeedVersion)...');
        final ByteData data = await rootBundle.load('assets/data/desaparecidos_seed.db.gz');
        final List<int> compressed = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        final List<int> bytes = gzip.decode(compressed);
        await dbFile.writeAsBytes(bytes, flush: true);
        await prefs.setInt(keySeedVersion, currentSeedVersion);
        await prefs.setInt(keyLastSync, DateTime.now().millisecondsSinceEpoch);
        debugPrint('✅ [LOCAL-DB] Base de datos precompilada instalada exitosamente (${bytes.length} bytes).');
      } catch (e) {
        debugPrint('⚠️ [LOCAL-DB] Error instalando seed de base de datos: $e');
      }
    }

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableName (
        id TEXT PRIMARY KEY,
        nombres TEXT NOT NULL,
        apellidos TEXT NOT NULL,
        sexo TEXT,
        dni TEXT,
        telefono_contacto TEXT,
        fecha_nacimiento INTEGER,
        fecha_desaparicion INTEGER NOT NULL,
        departamento TEXT NOT NULL,
        provincia TEXT,
        distrito TEXT,
        detalles_adicionales TEXT,
        estado TEXT NOT NULL DEFAULT 'activo',
        fecha_encontrado INTEGER,
        encontrado_detalles TEXT,
        foto_url TEXT,
        imagen_ficha_url TEXT,
        fecha_creacion INTEGER,
        fecha_actualizacion INTEGER,
        fecha_expiracion INTEGER,
        unidad_a_cargo TEXT,
        depitptim_id TEXT,
        depitptim_nombre TEXT,
        unidad_registradora TEXT,
        fecha_reasignacion_depitptim INTEGER
      )
    ''');

    // Índices para máxima velocidad de filtrado, paginación y ordenamiento
    await db.execute('CREATE INDEX idx_dl_fecha ON $tableName(fecha_desaparicion DESC)');
    await db.execute('CREATE INDEX idx_dl_estado_fecha ON $tableName(estado, fecha_desaparicion DESC)');
    await db.execute('CREATE INDEX idx_dl_depto_fecha ON $tableName(departamento, fecha_desaparicion DESC)');
    await db.execute('CREATE INDEX idx_dl_estado_depto ON $tableName(estado, departamento, fecha_desaparicion DESC)');
    await db.execute('CREATE INDEX idx_dl_expiracion ON $tableName(fecha_expiracion)');
  }

  Map<String, dynamic> _toMapDb(Desaparecido d) {
    return {
      'id': d.id,
      'nombres': d.nombres,
      'apellidos': d.apellidos,
      'sexo': d.sexo,
      'dni': d.dni,
      'telefono_contacto': d.telefonoContacto,
      'fecha_nacimiento': d.fechaNacimiento?.millisecondsSinceEpoch,
      'fecha_desaparicion': d.fechaDesaparicion?.millisecondsSinceEpoch ?? 0,
      'departamento': d.departamento ?? '',
      'provincia': d.provincia,
      'distrito': d.distrito,
      'detalles_adicionales': d.detallesAdicionales,
      'estado': d.estado ?? 'activo',
      'fecha_encontrado': d.fechaEncontrado?.millisecondsSinceEpoch,
      'encontrado_detalles': d.encontradoDetalles,
      'foto_url': d.fotoUrl,
      'imagen_ficha_url': d.imagenFichaUrl,
      'fecha_creacion': d.fechaCreacion?.millisecondsSinceEpoch,
      'fecha_actualizacion': d.fechaActualizacion?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
      // 5 meses de vigencia estricta por regla de negocio
      'fecha_expiracion': d.fechaDesaparicion?.add(const Duration(days: 150)).millisecondsSinceEpoch,
      'unidad_a_cargo': d.unidadACargo,
      'depitptim_id': d.depitptimId,
      'depitptim_nombre': d.depitptimNombre,
      'unidad_registradora': d.unidadRegistradora,
      'fecha_reasignacion_depitptim': d.fechaReasignacionDepitptim?.millisecondsSinceEpoch,
    };
  }

  /// Guarda o actualiza un lote de desaparecidos en SQLite
  Future<void> saveDesaparecidosBatch(List<Desaparecido> list) async {
    if (kIsWeb || list.isEmpty) return;
    final db = await database;
    if (db == null) return;

    final batch = db.batch();
    for (final d in list) {
      if (d.id == null || d.id!.isEmpty) continue;
      batch.insert(
        tableName,
        _toMapDb(d),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Obtiene los casos de la base de datos local con filtros y paginación
  Future<List<Desaparecido>> getDesaparecidos({
    MissingFilter filter = MissingFilter.active,
    String? departamento,
    String? provincia,
    String? searchQuery,
    int limit = 30,
    int offset = 0,
  }) async {
    if (kIsWeb) return [];
    final db = await database;
    if (db == null) return [];

    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    // 1. Filtro por estado
    if (filter == MissingFilter.found) {
      whereClauses.add("estado = 'encontrado'");
    } else if (filter == MissingFilter.active) {
      whereClauses.add("estado != 'encontrado'");
    }

    // 2. Filtro por departamento
    final cleanDept = departamento?.trim();
    if (cleanDept != null &&
        cleanDept.isNotEmpty &&
        cleanDept.toLowerCase() != 'todos' &&
        cleanDept.toLowerCase() != 'todos los departamentos') {
      final variants = GpsLocationService.getDepartmentVariants(cleanDept);
      final upperVariants = variants.map((v) => v.toUpperCase().trim()).toSet().toList();
      if (upperVariants.isNotEmpty) {
        final placeholders = List.filled(upperVariants.length, '?').join(', ');
        whereClauses.add("UPPER(TRIM(departamento)) IN ($placeholders)");
        whereArgs.addAll(upperVariants);
      } else {
        whereClauses.add("UPPER(TRIM(departamento)) = ?");
        whereArgs.add(cleanDept.toUpperCase());
      }
    }

    // 2.1 Filtro por provincia
    final cleanProv = provincia?.trim();
    if (cleanProv != null &&
        cleanProv.isNotEmpty &&
        cleanProv.toLowerCase() != 'todas' &&
        cleanProv.toLowerCase() != 'todas las provincias') {
      final pLike = '%${cleanProv.toUpperCase()}%';
      whereClauses.add("(UPPER(COALESCE(provincia, '')) LIKE ? OR UPPER(COALESCE(distrito, '')) LIKE ?)");
      whereArgs.addAll([pLike, pLike]);
    }

    // 3. Filtro por búsqueda de texto (robusto, por partes de nombres, apellidos y sin sensibilidad a tildes)
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final tokens = searchQuery.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      for (final rawToken in tokens) {
        final normToken = rawToken
            .toUpperCase()
            .replaceAll('Á', 'A')
            .replaceAll('É', 'E')
            .replaceAll('Í', 'I')
            .replaceAll('Ó', 'O')
            .replaceAll('Ú', 'U');
        final q = '%$normToken%';
        whereClauses.add('''
          (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(UPPER(COALESCE(nombres, '') || ' ' || COALESCE(apellidos, '')), 'Á', 'A'), 'É', 'E'), 'Í', 'I'), 'Ó', 'O'), 'Ú', 'U') LIKE ?
           OR UPPER(COALESCE(dni, '')) LIKE ?)
        ''');
        whereArgs.addAll([q, q]);
      }
    }

    // 4. Regla estricta de 5 meses (150 días)
    final limiteCincoMesesMs = DateTime.now().subtract(const Duration(days: 150)).millisecondsSinceEpoch;
    if (filter == MissingFilter.active) {
      whereClauses.add("fecha_desaparicion >= ?");
      whereArgs.add(limiteCincoMesesMs);
    } else {
      whereClauses.add("(fecha_encontrado >= ? OR fecha_desaparicion >= ?)");
      whereArgs.addAll([limiteCincoMesesMs, limiteCincoMesesMs]);
    }

    // 5. Sólo mostrar en feed casos con fotografía o Nota de Alerta disponible
    whereClauses.add(
      "((foto_url IS NOT NULL AND TRIM(foto_url) != '') OR (imagen_ficha_url IS NOT NULL AND TRIM(imagen_ficha_url) != ''))",
    );

    final whereString = whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null;

    // Ordenamiento: Encontrados por fecha de hallazgo desc, activos por fecha de desaparición desc
    final orderBy = filter == MissingFilter.found
        ? "COALESCE(fecha_encontrado, fecha_desaparicion) DESC, id DESC"
        : "fecha_desaparicion DESC, id DESC";

    final rows = await db.query(
      tableName,
      where: whereString,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );

    return rows.map((row) => Desaparecido.fromMap(row, row['id'] as String?)).toList();
  }

  /// Conteo total rápido de registros que coinciden con los filtros
  Future<int> getTotalCount({
    MissingFilter filter = MissingFilter.active,
    String? departamento,
    String? provincia,
    String? searchQuery,
  }) async {
    if (kIsWeb) return 0;
    final db = await database;
    if (db == null) return 0;

    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    if (filter == MissingFilter.found) {
      whereClauses.add("estado = 'encontrado'");
    } else if (filter == MissingFilter.active) {
      whereClauses.add("estado != 'encontrado'");
    }

    final cleanDept = departamento?.trim();
    if (cleanDept != null &&
        cleanDept.isNotEmpty &&
        cleanDept.toLowerCase() != 'todos' &&
        cleanDept.toLowerCase() != 'todos los departamentos') {
      final variants = GpsLocationService.getDepartmentVariants(cleanDept);
      final upperVariants = variants.map((v) => v.toUpperCase().trim()).toSet().toList();
      if (upperVariants.isNotEmpty) {
        final placeholders = List.filled(upperVariants.length, '?').join(', ');
        whereClauses.add("UPPER(TRIM(departamento)) IN ($placeholders)");
        whereArgs.addAll(upperVariants);
      } else {
        whereClauses.add("UPPER(TRIM(departamento)) = ?");
        whereArgs.add(cleanDept.toUpperCase());
      }
    }

    final cleanProv = provincia?.trim();
    if (cleanProv != null &&
        cleanProv.isNotEmpty &&
        cleanProv.toLowerCase() != 'todas' &&
        cleanProv.toLowerCase() != 'todas las provincias') {
      final pLike = '%${cleanProv.toUpperCase()}%';
      whereClauses.add("(UPPER(COALESCE(provincia, '')) LIKE ? OR UPPER(COALESCE(distrito, '')) LIKE ?)");
      whereArgs.addAll([pLike, pLike]);
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final tokens = searchQuery.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      for (final rawToken in tokens) {
        final normToken = rawToken
            .toUpperCase()
            .replaceAll('Á', 'A')
            .replaceAll('É', 'E')
            .replaceAll('Í', 'I')
            .replaceAll('Ó', 'O')
            .replaceAll('Ú', 'U');
        final q = '%$normToken%';
        whereClauses.add('''
          (REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(UPPER(COALESCE(nombres, '') || ' ' || COALESCE(apellidos, '')), 'Á', 'A'), 'É', 'E'), 'Í', 'I'), 'Ó', 'O'), 'Ú', 'U') LIKE ?
           OR UPPER(COALESCE(dni, '')) LIKE ?)
        ''');
        whereArgs.addAll([q, q]);
      }
    }

    final limiteCincoMesesMs = DateTime.now().subtract(const Duration(days: 150)).millisecondsSinceEpoch;
    if (filter == MissingFilter.active) {
      whereClauses.add("fecha_desaparicion >= ?");
      whereArgs.add(limiteCincoMesesMs);
    } else {
      whereClauses.add("(fecha_encontrado >= ? OR fecha_desaparicion >= ?)");
      whereArgs.addAll([limiteCincoMesesMs, limiteCincoMesesMs]);
    }

    // Sólo casos con fotografía o Nota de Alerta
    whereClauses.add(
      "((foto_url IS NOT NULL AND TRIM(foto_url) != '') OR (imagen_ficha_url IS NOT NULL AND TRIM(imagen_ficha_url) != ''))",
    );

    final whereString = whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null;

    final result = await db.rawQuery(
      'SELECT COUNT(*) as total FROM $tableName ${whereString != null ? 'WHERE $whereString' : ''}',
      whereArgs.isNotEmpty ? whereArgs : null,
    );

    if (result.isNotEmpty && result.first['total'] != null) {
      return Sqflite.firstIntValue(result) ?? 0;
    }
    return 0;
  }

  /// Total general de casos almacenados localmente
  Future<int> getLocalCount() async {
    if (kIsWeb) return 0;
    final db = await database;
    if (db == null) return 0;
    final result = await db.rawQuery('SELECT COUNT(*) as total FROM $tableName');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Actualiza un caso a estado encontrado localmente
  Future<void> markAsFoundLocal(String id, DateTime fecha, String detalles) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;
    await db.update(
      tableName,
      {
        'estado': 'encontrado',
        'fecha_encontrado': fecha.millisecondsSinceEpoch,
        'encontrado_detalles': detalles.toUpperCase(),
        'fecha_actualizacion': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Elimina casos que exceden los 5 meses (150 días)
  Future<int> purgeExpiredCases() async {
    if (kIsWeb) return 0;
    final db = await database;
    if (db == null) return 0;
    final limiteMs = DateTime.now().subtract(const Duration(days: 150)).millisecondsSinceEpoch;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    return await db.delete(
      tableName,
      where: "(estado != 'encontrado' AND (fecha_desaparicion < ? OR (fecha_expiracion IS NOT NULL AND fecha_expiracion < ?))) OR (estado = 'encontrado' AND COALESCE(fecha_encontrado, fecha_desaparicion) < ?)",
      whereArgs: [limiteMs, nowMs, limiteMs],
    );
  }

  /// Obtiene la marca de tiempo de la última sincronización con Firebase
  Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final millis = prefs.getInt(keyLastSync);
    if (millis != null) {
      return DateTime.fromMillisecondsSinceEpoch(millis);
    }
    return null;
  }

  /// Guarda la marca de tiempo de sincronización exitosa
  Future<void> setLastSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(keyLastSync, time.millisecondsSinceEpoch);
  }
}
