import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../common/constants/peru_locations.dart';

enum LocationSource {
  gpsSensor,
  userProfile,
  manualSelection,
  nationalDefault,
}

class GpsLocationResult {
  final String departamento;
  final String provincia;
  final String distrito;
  final double latitude;
  final double longitude;
  final bool isFromGps;
  final LocationSource source;
  final String statusMessage;

  const GpsLocationResult({
    required this.departamento,
    required this.provincia,
    this.distrito = '',
    required this.latitude,
    required this.longitude,
    this.isFromGps = true,
    this.source = LocationSource.gpsSensor,
    this.statusMessage = '',
  });

  @override
  String toString() =>
      'GpsLocationResult(dept: $departamento, prov: $provincia, dist: $distrito, lat: $latitude, lng: $longitude, source: $source)';
}

class GpsLocationService {
  static const String keyUserDept = 'user_departamento';
  static const String keyUserProv = 'user_provincia';
  static const String keyUserDist = 'user_distrito';

  /// Coordenadas de referencia de los departamentos del Perú (capital / centroide aproximado)
  static const Map<String, Map<String, dynamic>> _deptCentroids = {
    'AMAZONAS': {'lat': -6.2294, 'lng': -77.8728, 'prov': 'Chachapoyas'},
    'ÁNCASH': {'lat': -9.5278, 'lng': -77.5278, 'prov': 'Huaraz'},
    'ANCASH': {'lat': -9.5278, 'lng': -77.5278, 'prov': 'Huaraz'},
    'APURÍMAC': {'lat': -13.6339, 'lng': -72.8814, 'prov': 'Abancay'},
    'APURIMAC': {'lat': -13.6339, 'lng': -72.8814, 'prov': 'Abancay'},
    'AREQUIPA': {'lat': -16.4090, 'lng': -71.5375, 'prov': 'Arequipa'},
    'AYACUCHO': {'lat': -13.1588, 'lng': -74.2239, 'prov': 'Huamanga'},
    'CAJAMARCA': {'lat': -7.1638, 'lng': -78.5003, 'prov': 'Cajamarca'},
    'CALLAO': {'lat': -12.0566, 'lng': -77.1181, 'prov': 'Callao'},
    'CUSCO': {'lat': -13.5319, 'lng': -71.9675, 'prov': 'Cusco'},
    'HUANCAVELICA': {'lat': -12.7864, 'lng': -74.9727, 'prov': 'Huancavelica'},
    'HUÁNUCO': {'lat': -9.9306, 'lng': -76.2422, 'prov': 'Huánuco'},
    'HUANUCO': {'lat': -9.9306, 'lng': -76.2422, 'prov': 'Huánuco'},
    'ICA': {'lat': -14.0678, 'lng': -75.7286, 'prov': 'Ica'},
    'JUNÍN': {'lat': -12.0651, 'lng': -75.2049, 'prov': 'Huancayo'},
    'JUNIN': {'lat': -12.0651, 'lng': -75.2049, 'prov': 'Huancayo'},
    'LA LIBERTAD': {'lat': -8.1160, 'lng': -79.0300, 'prov': 'Trujillo'},
    'LAMBAYEQUE': {'lat': -6.7714, 'lng': -79.8409, 'prov': 'Chiclayo'},
    'LIMA': {'lat': -12.0464, 'lng': -77.0428, 'prov': 'Lima'},
    'LORETO': {'lat': -3.7437, 'lng': -73.2516, 'prov': 'Maynas'},
    'MADRE DE DIOS': {'lat': -12.5933, 'lng': -69.1891, 'prov': 'Tambopata'},
    'MOQUEGUA': {'lat': -17.1983, 'lng': -70.9357, 'prov': 'Mariscal Nieto'},
    'PASCO': {'lat': -10.6675, 'lng': -76.2567, 'prov': 'Pasco'},
    'PIURA': {'lat': -5.1945, 'lng': -80.6328, 'prov': 'Piura'},
    'PUNO': {'lat': -15.8422, 'lng': -70.0199, 'prov': 'Puno'},
    'SAN MARTÍN': {'lat': -6.0342, 'lng': -76.9717, 'prov': 'Moyobamba'},
    'SAN MARTIN': {'lat': -6.0342, 'lng': -76.9717, 'prov': 'Moyobamba'},
    'TACNA': {'lat': -18.0066, 'lng': -70.2463, 'prov': 'Tacna'},
    'TUMBES': {'lat': -3.5669, 'lng': -80.4515, 'prov': 'Tumbes'},
    'UCAYALI': {'lat': -8.3791, 'lng': -74.5539, 'prov': 'Coronel Portillo'},
  };

  static const Map<String, List<Map<String, dynamic>>> _provCentroids = {
    'AMAZONAS': [
      {'name': 'Chachapoyas', 'lat': -6.2294, 'lng': -77.8728},
      {'name': 'Bagua', 'lat': -5.6394, 'lng': -78.5311},
      {'name': 'Bongará', 'lat': -5.9769, 'lng': -77.9772},
      {'name': 'Condorcanqui', 'lat': -4.5869, 'lng': -77.8689},
      {'name': 'Luya', 'lat': -6.1636, 'lng': -77.9442},
      {'name': 'Rodríguez de Mendoza', 'lat': -6.3956, 'lng': -77.4878},
      {'name': 'Utcubamba', 'lat': -5.7561, 'lng': -78.4447},
    ],
    'ÁNCASH': [
      {'name': 'Huaraz', 'lat': -9.5278, 'lng': -77.5278},
      {'name': 'Santa', 'lat': -9.0744, 'lng': -78.5936},
      {'name': 'Casma', 'lat': -9.4739, 'lng': -78.3039},
      {'name': 'Huarmey', 'lat': -10.0681, 'lng': -78.1522},
      {'name': 'Huaylas', 'lat': -9.0494, 'lng': -77.7442},
      {'name': 'Yungay', 'lat': -9.1419, 'lng': -77.7436},
      {'name': 'Carhuaz', 'lat': -9.2819, 'lng': -77.6444},
      {'name': 'Recuay', 'lat': -9.7233, 'lng': -77.4558},
      {'name': 'Bolognesi', 'lat': -10.1517, 'lng': -77.1264},
      {'name': 'Huari', 'lat': -9.3497, 'lng': -77.1683},
    ],
    'APURÍMAC': [
      {'name': 'Andahuaylas', 'lat': -13.6556, 'lng': -73.3872, 'dists': [{'name': 'Talavera', 'lat': -13.6534, 'lng': -73.4281}, {'name': 'San Jerónimo', 'lat': -13.6514, 'lng': -73.3639}, {'name': 'Andahuaylas', 'lat': -13.6556, 'lng': -73.3872}, {'name': 'Pacucha', 'lat': -13.6067, 'lng': -73.3364}, {'name': 'Santa María de Chicmo', 'lat': -13.6492, 'lng': -73.4861}]},
      {'name': 'Abancay', 'lat': -13.6339, 'lng': -72.8814, 'dists': [{'name': 'Abancay', 'lat': -13.6339, 'lng': -72.8814}, {'name': 'Tamburco', 'lat': -13.6158, 'lng': -72.8731}, {'name': 'Curahuasi', 'lat': -13.5414, 'lng': -72.6989}]},
      {'name': 'Chincheros', 'lat': -13.5222, 'lng': -73.7222},
      {'name': 'Aymaraes', 'lat': -14.2961, 'lng': -73.2386},
      {'name': 'Cotabambas', 'lat': -13.9431, 'lng': -72.3533},
      {'name': 'Antabamba', 'lat': -14.3644, 'lng': -72.8833},
      {'name': 'Grau', 'lat': -14.1017, 'lng': -72.7103},
    ],
    'AREQUIPA': [
      {'name': 'Arequipa', 'lat': -16.409, 'lng': -71.5375},
      {'name': 'Camaná', 'lat': -16.6239, 'lng': -72.7111},
      {'name': 'Caravelí', 'lat': -15.7725, 'lng': -73.3653},
      {'name': 'Castilla', 'lat': -15.7208, 'lng': -72.4439},
      {'name': 'Caylloma', 'lat': -15.6386, 'lng': -71.6028},
      {'name': 'Condesuyos', 'lat': -15.8117, 'lng': -72.9003},
      {'name': 'Islay', 'lat': -17.0228, 'lng': -72.0147},
      {'name': 'La Unión', 'lat': -15.1978, 'lng': -72.8808},
    ],
    'AYACUCHO': [
      {'name': 'Huamanga', 'lat': -13.1588, 'lng': -74.2239},
      {'name': 'Cangallo', 'lat': -13.6308, 'lng': -74.1436},
      {'name': 'Huanta', 'lat': -12.9428, 'lng': -74.2478},
      {'name': 'La Mar', 'lat': -12.9833, 'lng': -73.8},
      {'name': 'Lucanas', 'lat': -14.6933, 'lng': -74.1239},
      {'name': 'Parinacochas', 'lat': -15.0117, 'lng': -73.7889},
      {'name': 'Páucar del Sara Sara', 'lat': -15.2639, 'lng': -73.3375},
      {'name': 'Sucre', 'lat': -14.0494, 'lng': -73.7719},
      {'name': 'Víctor Fajardo', 'lat': -13.6822, 'lng': -74.0583},
      {'name': 'Vilcas Huamán', 'lat': -13.6528, 'lng': -73.9536},
    ],
    'CUSCO': [
      {'name': 'Cusco', 'lat': -13.5319, 'lng': -71.9675},
      {'name': 'Urubamba', 'lat': -13.3056, 'lng': -72.1158},
      {'name': 'Calca', 'lat': -13.3328, 'lng': -71.9547},
      {'name': 'La Convención', 'lat': -12.8639, 'lng': -72.6972},
      {'name': 'Anta', 'lat': -13.4619, 'lng': -72.1489},
      {'name': 'Quispicanchi', 'lat': -13.6739, 'lng': -71.6778},
      {'name': 'Canchis', 'lat': -14.2861, 'lng': -71.2269},
      {'name': 'Espinar', 'lat': -14.7936, 'lng': -71.4089},
      {'name': 'Chumbivilcas', 'lat': -14.45, 'lng': -71.9833},
      {'name': 'Paucartambo', 'lat': -13.3167, 'lng': -71.5956},
    ],
    'LIMA': [
      {'name': 'Lima', 'lat': -12.0464, 'lng': -77.0428},
      {'name': 'Barranca', 'lat': -10.75, 'lng': -77.7611},
      {'name': 'Cajatambo', 'lat': -10.4719, 'lng': -76.9928},
      {'name': 'Canta', 'lat': -11.4678, 'lng': -76.6239},
      {'name': 'Cañete', 'lat': -13.0767, 'lng': -76.3861},
      {'name': 'Huaral', 'lat': -11.4947, 'lng': -77.2078},
      {'name': 'Huarochirí', 'lat': -11.8419, 'lng': -76.3828},
      {'name': 'Huaura', 'lat': -11.1067, 'lng': -77.605},
      {'name': 'Oyón', 'lat': -10.6692, 'lng': -76.7719},
      {'name': 'Yauyos', 'lat': -12.4594, 'lng': -75.9189},
    ],
    'CALLAO': [
      {'name': 'Callao', 'lat': -12.0566, 'lng': -77.1181},
    ],
    'JUNÍN': [
      {'name': 'Huancayo', 'lat': -12.0651, 'lng': -75.2049},
      {'name': 'Concepción', 'lat': -11.9189, 'lng': -75.3139},
      {'name': 'Chanchamayo', 'lat': -11.0547, 'lng': -75.3308},
      {'name': 'Jauja', 'lat': -11.7758, 'lng': -75.4967},
      {'name': 'Junín', 'lat': -11.1581, 'lng': -75.9928},
      {'name': 'Satipo', 'lat': -11.2522, 'lng': -74.6386},
      {'name': 'Tarma', 'lat': -11.4194, 'lng': -75.6897},
      {'name': 'Yauli', 'lat': -11.5208, 'lng': -75.9083},
    ],
    'PUNO': [
      {'name': 'Puno', 'lat': -15.8422, 'lng': -70.0199},
      {'name': 'San Román', 'lat': -15.4975, 'lng': -70.1333},
      {'name': 'Azángaro', 'lat': -14.9083, 'lng': -70.1964},
      {'name': 'Carabaya', 'lat': -14.0306, 'lng': -70.4356},
      {'name': 'Chucuito', 'lat': -16.2208, 'lng': -69.3242},
      {'name': 'El Collao', 'lat': -16.0353, 'lng': -69.6083},
      {'name': 'Melgar', 'lat': -14.8817, 'lng': -70.5889},
      {'name': 'Sandia', 'lat': -14.3314, 'lng': -69.4319},
      {'name': 'Yunguyo', 'lat': -16.2425, 'lng': -69.0917},
    ],
    'LA LIBERTAD': [
      {'name': 'Trujillo', 'lat': -8.116, 'lng': -79.03},
      {'name': 'Ascope', 'lat': -7.7144, 'lng': -79.1078},
      {'name': 'Chepén', 'lat': -7.2272, 'lng': -79.4308},
      {'name': 'Pacasmayo', 'lat': -7.4008, 'lng': -79.5714},
      {'name': 'Otuzco', 'lat': -7.9, 'lng': -78.5833},
      {'name': 'Sánchez Carrión', 'lat': -7.8139, 'lng': -78.0494},
      {'name': 'Virú', 'lat': -8.4167, 'lng': -78.75},
    ],
    'LAMBAYEQUE': [
      {'name': 'Chiclayo', 'lat': -6.7714, 'lng': -79.8409},
      {'name': 'Ferreñafe', 'lat': -6.6389, 'lng': -79.7892},
      {'name': 'Lambayeque', 'lat': -6.7058, 'lng': -79.9061},
    ],
    'PIURA': [
      {'name': 'Piura', 'lat': -5.1945, 'lng': -80.6328},
      {'name': 'Ayabaca', 'lat': -4.6397, 'lng': -79.715},
      {'name': 'Huancabamba', 'lat': -5.2389, 'lng': -79.45},
      {'name': 'Morropón', 'lat': -5.1817, 'lng': -80.1658},
      {'name': 'Paita', 'lat': -5.0892, 'lng': -81.1144},
      {'name': 'Sullana', 'lat': -4.9039, 'lng': -80.6853},
      {'name': 'Talara', 'lat': -4.5772, 'lng': -81.2719},
      {'name': 'Sechura', 'lat': -5.5569, 'lng': -80.8222},
    ],
    'SAN MARTÍN': [
      {'name': 'Moyobamba', 'lat': -6.0342, 'lng': -76.9717},
      {'name': 'San Martín', 'lat': -6.4917, 'lng': -76.3683},
      {'name': 'Rioja', 'lat': -6.0639, 'lng': -77.1683},
      {'name': 'Lamas', 'lat': -6.4239, 'lng': -76.5167},
      {'name': 'Bellavista', 'lat': -7.0561, 'lng': -76.5911},
      {'name': 'Mariscal Cáceres', 'lat': -7.1772, 'lng': -76.7239},
      {'name': 'Tocache', 'lat': -8.1883, 'lng': -76.5175},
    ],
    'ICA': [
      {'name': 'Ica', 'lat': -14.0678, 'lng': -75.7286},
      {'name': 'Chincha', 'lat': -13.4178, 'lng': -76.1328},
      {'name': 'Nazca', 'lat': -14.8308, 'lng': -74.9389},
      {'name': 'Palpa', 'lat': -14.5336, 'lng': -75.1856},
      {'name': 'Pisco', 'lat': -13.7083, 'lng': -76.2056},
    ],
    'TACNA': [
      {'name': 'Tacna', 'lat': -18.0066, 'lng': -70.2463},
      {'name': 'Candarave', 'lat': -17.2678, 'lng': -70.2489},
      {'name': 'Jorge Basadre', 'lat': -17.7561, 'lng': -70.7656},
      {'name': 'Tarata', 'lat': -17.4744, 'lng': -70.0328},
    ],
    'MOQUEGUA': [
      {'name': 'Mariscal Nieto', 'lat': -17.1983, 'lng': -70.9357},
      {'name': 'General Sánchez Cerro', 'lat': -16.7125, 'lng': -71.0253},
      {'name': 'Ilo', 'lat': -17.6394, 'lng': -71.3375},
    ],
    'HUÁNUCO': [
      {'name': 'Huánuco', 'lat': -9.9306, 'lng': -76.2422},
      {'name': 'Leoncio Prado', 'lat': -9.2975, 'lng': -75.9961},
      {'name': 'Ambo', 'lat': -10.1308, 'lng': -76.2047},
      {'name': 'Dos de Mayo', 'lat': -9.8439, 'lng': -76.7167},
      {'name': 'Huacaybamba', 'lat': -9.0389, 'lng': -76.9536},
      {'name': 'Huamalíes', 'lat': -9.5447, 'lng': -76.7539},
      {'name': 'Marañón', 'lat': -8.6744, 'lng': -77.1472},
      {'name': 'Pachitea', 'lat': -9.9472, 'lng': -75.9875},
      {'name': 'Puerto Inca', 'lat': -9.38, 'lng': -74.9667},
      {'name': 'Lauricocha', 'lat': -10.1558, 'lng': -76.7214},
      {'name': 'Yarowilca', 'lat': -9.7925, 'lng': -76.6239},
    ],
    'HUANCAVELICA': [
      {'name': 'Huancavelica', 'lat': -12.7864, 'lng': -74.9727},
      {'name': 'Acobamba', 'lat': -12.8428, 'lng': -74.5714},
      {'name': 'Angaraes', 'lat': -12.9842, 'lng': -74.5806},
      {'name': 'Castrovirreyna', 'lat': -13.2789, 'lng': -75.3183},
      {'name': 'Churcampa', 'lat': -12.7428, 'lng': -74.3889},
      {'name': 'Huaytará', 'lat': -13.6039, 'lng': -75.3533},
      {'name': 'Tayacaja', 'lat': -12.3833, 'lng': -74.8667},
    ],
    'CAJAMARCA': [
      {'name': 'Cajamarca', 'lat': -7.1638, 'lng': -78.5003},
      {'name': 'Jaén', 'lat': -5.7078, 'lng': -78.8078},
      {'name': 'Chota', 'lat': -6.5544, 'lng': -78.6539},
      {'name': 'Cutervo', 'lat': -6.3775, 'lng': -78.8228},
      {'name': 'Celendín', 'lat': -6.8703, 'lng': -78.1444},
      {'name': 'Cajabamba', 'lat': -7.6239, 'lng': -78.0483},
      {'name': 'Hualgayoc', 'lat': -6.7644, 'lng': -78.6083},
      {'name': 'San Ignacio', 'lat': -5.1464, 'lng': -79.0039},
      {'name': 'San Marcos', 'lat': -7.3333, 'lng': -78.1667},
      {'name': 'San Miguel', 'lat': -7.0, 'lng': -78.85},
      {'name': 'Santa Cruz', 'lat': -6.6269, 'lng': -78.9458},
    ],
    'LORETO': [
      {'name': 'Maynas', 'lat': -3.7437, 'lng': -73.2516},
      {'name': 'Alto Amazonas', 'lat': -5.9, 'lng': -76.1},
      {'name': 'Loreto', 'lat': -4.4756, 'lng': -74.1958},
      {'name': 'Mariscal Ramón Castilla', 'lat': -3.9056, 'lng': -70.5208},
      {'name': 'Requena', 'lat': -5.0567, 'lng': -73.8189},
      {'name': 'Ucayali', 'lat': -7.3167, 'lng': -75.0},
      {'name': 'Datem del Marañón', 'lat': -4.9042, 'lng': -76.5175},
    ],
    'MADRE DE DIOS': [
      {'name': 'Tambopata', 'lat': -12.5933, 'lng': -69.1891},
      {'name': 'Manu', 'lat': -12.25, 'lng': -70.9},
      {'name': 'Tahuamanu', 'lat': -11.4167, 'lng': -69.5},
    ],
    'PASCO': [
      {'name': 'Pasco', 'lat': -10.6675, 'lng': -76.2567},
      {'name': 'Daniel Alcides Carrión', 'lat': -10.4858, 'lng': -76.5167},
      {'name': 'Oxapampa', 'lat': -10.575, 'lng': -75.4019},
    ],
    'TUMBES': [
      {'name': 'Tumbes', 'lat': -3.5669, 'lng': -80.4515},
      {'name': 'Contralmirante Villar', 'lat': -3.75, 'lng': -80.65},
      {'name': 'Zarumilla', 'lat': -3.5, 'lng': -80.2667},
    ],
    'UCAYALI': [
      {'name': 'Coronel Portillo', 'lat': -8.3791, 'lng': -74.5539},
      {'name': 'Atalaya', 'lat': -10.7333, 'lng': -73.75},
      {'name': 'Padre Abad', 'lat': -9.0333, 'lng': -75.5},
      {'name': 'Purús', 'lat': -9.8167, 'lng': -70.75},
    ],
  };

  /// Obtiene la ubicación actual del ciudadano usando GPS y resuelve departamento y provincia
  static Future<GpsLocationResult?> getCurrentLocation({bool requestPermission = true}) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('[GPS] Servicio de ubicación deshabilitado');
        return await getSavedLocation();
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        debugPrint('[GPS] Permiso de ubicación denegado: $permission');
        return await getSavedLocation();
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (posError) {
        debugPrint('[GPS] getCurrentPosition falló o demoró, probando getLastKnownPosition: $posError');
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null) {
        return await getSavedLocation();
      }

      final resolved = await _resolveDepartmentAndProvince(position.latitude, position.longitude);
      if (resolved != null) {
        // Guardar la lectura del sensor GPS y las coordenadas actualizadas
        await saveGpsSensorReading(resolved);
        await saveCoordinates(latitud: position.latitude, longitud: position.longitude);
        return resolved;
      }

      return GpsLocationResult(
        departamento: 'LIMA',
        provincia: 'Lima',
        latitude: position.latitude,
        longitude: position.longitude,
        isFromGps: true,
        source: LocationSource.gpsSensor,
      );
    } catch (e) {
      debugPrint('[GPS] Error capturando posición GPS: $e');
      return await getSavedLocation();
    }
  }

  @visibleForTesting
  static Future<GpsLocationResult?> resolveCoordinates(double lat, double lng) =>
      _resolveDepartmentAndProvince(lat, lng);

  /// Resuelve departamento, provincia y distrito a partir de coordenadas GPS
  static Future<GpsLocationResult?> _resolveDepartmentAndProvince(double lat, double lng) async {
    // 1. Intentar reverse geocoding en línea mediante BigDataCloud (CORS compatible, 0 API key, ideal para Web y Móvil)
    try {
      final bdcUri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=es',
      );
      final bdcResponse = await http.get(bdcUri).timeout(const Duration(seconds: 4));
      if (bdcResponse.statusCode == 200) {
        final data = jsonDecode(bdcResponse.body) as Map<String, dynamic>;
        String? rawDept;
        String? rawProv;
        String? rawDist = data['locality']?.toString() ?? data['city']?.toString();

        final admin = data['localityInfo']?['administrative'] as List<dynamic>?;
        if (admin != null) {
          for (final a in admin) {
            if (a is Map<String, dynamic>) {
              final lvl = a['adminLevel'];
              final name = a['name']?.toString() ?? '';
              if (lvl == 4) {
                rawDept = name;
              } else if (lvl == 6) {
                rawProv = name;
              } else if (lvl == 8) {
                rawDist = name;
              }
            }
          }
        }
        rawDept ??= data['principalSubdivision']?.toString();

        final matched = _matchDepartmentProvinceDistrict(rawDept, rawProv, rawDist);
        if (matched != null) {
          final dept = matched['departamento']!;
          final prov = matched['provincia']!;
          final dist = matched['distrito'] ?? '';
          return GpsLocationResult(
            departamento: dept,
            provincia: prov,
            distrito: dist,
            latitude: lat,
            longitude: lng,
            isFromGps: true,
            source: LocationSource.gpsSensor,
            statusMessage: dist.isNotEmpty
                ? 'Ubicación GPS: $dist, $prov, $dept'
                : 'Ubicación GPS: $prov, $dept',
          );
        }
      }
    } catch (e) {
      debugPrint('[GPS] Reverse geocoding BigDataCloud falló: $e');
    }

    // 2. Intentar reverse geocoding en línea mediante OpenStreetMap Nominatim
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1',
      );
      final headers = <String, String>{
        'Accept-Language': 'es',
      };
      if (!kIsWeb) {
        headers['User-Agent'] = 'AlertaDesaparecidosPNP/2.0';
      }
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>?;
        if (address != null) {
          String? rawState = address['state']?.toString() ?? address['region']?.toString() ?? address['province']?.toString();
          String? rawCounty = address['county']?.toString() ?? address['region']?.toString();
          String? rawDist = address['suburb']?.toString() ??
              address['neighbourhood']?.toString() ??
              address['town']?.toString() ??
              address['village']?.toString() ??
              address['city_district']?.toString() ??
              address['district']?.toString() ??
              address['city']?.toString();

          final matched = _matchDepartmentProvinceDistrict(rawState, rawCounty, rawDist);
          if (matched != null) {
            final dept = matched['departamento']!;
            final prov = matched['provincia']!;
            final dist = matched['distrito'] ?? '';
            return GpsLocationResult(
              departamento: dept,
              provincia: prov,
              distrito: dist,
              latitude: lat,
              longitude: lng,
              isFromGps: true,
              source: LocationSource.gpsSensor,
              statusMessage: dist.isNotEmpty
                  ? 'Ubicación GPS: $dist, $prov, $dept'
                  : 'Ubicación GPS: $prov, $dept',
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[GPS] Reverse geocoding online Nominatim falló: $e');
    }

    // 3. Fallback robusto por proximidad geográfica a centroides provinciales y distritales
    return _resolveByProximity(lat, lng);
  }

  /// Resuelve departamento, provincia y distrito por proximidad geográfica offline
  static GpsLocationResult _resolveByProximity(double lat, double lng) {
    String nearestDept = 'LIMA';
    String nearestProv = 'Lima';
    String nearestDist = '';
    double minProvDistance = double.infinity;

    for (final deptEntry in _provCentroids.entries) {
      final deptName = deptEntry.key;
      for (final provData in deptEntry.value) {
        final pLat = (provData['lat'] as num).toDouble();
        final pLng = (provData['lng'] as num).toDouble();
        final dist = _calculateDistance(lat, lng, pLat, pLng);
        if (dist < minProvDistance) {
          minProvDistance = dist;
          nearestDept = deptName;
          nearestProv = provData['name'] as String;

          final dists = provData['dists'] as List<dynamic>?;
          if (dists != null && dists.isNotEmpty) {
            double minDistDistance = double.infinity;
            String bestDist = '';
            for (final d in dists) {
              if (d is Map<String, dynamic>) {
                final dLat = (d['lat'] as num).toDouble();
                final dLng = (d['lng'] as num).toDouble();
                final dDist = _calculateDistance(lat, lng, dLat, dLng);
                if (dDist < minDistDistance) {
                  minDistDistance = dDist;
                  bestDist = d['name'] as String;
                }
              }
            }
            nearestDist = bestDist;
          } else {
            nearestDist = '';
          }
        }
      }
    }

    return GpsLocationResult(
      departamento: nearestDept,
      provincia: nearestProv,
      distrito: nearestDist,
      latitude: lat,
      longitude: lng,
      isFromGps: true,
      source: LocationSource.gpsSensor,
      statusMessage: nearestDist.isNotEmpty
          ? 'Ubicación GPS por proximidad: $nearestDist, $nearestProv, $nearestDept'
          : 'Ubicación GPS por proximidad: $nearestProv, $nearestDept',
    );
  }

  /// Normaliza y busca coincidencia exacta con PeruLocations y Ubigeo
  static Map<String, String>? _matchDepartmentProvinceDistrict(
    String? rawDept,
    String? rawProv,
    String? rawDist,
  ) {
    if (rawDept == null && rawProv == null && rawDist == null) return null;

    String cleanText(String s) {
      return s
          .toUpperCase()
          .replaceAll('DEPARTAMENTO DE ', '')
          .replaceAll('PROVINCIA DE ', '')
          .replaceAll('DISTRITO DE ', '')
          .replaceAll('REGION ', '')
          .replaceAll('REGIÓN ', '')
          .replaceAll('Á', 'A')
          .replaceAll('É', 'E')
          .replaceAll('Í', 'I')
          .replaceAll('Ó', 'O')
          .replaceAll('Ú', 'U')
          .replaceAll('Ü', 'U')
          .trim();
    }

    final targetDept = cleanText(rawDept ?? '');
    String? matchedDept;

    for (final dept in PeruLocations.departamentos) {
      final deptClean = cleanText(dept);
      if (targetDept == deptClean ||
          targetDept.contains(deptClean) ||
          deptClean.contains(targetDept)) {
        matchedDept = dept;
        break;
      }
    }

    // Si aún no coincide el departamento, intentar deducirlo a partir de la provincia
    if (matchedDept == null && rawProv != null) {
      matchedDept = PeruLocations.getDepartmentForProvince(rawProv);
    }

    matchedDept ??= 'LIMA';

    final provincias = PeruLocations.getProvincias(matchedDept);
    String matchedProv = provincias.isNotEmpty ? provincias.first : 'Lima';

    if (rawProv != null && rawProv.trim().isNotEmpty) {
      final targetProv = cleanText(rawProv);
      for (final p in provincias) {
        final pClean = cleanText(p);
        if (targetProv == pClean ||
            targetProv.contains(pClean) ||
            pClean.contains(targetProv)) {
          matchedProv = p;
          break;
        }
      }
    }

    // Limpiar el nombre de distrito
    String cleanDist = '';
    if (rawDist != null && rawDist.trim().isNotEmpty) {
      cleanDist = rawDist.trim();
      cleanDist = cleanDist
          .replaceAll(RegExp(r'^Distrito\s+(de\s+)?', caseSensitive: false), '')
          .replaceAll(RegExp(r'^Villa\s+(de\s+)?', caseSensitive: false), '')
          .replaceAll(RegExp(r'^Ciudad\s+(de\s+)?', caseSensitive: false), '')
          .trim();

      if (cleanDist.toLowerCase().startsWith('talavera')) {
        cleanDist = 'Talavera';
      }
    }

    return {
      'departamento': matchedDept,
      'provincia': matchedProv,
      'distrito': cleanDist,
    };
  }

  static double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // Math.PI / 180
    final a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2;
    return 12742 * math.asin(math.sqrt(a)); // 2 * R; R = 6371 km
  }

  /// Guarda la lectura del sensor GPS en claves separadas sin sobreescribir el perfil permanente del ciudadano
  static Future<void> saveGpsSensorReading(GpsLocationResult result) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gps_departamento', result.departamento);
      await prefs.setString('gps_provincia', result.provincia);
      if (result.distrito.isNotEmpty) {
        await prefs.setString('gps_distrito', result.distrito);
      }
      await prefs.setDouble('gps_latitude', result.latitude);
      await prefs.setDouble('gps_longitude', result.longitude);

      // Solo si el usuario nunca ha configurado su departamento de residencia, asignar inicial
      final existingDept = prefs.getString(keyUserDept) ?? prefs.getString('user_departamento');
      if (existingDept == null || existingDept.isEmpty) {
        await prefs.setString(keyUserDept, result.departamento);
        await prefs.setString('user_department', result.departamento);
        await prefs.setString(keyUserProv, result.provincia);
        await prefs.setString('user_provincia', result.provincia);
        if (result.distrito.isNotEmpty) {
          await prefs.setString(keyUserDist, result.distrito);
          await prefs.setString('user_distrito', result.distrito);
        }
      }
    } catch (e) {
      debugPrint('[GPS] Error guardando lectura de sensor GPS: $e');
    }
  }

  /// Guarda directamente coordenadas geográficas actualizadas
  static Future<void> saveCoordinates({required double latitud, required double longitud}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('gps_latitude', latitud);
      await prefs.setDouble('gps_longitude', longitud);
    } catch (e) {
      debugPrint('[GPS] Error guardando coordenadas en caché: $e');
    }
  }

  /// Guarda la ubicación declarada del usuario en SharedPreferences y en Firestore si el usuario está autenticado
  static Future<void> saveLocation(
    String departamento,
    String provincia, {
    String distrito = '',
    bool syncFirestore = true,
  }) async {
    try {
      final canonicalDept = departamento.trim().toUpperCase();
      final canonicalProv = PeruLocations.matchProvincia(canonicalDept, provincia.trim());
      final cleanDist = distrito.trim();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(keyUserDept, canonicalDept);
      await prefs.setString('user_department', canonicalDept);
      await prefs.setString('user_departamento', canonicalDept);
      await prefs.setString(keyUserProv, canonicalProv);
      await prefs.setString('user_provincia', canonicalProv);
      if (cleanDist.isNotEmpty) {
        await prefs.setString(keyUserDist, cleanDist);
        await prefs.setString('user_distrito', cleanDist);
      }

      if (syncFirestore) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final Map<String, dynamic> updateData = {
            'departamento': canonicalDept,
            'provincia': canonicalProv,
            'fecha_actualizacion_ubicacion': FieldValue.serverTimestamp(),
          };
          if (cleanDist.isNotEmpty) {
            updateData['distrito'] = cleanDist;
          }
          await FirebaseFirestore.instance.collection('ciudadanos').doc(user.uid).set(
            updateData,
            SetOptions(merge: true),
          );
        }
      }
      debugPrint('[GPS] Ubicación declarada guardada exitosamente: $canonicalDept - $canonicalProv - $cleanDist');
    } catch (e) {
      debugPrint('[GPS] Error guardando ubicación declarada: $e');
    }
  }
  /// Normaliza texto removiendo acentos y pasando a mayúsculas para comparaciones precisas
  static String normalize(String text) {
    var result = text.trim().toUpperCase();
    const map = {
      '\u00C1': 'A', // Á
      '\u00C9': 'E', // É
      '\u00CD': 'I', // Í
      '\u00D3': 'O', // Ó
      '\u00DA': 'U', // Ú
      '\u00DC': 'U', // Ü
      '\u00E1': 'A', // á
      '\u00E9': 'E', // é
      '\u00ED': 'I', // í
      '\u00F3': 'O', // ó
      '\u00FA': 'U', // ú
      '\u00FC': 'U', // ü
    };
    map.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  /// Verifica si dos nombres de departamento o provincia coinciden tolerando acentos y variaciones
  /// sin producir falsos positivos por subcadenas (ej. ICA dentro de HUANCAVELICA)
  static bool matches(String a, String b) {
    final trimA = a.trim();
    final trimB = b.trim();
    if (trimA.isEmpty || trimB.isEmpty) return false;

    final normA = normalize(trimA);
    final normB = normalize(trimB);
    if (normA == normB) return true;

    // Si ambos son departamentos de Perú, comparar usando nombres canónicos
    final deptA = PeruLocations.canonicalDepartment(trimA);
    final deptB = PeruLocations.canonicalDepartment(trimB);
    if (deptA != null && deptB != null) {
      return deptA == deptB;
    }

    // Coincidencia exacta por palabra completa (evita que "ICA" coincida con "HUANCAVELICA")
    final regexA = RegExp(r'\b' + RegExp.escape(normA) + r'\b');
    final regexB = RegExp(r'\b' + RegExp.escape(normB) + r'\b');
    return regexA.hasMatch(normB) || regexB.hasMatch(normA);
  }

  /// Genera todas las variantes válidas de un departamento (con y sin acentos, mayúsculas y minúsculas)
  /// para asegurar que las consultas en Firestore nunca queden vacías por problemas de tildes o mayúsculas.
  static List<String> getDepartmentVariants(String? departamento) {
    if (departamento == null) return [];
    final clean = departamento.trim();
    if (clean.isEmpty ||
        clean.toLowerCase() == 'todos' ||
        clean.toLowerCase() == 'todos los departamentos') {
      return [];
    }

    final canon = PeruLocations.canonicalDepartment(clean);
    final Set<String> variants = {
      clean,
      clean.toUpperCase(),
      clean.toLowerCase(),
      normalize(clean),
    };

    if (canon != null) {
      variants.add(canon);
      variants.add(canon.toUpperCase());
      variants.add(canon.toLowerCase());
      variants.add(normalize(canon));
      if (canon.isNotEmpty) {
        variants.add(canon[0].toUpperCase() + canon.substring(1).toLowerCase());
      }

      // Variaciones y alias comunes en bases de datos peruanas
      if (canon == 'LIMA') {
        variants.addAll([
          'LIMA METROPOLITANA',
          'Lima Metropolitana',
          'lima metropolitana',
          'LIMA PROVINCIAS',
          'Lima Provincias',
          'lima provincias',
          'REGION LIMA',
          'Region Lima',
          'DEPARTAMENTO DE LIMA',
        ]);
      } else if (canon == 'CALLAO') {
        variants.addAll([
          'CALLAO',
          'Callao',
          'callao',
          'PROVINCIA CONSTITUCIONAL DEL CALLAO',
          'Provincia Constitucional del Callao',
        ]);
      } else if (canon == 'ÁNCASH') {
        variants.addAll(['ÁNCASH', 'ANCASH', 'Áncash', 'Ancash', 'áncash', 'ancash']);
      } else if (canon == 'APURÍMAC') {
        variants.addAll(['APURÍMAC', 'APURIMAC', 'Apurímac', 'Apurimac', 'apurímac', 'apurimac']);
      } else if (canon == 'HUÁNUCO') {
        variants.addAll(['HUÁNUCO', 'HUANUCO', 'Huánuco', 'Huanuco', 'huánuco', 'huanuco']);
      } else if (canon == 'JUNÍN') {
        variants.addAll(['JUNÍN', 'JUNIN', 'Junín', 'Junin', 'junín', 'junin']);
      } else if (canon == 'SAN MARTÍN') {
        variants.addAll(['SAN MARTÍN', 'SAN MARTIN', 'San Martín', 'San Martin', 'san martín', 'san martin']);
      } else if (canon == 'MADRE DE DIOS') {
        variants.addAll(['MADRE DE DIOS', 'Madre de Dios', 'madre de dios']);
      } else if (canon == 'LA LIBERTAD') {
        variants.addAll(['LA LIBERTAD', 'La Libertad', 'la libertad']);
      }
    }

    return variants.where((v) => v.isNotEmpty).toList();
  }

  /// Recupera la ubicación guardada localmente o desde Firestore (ciudadanos o policías)
  static Future<GpsLocationResult?> getSavedLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? dept = prefs.getString('user_departamento') ??
          prefs.getString('user_department') ??
          prefs.getString(keyUserDept);
      String? prov = prefs.getString('user_provincia') ??
          prefs.getString(keyUserProv);
      String? dist = prefs.getString('user_distrito') ??
          prefs.getString(keyUserDist);

      if (dept == null || dept.isEmpty) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          // 1. Intentar buscar en ciudadanos por UID
          final doc = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(user.uid)
              .get();
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            dept = data['departamento'] as String?;
            prov = data['provincia'] as String?;
            dist = data['distrito'] as String?;
          }

          // 2. Si no se encontró por UID, buscar en ciudadanos por teléfono
          if ((dept == null || dept.isEmpty) && user.phoneNumber != null) {
            final phoneQuery = await FirebaseFirestore.instance
                .collection('ciudadanos')
                .where('telefono', isEqualTo: user.phoneNumber)
                .limit(1)
                .get();
            if (phoneQuery.docs.isNotEmpty) {
              final data = phoneQuery.docs.first.data();
              dept = data['departamento'] as String?;
              prov = data['provincia'] as String?;
              dist = data['distrito'] as String?;
            }
          }

          // 3. Si no es ciudadano, buscar en policías por UID
          if (dept == null || dept.isEmpty) {
            final polDoc = await FirebaseFirestore.instance
                .collection('policias')
                .doc(user.uid)
                .get();
            if (polDoc.exists && polDoc.data() != null) {
              final polData = polDoc.data()!;
              dept = polData['departamento'] as String?;
              prov = polData['provincia'] as String?;
            }
          }

          // 4. Buscar en policías por teléfono
          if ((dept == null || dept.isEmpty) && user.phoneNumber != null) {
            final polPhoneQuery = await FirebaseFirestore.instance
                .collection('policias')
                .where('telefono', isEqualTo: user.phoneNumber)
                .limit(1)
                .get();
            if (polPhoneQuery.docs.isNotEmpty) {
              final polData = polPhoneQuery.docs.first.data();
              dept = polData['departamento'] as String?;
              prov = polData['provincia'] as String?;
            }
          }
        }
      }

      // Si encontramos datos válidos, persistirlos localmente para futuros accesos inmediatos
      if (dept != null && dept.isNotEmpty) {
        await prefs.setString(keyUserDept, dept);
        await prefs.setString('user_department', dept);
        await prefs.setString('user_departamento', dept);
        if (prov != null && prov.isNotEmpty) {
          await prefs.setString(keyUserProv, prov);
          await prefs.setString('user_provincia', prov);
        }
        if (dist != null && dist.isNotEmpty) {
          await prefs.setString(keyUserDist, dist);
          await prefs.setString('user_distrito', dist);
        }
      }

      final bool hasSpecificProfile = dept != null &&
          dept.trim().isNotEmpty &&
          dept.toUpperCase() != 'TODOS' &&
          dept.toUpperCase() != 'TODAS' &&
          !dept.toUpperCase().contains('TODO');

      if (hasSpecificProfile) {
        final canonicalDept = PeruLocations.departamentos.firstWhere(
          (d) => PeruLocations.normalize(d) == PeruLocations.normalize(dept!),
          orElse: () => dept!.toUpperCase(),
        );
        final canonicalProv = PeruLocations.matchProvincia(canonicalDept, prov);
        final centroid = getCentroid(canonicalDept);

        return GpsLocationResult(
          departamento: canonicalDept,
          provincia: canonicalProv,
          distrito: dist ?? '',
          latitude: (centroid['lat'] as num).toDouble(),
          longitude: (centroid['lng'] as num).toDouble(),
          isFromGps: false,
          source: LocationSource.userProfile,
          statusMessage: 'Ubicación basada en tu perfil ($canonicalDept)',
        );
      }

      // Si no hay perfil específico, revisar si existe una lectura previa de GPS en caché
      final cachedGpsDept = prefs.getString('gps_departamento');
      final cachedGpsProv = prefs.getString('gps_provincia');
      final cachedGpsDist = prefs.getString('gps_distrito') ?? '';
      final cachedLat = prefs.getDouble('gps_latitude');
      final cachedLng = prefs.getDouble('gps_longitude');

      if (cachedGpsDept != null &&
          cachedGpsDept.isNotEmpty &&
          cachedGpsDept.toUpperCase() != 'TODOS' &&
          cachedLat != null &&
          cachedLng != null) {
        return GpsLocationResult(
          departamento: cachedGpsDept,
          provincia: cachedGpsProv ?? '',
          distrito: cachedGpsDist,
          latitude: cachedLat,
          longitude: cachedLng,
          isFromGps: true,
          source: LocationSource.gpsSensor,
          statusMessage: 'Ubicación GPS registrada previamente',
        );
      }

      // Predeterminado nacional sin filtro estricto de departamento (Todo el Perú)
      return const GpsLocationResult(
        departamento: '',
        provincia: '',
        latitude: -12.0464,
        longitude: -77.0428,
        isFromGps: false,
        source: LocationSource.nationalDefault,
        statusMessage: 'Ubicación predeterminada (Nacional)',
      );
    } catch (e) {
      debugPrint('[GPS] Error recuperando ubicación guardada: $e');
      return const GpsLocationResult(
        departamento: '',
        provincia: '',
        latitude: -12.0464,
        longitude: -77.0428,
        isFromGps: false,
        source: LocationSource.nationalDefault,
        statusMessage: 'Ubicación predeterminada (Nacional)',
      );
    }
  }

  /// Obtiene el centroide de referencia para cualquier departamento
  static Map<String, dynamic> getCentroid(String departamento) {
    final norm = normalize(departamento);
    return _deptCentroids[norm] ?? _deptCentroids['LIMA']!;
  }

  /// Crea un GpsLocationResult a partir de una selección manual del ciudadano
  static GpsLocationResult fromManualSelection(
    String departamento,
    String provincia, [
    String distrito = '',
  ]) {
    final canonicalDept = PeruLocations.departamentos.firstWhere(
      (d) => PeruLocations.normalize(d) == PeruLocations.normalize(departamento),
      orElse: () => departamento.toUpperCase(),
    );
    final canonicalProv = PeruLocations.matchProvincia(canonicalDept, provincia);
    final centroid = getCentroid(canonicalDept);

    return GpsLocationResult(
      departamento: canonicalDept,
      provincia: canonicalProv,
      distrito: distrito,
      latitude: (centroid['lat'] as num).toDouble(),
      longitude: (centroid['lng'] as num).toDouble(),
      isFromGps: false,
      source: LocationSource.manualSelection,
      statusMessage: distrito.isNotEmpty
          ? 'Selección manual: $canonicalDept, $canonicalProv, $distrito'
          : 'Selección manual: $canonicalDept, $canonicalProv',
    );
  }
}