import '../../domain/entities/desaparecido.dart';

/// Utilidad pura de normalización fonética para español peruano y toponimia/apellidos
/// quechuas o andinos (ej. Quispe/Qhispe/Kispe, Huamán/Wamán, Nasca/Nazca, Yerson/Jherson).
class PhoneticSearchHelper {
  static const Map<String, String> _diacritics = {
    'Á': 'A',
    'À': 'A',
    'Ä': 'A',
    'Â': 'A',
    'É': 'E',
    'È': 'E',
    'Ë': 'E',
    'Ê': 'E',
    'Í': 'I',
    'Ì': 'I',
    'Ï': 'I',
    'Î': 'I',
    'Ó': 'O',
    'Ò': 'O',
    'Ö': 'O',
    'Ô': 'O',
    'Ú': 'U',
    'Ù': 'U',
    'Ü': 'U',
    'Û': 'U',
    'Ñ': 'N',
  };

  /// Quita tildes, signos y espacios repetidos preservando letras A-Z y dígitos.
  static String normalizeBasic(String input) {
    final upper = input.toUpperCase();
    final buffer = StringBuffer();
    for (final rune in upper.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(_diacritics[ch] ?? ch);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Convierte un texto a una clave fonética estable para búsquedas tolerantes.
  static String phoneticKey(String input) {
    var s = normalizeBasic(input);
    if (s.isEmpty) return '';

    // 1. Secuencias vocálico-labiales andinas (Huaman/Waman, Huaraz/Waraz, Guaman)
    s = s.replaceAll(RegExp(r'\b(HU|GU)(?=[AEIOU])'), 'W');
    s = s.replaceAll(RegExp(r'(HU|GU)(?=[AEIOU])'), 'W');

    // 2. Equivalencias y/j inicial e itacismos (Jherson/Yerson, Llanos/Yanos)
    s = s.replaceAll(RegExp(r'\bJH'), 'Y');
    s = s.replaceAll('LL', 'Y');

    // 3. Velares y postvelares quechuas (Quispe/Qhispe/Kispe, Casa/Kasa)
    s = s.replaceAll('QH', 'K');
    s = s.replaceAll(RegExp(r'QU(?=[EI])'), 'K');
    s = s.replaceAll('Q', 'K');
    s = s.replaceAll(RegExp(r'C(?=[AOU])'), 'K');

    // 4. Sibilantes y ceceo/seseo (Nazca/Nasca, Cesar/Sesar, Z/S)
    s = s.replaceAll('Z', 'S');
    s = s.replaceAll(RegExp(r'C(?=[EI])'), 'S');

    // 5. Labiales B/V y fricativas G(e,i)/J
    s = s.replaceAll('V', 'B');
    s = s.replaceAll(RegExp(r'G(?=[EI])'), 'J');

    // 6. H muda residual y duplicación consonántica
    s = s.replaceAll(RegExp(r'(?<!C)H'), '');
    s = s.replaceAll(RegExp(r'(.)\1+'), r'$1');

    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Determina si un ciudadano/desaparecido coincide de forma exacta o fonética.
  static bool matchesPerson({
    required String query,
    required String nombres,
    required String apellidos,
    String? dni,
  }) {
    final cleanQuery = normalizeBasic(query);
    if (cleanQuery.isEmpty) return true;

    final cleanDni = (dni ?? '').trim().toUpperCase();
    if (cleanDni.isNotEmpty && cleanDni.contains(cleanQuery)) {
      return true;
    }

    final cleanFullName = normalizeBasic('$nombres $apellidos');
    if (cleanFullName.isEmpty) return false;
    if (cleanFullName.contains(cleanQuery)) {
      return true;
    }

    final phoneticQuery = phoneticKey(cleanQuery);
    final phoneticFull = phoneticKey(cleanFullName);
    if (phoneticQuery.isNotEmpty && phoneticFull.contains(phoneticQuery)) {
      return true;
    }

    final queryTokens =
        phoneticQuery.split(' ').where((t) => t.isNotEmpty).toList();
    if (queryTokens.isEmpty) return false;
    final nameTokens =
        phoneticFull.split(' ').where((t) => t.isNotEmpty).toList();

    return queryTokens.every(
      (qTok) => nameTokens.any((nTok) => nTok.contains(qTok)),
    );
  }

  /// Helper compartido para ViewMissingViewModel y ViewFoundViewModel.
  static List<Desaparecido> filterDesaparecidos(
    List<Desaparecido> data,
    String? query,
  ) {
    final trimmed = query?.trim();
    if (trimmed == null || trimmed.isEmpty) return data;
    return data
        .where(
          (d) => matchesPerson(
            query: trimmed,
            nombres: d.nombres,
            apellidos: d.apellidos,
            dni: d.dni,
          ),
        )
        .toList();
  }
}
