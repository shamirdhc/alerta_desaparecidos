import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// ============================================================================
/// 🗺️ GEO MAPS HELPER: UTILITARIO DE GEORREFERENCIACIÓN Y GOOGLE MAPS
/// ============================================================================
/// Detecta coordenadas GPS o descripciones de lugares en pistas y comentarios,
/// y genera enlaces directos e interactivos para abrirlos en Google Maps.
class GeoMapsHelper {
  /// Regex para detectar coordenadas latitud/longitud en formato decimal
  /// Ejemplos: "-13.6556, -73.3872", "GPS: -12.0463, -77.0297", "(-13.65, -73.38)"
  static final RegExp _latLngRegex = RegExp(
    r'(-?\d{1,2}\.\d{3,})\s*,\s*(-?\d{1,3}\.\d{3,})',
  );

  /// Regex para extraer la línea de Lugar en pistas estructuradas
  static final RegExp _lugarRegex = RegExp(
    r'(?:•\s*Lugar|Lugar)\s*:\s*([^\n\r]+)',
    caseSensitive: false,
  );

  /// Extrae coordenadas numéricas si existen en el texto
  static Map<String, double>? extractLatLng(String text) {
    if (text.isEmpty) return null;
    final match = _latLngRegex.firstMatch(text);
    if (match != null) {
      try {
        final lat = double.parse(match.group(1)!);
        final lng = double.parse(match.group(2)!);
        // Validar rangos geográficos válidos para Perú o generales
        if (lat >= -90.0 && lat <= 90.0 && lng >= -180.0 && lng <= 180.0) {
          return {'lat': lat, 'lng': lng};
        }
      } catch (_) {}
    }
    return null;
  }

  /// Extrae el texto del lugar o dirección
  static String? extractLugarText(String text) {
    if (text.isEmpty) return null;
    final match = _lugarRegex.firstMatch(text);
    if (match != null) {
      final lugar = match.group(1)!.trim();
      if (lugar.isNotEmpty) return lugar;
    }
    return null;
  }

  /// Verifica si el texto contiene una georreferencia detectable
  static bool hasGeoreference(String text) {
    return extractLatLng(text) != null || extractLugarText(text) != null;
  }

  /// Construye la URL de Google Maps para el texto provisto
  static String? getGoogleMapsUrl(String text) {
    final latLng = extractLatLng(text);
    if (latLng != null) {
      final lat = latLng['lat']!;
      final lng = latLng['lng']!;
      return 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    }

    final lugar = extractLugarText(text) ?? (text.trim().length > 3 && !text.contains('\n') ? text.trim() : null);
    if (lugar != null && lugar.isNotEmpty) {
      // Limpiar etiquetas como "(GPS: ...)" si existieran para la búsqueda por texto
      final cleanLugar = lugar.replaceAll(RegExp(r'\(GPS:.*?\)', caseSensitive: false), '').trim();
      final query = cleanLugar.isNotEmpty ? cleanLugar : lugar;
      return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$query, Peru')}';
    }

    return null;
  }

  /// Genera una etiqueta amigable para el botón interactivo
  static String getLabelForGeoref(String text) {
    final latLng = extractLatLng(text);
    if (latLng != null) {
      final lat = latLng['lat']!.toStringAsFixed(4);
      final lng = latLng['lng']!.toStringAsFixed(4);
      return '📍 Ver ubicación GPS en Google Maps ($lat, $lng)';
    }

    final lugar = extractLugarText(text);
    if (lugar != null && lugar.isNotEmpty) {
      final cleanLugar = lugar.replaceAll(RegExp(r'\(GPS:.*?\)', caseSensitive: false), '').trim();
      final display = cleanLugar.length > 28 ? '${cleanLugar.substring(0, 28)}...' : cleanLugar;
      return '📍 Ver "$display" en Google Maps';
    }

    return '📍 Abrir en Google Maps';
  }

  /// Abre la ubicación en Google Maps en la app nativa o navegador
  static Future<bool> openGoogleMaps(String textOrUrl) async {
    String url = textOrUrl.startsWith('http') ? textOrUrl : (getGoogleMapsUrl(textOrUrl) ?? '');
    if (url.isEmpty) {
      final query = Uri.encodeComponent(textOrUrl.trim());
      url = 'https://www.google.com/maps/search/?api=1&query=$query';
    }

    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        return await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('Error abriendo Google Maps: $e');
      return false;
    }
  }
}
