import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/services.dart';

import '../core/utils/app_logger.dart';
/// Helper multiplataforma de Ubigeo Perú.
/// Soporta Web y Safari parseando en memoria 'assets/ubigeo_peru.sql',
/// y en Android/iOS nativo ejecuta un Batch transaccional optimizado.
({
  List<Map<String, dynamic>> departments,
  List<Map<String, dynamic>> provinces,
  List<Map<String, dynamic>> districts,
}) _parseUbigeoSqlIsolate(String sqlScript) {
  final depts = <Map<String, dynamic>>[];
  final provs = <Map<String, dynamic>>[];
  final dists = <Map<String, dynamic>>[];
  final RegExp tupleRegex = RegExp(
    r"\('([^']*)',\s*'([^']*)'(?:,\s*'([^']*)')?(?:,\s*'([^']*)')?\)",
  );

  for (final rawLine in sqlScript.split(';')) {
    final line = rawLine.trim();
    if (line.contains('ubigeo_peru_departments')) {
      for (final m in tupleRegex.allMatches(line)) {
        depts.add({'id': m.group(1) ?? '', 'name': m.group(2) ?? ''});
      }
    } else if (line.contains('ubigeo_peru_provinces')) {
      for (final m in tupleRegex.allMatches(line)) {
        provs.add({
          'id': m.group(1) ?? '',
          'name': m.group(2) ?? '',
          'department_id': m.group(3) ?? '',
        });
      }
    } else if (line.contains('ubigeo_peru_districts')) {
      for (final m in tupleRegex.allMatches(line)) {
        dists.add({
          'id': m.group(1) ?? '',
          'name': m.group(2) ?? '',
          'province_id': m.group(3) ?? '',
          'department_id': m.group(4) ?? '',
        });
      }
    }
  }
  return (departments: depts, provinces: provs, districts: dists);
}

class DatabaseHelper {
  static const String sqlFileName = 'ubigeo_peru.sql';
  static const String dbName = 'ubigeo_peru.sqlite';
  static Database? _database;
  static Future<Database>? _initFuture;
  static Future<void>? _webInitFuture;

  static List<Map<String, dynamic>>? _webDepartmentsCache;
  static List<Map<String, dynamic>>? _webProvincesCache;
  static List<Map<String, dynamic>>? _webDistrictsCache;

  Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null && _database!.isOpen) return _database!;
    _initFuture ??= _initDatabase();
    try {
      _database = await _initFuture!;
      return _database!;
    } catch (e) {
      _initFuture = null;
      rethrow;
    }
  }

  Future<void> _ensureWebMemoryCache() async {
    if (_webDepartmentsCache != null) return;
    _webInitFuture ??= _loadWebMemoryCache();
    try {
      await _webInitFuture;
    } catch (_) {
      _webInitFuture = null;
    }
  }

  Future<void> _loadWebMemoryCache() async {
    try {
      final String sqlScript = await rootBundle.loadString('assets/$sqlFileName');
      final parsed = await compute(_parseUbigeoSqlIsolate, sqlScript);
      _webDepartmentsCache = parsed.departments;
      _webProvincesCache = parsed.provinces;
      _webDistrictsCache = parsed.districts;
      AppLogger.debug(
        'DatabaseHelpers',
        '✅ [UbigeoWeb] Departamentos: ${_webDepartmentsCache!.length}, Provincias: ${_webProvincesCache!.length}, Distritos: ${_webDistrictsCache!.length}',
      );
    } catch (e) {
      _webDepartmentsCache = const [];
      _webProvincesCache = const [];
      _webDistrictsCache = const [];
      debugPrint('[UbigeoMemory] Error cargando ubigeo en memoria: $e');
    }
  }

  Future<Database> _initDatabase() async {
    final String dbPath = await getDatabasesPath();
    final String path = join(dbPath, dbName);

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        final String sqlScript = await rootBundle.loadString('assets/$sqlFileName');
        final List<String> sqlCommands = sqlScript.split(';');
        final Batch batch = db.batch();
        for (final command in sqlCommands) {
          if (command.trim().isNotEmpty) {
            batch.execute(command.trim());
          }
        }
        await batch.commit(noResult: true);
      },
    );
  }

  Future<List<Map<String, dynamic>>> getDepartamentos() async {
    if (kIsWeb) {
      await _ensureWebMemoryCache();
      return _webDepartmentsCache ?? [];
    }
    try {
      final db = await database;
      return await db!.query('ubigeo_peru_departments');
    } catch (_) {
      await _ensureWebMemoryCache();
      return _webDepartmentsCache ?? [];
    }
  }

  Future<List<Map<String, dynamic>>> getProvincias(String departmentId) async {
    if (kIsWeb) {
      await _ensureWebMemoryCache();
      return (_webProvincesCache ?? [])
          .where((p) => p['department_id'] == departmentId)
          .toList();
    }
    try {
      final db = await database;
      return await db!.query(
        'ubigeo_peru_provinces',
        where: 'department_id = ?',
        whereArgs: [departmentId],
      );
    } catch (_) {
      await _ensureWebMemoryCache();
      return (_webProvincesCache ?? [])
          .where((p) => p['department_id'] == departmentId)
          .toList();
    }
  }

  Future<List<Map<String, dynamic>>> getDistritos(String provinceId) async {
    if (kIsWeb) {
      await _ensureWebMemoryCache();
      return (_webDistrictsCache ?? [])
          .where((d) => d['province_id'] == provinceId)
          .toList();
    }
    try {
      final db = await database;
      return await db!.query(
        'ubigeo_peru_districts',
        where: 'province_id = ?',
        whereArgs: [provinceId],
      );
    } catch (_) {
      await _ensureWebMemoryCache();
      return (_webDistrictsCache ?? [])
          .where((d) => d['province_id'] == provinceId)
          .toList();
    }
  }
}