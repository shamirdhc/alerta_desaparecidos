import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/core/config/app_distribution.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/comment_bubble.dart';
import 'package:alerta_desaparecidos/services/account_deletion_service.dart';
import 'package:alerta_desaparecidos/services/app_update_service.dart';
import 'package:alerta_desaparecidos/services/ugc_safety_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UgcSafetyService.instance.clearLocalCaches();
    AppDistribution.debugOverrideChannel(null);
    debugDefaultTargetPlatformOverride = null;
  });

  tearDown(() async {
    AppDistribution.debugOverrideChannel(null);
    debugDefaultTargetPlatformOverride = null;
    await UgcSafetyService.instance.clearLocalCaches();
  });

  group('AppDistribution & Store Channel Policy Compliance', () {
    test('disables in-app APK OTA updates on Play Store and App Store channels', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AppDistribution.debugOverrideChannel(StoreChannel.playStore);
      expect(AppDistribution.isManagedStore, isTrue);
      expect(AppDistribution.supportsInAppApkOta, isFalse);

      AppDistribution.debugOverrideChannel(StoreChannel.appStore);
      expect(AppDistribution.isManagedStore, isTrue);
      expect(AppDistribution.supportsInAppApkOta, isFalse);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      AppDistribution.debugOverrideChannel(StoreChannel.directOta);
      expect(AppDistribution.supportsInAppApkOta, isFalse);
    });

    test('enables in-app APK OTA only for Android directOta flavor', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AppDistribution.debugOverrideChannel(StoreChannel.directOta);
      expect(AppDistribution.isManagedStore, isFalse);
      expect(AppDistribution.supportsInAppApkOta, isTrue);

      AppDistribution.debugOverrideChannel(StoreChannel.web);
      expect(AppDistribution.isManagedStore, isFalse);
      expect(AppDistribution.supportsInAppApkOta, isFalse);
    });

    test('AppUpdateService.checkForUpdate returns noUpdate immediately on managed stores', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AppDistribution.debugOverrideChannel(StoreChannel.playStore);

      final info = await AppUpdateService.checkForUpdate();
      expect(info.hasUpdate, isFalse);
      expect(info.apkUrl, isEmpty);
    });
  });

  group('UgcSafetyService Moderation, Report & Block Compliance', () {
    test('blocking a user immediately hides all comments from that author', () async {
      final safety = UgcSafetyService.instance;
      expect(
        safety.shouldDisplayComment(
          commentId: 'c_1',
          authorUserId: 'bad_actor_uid',
          moderationStatus: 'aprobado',
        ),
        isTrue,
      );

      await safety.blockUser('bad_actor_uid', targetUserName: 'Usuario Molesto');

      expect(safety.isUserBlocked('bad_actor_uid'), isTrue);
      expect(
        safety.shouldDisplayComment(
          commentId: 'c_1',
          authorUserId: 'bad_actor_uid',
          moderationStatus: 'aprobado',
        ),
        isFalse,
      );
      expect(
        safety.shouldDisplayComment(
          commentId: 'c_2',
          authorUserId: 'good_citizen_uid',
          moderationStatus: 'aprobado',
        ),
        isTrue,
      );
    });

    test('reporting a comment and rejected status hide targeted comment immediately', () async {
      final safety = UgcSafetyService.instance;

      expect(
        safety.shouldDisplayComment(
          commentId: 'c_rejected',
          authorUserId: 'u_1',
          moderationStatus: 'rechazado',
        ),
        isFalse,
      );

      await safety.reportComment(
        caseId: 'case_123',
        commentId: 'c_abusive',
        reportedUserId: 'u_2',
        reportedUserName: 'Reportado',
        commentText: 'Texto inapropiado',
        reason: 'Acoso, insulto o difamación',
      );

      expect(safety.isCommentReported('c_abusive'), isTrue);
      expect(
        safety.shouldDisplayComment(
          commentId: 'c_abusive',
          authorUserId: 'u_2',
          moderationStatus: 'pendiente',
        ),
        isFalse,
      );

      await safety.unblockAllUsers();
      expect(safety.blockedCount, 0);
    });

    test('AccountDeletionService clears local prefs and UGC caches cleanly', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', 'Ana Citizen');
      await UgcSafetyService.instance.blockUser('user_x');
      expect(UgcSafetyService.instance.blockedCount, 1);

      await AccountDeletionService.clearAllLocalUserData();

      expect(UgcSafetyService.instance.blockedCount, 0);
      expect(UgcSafetyService.instance.reportedCommentIds, isEmpty);
      expect(prefs.getString('user_name'), isNull);
    });
  });

  group('CommentBubble Moderation Menu Widget Compliance', () {
    testWidgets('shows moderation menu and triggers report and block callbacks for other users', (
      tester,
    ) async {
      var reported = false;
      var blocked = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CommentBubble(
              text: 'Lo vi cerca del parque central.',
              timestamp: null,
              phoneNumber: '',
              userId: 'other_user_uid',
              isCurrentUser: false,
              userName: 'Carlos Mendoza',
              estadoModeracion: 'aprobado',
              onReportComment: () => reported = true,
              onBlockUser: () => blocked = true,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byTooltip('Opciones de moderación'), findsOneWidget);

      await tester.tap(find.byTooltip('Opciones de moderación'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reportar comentario'));
      await tester.pumpAndSettle();
      expect(reported, isTrue);

      await tester.tap(find.byTooltip('Opciones de moderación'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bloquear usuario'));
      await tester.pumpAndSettle();
      expect(blocked, isTrue);
    });

    testWidgets('hides moderation menu on own comments', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CommentBubble(
              text: 'Aporte propio verificado.',
              timestamp: null,
              phoneNumber: '',
              userId: 'my_uid',
              isCurrentUser: true,
              userName: 'Elena Ruiz',
              onReportComment: () {},
              onBlockUser: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byTooltip('Opciones de moderación'), findsNothing);
      expect(find.text('Tú'), findsOneWidget);
    });
  });
}
