import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/common/utils/phonetic_search_helper.dart';
import 'package:alerta_desaparecidos/core/utils/deep_link_helper.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';

void main() {
  group('PhoneticSearchHelper (Español / Quechua Peruano)', () {
    test('reconoce equivalencias fonéticas andinas y ortográficas comunes', () {
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'Qhispe',
          nombres: 'JUAN CARLOS',
          apellidos: 'QUISPE MAMANI',
        ),
        isTrue,
      );
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'Kispe',
          nombres: 'MARÍA',
          apellidos: 'QUISPE HUAMÁN',
        ),
        isTrue,
      );
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'Waman',
          nombres: 'ROSA',
          apellidos: 'HUAMÁN PÉREZ',
        ),
        isTrue,
      );
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'Yerson Bargas',
          nombres: 'JHERSON',
          apellidos: 'VARGAS FLORES',
        ),
        isTrue,
      );
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'Nasca',
          nombres: 'LUIS NAZCA',
          apellidos: 'RAMOS',
        ),
        isTrue,
      );
    });

    test('mantiene coincidencias exactas por DNI y rechaza personas no relacionadas', () {
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: '71234567',
          nombres: 'CARLOS',
          apellidos: 'MENDOZA',
          dni: '71234567',
        ),
        isTrue,
      );
      expect(
        PhoneticSearchHelper.matchesPerson(
          query: 'ZAPATA',
          nombres: 'JUAN',
          apellidos: 'QUISPE MAMANI',
          dni: '40112233',
        ),
        isFalse,
      );
    });

    test('filterDesaparecidos filtra listas de entidades usando normalización fonética', () {
      final list = [
        Desaparecido(
          id: '1',
          nombres: 'Jherson',
          apellidos: 'Huamán Quispe',
          dni: '70001111',
        ),
        Desaparecido(
          id: '2',
          nombres: 'Pedro',
          apellidos: 'Castillo Salazar',
          dni: '40002222',
        ),
      ];

      final res = PhoneticSearchHelper.filterDesaparecidos(list, 'Yerson Waman Qhispe');
      expect(res, hasLength(1));
      expect(res.first.id, '1');
    });
  });

  group('DeepLinkHelper', () {
    test('extrae ID válido desde URL Web /caso/:id y query ?caso= o ?id=', () {
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://pnpalerta.web.app/caso/abc_123-XYZ'),
        ),
        equals('abc_123-XYZ'),
      );
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://pnpalerta.web.app/?caso=case9876'),
        ),
        equals('case9876'),
      );
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://pnpalerta.web.app/?id=legacyCase55'),
        ),
        equals('legacyCase55'),
      );
    });

    test('prioriza routeName de Android App Links y rechaza rutas o caracteres inválidos', () {
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://localhost/'),
          routeName: '/caso/movil_9911',
        ),
        equals('movil_9911'),
      );
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://pnpalerta.web.app/caso/<script>'),
        ),
        isNull,
      );
      expect(
        DeepLinkHelper.extractCaseId(
          baseUri: Uri.parse('https://pnpalerta.web.app/acerca'),
        ),
        isNull,
      );
    });
  });
}
