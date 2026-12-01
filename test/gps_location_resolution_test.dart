import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/services/gps_location_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GPS Location Resolution Tests', () {
    test('Resolución exacta de Talavera, Andahuaylas, Apurímac', () async {
      // Coordenadas exactas del usuario en Talavera
      const double lat = -13.6534;
      const double lng = -73.4281;

      final result = await GpsLocationService.resolveCoordinates(lat, lng);
      expect(result, isNotNull);
      expect(result!.departamento, equals('APURÍMAC'));
      expect(result.provincia, equals('Andahuaylas'));
      expect(result.distrito, equals('Talavera'));
    });

    test('Resolución exacta de Abancay, Apurímac', () async {
      const double lat = -13.6339;
      const double lng = -72.8814;

      final result = await GpsLocationService.resolveCoordinates(lat, lng);
      expect(result, isNotNull);
      expect(result!.departamento, equals('APURÍMAC'));
      expect(result.provincia, equals('Abancay'));
    });

    test('Normalización y coincidencia de nombres', () {
      expect(GpsLocationService.matches('Talavera', 'Distrito de Talavera de la Reyna'), isTrue);
      expect(GpsLocationService.matches('Andahuaylas', 'Provincia de Andahuaylas'), isTrue);
      expect(GpsLocationService.matches('Apurímac', 'APURÍMAC'), isTrue);
      expect(GpsLocationService.matches('Apurimac', 'Apurímac'), isTrue);
    });

    test('Modelo GpsLocationResult conserva distrito', () {
      const loc = GpsLocationResult(
        departamento: 'APURÍMAC',
        provincia: 'Andahuaylas',
        distrito: 'Talavera',
        latitude: -13.6534,
        longitude: -73.4281,
      );
      expect(loc.departamento, equals('APURÍMAC'));
      expect(loc.provincia, equals('Andahuaylas'));
      expect(loc.distrito, equals('Talavera'));
      expect(loc.toString(), contains('dist: Talavera'));
    });
  });
}
