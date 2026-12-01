import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// Cargador centralizado y en caché de fuentes TrueType Unicode para PDFs
/// (evita advertencias y pérdida de tildes/ñ/quechua de Helvetica estándar).
class AppPdfFontBundle {
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font displayBold;

  const AppPdfFontBundle({
    required this.regular,
    required this.bold,
    required this.displayBold,
  });

  pw.ThemeData get themeData => pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: regular,
        boldItalic: bold,
        fontFallback: [regular],
      );
}

class AppPdfFonts {
  static AppPdfFontBundle? _cached;

  static Future<AppPdfFontBundle> load() async {
    if (_cached != null) return _cached!;
    try {
      final regData = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Inter-Bold.ttf');
      final dispData = await rootBundle.load('assets/fonts/LibreFranklin-Bold.ttf');
      _cached = AppPdfFontBundle(
        regular: pw.Font.ttf(regData),
        bold: pw.Font.ttf(boldData),
        displayBold: pw.Font.ttf(dispData),
      );
      return _cached!;
    } catch (_) {
      return AppPdfFontBundle(
        regular: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        displayBold: pw.Font.helveticaBold(),
      );
    }
  }
}
