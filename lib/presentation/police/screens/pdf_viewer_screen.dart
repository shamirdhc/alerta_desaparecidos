import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import '../../../common/styles/styles.dart';
import '../../../domain/entities/tutorial.dart';

class PdfViewerScreen extends StatefulWidget {
  final Tutorial tutorial;

  const PdfViewerScreen({
    super.key,
    required this.tutorial,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  static const String _storageBaseUrl =
      'https://storage.googleapis.com/alerta-desaparecidos-pnp.firebasestorage.app/tutoriales_policia/';

  int _currentPage = 1;
  int _totalPages = 0;
  bool _isLoading = false;
  bool _isFetchingPdf = true;
  String? _cachedFilePath;
  Uint8List? _pdfBytes;
  String? _pdfError;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _loadTutorialPdf();
  }

  Future<Uint8List> _resolvePdfBytes() async {
    if (_pdfBytes != null) return _pdfBytes!;

    final fileName = widget.tutorial.fileName;
    if (!kIsWeb) {
      final supportDir = await getApplicationSupportDirectory();
      final cacheDir = Directory('${supportDir.path}/tutoriales_pnp');
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }
      final cachedFile = File('${cacheDir.path}/$fileName');
      if (await cachedFile.exists() && await cachedFile.length() > 1024) {
        _cachedFilePath = cachedFile.path;
        _pdfBytes = await cachedFile.readAsBytes();
        return _pdfBytes!;
      }

      final url = '$_storageBaseUrl${Uri.encodeComponent(fileName)}';
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw Exception('Servidor respondió HTTP ${response.statusCode}');
      }
      await cachedFile.writeAsBytes(response.bodyBytes, flush: true);
      _cachedFilePath = cachedFile.path;
      _pdfBytes = response.bodyBytes;
      return _pdfBytes!;
    }

    final url = '$_storageBaseUrl${Uri.encodeComponent(fileName)}';
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 45));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw Exception('Servidor respondió HTTP ${response.statusCode}');
    }
    _pdfBytes = response.bodyBytes;
    return _pdfBytes!;
  }

  Future<void> _loadTutorialPdf() async {
    if (mounted) {
      setState(() {
        _isFetchingPdf = true;
        _pdfError = null;
      });
    }
    try {
      await _resolvePdfBytes();
      if (mounted) {
        setState(() {
          _isFetchingPdf = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFetchingPdf = false;
          _pdfError = 'No se pudo descargar el manual oficial ($e). Verifica tu conexión.';
        });
      }
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Future<void> _sharePdf() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final Uint8List bytes = await _resolvePdfBytes();
      
      // Obtener directorio temporal
      final Directory tempDir = await getTemporaryDirectory();
      final String fileName = widget.tutorial.fileName;
      final File tempFile = File('${tempDir.path}/$fileName');
      
      // Escribir el archivo temporal
      await tempFile.writeAsBytes(bytes);
      
      // Compartir el archivo
      await Share.shareXFiles(
        [XFile(tempFile.path)],
        text: 'Protocolo Policial: ${widget.tutorial.title}',
        subject: 'Protocolo PNP - ${widget.tutorial.title}',
      );
      
      // Mostrar mensaje de éxito
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(FontAwesomeIcons.check, color: Colors.white, size: 16),
                SizedBox(width: AppSpacing.xs),
                Text('PDF compartido exitosamente', style: TextStyle(color: Colors.white)),
              ],
            ),
            backgroundColor: AppColors.sidebarTop,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(FontAwesomeIcons.exclamationTriangle, color: Colors.white, size: 16),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Error al compartir: ${e.toString()}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final Uint8List bytes = await _resolvePdfBytes();
      
      if (kIsWeb) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'El documento "${widget.tutorial.title}" está listo para visualización directa.',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: AppColors.successColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
            ),
          );
        }
        return;
      }

      // Obtener directorio de descargas en móvil
      Directory? downloadsDir;
      if (Platform.isAndroid) {
        downloadsDir = Directory('/storage/emulated/0/Download');
        if (!await downloadsDir.exists()) {
          downloadsDir = await getExternalStorageDirectory();
        }
      } else {
        downloadsDir = await getApplicationDocumentsDirectory();
      }
      
      if (downloadsDir != null) {
        final String fileName = widget.tutorial.fileName;
        final File downloadFile = File('${downloadsDir.path}/$fileName');
        
        // Escribir el archivo
        await downloadFile.writeAsBytes(bytes);
        
        // Mostrar mensaje de éxito
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(FontAwesomeIcons.download, color: Colors.white, size: 16),
                      SizedBox(width: AppSpacing.xs),
                      Text('PDF descargado exitosamente', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ubicación: ${downloadFile.path}',
                    style: const TextStyle(fontSize: 12, color: AppColors.sidebarItemFg),
                  ),
                ],
              ),
              backgroundColor: AppColors.sidebarTop,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(FontAwesomeIcons.exclamationTriangle, color: Colors.white, size: 16),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Error al descargar: ${e.toString()}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: sem.canvasBg,
        body: Column(
          children: [
            _buildPoliceAppBar(),
            const SizedBox(height: AppSpacing.sm),
            _buildInfoBar(),
            _buildActionButtons(),
            Expanded(
              child: _buildPdfViewer(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _sharePdf,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(FontAwesomeIcons.share, size: 15),
                  label: const Text('COMPARTIR'),
                  style: AppButtonStyles.primaryButtonStyle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _downloadPdf,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.sidebarTop),
                          ),
                        )
                      : const Icon(FontAwesomeIcons.download, size: 15),
                  label: const Text('DESCARGAR'),
                  style: AppButtonStyles.goldButtonStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPoliceAppBar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: Border(
          bottom: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: AppRadii.inputRadius,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: const Icon(
                    FontAwesomeIcons.arrowLeft,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PROTOCOLO POLICIAL',
                      style: TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.tutorial.title.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (_totalPages > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
                  decoration: BoxDecoration(
                    color: widget.tutorial.isRequired
                        ? AppColors.goldLight
                        : Colors.white.withValues(alpha: 0.14),
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: widget.tutorial.isRequired
                          ? AppColors.goldLight
                          : AppColors.goldSoftBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FontAwesomeIcons.fileLines,
                        color: widget.tutorial.isRequired ? AppColors.sidebarTop : Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$_currentPage / $_totalPages',
                        style: TextStyle(
                          color: widget.tutorial.isRequired ? AppColors.sidebarTop : Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBar() {
    final sem = context.semantic;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: widget.tutorial.isRequired ? sem.execNoteBg : sem.surfaceCard,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(
                color: widget.tutorial.isRequired ? sem.execNoteBorder : sem.borderHairline,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: widget.tutorial.isRequired
                        ? AppColors.goldLight.withValues(alpha: 0.18)
                        : sem.actionSoftBg,
                    borderRadius: AppRadii.badgeRadius,
                  ),
                  child: Icon(
                    widget.tutorial.isRequired
                        ? FontAwesomeIcons.exclamationTriangle
                        : FontAwesomeIcons.infoCircle,
                    color: widget.tutorial.isRequired ? sem.eyebrowGold : sem.actionPrimary,
                    size: 16,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.tutorial.isRequired
                            ? 'PROTOCOLO OBLIGATORIO'
                            : 'PROTOCOLO INFORMATIVO',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: sem.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.tutorial.isRequired
                            ? 'Lectura requerida para todo el personal PNP'
                            : 'Tiempo estimado: ${widget.tutorial.estimatedReadTime} minutos',
                        style: TextStyle(
                          color: sem.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPdfViewer() {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline),
        boxShadow: AppShadows.elevated(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.hero - 1),
        child: _isFetchingPdf
            ? Container(
                color: AppColors.obsidianNavy,
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
                        strokeWidth: 3,
                      ),
                      SizedBox(height: AppSpacing.lg),
                      Text(
                        'DESCARGANDO PROTOCOLO OFICIAL...',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 14.5,
                          color: AppColors.goldLight,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : _pdfError != null
                ? Container(
                    color: AppColors.obsidianNavy,
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: AppColors.goldLight,
                            size: 48,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _pdfError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.sidebarItemFg,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ElevatedButton.icon(
                            onPressed: _loadTutorialPdf,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Reintentar descarga'),
                            style: AppButtonStyles.goldButtonStyle,
                          ),
                        ],
                      ),
                    ),
                  )
                : (!kIsWeb && _cachedFilePath != null)
                    ? PdfViewer.file(
                        _cachedFilePath!,
                        params: PdfViewerParams(
                          onPageChanged: (pageNumber) {
                            setState(() {
                              _currentPage = pageNumber ?? 1;
                            });
                          },
                          onDocumentChanged: (document) {
                            if (document != null) {
                              setState(() {
                                _totalPages = document.pages.length;
                              });
                            }
                          },
                        ),
                      )
                    : PdfViewer.data(
                        _pdfBytes!,
                        sourceName: widget.tutorial.fileName,
                        params: PdfViewerParams(
                          onPageChanged: (pageNumber) {
                            setState(() {
                              _currentPage = pageNumber ?? 1;
                            });
                          },
                          onDocumentChanged: (document) {
                            if (document != null) {
                              setState(() {
                                _totalPages = document.pages.length;
                              });
                            }
                          },
                        ),
                      ),
      ),
    );
  }
}