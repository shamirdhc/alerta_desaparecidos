import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/core/security/local_data_cipher.dart';
import 'package:alerta_desaparecidos/services/mi_familia_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MiFamiliaService Encrypted Persistence & Demo Isolation', () {
    test('saves family profile encrypted and deletes legacy plaintext keys', () async {
      SharedPreferences.setMockInitialValues({});
      final service = MiFamiliaService();
      await service.loadFamiliares();

      final profile = FamiliarProfile(
        id: 'fam_001',
        nombreCompleto: 'Carlos Mendoza',
        parentesco: 'Hijo',
        edad: 9,
        dni: '75112233',
        telefonoContacto: '999888777',
      );

      await service.saveFamiliar(profile);

      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('mi_familia_segura_profiles_v4_enc');
      expect(stored, isNotNull);
      expect(stored, startsWith('ENC_V1:'));
      // Verify PII is not stored in plaintext in SharedPreferences
      expect(stored, isNot(contains('75112233')));
      expect(stored, isNot(contains('Carlos Mendoza')));

      final decrypted = await LocalDataCipher.decryptPayload(stored, prefsOverride: prefs);
      expect(decrypted, contains('75112233'));

      // Reload into a fresh instance to confirm transparent decryption
      final reloadedService = MiFamiliaService();
      await reloadedService.loadFamiliares();
      expect(reloadedService.familiares.length, equals(1));
      expect(reloadedService.familiares.first.nombreCompleto, equals('Carlos Mendoza'));
      expect(reloadedService.demoProfiles.length, equals(3));
    });

    test('migrates legacy v3 plaintext records to v4 encrypted storage', () async {
      final legacyList = [
        FamiliarProfile(
          id: 'fam_legacy',
          nombreCompleto: 'Ana Torres',
          parentesco: 'Abuela',
          edad: 75,
          dni: '10203040',
        ).toMap(),
      ];

      SharedPreferences.setMockInitialValues({
        'mi_familia_segura_profiles_v3': jsonEncode(legacyList),
      });

      final service = MiFamiliaService();
      await service.loadFamiliares();

      expect(service.familiares.length, equals(1));
      expect(service.familiares.first.dni, equals('10203040'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('mi_familia_segura_profiles_v3'), isNull);
      expect(prefs.getString('mi_familia_segura_profiles_v4_enc'), startsWith('ENC_V1:'));
    });
  });
}
