// Stub para plataformas nativas (Android, iOS)

void platformShowDesktopNotification({
  required String title,
  required String body,
  String? iconUrl,
  String? caseId,
}) {
  // No-op en Android/iOS nativo
}

void platformRegisterNotificationClickListener(
  void Function(String caseId) onCaseClicked,
) {
  // No-op en Android/iOS nativo
}
