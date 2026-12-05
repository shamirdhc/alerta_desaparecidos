import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../common/styles/styles.dart';
import '../presentation/screens/welcome_screen.dart';
import 'fcm_notification_service.dart';
import 'google_auth_service.dart';
import 'logout_service.dart';
import 'mi_familia_service.dart';
import 'notification_preferences_service.dart';
import 'session_service.dart';
import 'ugc_safety_service.dart';

enum AccountDeletionOutcome {
  deleted,
  requiresRecentLogin,
  failed,
}

class AccountDeletionResult {
  final AccountDeletionOutcome outcome;
  final String message;

  const AccountDeletionResult({
    required this.outcome,
    required this.message,
  });
}

/// Servicio centralizado de eliminación permanente de cuenta y datos personales.
/// Cumple con las políticas de Google Play Console (Data Safety / Account Deletion)
/// y Apple App Store (Guideline 5.1.1(v)).
class AccountDeletionService {
  AccountDeletionService._();

  /// Muestra diálogo de confirmación explícita antes de borrar datos y cuenta.
  static Future<void> confirmAndDeleteAccount(
    BuildContext context, {
    bool isPoliceAccount = false,
  }) async {
    final sem = context.semantic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.emergencyCrimson.withValues(alpha: 0.4)),
        ),
        title: Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: sem.emergencyCrimson, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Eliminar Cuenta y Datos',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Esta acción es permanente y eliminará de forma irreversible:',
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '• Tu perfil y datos personales registrados en la nube.\n'
              '• Tu cuenta de autenticación asociada.\n'
              '• Tus fichas preventivas locales de "Mi Familia Segura" y preferencias en este dispositivo.',
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Eliminar Definitivamente'),
            style: ElevatedButton.styleFrom(
              backgroundColor: sem.emergencyCrimson,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text(
                    'Eliminando cuenta y datos...',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final result = await deleteCurrentAccountAndData(
      isPoliceAccount: isPoliceAccount,
    );

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (result.outcome == AccountDeletionOutcome.requiresRecentLogin) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: sem.surfaceCard,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
          title: const Text('Verificación de Seguridad'),
          content: Text(result.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.outcome == AccountDeletionOutcome.deleted
            ? sem.foundEmerald
            : sem.emergencyCrimson,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (result.outcome == AccountDeletionOutcome.deleted && context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    }
  }

  /// Ejecuta la eliminación completa en Firebase Firestore, Auth y almacenamiento local.
  static Future<AccountDeletionResult> deleteCurrentAccountAndData({
    bool isPoliceAccount = false,
  }) async {
    try {
      final auth = FirebaseAuth.instance;
      User? user = auth.currentUser;

      // 1. Verificar/refrescar sesión antes de borrar Firestore para nunca dejar
      //    datos eliminados si Auth exige re-autenticación reciente
      if (user != null) {
        final hasGoogle = user.providerData
            .any((info) => info.providerId == 'google.com');
        final lastSignIn = user.metadata.lastSignInTime;
        final isSessionStale = lastSignIn == null ||
            DateTime.now().difference(lastSignIn).inMinutes >= 4;

        if (isSessionStale && hasGoogle) {
          try {
            await GoogleAuthService.signInWithGoogle();
            user = auth.currentUser;
            if (user == null) {
              return const AccountDeletionResult(
                outcome: AccountDeletionOutcome.requiresRecentLogin,
                message:
                    'Por seguridad, vuelve a iniciar sesión recientemente para completar la eliminación de tu cuenta o solicítala en https://pnpalerta.web.app/eliminar-cuenta.html.',
              );
            }
          } catch (_) {
            return const AccountDeletionResult(
              outcome: AccountDeletionOutcome.requiresRecentLogin,
              message:
                  'Por seguridad, vuelve a iniciar sesión recientemente para completar la eliminación de tu cuenta o solicítala en https://pnpalerta.web.app/eliminar-cuenta.html.',
            );
          }
        } else if (isSessionStale && !user.isAnonymous) {
          return const AccountDeletionResult(
            outcome: AccountDeletionOutcome.requiresRecentLogin,
            message:
                'Por seguridad, cierra sesión y vuelve a ingresar antes de eliminar tu cuenta, o solicítalo en https://pnpalerta.web.app/eliminar-cuenta.html.',
          );
        }

        final uid = user.uid;
        try {
          final blockedSnap = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(uid)
              .collection('usuarios_bloqueados')
              .limit(200)
              .get()
              .timeout(const Duration(seconds: 5));
          for (final doc in blockedSnap.docs) {
            await doc.reference.delete().timeout(const Duration(seconds: 4));
          }
        } catch (_) {}

        try {
          await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(uid)
              .delete()
              .timeout(const Duration(seconds: 6));
        } catch (e) {
          debugPrint('ℹ️ [DeleteAccount] Limpieza Firestore ciudadanos: $e');
        }

        // 2. Eliminar cuenta de Firebase Auth
        try {
          await user.delete().timeout(const Duration(seconds: 8));
        } on FirebaseAuthException catch (e) {
          if (e.code == 'requires-recent-login') {
            if (hasGoogle) {
              try {
                await GoogleAuthService.signInWithGoogle();
                user = auth.currentUser;
                if (user != null) {
                  await user.delete().timeout(const Duration(seconds: 8));
                }
              } catch (_) {
                return const AccountDeletionResult(
                  outcome: AccountDeletionOutcome.requiresRecentLogin,
                  message:
                      'Por seguridad, vuelve a iniciar sesión recientemente para completar la eliminación de tu cuenta o solicítala en https://pnpalerta.web.app/eliminar-cuenta.html.',
                );
              }
            } else {
              return const AccountDeletionResult(
                outcome: AccountDeletionOutcome.requiresRecentLogin,
                message:
                    'Por seguridad, vuelve a iniciar sesión para confirmar el borrado o solicítalo desde https://pnpalerta.web.app/eliminar-cuenta.html.',
              );
            }
          } else {
            return AccountDeletionResult(
              outcome: AccountDeletionOutcome.failed,
              message:
                  'No se pudo eliminar la cuenta de autenticación (${e.code}). Intenta nuevamente.',
            );
          }
        }
      }

      // 3. Borrar todos los datos locales cifrados, preferencias y sesión
      await clearAllLocalUserData(isPoliceAccount: isPoliceAccount);

      return const AccountDeletionResult(
        outcome: AccountDeletionOutcome.deleted,
        message: 'Tu cuenta y todos tus datos han sido eliminados permanentemente.',
      );
    } catch (e) {
      debugPrint('❌ [DeleteAccount] Error eliminando cuenta: $e');
      return AccountDeletionResult(
        outcome: AccountDeletionOutcome.failed,
        message: 'No se pudo completar la eliminación: $e',
      );
    }
  }

  /// Borra datos locales, caché UGC, Mi Familia Segura y tokens de sesión.
  @visibleForTesting
  static Future<void> clearAllLocalUserData({
    bool isPoliceAccount = false,
  }) async {
    try {
      await MiFamiliaService.clearAllLocalData();
    } catch (_) {}

    try {
      await UgcSafetyService.instance.clearLocalCaches();
    } catch (_) {}

    try {
      await NotificationPreferencesService.instance.clearLocalPreferences();
    } catch (_) {}

    try {
      await FCMNotificationService().clearOnLogout(unsubscribeAllTopics: true);
    } catch (_) {}

    try {
      await SessionService.clearUserSession();
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}

    try {
      if (isPoliceAccount) {
        PoliceLogoutService.markManualLogout();
      } else {
        CitizenLogoutService.markManualLogout();
      }
      await GoogleAuthService.signOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
}
