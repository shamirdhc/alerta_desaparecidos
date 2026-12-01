import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../common/constants/gemini_constants.dart';
import '../core/security/gemini_proxy_client.dart';
import 'gemini_extractor_service.dart';

/// Resultado del análisis de moderación de comentarios y pistas ciudadanas
class ModerationResult {
  final bool aprobado;
  final String motivo;

  const ModerationResult({
    required this.aprobado,
    required this.motivo,
  });

  factory ModerationResult.approved() => const ModerationResult(
        aprobado: true,
        motivo: '',
      );

  factory ModerationResult.rejected(String motivo) => ModerationResult(
        aprobado: false,
        motivo: motivo,
      );
}

/// Servicio de moderación blindada con Inteligencia Artificial y filtro heurístico local
/// Diseñado bajo principios de Protección a la Víctima, Cero Tolerancia a Revictimización
/// y Preservación de la Dignidad de las Personas Desaparecidas y sus Familias.
class GeminiCommentModeratorService {
  /// 🛑 Patrones y frases directas de revictimización, estigmatización y juicio moral
  static final List<String> _revictimizationPhrases = [
    // Especulaciones sexuales o denigrantes
    'prosti',
    'prostituy',
    'prostituta',
    'prostitucion',
    'chulead',
    'prostibulo',
    'burdel',
    'lenocinio',
    'embaraz',
    'embaras',
    'emabaraz',
    'embarazo',
    'preñad',
    'mujerzuela',
    'calentona',
    'facilona',
    'callejera',
    
    // Culpabilización de la víctima (Victim Blaming)
    'se fue con el novio',
    'se fue con el amante',
    'se fue con un hombre',
    'se fue con el marido',
    'se fue con su peor es nada',
    'se fue con el pata',
    'se escapo con',
    'se largo con',
    'se fugo con',
    'andaba de fiesta',
    'andaba de juerga',
    'andaba tomando',
    'andaba chupando',
    'estara tomando',
    'estara de fiesta',
    'estara de juerga',
    'de parranda',
    'bien merecido',
    'se lo merece',
    'se lo busco',
    'para que sale',
    'por andar de',
    'por andar vestida',
    'por salir de noche',
    'por zorra',
    'por puta',
    'malos pasos',
    'andaba en malos pasos',
    
    // Drogas / Delincuencia sin fundamento
    'drogandose',
    'drogadict',
    'fumando pasta',
    'fumon',
    'fumona',
    'pastillero',
    
    // Falsas alarmas destructivas o burlas insensibles
    'ya murio',
    'ya fue',
    'ya la mataron',
    'ya lo mataron',
    'bajo tierra',
    'dejen de buscar',
    'perdida de tiempo',
    'no la busquen',
    'no lo busquen',
    'a nadie le importa',
  ];

  /// 🤬 Palabras soeces, insultos directos y vulgaridades peruanas
  static final List<String> _profanityWords = [
    'hdp', 'mierda', 'puta', 'puto', 'conchetumadre', 'ctm', 'ptm', 'chucha',
    'maricon', 'imbecil', 'estupido', 'cojudo', 'tarado', 'malnacido',
    'muerete', 'perra', 'carajo', 'pendejo', 'webon', 'huevon', 'asqueroso',
    'chupapinga', 'pinga', 'culo', 'concha', 'verga', 'maldita', 'maldito',
    'desgraciado', 'desgraciada', 'zorra'
  ];

  /// Normaliza texto removiendo diacríticos, acentos y leetspeak común
  static String _normalizeText(String input) {
    var text = input.toLowerCase();

    // Reemplazar vocales con acento
    text = text
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u');

    // Desactivar leetspeak básico (números por letras)
    text = text
        .replaceAll('@', 'a')
        .replaceAll('4', 'a')
        .replaceAll('3', 'e')
        .replaceAll('1', 'i')
        .replaceAll('!', 'i')
        .replaceAll('0', 'o')
        .replaceAll('5', 's')
        .replaceAll('7', 't');

    // Comprimir caracteres repetidos (ej: "puuuuta" -> "puta", "prostituuuuyendose" -> "prostituyendose")
    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i > 1 && text[i] == text[i - 1] && text[i] == text[i - 2]) {
        continue; // Omitir 3 o más letras idénticas consecutivas
      }
      buffer.write(text[i]);
    }

    return buffer.toString();
  }

  /// Filtro heurístico local instantáneo (Capa 1: Evaluación en 0 ms)
  static ModerationResult _checkLocalSafetyRules(String text) {
    final norm = _normalizeText(text);

    // 1. Revisar patrones de revictimización y culpabilización de la víctima
    for (final phrase in _revictimizationPhrases) {
      if (norm.contains(phrase)) {
        return ModerationResult.rejected(
          'No se admiten especulaciones, rumores o comentarios que revictimicen o afecten la dignidad de la persona desaparecida.',
        );
      }
    }

    // 2. Revisar insultos y palabras soeces
    for (final word in _profanityWords) {
      final pattern = RegExp(r'\b' + RegExp.escape(word) + r'\b', caseSensitive: false);
      if (pattern.hasMatch(norm) || norm.contains(' $word ') || norm.startsWith('$word ') || norm.endsWith(' $word')) {
        return ModerationResult.rejected(
          'El mensaje contiene palabras ofensivas o no permitidas.',
        );
      }
    }

    return ModerationResult.approved();
  }

  /// Modera un comentario o pista ciudadana
  /// Ejecuta primero el filtro heurístico local y luego valida con Gemini AI
  static Future<ModerationResult> moderateComment(String commentText) async {
    final text = commentText.trim();
    if (text.isEmpty) {
      return ModerationResult.rejected('El contenido no puede estar vacío.');
    }

    // =========================================================================
    // CAPA 1: FILTRO LOCAL INSTANTÁNEO (Protección inmediata de alta velocidad)
    // =========================================================================
    final localResult = _checkLocalSafetyRules(text);
    if (!localResult.aprobado) {
      return localResult; // Rechazo inmediato sin esperar llamada de red
    }

    // =========================================================================
    // CAPA 2: INTELIGENCIA ARTIFICIAL GEMINI (Proxy seguro -> fallback local)
    // =========================================================================
    try {
      // 2A. Intentar primero mediante el proxy autenticado en Cloud Functions
      final proxyRes = await GeminiProxyClient.moderateComment(text);
      if (proxyRes != null) {
        final aprobado = proxyRes['aprobado'] == true;
        final motivo = proxyRes['motivo']?.toString() ?? '';
        return ModerationResult(
          aprobado: aprobado,
          motivo: aprobado
              ? ''
              : (motivo.isNotEmpty
                  ? motivo
                  : 'Comentario rechazado: no se permiten especulaciones ofensivas ni revictimización.'),
        );
      }

      final apiKey = await GeminiExtractorService.getSavedApiKey() ?? GeminiConstants.apiKey;

      if (apiKey.isEmpty) {
        // Si no hay API key, el filtro local ya garantizó las reglas esenciales
        return ModerationResult.approved();
      }

      final modelsToTry = [
        GeminiConstants.defaultModel,
        ...GeminiConstants.fallbackModels.where((m) => m != GeminiConstants.defaultModel),
      ];

      for (final modelName in modelsToTry) {
        try {
          final model = GenerativeModel(
            model: modelName,
            apiKey: apiKey,
            generationConfig: GenerationConfig(
              temperature: 0.0,
              responseMimeType: 'application/json',
            ),
          );

          const prompt = '''
Eres el Oficial Supervisor de Contenido de la Policía Nacional del Perú (PNP) para el Sistema Nacional de Búsqueda de Personas Desaparecidas.

Tu deber es garantizar que los comentarios y pistas ciudadanas sean RESPETUOSOS, DIGNOS y ÚTILES para salvar vidas y localizar a la persona.

CRITERIOS ESTRICTOS DE MODERACIÓN:

1. RECHAZAR INMEDIATAMENTE (aprobado = false):
   * REVICTIMIZACIÓN O CULPABILIZACIÓN DE LA VÍCTIMA:
     - Afirmaciones o rumores de que "se fue por su cuenta", "se fue con el novio/amante/marido", "andaba de fiesta", "estará tomando", "se lo merecía", "nadie la manda a salir de noche", etc.
   * ESPECULACIÓN SEXUAL, MORAL O DIFAMACIÓN:
     - Insinuaciones o acusaciones de prostitución, embarazo, infidelidad, vida nocturna, consumo de drogas o actividades ilícitas sin sustento policial.
   * ATAQUES, INSULTOS O VULGARIDADES:
     - Groserías, palabras soeces, comentarios denigrantes o de odio hacia la persona desaparecida, su familia o la autoridad.
   * DESINFORMACIÓN O CRUELDAD:
     - Burlas, chistes insensibles, comentarios de "ya la mataron", "ya fue", "dejen de buscar", etc.

2. ACEPTAR (aprobado = true):
   * PISTAS Y AVISTAMIENTOS: Datos de lugar, fecha, hora, vestimenta o dirección donde fue vista la persona.
   * SOLIDARIDAD Y FE: Mensajes de apoyo a la familia ("Dios quiera que aparezca", "Fuerza a la familia", "Compartido").
   * PREGUNTAS Y DUDAS IDENTIFICATORIAS: Preguntas sobre señas particulares, cicatrices o vestimenta.
   * LENGUAJE POPULAR O EN QUECHUA: Errores gramaticales o giros idiomáticos peruanos siempre que sean respetuosos.

Responde ÚNICAMENTE un objeto JSON válido:
{
  "aprobado": true,
  "motivo": ""
}
Si es rechazado, incluye en "motivo" una explicación clara y respetuosa para el usuario (máximo 15 palabras).
''';

          final content = [
            Content.text(prompt),
            Content.text('Comentario o pista a evaluar:\n"""\n$text\n"""'),
          ];

          final response = await model.generateContent(content).timeout(
            const Duration(seconds: 6),
          );

          final responseText = response.text?.trim() ?? '';
          if (responseText.isNotEmpty) {
            final cleanJson = responseText
                .replaceAll('```json', '')
                .replaceAll('```', '')
                .trim();
            final parsed = jsonDecode(cleanJson) as Map<String, dynamic>;
            final aprobado = parsed['aprobado'] == true;
            final motivo = parsed['motivo']?.toString() ?? '';

            return ModerationResult(
              aprobado: aprobado,
              motivo: aprobado
                  ? ''
                  : (motivo.isNotEmpty
                      ? motivo
                      : 'Comentario rechazado: no se permiten especulaciones ofensivas ni revictimización.'),
            );
          }
        } catch (modelError) {
          debugPrint('⚠️ Intento con modelo $modelName en moderación: $modelError');
          continue; // Intentar siguiente modelo de respaldo
        }
      }

      // Si la IA no respondió a tiempo, el filtro local de Capa 1 ya fue validado
      return ModerationResult.approved();
    } catch (e) {
      debugPrint('⚠️ Error en GeminiCommentModeratorService: $e');
      return ModerationResult.approved();
    }
  }
}
