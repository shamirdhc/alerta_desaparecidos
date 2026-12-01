import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Segmento de gráfico Donut ejecutivo (ej. Activos vs Localizados o por Región).
@immutable
class ExecutiveSegment {
  final String label;
  final int count;
  final Color color;

  const ExecutiveSegment({
    required this.label,
    required this.count,
    required this.color,
  });
}

/// Resultado estructurado para el bloque "LECTURA EJECUTIVA" estilo SINTRAP-PNP.
@immutable
class ExecutiveInsight {
  final String headline;
  final String concentrationLabel;
  final String concentrationText;
  final String coverageLabel;
  final String coverageText;
  final String advisoryLabel;
  final String advisoryText;

  const ExecutiveInsight({
    required this.headline,
    this.concentrationLabel = 'CONCENTRACIÓN',
    required this.concentrationText,
    this.coverageLabel = 'COBERTURA Y RESOLUCIÓN',
    required this.coverageText,
    this.advisoryLabel = 'RECOMENDACIÓN OPERATIVA',
    required this.advisoryText,
  });
}

/// Generador determinista y puro de lecturas ejecutivas a partir de métricas reales.
class ExecutiveSummaryHelper {
  static ExecutiveInsight generate({
    required int activos,
    required int localizados,
    int nuevos = 0,
    String titleContext = 'Situación Nacional - Desaparecidos',
    Map<String, int>? breakdown,
  }) {
    final safeActivos = activos < 0 ? 0 : activos;
    final safeLocalizados = localizados < 0 ? 0 : localizados;
    final total = safeActivos + safeLocalizados;

    if (total == 0 && (breakdown == null || breakdown.isEmpty)) {
      return ExecutiveInsight(
        headline: 'Claves del periodo - $titleContext',
        concentrationText:
            'Aún no se registran casos acumulados en el corte seleccionado.',
        coverageText: 'Sincronización en espera de los primeros reportes válidos.',
        advisoryText:
            'Verifica la conectividad o ejecuta una conciliación desde el Centro PNP.',
      );
    }

    String concentrationText;
    if (breakdown != null && breakdown.isNotEmpty) {
      final sorted = breakdown.entries.where((e) => e.value > 0).toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (sorted.isNotEmpty) {
        final top = sorted.first;
        final sumBreakdown =
            sorted.fold<int>(0, (acc, item) => acc + item.value);
        final pct = sumBreakdown > 0
            ? ((top.value / sumBreakdown) * 100).round()
            : 0;
        concentrationText =
            '${top.key} concentra el $pct% (${top.value}) de los registros analizados (${sorted.length} jurisdicciones o categorías activas).';
      } else {
        concentrationText =
            'Distribución equilibrada sin concentración crítica reportada.';
      }
    } else {
      final activePct = total > 0 ? ((safeActivos / total) * 100).round() : 0;
      concentrationText =
          '$safeActivos alertas vigentes ($activePct% del padrón) frente a $safeLocalizados personas ubicadas.';
    }

    final resolvedPct =
        total > 0 ? ((safeLocalizados / total) * 100).toStringAsFixed(1) : '0.0';
    final nuevosLabel = nuevos > 0
        ? ' • +$nuevos ingresos recientes en el portal.'
        : ' • Padrón actualizado y conciliado.';
    final coverageText =
        'Tasa de localización del $resolvedPct% sobre un total de $total registros$nuevosLabel';

    final String advisoryText;
    if (safeActivos > safeLocalizados && safeActivos > 0) {
      advisoryText =
          'Priorizar difusión comunitaria, activación AMBER (D.L. 1428) y revisión de pistas recibidas en las jurisdicciones con mayor carga.';
    } else {
      advisoryText =
          'Mantener la articulación con comisarías, monitoreo geográfico y difusión rápida durante las primeras 48 horas.';
    }

    return ExecutiveInsight(
      headline: 'Claves del periodo - $titleContext',
      concentrationText: concentrationText,
      coverageText: coverageText,
      advisoryText: advisoryText,
    );
  }
}

/// Candidato detectado en el chequeo previo anti-duplicados (estilo SINTRAP).
@immutable
class DuplicateMatchCandidate {
  final String id;
  final String fullName;
  final String dni;
  final String departamento;
  final String status;
  final String matchReason;
  final double score;

  const DuplicateMatchCandidate({
    required this.id,
    required this.fullName,
    required this.dni,
    required this.departamento,
    required this.status,
    required this.matchReason,
    required this.score,
  });
}

/// Motor puro + conector Firestore acotado para detectar posibles casos duplicados
/// antes de crear un nuevo registro de persona desaparecida.
class DuplicateCheckHelper {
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

  /// Normaliza textos quitando tildes, signos y espacios redundantes.
  static String normalizeText(String raw) {
    final upper = raw.toUpperCase();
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

  /// Limpia un documento de identidad dejando solo alfanuméricos en mayúscula.
  static String normalizeDni(String? raw) =>
      (raw ?? '').replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase().trim();

  /// Evalúa una lista de candidatos locales de forma determinista y sin red.
  static List<DuplicateMatchCandidate> findLocalMatches({
    required String nombres,
    required String apellidos,
    String? dni,
    String? departamento,
    required List<DuplicateMatchCandidate> existing,
  }) {
    final targetDni = normalizeDni(dni);
    final targetFull = normalizeText('$nombres $apellidos');
    final targetDep = normalizeText(departamento ?? '');
    final targetTokens =
        targetFull.split(' ').where((t) => t.length >= 2).toSet();

    final matches = <DuplicateMatchCandidate>[];
    for (final candidate in existing) {
      final candDni = normalizeDni(candidate.dni);
      if (targetDni.length >= 6 && candDni.isNotEmpty && targetDni == candDni) {
        matches.add(
          DuplicateMatchCandidate(
            id: candidate.id,
            fullName: candidate.fullName,
            dni: candidate.dni,
            departamento: candidate.departamento,
            status: candidate.status,
            matchReason: 'Coincidencia exacta de DNI ($targetDni)',
            score: 1.0,
          ),
        );
        continue;
      }

      final candFull = normalizeText(candidate.fullName);
      if (targetFull.isEmpty || candFull.isEmpty) continue;

      if (targetFull == candFull) {
        matches.add(
          DuplicateMatchCandidate(
            id: candidate.id,
            fullName: candidate.fullName,
            dni: candidate.dni,
            departamento: candidate.departamento,
            status: candidate.status,
            matchReason: 'Nombre y apellidos idénticos',
            score: 0.95,
          ),
        );
        continue;
      }

      if (targetTokens.length >= 2) {
        final candTokens =
            candFull.split(' ').where((t) => t.length >= 2).toSet();
        if (candTokens.length >= 2) {
          final intersection = targetTokens.intersection(candTokens).length;
          final union = targetTokens.union(candTokens).length;
          final jaccard = union > 0 ? intersection / union : 0.0;
          final sameDep = targetDep.isNotEmpty &&
              normalizeText(candidate.departamento) == targetDep;
          final boosted = sameDep ? (jaccard + 0.12).clamp(0.0, 0.94) : jaccard;
          if (intersection >= 2 && boosted >= 0.70) {
            matches.add(
              DuplicateMatchCandidate(
                id: candidate.id,
                fullName: candidate.fullName,
                dni: candidate.dni,
                departamento: candidate.departamento,
                status: candidate.status,
                matchReason: sameDep
                    ? 'Similitud alta de nombre en $departamento'
                    : 'Similitud alta de nombres y apellidos',
                score: boosted,
              ),
            );
          }
        }
      }
    }

    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.take(3).toList();
  }

  /// Consulta acotada en Firestore antes de guardar un nuevo caso policial.
  static Future<List<DuplicateMatchCandidate>> findFirestoreMatches({
    required String nombres,
    required String apellidos,
    String? dni,
    String? departamento,
    FirebaseFirestore? firestore,
  }) async {
    try {
      final db = firestore ?? FirebaseFirestore.instance;
      final cleanDni = normalizeDni(dni);
      final pool = <String, DuplicateMatchCandidate>{};

      if (cleanDni.length >= 6) {
        final dniSnap = await db
            .collection('desaparecidos')
            .where('dni', isEqualTo: cleanDni)
            .limit(5)
            .get()
            .timeout(const Duration(seconds: 4));
        for (final doc in dniSnap.docs) {
          pool[doc.id] = _fromDoc(doc);
        }
      }

      final depUpper = (departamento ?? '').trim().toUpperCase();
      Query<Map<String, dynamic>> query = db.collection('desaparecidos');
      if (depUpper.isNotEmpty) {
        query = query.where('departamento', isEqualTo: depUpper).limit(60);
      } else {
        query = query.orderBy('fecha_creacion', descending: true).limit(40);
      }

      final nameSnap = await query.get().timeout(const Duration(seconds: 4));
      for (final doc in nameSnap.docs) {
        pool.putIfAbsent(doc.id, () => _fromDoc(doc));
      }

      return findLocalMatches(
        nombres: nombres,
        apellidos: apellidos,
        dni: dni,
        departamento: departamento,
        existing: pool.values.toList(),
      );
    } catch (_) {
      // Tolerancia a fallos / modo offline: no bloquea el registro si no hay red.
      return const [];
    }
  }

  static DuplicateMatchCandidate _fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final nom = (data['nombres'] ?? '').toString().trim();
    final ape = (data['apellidos'] ?? '').toString().trim();
    return DuplicateMatchCandidate(
      id: doc.id,
      fullName: '$nom $ape'.trim(),
      dni: (data['dni'] ?? '').toString(),
      departamento: (data['departamento'] ?? '').toString(),
      status: (data['estado'] ?? data['status'] ?? 'DESAPARECIDO').toString(),
      matchReason: '',
      score: 0,
    );
  }
}

/// Resuelve las iniciales reales del perfil para botones e insignias de usuario.
///
/// Reglas de negocio:
/// - Ignora etiquetas genéricas ("Usuario", "Ciudadano", "Cargando...", etc.).
/// - Si existen `nombres` y `apellidos` por separado (p. ej. onboarding/policía),
///   toma la inicial del primer nombre (1 palabra -> 1 letra) y si tiene dos
///   o más nombres toma las iniciales de los dos primeros ("Shamir" -> "S",
///   "Shamir Deyvis" -> "SD").
/// - Si sólo existe nombre completo unificado o `displayName`, toma hasta las
///   dos primeras palabras significativas ("Carlos" -> "C", "Carlos Ruiz" -> "CR").
class ProfileInitialsHelper {
  const ProfileInitialsHelper._();

  static const Set<String> _placeholders = {
    'cargando...',
    'cargando',
    'usuario',
    'ciudadano',
    'ciudadano registrado',
    'modo espectador',
    'modo explorador',
    'visitante',
    'oficial',
    'oficial pnp',
    'comando policial (modo vista)',
  };

  static const Set<String> _connectors = {
    'de',
    'del',
    'la',
    'las',
    'los',
    'y',
  };

  static String? _cleanNonPlaceholder(String? raw) {
    final trimmed = (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) return null;
    if (_placeholders.contains(trimmed.toLowerCase())) return null;
    return trimmed;
  }

  static String _initialsFromWords(String source) {
    final rawWords = source
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'^[^\p{L}]+|[^\p{L}]+$', unicode: true), ''))
        .where((w) => w.isNotEmpty)
        .toList();
    if (rawWords.isEmpty) return '';

    final meaningful = rawWords.where((w) => !_connectors.contains(w.toLowerCase())).toList();
    final tokens = meaningful.isNotEmpty ? meaningful : rawWords;

    return tokens
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
        .join();
  }

  static String resolve({
    String? nombres,
    String? apellidos,
    String? fullName,
    String? authDisplayName,
    bool isSpectator = false,
    String spectatorFallback = 'EX',
    String emptyFallback = '',
  }) {
    final cleanNombres = _cleanNonPlaceholder(nombres);
    final cleanApellidos = _cleanNonPlaceholder(apellidos);
    final cleanFullName = _cleanNonPlaceholder(fullName);
    final cleanAuthName = _cleanNonPlaceholder(authDisplayName);

    String? source;
    if (cleanNombres != null && cleanApellidos != null) {
      source = cleanNombres;
    } else {
      source = cleanFullName ?? cleanNombres ?? cleanAuthName;
    }

    if (source != null) {
      final result = _initialsFromWords(source);
      if (result.isNotEmpty) return result;
    }

    return isSpectator ? spectatorFallback : emptyFallback;
  }
}
