import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio de seguridad y moderación comunitaria para contenido generado por usuarios (UGC).
/// Cumple con las políticas de Google Play (UGC + Child Safety / CSAE) y Apple (Guideline 1.2):
/// - Reporte inmediato in-app de comentarios o pistas inapropiadas.
/// - Bloqueo inmediato de usuarios con filtrado instantáneo en el feed local.
class UgcSafetyService extends ChangeNotifier {
  UgcSafetyService._();

  static final UgcSafetyService instance = UgcSafetyService._();

  static const String _blockedUsersKey = 'ugc_blocked_user_ids_v1';
  static const String _reportedCommentsKey = 'ugc_reported_comment_ids_v1';

  final Set<String> _blockedUserIds = <String>{};
  final Set<String> _reportedCommentIds = <String>{};
  bool _loaded = false;

  Set<String> get blockedUserIds => Set.unmodifiable(_blockedUserIds);
  Set<String> get reportedCommentIds => Set.unmodifiable(_reportedCommentIds);
  int get blockedCount => _blockedUserIds.length;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final blocked = prefs.getStringList(_blockedUsersKey) ?? const [];
      final reported = prefs.getStringList(_reportedCommentsKey) ?? const [];
      _blockedUserIds
        ..clear()
        ..addAll(blocked.where((e) => e.trim().isNotEmpty));
      _reportedCommentIds
        ..clear()
        ..addAll(reported.where((e) => e.trim().isNotEmpty));
    } catch (e) {
      debugPrint('⚠️ [UgcSafety] Error cargando lista de bloqueo: $e');
    }
  }

  bool isUserBlocked(String? userId) {
    final clean = (userId ?? '').trim();
    if (clean.isEmpty) return false;
    return _blockedUserIds.contains(clean);
  }

  bool isCommentReported(String? commentId) {
    final clean = (commentId ?? '').trim();
    if (clean.isEmpty) return false;
    return _reportedCommentIds.contains(clean);
  }

  /// Determina si un comentario debe mostrarse al usuario actual.
  bool shouldDisplayComment({
    required String commentId,
    required String authorUserId,
    required String? moderationStatus,
  }) {
    if ((moderationStatus ?? '').trim().toLowerCase() == 'rechazado') {
      return false;
    }
    if (isCommentReported(commentId)) return false;
    if (isUserBlocked(authorUserId)) return false;
    return true;
  }

  /// Bloquea a un usuario y oculta inmediatamente todos sus comentarios en la app.
  Future<void> blockUser(
    String targetUserId, {
    String? targetUserName,
  }) async {
    await ensureLoaded();
    final cleanId = targetUserId.trim();
    if (cleanId.isEmpty) return;

    _blockedUserIds.add(cleanId);
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_blockedUsersKey, _blockedUserIds.toList());
    } catch (_) {}

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null && currentUser.uid != cleanId) {
        await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(currentUser.uid)
            .collection('usuarios_bloqueados')
            .doc(cleanId)
            .set({
          'blockedUid': cleanId,
          if (targetUserName != null && targetUserName.trim().isNotEmpty)
            'blockedName': targetUserName.trim(),
          'blockedAt': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 5));
      }
    } catch (e) {
      debugPrint('ℹ️ [UgcSafety] Bloqueo guardado localmente (sync pendiente): $e');
    }
  }

  Future<void> unblockAllUsers() async {
    await ensureLoaded();
    final previous = _blockedUserIds.toList();
    _blockedUserIds.clear();
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_blockedUsersKey);
    } catch (_) {}

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null && previous.isNotEmpty) {
        for (final id in previous) {
          await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(currentUser.uid)
              .collection('usuarios_bloqueados')
              .doc(id)
              .delete()
              .timeout(const Duration(seconds: 4));
        }
      }
    } catch (_) {}
  }

  /// Envía un reporte de contenido abusivo/falso/CSAE a Firestore y lo oculta al instante.
  Future<void> reportComment({
    required String caseId,
    required String commentId,
    required String reportedUserId,
    required String reportedUserName,
    required String commentText,
    required String reason,
  }) async {
    await ensureLoaded();
    final cleanCommentId = commentId.trim();
    if (cleanCommentId.isNotEmpty) {
      _reportedCommentIds.add(cleanCommentId);
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(
          _reportedCommentsKey,
          _reportedCommentIds.toList(),
        );
      } catch (_) {}
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      final reporterUid = user?.uid ?? 'ciudadano_local';
      await FirebaseFirestore.instance
          .collection('reportes_ugc')
          .add({
            'caseId': caseId,
            'commentId': cleanCommentId,
            'reportedUserId': reportedUserId,
            'reportedUserName': reportedUserName,
            'commentText': commentText.length > 500
                ? commentText.substring(0, 500)
                : commentText,
            'reason': reason,
            'reporterUid': reporterUid,
            'status': 'pendiente',
            'createdAt': DateTime.now().toIso8601String(),
            'timestamp': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 6));
    } catch (e) {
      debugPrint('ℹ️ [UgcSafety] Reporte registrado localmente: $e');
    }
  }

  Future<void> clearLocalCaches() async {
    _blockedUserIds.clear();
    _reportedCommentIds.clear();
    _loaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_blockedUsersKey);
      await prefs.remove(_reportedCommentsKey);
    } catch (_) {}
  }

  @visibleForTesting
  void debugSetBlockedAndReported({
    Iterable<String> blockedUserIds = const [],
    Iterable<String> reportedCommentIds = const [],
  }) {
    _loaded = true;
    _blockedUserIds
      ..clear()
      ..addAll(blockedUserIds);
    _reportedCommentIds
      ..clear()
      ..addAll(reportedCommentIds);
    notifyListeners();
  }
}
