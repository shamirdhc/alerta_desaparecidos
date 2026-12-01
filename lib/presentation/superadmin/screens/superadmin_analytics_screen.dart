import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import '../../common/widgets/branded_loading_dialog.dart';
import '../../common/widgets/pdf_viewer_modal.dart';
import '../../../common/styles/styles.dart';
import '../../../common/styles/app_pdf_fonts.dart';
import '../../../core/utils/executive_and_duplicate_helpers.dart';
import '../../common_widgets/executive_dashboard_components.dart';
import 'superadmin_sync_monitor_screen.dart';

/// Pantalla exclusiva para el SuperAdmin para visualizar KPIs de adopción,
/// estadísticas de uso por módulo, concentración geográfica e imprimir informes oficiales en PDF.
class SuperAdminAnalyticsScreen extends StatefulWidget {
  const SuperAdminAnalyticsScreen({super.key});

  @override
  State<SuperAdminAnalyticsScreen> createState() => _SuperAdminAnalyticsScreenState();
}

class _SuperAdminAnalyticsScreenState extends State<SuperAdminAnalyticsScreen> {
  bool _isLoading = true;
  int _totalInstalaciones = 0;
  int _totalSesiones = 0;
  Map<String, int> _modulosUso = {};
  Map<String, int> _regionesUso = {};
  final Map<String, int> _plataformas = {};
  final List<Map<String, dynamic>> _ultimasInstalaciones = [];

  String _filtroMes = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _filtroMes = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    _cargarMetricas();
  }

  Future<void> _cargarMetricas() async {
    setState(() => _isLoading = true);
    try {
      // 1. Obtener conteo de instalaciones totales
      final instSnap = await FirebaseFirestore.instance
          .collection('instalaciones_dispositivos')
          .orderBy('first_open', descending: true)
          .limit(50)
          .get();

      _totalInstalaciones = instSnap.docs.length;
      _ultimasInstalaciones.clear();
      _plataformas.clear();

      for (var doc in instSnap.docs) {
        final data = doc.data();
        _ultimasInstalaciones.add(data);
        final plat = data['platform']?.toString() ?? 'Otro';
        _plataformas[plat] = (_plataformas[plat] ?? 0) + 1;
      }

      // 2. Obtener métricas agregadas del mes actual
      final metricDoc = await FirebaseFirestore.instance
          .collection('metricas_resumen')
          .doc(_filtroMes)
          .get();

      if (metricDoc.exists) {
        final data = metricDoc.data() ?? {};
        _totalSesiones = (data['total_sesiones'] as num?)?.toInt() ?? 0;

        final rawModulos = data['modulos'] as Map<String, dynamic>? ?? {};
        _modulosUso = rawModulos.map((k, v) => MapEntry(k, (v as num).toInt()));

        final rawRegiones = data['regiones'] as Map<String, dynamic>? ?? {};
        _regionesUso = rawRegiones.map((k, v) => MapEntry(k, (v as num).toInt()));
      } else {
        _totalSesiones = 0;
        _modulosUso = {};
        _regionesUso = {};
      }
    } catch (e) {
      debugPrint('⚠️ [SuperAdminAnalytics] Error al cargar: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _generarReportePdf() async {
    final fontBundle = await AppPdfFonts.load();
    final pdf = pw.Document(theme: fontBundle.themeData);
    final fontTitle = fontBundle.bold;
    final fontRegular = fontBundle.regular;
    final nowFormatted = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // Cabecera Oficial
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 12),
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: PdfColors.teal800, width: 2)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ALERTA DESAPARECIDOS PERÚ',
                        style: pw.TextStyle(font: fontTitle, fontSize: 16, color: PdfColors.teal900),
                      ),
                      pw.Text(
                        'INFORME EJECUTIVO DE IMPACTO Y ADOPCIÓN TECNOLÓGICA',
                        style: pw.TextStyle(font: fontTitle, fontSize: 11, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Periodo: $_filtroMes', style: pw.TextStyle(font: fontRegular, fontSize: 10)),
                      pw.Text('Generado: $nowFormatted', style: pw.TextStyle(font: fontRegular, fontSize: 9, color: PdfColors.grey600)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // Resumen Ejecutivo
            pw.Text('1. RESUMEN EJECUTIVO', style: pw.TextStyle(font: fontTitle, fontSize: 13, color: PdfColors.teal800)),
            pw.SizedBox(height: 6),
            pw.Text(
              'El presente informe detalla las métricas de penetración, retención y nivel de servicio de la plataforma preventiva y ciudadana "Alerta Desaparecidos Perú". Todos los datos han sido recolectados de manera anónima mediante telemetría en tiempo real.',
              style: pw.TextStyle(font: fontRegular, fontSize: 10),
            ),
            pw.SizedBox(height: 12),

            // Tabla de KPIs
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.teal50),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Indicador Clave (KPI)', style: pw.TextStyle(font: fontTitle, fontSize: 10)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Valor Registrado', style: pw.TextStyle(font: fontTitle, fontSize: 10)),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Dispositivos e Instalaciones Registradas', style: pw.TextStyle(font: fontRegular, fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('$_totalInstalaciones equipos', style: pw.TextStyle(font: fontTitle, fontSize: 10))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Sesiones de Uso en el Periodo', style: pw.TextStyle(font: fontRegular, fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('$_totalSesiones aperturas', style: pw.TextStyle(font: fontTitle, fontSize: 10))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Módulo Más Solicitado', style: pw.TextStyle(font: fontRegular, fontSize: 10))),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(_modulosUso.isEmpty ? 'Central de Auxilio' : _modulosUso.entries.first.key, style: pw.TextStyle(font: fontTitle, fontSize: 10, color: PdfColors.teal700)),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Detalle de Uso por Módulos
            pw.Text('2. HERRAMIENTAS Y MÓDULOS MÁS UTILIZADOS', style: pw.TextStyle(font: fontTitle, fontSize: 13, color: PdfColors.teal800)),
            pw.SizedBox(height: 6),
            if (_modulosUso.isEmpty)
              pw.Text('No se registran eventos agregados en este periodo.', style: pw.TextStyle(font: fontRegular, fontSize: 10, color: PdfColors.grey600))
            else
              pw.Column(
                children: _modulosUso.entries.map((entry) {
                  return pw.Container(
                    margin: const pw.EdgeInsets.symmetric(vertical: 2),
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(entry.key, style: pw.TextStyle(font: fontTitle, fontSize: 10)),
                        pw.Text('${entry.value} interacciones', style: pw.TextStyle(font: fontRegular, fontSize: 10)),
                      ],
                    ),
                  );
                }).toList(),
              ),

            pw.SizedBox(height: 16),

            // Distribución de Dispositivos
            pw.Text('3. PLATAFORMAS DE ACCESO CIUDADANO', style: pw.TextStyle(font: fontTitle, fontSize: 13, color: PdfColors.teal800)),
            pw.SizedBox(height: 6),
            pw.Row(
              children: _plataformas.entries.map((entry) {
                return pw.Expanded(
                  child: pw.Container(
                    margin: const pw.EdgeInsets.only(right: 8),
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey400),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(entry.key, style: pw.TextStyle(font: fontTitle, fontSize: 11, color: PdfColors.teal900)),
                        pw.SizedBox(height: 4),
                        pw.Text('${entry.value} dispositivos', style: pw.TextStyle(font: fontRegular, fontSize: 10)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            pw.SizedBox(height: 24),
            pw.Divider(color: PdfColors.grey400),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Desarrollado de forma independiente por S2 PNP Shamir D. Huerta Ccarhuas', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey600)),
                pw.Text('Página 1 de 1', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey600)),
              ],
            ),
          ];
        },
      ),
    );

    final pdfBytes = await pdf.save();
    if (mounted) {
      await PdfViewerModal.mostrar(
        context,
        title: 'Informe de Inteligencia y Métricas - $_filtroMes',
        pdfBytes: pdfBytes,
        filename: 'Informe_Impacto_Alerta_Desaparecidos_$_filtroMes.pdf',
        icon: Icons.analytics_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.obsidianNavy,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldLight, size: 20),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text(
            'Inteligencia y Métricas SuperAdmin',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: Colors.white,
            ),
          ),
          backgroundColor: AppColors.sidebarTop,
          foregroundColor: Colors.white,
          elevation: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: AppColors.goldSoftBorder),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.bolt_rounded, color: AppColors.goldLight),
              tooltip: 'Sincronizar Casos Ahora (PNP)',
              onPressed: () {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const PnpSyncProgressDialog(),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.sync_alt_rounded, color: AppColors.sidebarItemFg),
              tooltip: 'Centro de Sincronización PNP',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.sidebarItemFg),
              tooltip: 'Actualizar Datos',
              onPressed: _cargarMetricas,
            ),
            IconButton(
              icon: const Icon(Icons.picture_as_pdf, color: AppColors.goldLight),
              tooltip: 'Exportar / Imprimir PDF',
              onPressed: _generarReportePdf,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: BrandedLoadingWidget(message: 'Cargando métricas y análisis de adopción...', size: 62))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Banner de Monitoreo de Sincronización PNP (Acceso Rápido)
                    InkWell(
                      borderRadius: AppRadii.heroRadius,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SuperAdminSyncMonitorScreen()),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          gradient: AppColors.policeHeroGradient,
                          borderRadius: AppRadii.heroRadius,
                          border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                          boxShadow: AppShadows.hero(isDark: true),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.goldLight.withValues(alpha: 0.16),
                                borderRadius: AppRadii.tileRadius,
                                border: Border.all(color: AppColors.goldSoftBorder),
                              ),
                              child: const Icon(Icons.sync_rounded, color: AppColors.goldLight, size: 28),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Flexible(
                                        child: Text(
                                          'Centro de Sincronización PNP',
                                          style: TextStyle(
                                            fontFamily: AppTheme.displayFontFamily,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.successColor.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(AppRadii.xs),
                                          border: Border.all(color: AppColors.successColor.withValues(alpha: 0.45)),
                                        ),
                                        child: const Text(
                                          'EN VIVO',
                                          style: TextStyle(
                                            color: AppColors.successColor,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Ver cada actualización: casos nuevos, ubicados, transiciones y salud del motor.',
                                    style: TextStyle(color: AppColors.sidebarItemFg, fontSize: 12),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          showDialog(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (_) => const PnpSyncProgressDialog(),
                                          );
                                        },
                                        icon: const Icon(Icons.bolt_rounded, size: 16),
                                        label: const Text(
                                          '⚡ Sincronizar Ahora',
                                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                        ),
                                        style: AppButtonStyles.goldButtonStyle.copyWith(
                                          padding: const WidgetStatePropertyAll(
                                            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          ),
                                          minimumSize: const WidgetStatePropertyAll(Size.zero),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.goldLight, size: 16),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // Banner de estado Ejecutivo SINTRAP-PNP
                  ExecutiveHeroCard(
                    eyebrow: 'INTELIGENCIA INSTITUCIONAL',
                    title: 'Centro de Adopción Tecnológica',
                    subtitle:
                        'Monitoreo anónimo de cobertura operativa e impacto ciudadano en el Perú.',
                    badgeLine: 'Periodo activo: $_filtroMes',
                    actions: [
                      ExecutiveHeroAction(
                        label: 'Exportar PDF',
                        icon: Icons.picture_as_pdf_rounded,
                        onTap: _generarReportePdf,
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // Tarjetas KPI Institucionales SINTRAP-PNP
                  LayoutBuilder(
                    builder: (context, kpiConstraints) {
                      final wide = kpiConstraints.maxWidth >= 700;
                      final card1 = SintrapKpiCard(
                        title: 'Instalaciones Totales',
                        subtitle: 'Dispositivos vinculados al sistema',
                        value: '$_totalInstalaciones',
                        icon: Icons.install_mobile_rounded,
                        color: AppColors.kpiSteelBlue,
                      );
                      final card2 = SintrapKpiCard(
                        title: 'Sesiones Activas ($_filtroMes)',
                        subtitle: 'Aperturas registradas en el mes',
                        value: '$_totalSesiones',
                        icon: Icons.touch_app_rounded,
                        color: AppColors.kpiBronzeGold,
                      );
                      if (wide) {
                        return Row(
                          children: [
                            Expanded(child: card1),
                            const SizedBox(width: 12),
                            Expanded(child: card2),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          card1,
                          const SizedBox(height: 10),
                          card2,
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 18),

                  // Donut Perú + Lectura Ejecutiva en tema oscuro consola SuperAdmin
                  Theme(
                    data: Theme.of(context).copyWith(
                      brightness: Brightness.dark,
                      extensions: const [AppSemanticTheme.dark],
                    ),
                    child: Builder(
                      builder: (darkCtx) {
                        final totalReg = _regionesUso.values
                            .fold<int>(0, (acc, v) => acc + v);
                        final topRegions = _regionesUso.entries.toList()
                          ..sort((a, b) => b.value.compareTo(a.value));
                        const palette = [
                          AppColors.kpiSteelBlue,
                          AppColors.accentColor,
                          AppColors.kpiMutedPurple,
                          AppColors.kpiTerracotta,
                          AppColors.kpiBronzeGold,
                        ];
                        final segments = topRegions
                            .take(5)
                            .toList()
                            .asMap()
                            .entries
                            .map(
                              (entry) => ExecutiveSegment(
                                label: entry.value.key,
                                count: entry.value.value,
                                color: palette[entry.key % palette.length],
                              ),
                            )
                            .toList();
                        final insight = ExecutiveSummaryHelper.generate(
                          activos: _totalInstalaciones,
                          localizados: _totalSesiones,
                          titleContext: 'Adopción ($_filtroMes)',
                          breakdown:
                              _regionesUso.isNotEmpty ? _regionesUso : _modulosUso,
                        );
                        return LayoutBuilder(
                          builder: (_, cons) {
                            final donut = PeruInteractiveDonutCard(
                              kicker: 'ADOPCIÓN TERRITORIAL',
                              total: totalReg > 0 ? totalReg : _totalInstalaciones,
                              totalCaption: totalReg > 0
                                  ? 'USUARIOS POR REGIÓN'
                                  : 'EQUIPOS VINCULADOS',
                              segments: segments.isNotEmpty
                                  ? segments
                                  : [
                                      ExecutiveSegment(
                                        label: 'Instalaciones',
                                        count: _totalInstalaciones,
                                        color: AppColors.kpiSteelBlue,
                                      ),
                                    ],
                            );
                            final reading =
                                ExecutiveReadingCallout(insight: insight);
                            if (cons.maxWidth >= 820) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 4, child: donut),
                                  const SizedBox(width: 14),
                                  Expanded(flex: 6, child: reading),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                donut,
                                const SizedBox(height: 12),
                                reading,
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Módulos Más Utilizados
                  const Text(
                    'Uso de Módulos y Herramientas',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (_modulosUso.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.sidebarTop,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(color: AppColors.sidebarBorder),
                      ),
                      child: const Center(
                        child: Text(
                          'Aún no hay interacciones registradas en este periodo. Los datos se actualizarán en tiempo real a medida que los ciudadanos utilicen las herramientas.',
                          style: TextStyle(color: AppColors.sidebarItemFg, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ..._modulosUso.entries.map((entry) => _buildModuleRow(entry.key, entry.value)),

                  const SizedBox(height: AppSpacing.xl),

                  // Regiones y Concentración Geográfica
                  const Text(
                    'Acogida por Regiones / Departamentos',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (_regionesUso.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.sidebarTop,
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(color: AppColors.sidebarBorder),
                      ),
                      child: const Text(
                        'Sin registros de geolocalización regional aún en este mes.',
                        style: TextStyle(color: AppColors.sidebarItemFg, fontSize: 12.5),
                      ),
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _regionesUso.entries.map((r) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: AppColors.sidebarTop,
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(color: AppColors.goldSoftBorder),
                          ),
                          child: Text(
                            '${r.key}: ${r.value} usuarios',
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: AppSpacing.xl),

                  // Plataformas
                  const Text(
                    'Plataformas de Acceso (Web vs Móvil)',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: _plataformas.entries.map((e) {
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(right: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.sidebarTop,
                            borderRadius: AppRadii.tileRadius,
                            border: Border.all(color: AppColors.sidebarBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.key,
                                style: const TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  color: AppColors.goldLight,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                '${e.value} equipos',
                                style: const TextStyle(color: AppColors.sidebarItemFg, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: AppSpacing.xl),

                  // Últimos Equipos Conectados (Anónimo)
                  const Text(
                    'Últimos Equipos que Instalaron el App',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _ultimasInstalaciones.take(8).length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final item = _ultimasInstalaciones[index];
                      final plat = item['platform'] ?? 'Desconocido';
                      final model = item['device_model'] ?? 'Dispositivo';
                      final depto = item['departamento'] ?? 'Perú';
                      final sessions = item['total_sessions'] ?? 1;

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.sidebarTop,
                          borderRadius: AppRadii.inputRadius,
                          border: Border.all(color: AppColors.sidebarBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              plat == 'Web' ? Icons.language : Icons.phone_android,
                              color: AppColors.goldLight,
                              size: 22,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    model,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Región: $depto • $sessions sesión(es)',
                                    style: const TextStyle(color: AppColors.sidebarMutedFg, fontSize: 11.5),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                              decoration: BoxDecoration(
                                color: AppColors.kpiSteelBlue.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(AppRadii.xs),
                                border: Border.all(color: AppColors.kpiSteelBlue.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                plat,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildModuleRow(String moduleName, int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.sidebarTop,
        borderRadius: AppRadii.inputRadius,
        border: Border.all(color: AppColors.sidebarBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            moduleName,
            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          Text(
            '$count usos',
            style: const TextStyle(
              color: AppColors.goldLight,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
