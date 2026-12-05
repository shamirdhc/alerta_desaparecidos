import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/security/local_data_cipher.dart';
import 'mi_familia_demo_data.dart';

/// ============================================================================
/// 👨‍👩‍👧‍👦 MI FAMILIA SERVICE: CARNETS PREVENTIVOS Y FICHAS DE BÚSQUEDA RÁPIDA
/// ============================================================================
/// Módulo preventivo diseñado para almacenar en el dispositivo de forma cifrada y local
/// los perfiles y carnets de emergencia de familiares vulnerables:
/// - Niños y niñas en edad escolar.
/// - Adultos mayores con condiciones de riesgo (ej. Alzheimer, demencia senil).
/// - Personas con discapacidad o condición médica especial (ej. Autismo/TEA).
///
/// Capacidades del Módulo:
/// 1. Generación de Afiche Oficial en PDF con código QR de contacto instantáneo.
/// 2. Exportación e impresión directa para pegar en comisarías y lugares públicos.
/// 3. Precarga de perfiles ilustrativos (demostrativos) para capacitar a la ciudadanía.
class FamiliarProfile {
  final String id;
  final String nombreCompleto;
  final String parentesco; // Hijo, Hija, Padre, Madre, Abuelo/a, Hermano/a, Pareja, Mascota / Otro
  final int edad;
  final String dni; // Documento Nacional de Identidad
  final String? fotoBase64;
  final DateTime fechaActualizacionFoto;
  final bool isDemo;
  
  // Rasgos físicos seleccionables y rápidos
  final String estatura; // Ej: 1.20 m, 1.65 m
  final String contextura; // Delgada, Regular, Robusta
  final String colorPiel; // Clara, Trigueña, Morena
  final String colorCabello; // Negro, Castaño, Rubio, Canoso
  final String senasParticulares; // Lunares, cicatrices, tatuajes
  
  // Salud y contacto
  final String datosMedicos; // Alergias, medicación
  final String tipoSangre; // O+, A+, B+, AB+, etc.
  final String condicionEspecial; // Ninguna, Alzheimer, Autismo/TEA, etc.
  final String telefonoContacto; // Teléfono del tutor / familiar
  
  final String estiloCarnet; // 'auto', 'nino', 'nina'
  
  // Vestimenta dinámica
  final String ropaDelDia; // Ropa que lleva puesta hoy
  final DateTime fechaActualizacionRopa;

  Uint8List? _cachedFotoBytes;
  bool _fotoDecodeAttempted = false;

  /// Decodifica una única vez la fotografía Base64 y reutiliza los bytes en rebuilds.
  Uint8List? get decodedFotoBytes {
    if (_fotoDecodeAttempted) return _cachedFotoBytes;
    _fotoDecodeAttempted = true;
    final raw = fotoBase64;
    if (raw == null || raw.isEmpty) return null;
    try {
      _cachedFotoBytes = base64Decode(raw);
    } catch (_) {
      _cachedFotoBytes = null;
    }
    return _cachedFotoBytes;
  }

  FamiliarProfile({
    required this.id,
    required this.nombreCompleto,
    required this.parentesco,
    required this.edad,
    this.dni = '',
    this.fotoBase64,
    DateTime? fechaActualizacionFoto,
    this.estatura = '',
    this.contextura = 'Regular',
    this.colorPiel = 'Trigueña',
    this.colorCabello = 'Negro',
    this.senasParticulares = '',
    this.datosMedicos = '',
    this.tipoSangre = 'O+',
    this.condicionEspecial = 'Ninguna',
    this.telefonoContacto = '',
    this.estiloCarnet = 'auto',
    this.ropaDelDia = '',
    DateTime? fechaActualizacionRopa,
    this.isDemo = false,
  })  : fechaActualizacionFoto = fechaActualizacionFoto ?? DateTime.now(),
        fechaActualizacionRopa = fechaActualizacionRopa ?? DateTime.now();

  bool get esFemenino {
    if (estiloCarnet == 'nina') return true;
    if (estiloCarnet == 'nino') return false;
    final p = parentesco.toLowerCase();
    final n = nombreCompleto.toLowerCase();
    return p.contains('hija') ||
        p.contains('niña') ||
        p.contains('madre') ||
        p.contains('abuela') ||
        p.contains('hermana') ||
        p.contains('prima') ||
        p.contains('tia') ||
        p.contains('tía') ||
        p.contains('sobrina') ||
        n.endsWith('a ') ||
        n.endsWith('a');
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombreCompleto': nombreCompleto,
        'parentesco': parentesco,
        'edad': edad,
        'dni': dni,
        'fotoBase64': fotoBase64,
        'fechaActualizacionFoto': fechaActualizacionFoto.toIso8601String(),
        'estatura': estatura,
        'contextura': contextura,
        'colorPiel': colorPiel,
        'colorCabello': colorCabello,
        'senasParticulares': senasParticulares,
        'datosMedicos': datosMedicos,
        'tipoSangre': tipoSangre,
        'condicionEspecial': condicionEspecial,
        'telefonoContacto': telefonoContacto,
        'estiloCarnet': estiloCarnet,
        'ropaDelDia': ropaDelDia,
        'fechaActualizacionRopa': fechaActualizacionRopa.toIso8601String(),
        'isDemo': isDemo,
      };

  factory FamiliarProfile.fromMap(Map<String, dynamic> map) {
    return FamiliarProfile(
      id: map['id'] ?? '',
      nombreCompleto: map['nombreCompleto'] ?? '',
      parentesco: map['parentesco'] ?? 'Familiar',
      edad: (map['edad'] as num?)?.toInt() ?? 0,
      dni: map['dni'] ?? '',
      fotoBase64: map['fotoBase64'],
      fechaActualizacionFoto: map['fechaActualizacionFoto'] != null
          ? DateTime.tryParse(map['fechaActualizacionFoto']) ?? DateTime.now()
          : DateTime.now(),
      estatura: map['estatura'] ?? '',
      contextura: map['contextura'] ?? 'Regular',
      colorPiel: map['colorPiel'] ?? 'Trigueña',
      colorCabello: map['colorCabello'] ?? 'Negro',
      senasParticulares: map['senasParticulares'] ?? map['caracteristicas'] ?? '',
      datosMedicos: map['datosMedicos'] ?? '',
      tipoSangre: map['tipoSangre'] ?? 'O+',
      condicionEspecial: map['condicionEspecial'] ?? 'Ninguna',
      telefonoContacto: map['telefonoContacto'] ?? '',
      estiloCarnet: map['estiloCarnet'] ?? 'auto',
      ropaDelDia: map['ropaDelDia'] ?? '',
      fechaActualizacionRopa: map['fechaActualizacionRopa'] != null
          ? DateTime.tryParse(map['fechaActualizacionRopa']) ?? DateTime.now()
          : DateTime.now(),
      isDemo: map['isDemo'] == true,
    );
  }

  FamiliarProfile copyWith({
    String? nombreCompleto,
    String? parentesco,
    int? edad,
    String? dni,
    String? fotoBase64,
    DateTime? fechaActualizacionFoto,
    String? estatura,
    String? contextura,
    String? colorPiel,
    String? colorCabello,
    String? senasParticulares,
    String? datosMedicos,
    String? tipoSangre,
    String? condicionEspecial,
    String? telefonoContacto,
    String? estiloCarnet,
    String? ropaDelDia,
    DateTime? fechaActualizacionRopa,
    bool? isDemo,
  }) {
    return FamiliarProfile(
      id: id,
      nombreCompleto: nombreCompleto ?? this.nombreCompleto,
      parentesco: parentesco ?? this.parentesco,
      edad: edad ?? this.edad,
      dni: dni ?? this.dni,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      fechaActualizacionFoto: fechaActualizacionFoto ?? this.fechaActualizacionFoto,
      estatura: estatura ?? this.estatura,
      contextura: contextura ?? this.contextura,
      colorPiel: colorPiel ?? this.colorPiel,
      colorCabello: colorCabello ?? this.colorCabello,
      senasParticulares: senasParticulares ?? this.senasParticulares,
      datosMedicos: datosMedicos ?? this.datosMedicos,
      tipoSangre: tipoSangre ?? this.tipoSangre,
      condicionEspecial: condicionEspecial ?? this.condicionEspecial,
      telefonoContacto: telefonoContacto ?? this.telefonoContacto,
      estiloCarnet: estiloCarnet ?? this.estiloCarnet,
      ropaDelDia: ropaDelDia ?? this.ropaDelDia,
      fechaActualizacionRopa: fechaActualizacionRopa ?? this.fechaActualizacionRopa,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  /// Retorna un resumen legible de los rasgos físicos
  String get resumenRasgosFisicos {
    final list = <String>[];
    if (estatura.isNotEmpty) list.add('Estatura: $estatura');
    if (contextura.isNotEmpty) list.add('Contextura: $contextura');
    if (colorPiel.isNotEmpty) list.add('Piel: $colorPiel');
    if (colorCabello.isNotEmpty) list.add('Cabello: $colorCabello');
    if (senasParticulares.isNotEmpty) list.add('Señas: $senasParticulares');
    return list.join(' | ');
  }
}

class MiFamiliaService extends ChangeNotifier {
  static const String _storageKey = 'mi_familia_segura_profiles_v3';
  static const String _encryptedStorageKey = 'mi_familia_segura_profiles_v4_enc';
  List<FamiliarProfile> _familiares = [];
  List<FamiliarProfile> _demoProfiles = [];
  bool _isLoaded = false;

  /// Lista de familiares reales registrados por el usuario
  List<FamiliarProfile> get familiares => List.unmodifiable(_familiares);

  /// Lista de perfiles ilustrativos de demostración (Niño escolar, Niña, Adulto Mayor)
  List<FamiliarProfile> get demoProfiles => List.unmodifiable(_demoProfiles);

  bool get isLoaded => _isLoaded;

  MiFamiliaService() {
    _demoProfiles = MiFamiliaDemoData.getDemoProfiles();
    loadFamiliares();
  }

  Future<void> loadFamiliares() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encStr = prefs.getString(_encryptedStorageKey);
      String? jsonStr;
      bool needsMigrationToEncrypted = false;

      if (encStr != null && encStr.isNotEmpty) {
        jsonStr = await LocalDataCipher.decryptPayload(encStr, prefsOverride: prefs);
      }

      if (jsonStr == null || jsonStr.isEmpty) {
        final legacy = prefs.getString(_storageKey) ??
            prefs.getString('mi_familia_segura_profiles_v2') ??
            prefs.getString('mi_familia_segura_profiles_v1');
        if (legacy != null && legacy.isNotEmpty) {
          jsonStr = await LocalDataCipher.decryptPayload(legacy, prefsOverride: prefs);
          needsMigrationToEncrypted = jsonStr != null && jsonStr.isNotEmpty;
        }
      }

      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(jsonStr);
        final allLoaded = decoded.map((m) => FamiliarProfile.fromMap(m)).toList();
        // Filtramos estrictamente solo los registros reales
        final realOnly = allLoaded.where((f) => !f.isDemo && !f.id.startsWith('demo_')).toList();
        _familiares = realOnly;
        if (needsMigrationToEncrypted || allLoaded.length != realOnly.length) {
          await _persist();
        }
      } else {
        _familiares = [];
      }
    } catch (e) {
      debugPrint('Error cargando familiares: $e');
      _familiares = [];
    } finally {
      if (_demoProfiles.isEmpty || _demoProfiles.any((d) => d.fotoBase64 == null)) {
        _demoProfiles = await MiFamiliaDemoData.getDemoProfilesAsync();
      }
      _isLoaded = true;
      notifyListeners();
    }
  }

  /// Restablece los perfiles demostrativos precargados (Niño, Niña, Adulto Mayor)
  Future<void> restoreDemoProfiles() async {
    _demoProfiles = await MiFamiliaDemoData.getDemoProfilesAsync();
    notifyListeners();
  }

  Future<void> saveFamiliar(FamiliarProfile profile) async {
    if (profile.isDemo || profile.id.startsWith('demo_')) {
      final idx = _demoProfiles.indexWhere((f) => f.id == profile.id);
      if (idx >= 0) {
        _demoProfiles[idx] = profile;
      } else {
        _demoProfiles.add(profile);
      }
      notifyListeners();
      return;
    }

    final index = _familiares.indexWhere((f) => f.id == profile.id);
    if (index >= 0) {
      _familiares[index] = profile;
    } else {
      _familiares.add(profile);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> updateFoto(String id, String fotoBase64) async {
    final demoIdx = _demoProfiles.indexWhere((f) => f.id == id);
    if (demoIdx >= 0) {
      _demoProfiles[demoIdx] = _demoProfiles[demoIdx].copyWith(
        fotoBase64: fotoBase64,
        fechaActualizacionFoto: DateTime.now(),
      );
      notifyListeners();
      return;
    }

    final index = _familiares.indexWhere((f) => f.id == id);
    if (index >= 0) {
      _familiares[index] = _familiares[index].copyWith(
        fotoBase64: fotoBase64,
        fechaActualizacionFoto: DateTime.now(),
      );
      await _persist();
      notifyListeners();
    }
  }

  Future<void> updateRopaDelDia(String id, String ropa) async {
    final demoIdx = _demoProfiles.indexWhere((f) => f.id == id);
    if (demoIdx >= 0) {
      _demoProfiles[demoIdx] = _demoProfiles[demoIdx].copyWith(
        ropaDelDia: ropa,
        fechaActualizacionRopa: DateTime.now(),
      );
      notifyListeners();
      return;
    }

    final index = _familiares.indexWhere((f) => f.id == id);
    if (index >= 0) {
      _familiares[index] = _familiares[index].copyWith(
        ropaDelDia: ropa,
        fechaActualizacionRopa: DateTime.now(),
      );
      await _persist();
      notifyListeners();
    }
  }

  Future<void> deleteFamiliar(String id) async {
    _demoProfiles.removeWhere((f) => f.id == id);
    _familiares.removeWhere((f) => f.id == id);
    await _persist();
    notifyListeners();
  }

  /// Borra todas las fichas locales de Mi Familia Segura al eliminar la cuenta del usuario.
  static Future<void> clearAllLocalData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_encryptedStorageKey),
        prefs.remove(_storageKey),
        prefs.remove('mi_familia_segura_profiles_v2'),
        prefs.remove('mi_familia_segura_profiles_v1'),
      ]);
    } catch (e) {
      debugPrint('Error limpiando datos locales de Mi Familia: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_familiares.map((f) => f.toMap()).toList());
      final encrypted = await LocalDataCipher.encryptPayload(jsonStr, prefsOverride: prefs);
      await prefs.setString(_encryptedStorageKey, encrypted);
      // Purgar claves antiguas en texto plano tras migrar a almacenamiento cifrado
      await Future.wait([
        prefs.remove(_storageKey),
        prefs.remove('mi_familia_segura_profiles_v2'),
        prefs.remove('mi_familia_segura_profiles_v1'),
      ]);
    } catch (e) {
      debugPrint('Error guardando familiares: $e');
    }
  }

  /// Genera texto de alerta inmediata para WhatsApp / Redes Sociales
  String generarTextoAlertaInmediata(FamiliarProfile f, {String? ubicacionActual}) {
    final buffer = StringBuffer();
    buffer.writeln('🚨 *¡ALERTA URGENTE DE EXTRAVÍO!* 🚨');
    buffer.writeln('Por favor ayúdanos a encontrar a: *${f.nombreCompleto.toUpperCase()}*');
    buffer.writeln('👤 *Parentesco:* ${f.parentesco}');
    buffer.writeln('🎂 *Edad:* ${f.edad} años');
    if (f.condicionEspecial.isNotEmpty && f.condicionEspecial != 'Ninguna') {
      buffer.writeln('🩺 *Condición Especial:* ${f.condicionEspecial}');
    }
    if (f.ropaDelDia.isNotEmpty) {
      buffer.writeln('👕 *Vestimenta de hoy:* ${f.ropaDelDia}');
    }
    final rasgos = f.resumenRasgosFisicos;
    if (rasgos.isNotEmpty) {
      buffer.writeln('🔍 *Rasgos físicos:* $rasgos');
    }
    if (f.datosMedicos.isNotEmpty) {
      buffer.writeln('⚠️ *Datos Médicos:* ${f.datosMedicos}');
    }
    if (f.telefonoContacto.isNotEmpty) {
      buffer.writeln('📞 *Contacto Familia/Tutor:* ${f.telefonoContacto}');
    }
    if (ubicacionActual != null && ubicacionActual.isNotEmpty) {
      buffer.writeln('📍 *Última zona conocida / Punto de alerta:* $ubicacionActual');
    }
    buffer.writeln('\n📞 *Líneas de Auxilio Inmediato:*');
    buffer.writeln('• Central Policía: *105*');
    buffer.writeln('• Desaparecidos PNP: *114*');
    buffer.writeln('• Plataforma Ciudadana: https://pnpalerta.web.app');
    buffer.writeln('\n_Generado con Alerta Desaparecidos - Kit Familiar Seguro_');
    return buffer.toString();
  }
}
