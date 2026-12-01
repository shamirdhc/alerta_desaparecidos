import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_env.dart';

/// Sincroniza y vincula de forma segura las cuentas policiales con
/// Firebase Custom Claims del backend (`linkMyPoliceAccount`).
class PoliceClaimSync {
  PoliceClaimSync._();

  /// Invoca la Cloud Function `linkMyPoliceAccount` para vincular un efectivo
  /// pre-registrado por correo/teléfono o el SuperAdmin al UID autenticado
  /// y refresca el ID Token con los nuevos Custom Claims.
  static Future<bool> syncClaimsForUser(User user) async {
    try {
      final tokenResult = await user.getIdTokenResult();
      final claims = tokenResult.claims ?? const <String, dynamic>{};
      if (claims['police'] == true) {
        return true;
      }

      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return false;

      final response = await http
          .post(
            Uri.parse('${AppEnv.cloudFunctionsBaseUrl}/linkMyPoliceAccount'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({'data': {}}),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        await user.getIdToken(true);
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ [PoliceClaimSync] Fallback a validación local/Firestore: $e');
    }
    return false;
  }
}
