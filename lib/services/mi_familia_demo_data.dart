import 'dart:convert';
import 'package:flutter/services.dart';
import 'mi_familia_service.dart';

/// Perfiles demostrativos ilustrativos para 'Mi Familia Segura'.
/// Carga las miniaturas optimizadas (~15-20 KB) bajo demanda desde `assets/images/`
/// evitando embeber cadenas Base64 pesadas dentro del código binario/JS compilado.
class MiFamiliaDemoData {
  static final Map<String, String?> _cachedThumbBase64 = {};

  static const Map<String, String> _assetPaths = {
    'demo_nino_mateo': 'assets/images/demo_mateo_thumb.jpg',
    'demo_nina_luciana': 'assets/images/demo_luciana_thumb.jpg',
    'demo_abuelo_manuel': 'assets/images/demo_abuelo_manuel_thumb.jpg',
  };

  static Future<String?> _loadThumbBase64(String id) async {
    if (_cachedThumbBase64.containsKey(id)) {
      return _cachedThumbBase64[id];
    }
    final assetPath = _assetPaths[id];
    if (assetPath == null) return null;
    try {
      final data = await rootBundle.load(assetPath);
      final encoded = base64Encode(data.buffer.asUint8List());
      _cachedThumbBase64[id] = encoded;
      return encoded;
    } catch (_) {
      return null;
    }
  }

  /// Devuelve los perfiles ilustrativos de forma síncrona usando la caché en RAM
  /// si ya fue precargada (para render inicial inmediato sin jank).
  static List<FamiliarProfile> getDemoProfiles() {
    return [
      FamiliarProfile(
        id: 'demo_nino_mateo',
        nombreCompleto: 'Mateo Sebastián Rojas',
        parentesco: 'Hijo',
        edad: 7,
        dni: '74829104',
        fotoBase64: _cachedThumbBase64['demo_nino_mateo'],
        estatura: '1.22 m',
        contextura: 'Delgada',
        colorPiel: 'Trigueña',
        colorCabello: 'Negro',
        senasParticulares:
            'Lunar visible en el lado izquierdo del cuello, pequeña cicatriz en la ceja',
        datosMedicos: 'Alérgico a la Penicilina',
        tipoSangre: 'O+',
        condicionEspecial: 'Ninguna',
        telefonoContacto: '984 512 876',
        estiloCarnet: 'nino',
        ropaDelDia:
            'Buzo escolar azul marino con franja ploma, casaca polar azul y zapatillas negras de colegio',
        isDemo: true,
      ),
      FamiliarProfile(
        id: 'demo_nina_luciana',
        nombreCompleto: 'Luciana Valentina Quispe',
        parentesco: 'Hija',
        edad: 5,
        dni: '78912340',
        fotoBase64: _cachedThumbBase64['demo_nina_luciana'],
        estatura: '1.05 m',
        contextura: 'Delgada',
        colorPiel: 'Clara',
        colorCabello: 'Castaño oscuro',
        senasParticulares:
            'Cabello ondeado, aretes de oro pequeños en forma de flor',
        datosMedicos: 'Control de vacunas completo, sin alergias registradas',
        tipoSangre: 'A+',
        condicionEspecial: 'Ninguna',
        telefonoContacto: '984 512 876',
        estiloCarnet: 'nina',
        ropaDelDia:
            'Casaca rosada con capucha, polo blanco de manga larga, buzo celeste y zapatillas blancas con luces',
        isDemo: true,
      ),
      FamiliarProfile(
        id: 'demo_abuelo_manuel',
        nombreCompleto: 'Don Manuel Huamán Carrillo',
        parentesco: 'Abuelo',
        edad: 78,
        dni: '09845120',
        fotoBase64: _cachedThumbBase64['demo_abuelo_manuel'],
        estatura: '1.62 m',
        contextura: 'Regular',
        colorPiel: 'Trigueña',
        colorCabello: 'Canoso',
        senasParticulares:
            'Bigote canoso recortado, usa bastón de madera tallada y sombrero andino de paño marrón',
        datosMedicos:
            'Alzheimer en etapa leve (desorientación espacial ocasional), Hipertensión arterial (Losartán 50mg/día)',
        tipoSangre: 'O+',
        condicionEspecial: 'Alzheimer / Memoria',
        telefonoContacto: '984 512 876',
        estiloCarnet: 'auto',
        ropaDelDia:
            'Poncho andino marrón claro, chompa gris de lana cuello V, pantalón de vestir oscuro y zapatos marrones',
        isDemo: true,
      ),
    ];
  }

  /// Precarga las miniaturas ilustrativas desde assets y devuelve la lista completa.
  static Future<List<FamiliarProfile>> getDemoProfilesAsync() async {
    await Future.wait(_assetPaths.keys.map(_loadThumbBase64));
    return getDemoProfiles();
  }
}
