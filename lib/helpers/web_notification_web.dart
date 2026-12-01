// Implementación para navegadores web utilizando dart:js_interop

import 'dart:js_interop';

@JS('window.showWebNotification')
external void _showWebNotification(
  JSString title,
  JSString body,
  JSString? iconUrl,
  JSString? caseId,
);

@JS('window.__flutterOnNotificationClick')
external set _flutterOnNotificationClick(JSFunction? callback);

void platformShowDesktopNotification({
  required String title,
  required String body,
  String? iconUrl,
  String? caseId,
}) {
  try {
    _showWebNotification(
      title.toJS,
      body.toJS,
      iconUrl?.toJS,
      caseId?.toJS,
    );
  } catch (_) {
    // Tolerancia a fallos si la API de notificaciones no está habilitada
  }
}

void platformRegisterNotificationClickListener(
  void Function(String caseId) onCaseClicked,
) {
  try {
    _flutterOnNotificationClick = ((JSString rawId) {
      final cleanId = rawId.toDart.trim();
      if (cleanId.isNotEmpty) {
        onCaseClicked(cleanId);
      }
    }).toJS;
  } catch (_) {}
}
