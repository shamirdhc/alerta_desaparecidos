/// Utilidad pura para resolver IDs de casos de desaparición desde enlaces profundos
/// Web (`/?caso=`, `/?id=`, `/caso/<id>`) y Android App Links (`defaultRouteName`).
class DeepLinkHelper {
  static final RegExp _validIdRegex = RegExp(r'^[a-zA-Z0-9_-]{3,128}$');

  static bool isValidCaseId(String? value) =>
      value != null && _validIdRegex.hasMatch(value.trim());

  /// Extrae un ID de caso válido a partir de [baseUri] y/o [routeName].
  static String? extractCaseId({Uri? baseUri, String? routeName}) {
    final candidates = <String>[];
    if (routeName != null && routeName.trim().isNotEmpty && routeName.trim() != '/') {
      candidates.add(routeName.trim());
    }
    if (baseUri != null) {
      candidates.add(baseUri.toString());
    }

    for (final raw in candidates) {
      final parsed = Uri.tryParse(raw);
      if (parsed == null) continue;

      final qCaso = parsed.queryParameters['caso'] ?? parsed.queryParameters['id'];
      if (isValidCaseId(qCaso)) {
        return qCaso!.trim();
      }

      final segments = parsed.pathSegments
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final idx = segments.indexOf('caso');
      if (idx != -1 && idx + 1 < segments.length) {
        final segId = segments[idx + 1];
        if (isValidCaseId(segId)) {
          return segId;
        }
      }
    }
    return null;
  }
}
