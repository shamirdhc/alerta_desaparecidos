import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/common/styles/app_tokens.dart';
import 'package:alerta_desaparecidos/presentation/common/widgets/branded_loading_dialog.dart';
import 'package:alerta_desaparecidos/core/utils/platform_file_downloader.dart';

/// Modal interactivo in-app para visualizar, descargar y compartir PDFs en Web, Android, iOS y Desktop
class PdfViewerModal extends StatefulWidget {
  final String title;
  final Uint8List? pdfBytes;
  final Future<Uint8List> Function()? docGenerator;
  final String filename;
  final IconData icon;
  final Widget Function(BuildContext context, VoidCallback onCompartir, VoidCallback onDescargar)? visualPreviewBuilder;

  const PdfViewerModal({
    super.key,
    required this.title,
    this.pdfBytes,
    this.docGenerator,
    required this.filename,
    this.icon = Icons.picture_as_pdf_rounded,
    this.visualPreviewBuilder,
  }) : assert(pdfBytes != null || docGenerator != null, 'Debe proveer pdfBytes o docGenerator');

  static Future<void> mostrar(
    BuildContext context, {
    required String title,
    Uint8List? pdfBytes,
    Future<Uint8List> Function()? docGenerator,
    required String filename,
    IconData icon = Icons.picture_as_pdf_rounded,
    Widget Function(BuildContext context, VoidCallback onCompartir, VoidCallback onDescargar)? visualPreviewBuilder,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => PdfViewerModal(
        title: title,
        pdfBytes: pdfBytes,
        docGenerator: docGenerator,
        filename: filename,
        icon: icon,
        visualPreviewBuilder: visualPreviewBuilder,
      ),
    );
  }

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    Uint8List? pdfBytes,
    Future<Uint8List> Function()? docGenerator,
    required String filename,
    IconData icon = Icons.picture_as_pdf_rounded,
    Widget Function(BuildContext context, VoidCallback onCompartir, VoidCallback onDescargar)? visualPreviewBuilder,
  }) => mostrar(
    context,
    title: title,
    pdfBytes: pdfBytes,
    docGenerator: docGenerator,
    filename: filename,
    icon: icon,
    visualPreviewBuilder: visualPreviewBuilder,
  );


  @override
  State<PdfViewerModal> createState() => _PdfViewerModalState();
}

class _PdfViewerModalState extends State<PdfViewerModal> {
  Uint8List? _cachedBytes;
  bool _mostrarVistaVisual = true;

  @override
  void initState() {
    super.initState();
    _cachedBytes = widget.pdfBytes;
    // Si no hay visualPreviewBuilder, comenzamos en vista de documento PDF
    if (widget.visualPreviewBuilder == null) {
      _mostrarVistaVisual = false;
    }
  }

  Future<Uint8List> _resolveBytes() async {
    if (_cachedBytes != null) return _cachedBytes!;
    if (widget.docGenerator != null) {
      final bytes = await widget.docGenerator!();
      _cachedBytes = bytes;
      return bytes;
    }
    throw Exception('No hay bytes disponibles para renderizar el PDF');
  }

  Future<void> _descargarOGuardar(BuildContext context) async {
    BrandedLoadingOverlay.show(
      context,
      message: 'Descargando documento PDF...',
      submessage: 'Generando archivo en alta resolución',
    );
    try {
      final bytes = await _resolveBytes();
      await PlatformFileDownloader.downloadPdf(
        bytes: bytes,
        filename: widget.filename,
      );
      if (context.mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(child: Text('Documento PDF descargado exitosamente')),
              ],
            ),
            backgroundColor: sem.foundEmerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Aviso al descargar PDF: $e');
      if (context.mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo descargar el archivo: $e'),
            backgroundColor: sem.emergencyCrimson,
          ),
        );
      }
    } finally {
      BrandedLoadingOverlay.hide();
    }
  }

  Future<void> _compartirNativo(BuildContext context) async {
    BrandedLoadingOverlay.show(
      context,
      message: 'Preparando documento PDF...',
      submessage: 'Listo para compartir por WhatsApp u otras aplicaciones',
    );
    try {
      final bytes = await _resolveBytes();
      final success = await PlatformFileDownloader.sharePdf(
        bytes: bytes,
        filename: widget.filename,
        subject: widget.title,
        text: 'Documento preventivo de seguridad: ${widget.title}',
      );
      if (!success && context.mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Documento PDF descargado en tu dispositivo. Puedes adjuntarlo por WhatsApp a tus contactos.',
                  ),
                ),
              ],
            ),
            backgroundColor: sem.brandNavy,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('Aviso al compartir PDF: $e');
      if (context.mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aviso: $e'),
            backgroundColor: sem.emergencyCrimson,
          ),
        );
      }
    } finally {
      BrandedLoadingOverlay.hide();
    }
  }

  Widget _buildFallbackCard(BuildContext context, Object error) {
    if (widget.visualPreviewBuilder != null) {
      return widget.visualPreviewBuilder!(
        context,
        () => _compartirNativo(context),
        () => _descargarOGuardar(context),
      );
    }

    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.modalRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sem.brandNavy,
                  border: Border.all(color: sem.goldAccent, width: 1.5),
                ),
                padding: const EdgeInsets.all(3),
                child: ClipOval(
                  child: Image.asset('assets/icons/icon_police.png', fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '¡${widget.title} Generado!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'El documento oficial en alta resolución (${widget.filename}) está listo con foto y código QR de auxilio.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: sem.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _compartirNativo(context),
                  icon: const Icon(Icons.share_rounded, color: Colors.white, size: 18),
                  label: const Text(
                    'Compartir PDF por WhatsApp',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: sem.foundEmerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _descargarOGuardar(context),
                  icon: Icon(
                    Icons.download_rounded,
                    color: isDark ? sem.goldAccent : sem.actionPrimary,
                    size: 18,
                  ),
                  label: Text(
                    'Descargar Archivo PDF',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? sem.goldAccent : sem.actionPrimary,
                    ),
                  ),
                  style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      backgroundColor: sem.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
      child: ClipRRect(
        borderRadius: AppRadii.modalRadius,
        child: SizedBox(
          width: 900,
          height: MediaQuery.of(context).size.height * 0.94,
          child: Scaffold(
            backgroundColor: sem.canvasBg,
            appBar: AppBar(
              backgroundColor: sem.surfaceCard,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
                tooltip: 'Cerrar Visor',
              ),
              title: Row(
                children: [
                  Icon(widget.icon, size: 22, color: sem.eyebrowGold),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: sem.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              actions: [
                if (widget.visualPreviewBuilder != null)
                  IconButton(
                    icon: Icon(
                      _mostrarVistaVisual ? Icons.picture_as_pdf_rounded : Icons.visibility_rounded,
                      color: isDark ? sem.goldAccent : sem.actionPrimary,
                    ),
                    tooltip: _mostrarVistaVisual ? 'Ver Hoja PDF' : 'Ver Vista Previa Interactiva',
                    onPressed: () {
                      setState(() {
                        _mostrarVistaVisual = !_mostrarVistaVisual;
                      });
                    },
                  ),
                IconButton(
                  icon: Icon(Icons.share_rounded, color: sem.foundEmerald),
                  tooltip: 'Compartir PDF',
                  onPressed: () => _compartirNativo(context),
                ),
                IconButton(
                  icon: Icon(Icons.download_rounded, color: sem.eyebrowGold),
                  tooltip: 'Descargar / Guardar PDF',
                  onPressed: () => _descargarOGuardar(context),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: _mostrarVistaVisual && widget.visualPreviewBuilder != null
                ? widget.visualPreviewBuilder!(
                    context,
                    () => _compartirNativo(context),
                    () => _descargarOGuardar(context),
                  )
                : PdfPreview(
                    build: (format) async => await _resolveBytes(),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    allowPrinting: false,
                    allowSharing: false,
                    pdfFileName: widget.filename,
                    loadingWidget: const Center(
                      child: BrandedLoadingWidget(
                        message: 'Generando documento oficial...',
                        submessage: 'Optimizando formato de alta resolución y código QR',
                        size: 64,
                      ),
                    ),
                    onError: (ctx, error) {
                      return _buildFallbackCard(context, error);
                    },
                    scrollViewDecoration: BoxDecoration(
                      color: sem.canvasBg,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
