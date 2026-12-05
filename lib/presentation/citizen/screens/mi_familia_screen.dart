import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import '../../../services/mi_familia_service.dart';
import '../../../common/styles/styles.dart';
import '../../../common/assets/app_assets.dart';
import '../../../services/mi_familia_pdf_service.dart';
import '../../../services/gps_location_service.dart';
import '../../../core/services/analytics_telemetry_service.dart';
import '../widgets/mi_familia/mi_familia_guide_sheet.dart';
import '../../../common/localization/app_strings.dart';
import '../../common/widgets/branded_loading_dialog.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class MiFamiliaScreen extends StatefulWidget {
  const MiFamiliaScreen({super.key});

  @override
  State<MiFamiliaScreen> createState() => _MiFamiliaScreenState();
}

class _MiFamiliaScreenState extends State<MiFamiliaScreen> {
  final MiFamiliaService _familiaService = MiFamiliaService();
  final ImagePicker _picker = ImagePicker();
  bool _mostrarCarnetsPrueba = false;

  @override
  void initState() {
    super.initState();
    AnalyticsTelemetryService().logModuleUsage('Mi Familia');
    _familiaService.addListener(_onServiceUpdate);
  }

  @override
  void dispose() {
    _familiaService.removeListener(_onServiceUpdate);
    super.dispose();
  }

  void _onServiceUpdate() {
    if (!mounted) return;
    setState(() {});
  }

  Future<String?> _tomarOSeleccionarFoto(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 75,
      );
      if (image == null) return null;

      if (mounted) {
        BrandedLoadingOverlay.show(
          context,
          message: 'Procesando fotografía...',
          submessage: 'Optimizando resolución y calidad para el carnet',
        );
      }
      final bytes = await image.readAsBytes();
      final base64Result = base64Encode(bytes);
      return base64Result;
    } catch (e) {
      debugPrint('Error al capturar foto: $e');
      if (mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
            content: Text(
              'No se pudo cargar la foto: $e',
              style: TextStyle(color: sem.textPrimary == Colors.white ? Colors.white : Colors.white),
            ),
          ),
        );
      }
      return null;
    } finally {
      BrandedLoadingOverlay.hide();
    }
  }

  Widget _buildSheetHandle(AppSemanticTheme sem) {
    return Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: sem.borderHairline,
        borderRadius: AppRadii.pillRadius,
      ),
    );
  }

  TextStyle _modalInputTextStyle(AppSemanticTheme sem, {double fontSize = 14}) {
    return TextStyle(
      color: sem.textPrimary,
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
    );
  }

  InputDecoration _modalInputDecoration(
    AppSemanticTheme sem, {
    required String label,
    String? hint,
    IconData? prefixIcon,
    Color? prefixColor,
    String? counterText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: counterText,
      filled: true,
      fillColor: sem.inputFill,
      labelStyle: TextStyle(color: sem.textSecondary, fontSize: 13),
      hintStyle: TextStyle(color: sem.textMuted, fontSize: 13),
      border: OutlineInputBorder(
        borderRadius: AppRadii.inputRadius,
        borderSide: BorderSide(color: sem.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadii.inputRadius,
        borderSide: BorderSide(color: sem.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.inputRadius,
        borderSide: BorderSide(color: sem.inputFocusBorder, width: AppBorders.focus),
      ),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: prefixColor ?? sem.actionPrimary, size: 20)
          : null,
    );
  }

  void _mostrarOpcionesOrigenFoto(BuildContext context, Function(ImageSource) onSourceSelected) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sem = ctx.semantic;
        return Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            border: Border(top: BorderSide(color: sem.borderHairline)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSheetHandle(sem),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Seleccionar Foto del Familiar',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Es obligatorio adjuntar una foto para emitir el carnet preventivo y el afiche.',
                    style: TextStyle(fontSize: 12, color: sem.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildActionTile(
                    icon: Icons.camera_alt_rounded,
                    iconColor: AppColors.goldBrass,
                    bgColor: AppColors.goldLight.withValues(alpha: 0.14),
                    title: 'Tomar Foto con Cámara',
                    subtitle: 'Foto en vivo ahora mismo',
                    onTap: () {
                      Navigator.pop(ctx);
                      onSourceSelected(ImageSource.camera);
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _buildActionTile(
                    icon: Icons.photo_library_rounded,
                    iconColor: sem.actionPrimary,
                    bgColor: sem.actionSoftBg,
                    title: 'Elegir de Galería',
                    subtitle: 'Seleccionar una foto guardada en tu dispositivo',
                    onTap: () {
                      Navigator.pop(ctx);
                      onSourceSelected(ImageSource.gallery);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAddEditDialog({FamiliarProfile? existing}) {
    final nombreCtrl = TextEditingController(text: existing?.nombreCompleto ?? '');
    final edadCtrl = TextEditingController(text: existing != null && existing.edad > 0 ? existing.edad.toString() : '');
    final dniCtrl = TextEditingController(text: existing?.dni ?? '');
    final estaturaCtrl = TextEditingController(text: existing?.estatura ?? '');
    final senasCtrl = TextEditingController(text: existing?.senasParticulares ?? '');
    final datosMedicosCtrl = TextEditingController(text: existing?.datosMedicos ?? '');
    final ropaCtrl = TextEditingController(text: existing?.ropaDelDia ?? '');
    final telefonoCtrl = TextEditingController(text: existing?.telefonoContacto ?? '');

    final parentescos = ['Hijo/a', 'Padre / Madre', 'Abuelo/a', 'Hermano/a', 'Pareja', 'Mascota / Otro'];
    String selectedParentesco = existing?.parentesco ?? 'Hijo/a';
    if (!parentescos.contains(selectedParentesco)) selectedParentesco = 'Hijo/a';

    final tiposSangre = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'No especificado'];
    String selectedTipoSangre = existing?.tipoSangre ?? 'O+';
    if (!tiposSangre.contains(selectedTipoSangre)) selectedTipoSangre = 'O+';

    // Opciones rápidas de rasgos
    final contexturas = ['Delgada', 'Regular', 'Robusta', 'Atlética'];
    String selectedContextura = existing?.contextura ?? 'Regular';
    if (!contexturas.contains(selectedContextura)) selectedContextura = 'Regular';

    final coloresPiel = ['Clara', 'Trigueña', 'Morena', 'Oscura'];
    String selectedColorPiel = existing?.colorPiel ?? 'Trigueña';
    if (!coloresPiel.contains(selectedColorPiel)) selectedColorPiel = 'Trigueña';

    final coloresCabello = ['Negro', 'Castaño oscuro', 'Castaño claro', 'Rubio', 'Canoso'];
    String selectedColorCabello = existing?.colorCabello ?? 'Negro';
    if (!coloresCabello.contains(selectedColorCabello)) selectedColorCabello = 'Negro';

    final condiciones = [
      'Ninguna',
      'Alzheimer / Pérdida de memoria',
      'Autismo / TEA',
      'Discapacidad auditiva/motriz',
      'Alergias severas',
      'Usa lentes / Dificultad visual',
      'Requiere medicación diaria'
    ];
    String selectedCondicion = existing?.condicionEspecial ?? 'Ninguna';
    if (!condiciones.contains(selectedCondicion)) selectedCondicion = 'Ninguna';

    String selectedEstiloCarnet = existing?.estiloCarnet ?? 'auto';

    String? fotoBase64 = existing?.fotoBase64;
    Uint8List? previewFotoBytes = existing?.decodedFotoBytes;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final sem = ctx.semantic;
          final hasPhoto = fotoBase64 != null && fotoBase64!.isNotEmpty;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl,
                ),
                decoration: BoxDecoration(
                  color: sem.surfaceCard,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
                  border: Border(top: BorderSide(color: sem.borderHairline)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: _buildSheetHandle(sem)),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppColors.goldLight.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.goldSoftBorder),
                            ),
                            child: const Icon(Icons.family_restroom_rounded, color: AppColors.goldBrass, size: 22),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              existing == null ? 'Registrar Familiar Seguro' : 'Editar Ficha Familiar',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: sem.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // FOTO DESTACADA (OBLIGATORIA)
                      Center(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: () {
                                _mostrarOpcionesOrigenFoto(context, (source) async {
                                  final base64Result = await _tomarOSeleccionarFoto(source);
                                  if (base64Result != null) {
                                    Uint8List? decoded;
                                    try {
                                      decoded = base64Decode(base64Result);
                                    } catch (_) {}
                                    setModalState(() {
                                      fotoBase64 = base64Result;
                                      previewFotoBytes = decoded;
                                    });
                                  }
                                });
                              },
                              child: Stack(
                                children: [
                                  Container(
                                    width: 108,
                                    height: 108,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: hasPhoto ? sem.foundEmerald : sem.emergencyCrimson,
                                        width: 3,
                                      ),
                                      color: (hasPhoto ? sem.foundEmerald : sem.emergencyCrimson)
                                          .withValues(alpha: 0.08),
                                    ),
                                    child: ClipOval(
                                      child: (hasPhoto && previewFotoBytes != null)
                                          ? Image.memory(
                                              previewFotoBytes!,
                                              fit: BoxFit.cover,
                                              cacheWidth: 260,
                                            )
                                          : Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.add_a_photo_rounded, size: 34, color: sem.emergencyCrimson),
                                                const SizedBox(height: AppSpacing.xxs),
                                                Text(
                                                  'FOTO\nOBLIGATORIA',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: sem.emergencyCrimson,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 2,
                                    right: 2,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: hasPhoto ? sem.foundEmerald : sem.emergencyCrimson,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: sem.surfaceCard, width: 2),
                                      ),
                                      child: const Icon(Icons.camera_alt_rounded, size: 15, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                              decoration: BoxDecoration(
                                color: (hasPhoto ? sem.foundEmerald : sem.emergencyCrimson).withValues(alpha: 0.12),
                                borderRadius: AppRadii.pillRadius,
                                border: Border.all(
                                  color: (hasPhoto ? sem.foundEmerald : sem.emergencyCrimson).withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    hasPhoto ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                                    size: 14,
                                    color: hasPhoto ? sem.foundEmerald : sem.emergencyCrimson,
                                  ),
                                  const SizedBox(width: AppSpacing.xxs),
                                  Text(
                                    hasPhoto
                                        ? 'Foto lista para Carnet SOS y Afiche'
                                        : '* Foto Obligatoria (Toca para agregar)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: hasPhoto ? sem.foundEmerald : sem.emergencyCrimson,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // Nombre
                      TextField(
                        controller: nombreCtrl,
                        style: _modalInputTextStyle(sem),
                        decoration: _modalInputDecoration(
                          sem,
                          label: 'Nombre Completo / Apodo *',
                          prefixIcon: Icons.person_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Parentesco, Edad y DNI
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              value: selectedParentesco,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 13.5),
                              decoration: _modalInputDecoration(sem, label: 'Parentesco'),
                              items: parentescos
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p, style: TextStyle(color: sem.textPrimary)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedParentesco = v ?? 'Hijo/a'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: edadCtrl,
                              keyboardType: TextInputType.number,
                              style: _modalInputTextStyle(sem),
                              decoration: _modalInputDecoration(
                                sem,
                                label: 'Edad',
                                prefixIcon: Icons.cake_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: dniCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 8,
                              style: _modalInputTextStyle(sem),
                              decoration: _modalInputDecoration(
                                sem,
                                label: 'DNI (opcional)',
                                prefixIcon: Icons.badge_outlined,
                                counterText: '',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Selector de Estilo de Carnet Cadete
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle,
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(color: sem.borderHairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.badge_rounded, size: 16, color: sem.actionPrimary),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  'Diseño del Carnet Escudo SOS:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: sem.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setModalState(() => selectedEstiloCarnet = 'nino'),
                                    borderRadius: AppRadii.badgeRadius,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                      decoration: BoxDecoration(
                                        color: selectedEstiloCarnet == 'nino'
                                            ? sem.actionSoftBg
                                            : sem.surfaceCard,
                                        borderRadius: AppRadii.badgeRadius,
                                        border: Border.all(
                                          color: selectedEstiloCarnet == 'nino'
                                              ? sem.actionPrimary
                                              : sem.borderHairline,
                                          width: selectedEstiloCarnet == 'nino'
                                              ? AppBorders.focus
                                              : AppBorders.hairline,
                                        ),
                                      ),
                                      child: Text(
                                        '👦 Cadete Niño\n(Neón Cian)',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: selectedEstiloCarnet == 'nino'
                                              ? sem.actionPrimary
                                              : sem.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setModalState(() => selectedEstiloCarnet = 'nina'),
                                    borderRadius: AppRadii.badgeRadius,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                      decoration: BoxDecoration(
                                        color: selectedEstiloCarnet == 'nina'
                                            ? sem.kpiTerracotta.withValues(alpha: 0.14)
                                            : sem.surfaceCard,
                                        borderRadius: AppRadii.badgeRadius,
                                        border: Border.all(
                                          color: selectedEstiloCarnet == 'nina'
                                              ? sem.kpiTerracotta
                                              : sem.borderHairline,
                                          width: selectedEstiloCarnet == 'nina'
                                              ? AppBorders.focus
                                              : AppBorders.hairline,
                                        ),
                                      ),
                                      child: Text(
                                        '👧 Cadete Niña\n(Rose Gold)',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: selectedEstiloCarnet == 'nina'
                                              ? sem.kpiTerracotta
                                              : sem.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setModalState(() => selectedEstiloCarnet = 'auto'),
                                    borderRadius: AppRadii.badgeRadius,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                                      decoration: BoxDecoration(
                                        color: selectedEstiloCarnet == 'auto'
                                            ? AppColors.goldLight.withValues(alpha: 0.16)
                                            : sem.surfaceCard,
                                        borderRadius: AppRadii.badgeRadius,
                                        border: Border.all(
                                          color: selectedEstiloCarnet == 'auto'
                                              ? AppColors.goldBrass
                                              : sem.borderHairline,
                                          width: selectedEstiloCarnet == 'auto'
                                              ? AppBorders.focus
                                              : AppBorders.hairline,
                                        ),
                                      ),
                                      child: Text(
                                        '🤖 Detección\nAutomática',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: selectedEstiloCarnet == 'auto'
                                              ? (isDark ? AppColors.goldLight : AppColors.goldBrass)
                                              : sem.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Teléfono de contacto de emergencia
                      TextField(
                        controller: telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        style: _modalInputTextStyle(sem),
                        decoration: _modalInputDecoration(
                          sem,
                          label: 'Teléfono de Contacto Familiar *',
                          hint: 'Número directo para recibir avisos (ej: 948269740)',
                          prefixIcon: Icons.phone_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // SECCIÓN: RASGOS FÍSICOS SELECCIONABLES (Rápido y Fácil)
                      Text(
                        'Rasgos Físicos Rápidos',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),

                      // Fila 1: Contextura y Color de Piel
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedContextura,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 13),
                              decoration: _modalInputDecoration(sem, label: 'Contextura'),
                              items: contexturas
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c, style: TextStyle(color: sem.textPrimary, fontSize: 13)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedContextura = v ?? 'Regular'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedColorPiel,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 13),
                              decoration: _modalInputDecoration(sem, label: 'Color de Piel'),
                              items: coloresPiel
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p, style: TextStyle(color: sem.textPrimary, fontSize: 13)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedColorPiel = v ?? 'Trigueña'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Fila 2: Cabello y Estatura
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedColorCabello,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 13),
                              decoration: _modalInputDecoration(sem, label: 'Color de Cabello'),
                              items: coloresCabello
                                  .map(
                                    (cb) => DropdownMenuItem(
                                      value: cb,
                                      child: Text(cb, style: TextStyle(color: sem.textPrimary, fontSize: 13)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedColorCabello = v ?? 'Negro'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: TextField(
                              controller: estaturaCtrl,
                              style: _modalInputTextStyle(sem),
                              decoration: _modalInputDecoration(
                                sem,
                                label: 'Estatura',
                                hint: 'Ej: 1.25 m, 1.68 m',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Grupo Sanguíneo y Condición Especial
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: selectedTipoSangre,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 13),
                              decoration: _modalInputDecoration(
                                sem,
                                label: 'Sangre',
                                prefixIcon: Icons.bloodtype_rounded,
                                prefixColor: sem.emergencyCrimson,
                              ),
                              items: tiposSangre
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s, style: TextStyle(color: sem.textPrimary, fontSize: 13)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedTipoSangre = v ?? 'O+'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              value: selectedCondicion,
                              isExpanded: true,
                              dropdownColor: sem.surfaceCard,
                              style: _modalInputTextStyle(sem, fontSize: 12),
                              decoration: _modalInputDecoration(sem, label: 'Condición Especial'),
                              items: condiciones
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(
                                        c,
                                        style: TextStyle(color: sem.textPrimary, fontSize: 12),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setModalState(() => selectedCondicion = v ?? 'Ninguna'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Ropa del día
                      TextField(
                        controller: ropaCtrl,
                        style: _modalInputTextStyle(sem),
                        decoration: _modalInputDecoration(
                          sem,
                          label: 'Vestimenta de hoy (Ropa al salir)',
                          hint: 'Ej: Casaca azul, pantalón plomo y zapatillas blancas',
                          prefixIcon: Icons.checkroom_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Señas particulares
                      TextField(
                        controller: senasCtrl,
                        style: _modalInputTextStyle(sem),
                        decoration: _modalInputDecoration(
                          sem,
                          label: 'Señas particulares (opcional)',
                          hint: 'Lunares, cicatriz, tatuaje, brackets, usa lentes...',
                          prefixIcon: Icons.visibility_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Alergias / Medicación
                      TextField(
                        controller: datosMedicosCtrl,
                        style: _modalInputTextStyle(sem),
                        decoration: _modalInputDecoration(
                          sem,
                          label: 'Alergias o medicación obligatoria (opcional)',
                          hint: 'Alergia al polen, insulina diaria...',
                          prefixIcon: Icons.medical_services_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Botón Guardar
                      SizedBox(
                        width: double.infinity,
                        height: AppSpacing.buttonMinHeight,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final nombre = nombreCtrl.text.trim();
                            if (nombre.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.sidebarTop,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                                  content: const Text(
                                    'Por favor ingresa el nombre de tu familiar',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              );
                              return;
                            }

                            if (fotoBase64 == null || fotoBase64!.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.errorColor,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                                  content: const Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: Colors.white),
                                      SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          '⚠️ La foto es obligatoria para emitir el Carnet SOS y el Afiche de Búsqueda.',
                                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              return;
                            }

                            if (mounted) {
                              BrandedLoadingOverlay.show(
                                context,
                                message: 'Guardando ficha familiar...',
                                submessage: 'Generando Credencial SOS y Afiche',
                              );
                            }
                            try {
                              final edad = int.tryParse(edadCtrl.text.trim()) ?? 0;
                              final newProfile = FamiliarProfile(
                                id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                                nombreCompleto: nombre,
                                parentesco: selectedParentesco,
                                edad: edad,
                                dni: dniCtrl.text.trim(),
                                fotoBase64: fotoBase64,
                                fechaActualizacionFoto: fotoBase64 != existing?.fotoBase64 ? DateTime.now() : existing?.fechaActualizacionFoto,
                                estatura: estaturaCtrl.text.trim(),
                                contextura: selectedContextura,
                                colorPiel: selectedColorPiel,
                                colorCabello: selectedColorCabello,
                                senasParticulares: senasCtrl.text.trim(),
                                telefonoContacto: telefonoCtrl.text.trim(),
                                tipoSangre: selectedTipoSangre,
                                condicionEspecial: selectedCondicion,
                                datosMedicos: datosMedicosCtrl.text.trim(),
                                ropaDelDia: ropaCtrl.text.trim(),
                                estiloCarnet: selectedEstiloCarnet,
                              );
                              await _familiaService.saveFamiliar(newProfile);
                              if (ctx.mounted) Navigator.pop(ctx);

                              // Auto-generación y apertura inmediata del Carnet SOS adaptado según edad
                              if (mounted) {
                                final String estiloMsg = newProfile.edad < 12
                                    ? (newProfile.esFemenino ? 'Cadete Escudo SOS (Niña - Rose Gold)' : 'Cadete Escudo SOS (Niño - Neón Cian)')
                                    : (newProfile.edad < 18 ? 'Juvenil ("ID Moderno")' : 'Adulto ("Credencial SOS")');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppColors.sidebarTop,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                                    content: Row(
                                      children: [
                                        const Icon(Icons.badge_rounded, color: AppColors.goldLight),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Text(
                                            '¡Ficha guardada! Mostrando Carnet SOS $estiloMsg...',
                                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                          ),
                                        ),
                                      ],
                                    ),
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                                MiFamiliaPdfService.abrirCarnetPdf(context, newProfile);
                              }
                            } finally {
                              BrandedLoadingOverlay.hide();
                            }
                          },
                          icon: const Icon(Icons.save_rounded),
                          label: const Text('Guardar Ficha Preventiva'),
                          style: AppButtonStyles.goldButtonStyle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showActualizarFotoModal(FamiliarProfile familiar) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sem = ctx.semantic;
        return Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            border: Border(top: BorderSide(color: sem.borderHairline)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSheetHandle(sem),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Actualizar Foto: ${familiar.nombreCompleto}',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: sem.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Mantener una foto actual es vital para una búsqueda inmediata efectiva.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: sem.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                _buildActionTile(
                  icon: Icons.camera_alt_rounded,
                  iconColor: AppColors.goldBrass,
                  bgColor: AppColors.goldLight.withValues(alpha: 0.14),
                  title: 'Tomar Foto con la Cámara',
                  subtitle: 'Foto en vivo ahora mismo',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final base64Str = await _tomarOSeleccionarFoto(ImageSource.camera);
                    if (base64Str != null) {
                      if (mounted) {
                        BrandedLoadingOverlay.show(
                          context,
                          message: 'Guardando fotografía...',
                          submessage: 'Actualizando carnet preventivo y afiche',
                        );
                      }
                      await _familiaService.updateFoto(familiar.id, base64Str);
                      BrandedLoadingOverlay.hide();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.sidebarTop,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                            content: const Text(
                              '✅ Foto actualizada exitosamente',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildActionTile(
                  icon: Icons.photo_library_rounded,
                  iconColor: sem.foundEmerald,
                  bgColor: sem.foundEmerald.withValues(alpha: 0.12),
                  title: 'Elegir de la Galería',
                  subtitle: 'Seleccionar una foto guardada reciente',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final base64Str = await _tomarOSeleccionarFoto(ImageSource.gallery);
                    if (base64Str != null) {
                      if (mounted) {
                        BrandedLoadingOverlay.show(
                          context,
                          message: 'Guardando fotografía...',
                          submessage: 'Actualizando carnet preventivo y afiche',
                        );
                      }
                      await _familiaService.updateFoto(familiar.id, base64Str);
                      BrandedLoadingOverlay.hide();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.sidebarTop,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                            content: const Text(
                              '✅ Foto actualizada exitosamente',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showUpdateRopaDialog(FamiliarProfile familiar) {
    final ropaCtrl = TextEditingController(text: familiar.ropaDelDia);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Row(
          children: [
            const Icon(Icons.checkroom_rounded, color: AppColors.goldBrass),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Ropa de Hoy: ${familiar.nombreCompleto}',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: sem.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ropaCtrl,
              autofocus: true,
              style: _modalInputTextStyle(sem),
              decoration: _modalInputDecoration(
                sem,
                label: 'Vestimenta actual',
                hint: '¿Qué ropa lleva puesta hoy?',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  backgroundColor: sem.inputFill,
                  side: BorderSide(color: sem.borderHairline),
                  label: Text(
                    'Uniforme Escolar',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.textPrimary),
                  ),
                  onPressed: () => ropaCtrl.text = 'Uniforme escolar completo con mochila',
                ),
                ActionChip(
                  backgroundColor: sem.inputFill,
                  side: BorderSide(color: sem.borderHairline),
                  label: Text(
                    'Buzo Deportivo',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.textPrimary),
                  ),
                  onPressed: () => ropaCtrl.text = 'Buzo deportivo y zapatillas',
                ),
                ActionChip(
                  backgroundColor: sem.inputFill,
                  side: BorderSide(color: sem.borderHairline),
                  label: Text(
                    'Casaca y Jean',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.textPrimary),
                  ),
                  onPressed: () => ropaCtrl.text = 'Casaca abrigadora, pantalón jean y zapatillas',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: isDark ? sem.textSecondary : AppColors.sidebarTop,
            ),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              BrandedLoadingOverlay.show(
                context,
                message: 'Actualizando vestimenta...',
                submessage: 'Guardando datos de hoy para el reporte',
              );
              try {
                await _familiaService.updateRopaDelDia(familiar.id, ropaCtrl.text.trim());
              } finally {
                BrandedLoadingOverlay.hide();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: AppButtonStyles.goldButtonStyle,
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }

  Future<void> _dispararAlertaExtravio(FamiliarProfile f) async {
    HapticFeedback.heavyImpact();
    BrandedLoadingOverlay.show(
      context,
      message: 'Activando Alerta SOS...',
      submessage: 'Obteniendo coordenadas GPS y preparando afiche',
    );
    try {
      String ubicacion = '';
      try {
        final loc = await GpsLocationService.getCurrentLocation();
        if (loc != null) {
          ubicacion = '${loc.departamento}, ${loc.provincia} (GPS: ${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)})';
        }
      } catch (_) {}

      final texto = _familiaService.generarTextoAlertaInmediata(f, ubicacionActual: ubicacion);

      // Si tiene foto, compartir como archivo de imagen + texto
      if (f.fotoBase64 != null && f.fotoBase64!.isNotEmpty) {
        try {
          final bytes = base64Decode(f.fotoBase64!);
          final xFile = XFile.fromData(
            bytes,
            mimeType: 'image/jpeg',
            name: 'alerta_extravio_${f.nombreCompleto.replaceAll(' ', '_')}.jpg',
          );
          BrandedLoadingOverlay.hide();
          await Share.shareXFiles(
            [xFile],
            text: texto,
            subject: '🚨 ALERTA DE EXTRAVÍO: ${f.nombreCompleto}',
          );
          return;
        } catch (e) {
          debugPrint('Aviso al compartir imagen con shareXFiles: $e');
        }
      }

      // Fallback a texto
      BrandedLoadingOverlay.hide();
      await Share.share(texto, subject: '🚨 ALERTA DE EXTRAVÍO: ${f.nombreCompleto}');
    } finally {
      BrandedLoadingOverlay.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final familiares = _familiaService.familiares;

    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: CustomScrollView(
              slivers: [
                // Banner explicativo y motivador
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: sem.surfaceCard,
                        borderRadius: AppRadii.heroRadius,
                        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                        boxShadow: AppShadows.card(isDark: isDark),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.goldLight.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.goldBrass, width: 1.4),
                            ),
                            child: Image.asset(AppAssets.iconCarnetSosFamilia, fit: BoxFit.contain),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.miFamiliaTitle,
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  strings.miFamiliaSubtitle,
                                  style: TextStyle(fontSize: 12, color: sem.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Botón agregar y Guía
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            onPressed: () => _showAddEditDialog(),
                            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                            label: Text(
                              strings.addFamilyMemberAction,
                              style: const TextStyle(fontSize: 13),
                            ),
                            style: AppButtonStyles.goldButtonStyle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: () => MiFamiliaGuideModals.showProteccionFamiliarGuide(
                              context,
                              onCreateNow: _showAddEditDialog,
                            ),
                            icon: Icon(
                              Icons.help_outline_rounded,
                              color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                              size: 18,
                            ),
                            label: Text(
                              strings.isQuechua ? 'Imaynatam yanapan?' : '¿Cómo ayuda?',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.goldLight : AppColors.sidebarTop,
                                fontSize: 12,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                                width: 1.4,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                              shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Botón Ver / Ocultar Carnets de Prueba Ilustrativos
                SliverToBoxAdapter(
                  child: _buildBotonVerCarnetsPrueba(isDark),
                ),

                // Sección de Carnets de Demostración Ilustrativos (Encapsulados en Contorno Ilustrativo)
                if (_mostrarCarnetsPrueba)
                  SliverToBoxAdapter(
                    child: _buildContenedorDemostracion(isDark),
                  ),

                // Sección de Familiares Reales Registrados
                if (familiares.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.shield_rounded, size: 16, color: sem.foundEmerald),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'MIS FAMILIARES REGISTRADOS (${familiares.length})',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: sem.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xxl),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final f = familiares[index];
                          return _buildFamiliarCard(f, isDark, isDemo: false);
                        },
                        childCount: familiares.length,
                      ),
                    ),
                  ),
                ] else ...[
                  // Estado vacío cuando aún no hay familiares reales creados
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      child: AppAssets.tacticalCard(
                        texturePath: AppAssets.textureGuilloche,
                        overlayColor: sem.surfaceCard,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: AppRadii.heroRadius,
                              child: Image.asset(
                                AppAssets.mockupCarnetSos3D,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              strings.noFamilyMembersYet,
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: sem.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              strings.isQuechua
                                  ? 'Willaykunapas fotokunapas celularkillaypimi kashan. Pipas chinkaptinqa PDF aficheta ruwaspa usqhaylla Polisiyata willayta atinki.'
                                  : 'Genera carnets de bolsillo en PDF con código QR y foto HD para tus hijos o adultos mayores. Listos para actuar en la Hora Dorada.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: sem.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ElevatedButton.icon(
                              onPressed: () => _showAddEditDialog(),
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                              label: const Text('Registrar Primer Familiar'),
                              style: AppButtonStyles.primaryButtonStyle,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBotonVerCarnetsPrueba(bool isDark) {
    final demoCount = _familiaService.demoProfiles.length;
    final sem = context.semantic;
    return SintrapTexturedCard(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xxs, AppSpacing.md, AppSpacing.xs),
      tone: _mostrarCarnetsPrueba ? SintrapCardTone.executiveCream : SintrapCardTone.navyGoldLight,
      borderColor: _mostrarCarnetsPrueba ? sem.actionPrimary : null,
      borderWidth: _mostrarCarnetsPrueba ? AppBorders.focus : AppBorders.hairline,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _mostrarCarnetsPrueba = !_mostrarCarnetsPrueba;
        });
      },
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: AppColors.policeCardGradient,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldAmber, width: 1.4),
            ),
            child: Icon(
              _mostrarCarnetsPrueba ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: AppColors.goldLight,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _mostrarCarnetsPrueba
                            ? 'Ocultar Carnets de Prueba'
                            : 'Ver Carnets de Prueba / Demostración',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: sem.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.sidebarTop,
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(color: AppColors.goldSoftBorder, width: 0.7),
                      ),
                      child: Text(
                        '$demoCount EJEMPLOS',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.goldLight,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _mostrarCarnetsPrueba
                      ? 'Toca para contraer y ver sólo tus registros familiares reales.'
                      : 'Explora cómo funciona el carnet SOS con 3 casos precargados (Niño, Niña, Alzheimer).',
                  style: TextStyle(fontSize: 11, color: sem.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            _mostrarCarnetsPrueba
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: sem.actionPrimary,
            size: 24,
          ),
        ],
      ),
    );
  }

  Widget _buildContenedorDemostracion(bool isDark) {
    final demoProfiles = _familiaService.demoProfiles;
    final sem = context.semantic;

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xxs, AppSpacing.sm, AppSpacing.lg),
      child: Container(
        decoration: BoxDecoration(
          color: sem.surfaceSubtle,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: AppColors.kpiSteelBlue,
            width: AppBorders.kpiTopStripe,
          ),
          boxShadow: AppShadows.elevated(isDark: isDark),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.hero - 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Contorno / Cabecera distintiva que certifica que son perfiles ilustrativos
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                decoration: const BoxDecoration(gradient: AppColors.policeCardGradient),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.goldSoftBorder),
                      ),
                      child: const Icon(Icons.school_rounded, color: AppColors.goldLight, size: 20),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CONTORNO ILUSTRATIVO — CARNETS DE PRUEBA',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Perfiles de muestra para sustentar la emisión de Carnets SOS, Afiches y Alertas. No representan personas reales.',
                            style: TextStyle(
                              color: AppColors.sidebarItemFg,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: const Text(
                        'DEMO',
                        style: TextStyle(
                          color: AppColors.sidebarTop,
                          fontWeight: FontWeight.w900,
                          fontSize: 10,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Lista de los 3 carnets de prueba encapsulados dentro del contorno
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, AppSpacing.xxs),
                child: Column(
                  children: demoProfiles.map((f) {
                    return _buildFamiliarCard(f, isDark, isDemo: true);
                  }).toList(),
                ),
              ),

              // Pie informativo del contorno
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.sm),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: sem.surfaceCard,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: sem.borderHairline),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: sem.actionPrimary, size: 16),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Puedes interactuar libremente: abrir el Carnet SOS, descargar el Afiche PDF o simular Alerta SOS.',
                          style: TextStyle(fontSize: 11, color: sem.textPrimary, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFamiliarCard(FamiliarProfile f, bool isDark, {bool isDemo = false}) {
    final bool esDemostrativo = isDemo || f.isDemo;
    final sem = context.semantic;
    return SintrapTexturedCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      borderColor: esDemostrativo ? AppColors.kpiSteelBlue : null,
      borderWidth: esDemostrativo ? 1.4 : AppBorders.hairline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Listón / Contorno de advertencia superior bitono Azul Noche + Latón Dorado
          if (esDemostrativo)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [AppColors.sidebarMid, AppColors.sidebarTop]
                      : [AppColors.sidebarTop, AppColors.kpiSteelBlue],
                ),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.goldAmber.withValues(alpha: 0.65),
                    width: AppBorders.hairline,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.goldLight.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.goldAmber, width: 0.8),
                    ),
                    child: const Icon(Icons.school_rounded, size: 11, color: AppColors.goldLight),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const Expanded(
                    child: Text(
                      'CARNET ILUSTRATIVO DE DEMOSTRACIÓN',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        color: AppColors.goldLight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: AppColors.goldBadgeGradient,
                      borderRadius: BorderRadius.circular(AppRadii.xs),
                    ),
                    child: const Text(
                      'EJEMPLO',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.obsidianNavy,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Cabecera de tarjeta con FOTO y datos alineados horizontalmente sin apilado vertical
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // FOTO GRANDE
                  GestureDetector(
                    onTap: () => _showActualizarFotoModal(f),
                    child: Stack(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                              width: 2.2,
                            ),
                            color: AppColors.goldLight.withValues(alpha: 0.14),
                          ),
                          child: ClipOval(
                            child: f.decodedFotoBytes != null
                                ? Image.memory(
                                    f.decodedFotoBytes!,
                                    fit: BoxFit.cover,
                                    cacheWidth: 220,
                                  )
                                : Center(
                                    child: Text(
                                      f.nombreCompleto.isNotEmpty ? f.nombreCompleto[0].toUpperCase() : '?',
                                      style: const TextStyle(
                                        fontFamily: AppTheme.displayFontFamily,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.goldBrass,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.goldBrass,
                              shape: BoxShape.circle,
                              border: Border.all(color: sem.surfaceCard, width: 1.5),
                            ),
                            child: const Icon(Icons.camera_alt_rounded, size: 11, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (f.isDemo)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: sem.actionSoftBg,
                                        borderRadius: AppRadii.badgeRadius,
                                        border: Border.all(color: sem.actionPrimary, width: 0.8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.visibility_rounded, size: 10, color: sem.actionPrimary),
                                          const SizedBox(width: 4),
                                          Text(
                                            'EJEMPLO ILUSTRATIVO',
                                            style: TextStyle(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w900,
                                              color: sem.actionPrimary,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Text(
                                    f.nombreCompleto,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTheme.displayFontFamily,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: sem.textPrimary,
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 2),
                            PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              iconSize: 20,
                              color: sem.surfaceCard,
                              iconColor: sem.textSecondary,
                              onSelected: (val) async {
                                if (val == 'carnet') MiFamiliaPdfService.abrirCarnetPdf(context, f);
                                if (val == 'foto') _showActualizarFotoModal(f);
                                if (val == 'edit') _showAddEditDialog(existing: f);
                                if (val == 'delete') {
                                  BrandedLoadingOverlay.show(
                                    context,
                                    message: 'Eliminando ficha...',
                                    submessage: 'Actualizando registro familiar',
                                  );
                                  await _familiaService.deleteFamiliar(f.id);
                                  BrandedLoadingOverlay.hide();
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'carnet',
                                  child: Row(
                                    children: [
                                      Icon(Icons.badge_rounded, size: 18, color: sem.actionPrimary),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text('Carnet SOS / Fotocheck', style: TextStyle(color: sem.textPrimary)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'foto',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.camera_alt_rounded, size: 18, color: AppColors.goldBrass),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text('Actualizar Foto', style: TextStyle(color: sem.textPrimary)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_rounded, size: 18, color: sem.textSecondary),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text('Editar Ficha', style: TextStyle(color: sem.textPrimary)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_rounded, size: 18, color: sem.emergencyCrimson),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text('Eliminar', style: TextStyle(color: sem.emergencyCrimson)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${f.parentesco} • ${f.edad > 0 ? '${f.edad} años' : 'Edad no especificada'} • Sangre: ${f.tipoSangre}',
                          style: TextStyle(fontSize: 12, color: sem.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        // Rasgos rápidos en cápsulas
                        Text(
                          f.resumenRasgosFisicos,
                          style: TextStyle(fontSize: 11.5, color: sem.textPrimary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (f.condicionEspecial.isNotEmpty && f.condicionEspecial != 'Ninguna')
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              '⚠️ ${f.condicionEspecial}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: sem.warningAmber,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bloque de ropa del día (con botón rápido)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: sem.execNoteBg,
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: sem.execNoteBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.checkroom_rounded, color: AppColors.goldBrass, size: 20),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ropa de hoy (Vestimenta al salir):',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: sem.eyebrowGold,
                          ),
                        ),
                        Text(
                          f.ropaDelDia.isNotEmpty
                              ? f.ropaDelDia
                              : 'Toca para registrar qué ropa lleva puesta hoy',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: f.ropaDelDia.isEmpty ? FontStyle.italic : FontStyle.normal,
                            color: sem.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _showUpdateRopaDialog(f),
                    icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.goldBrass),
                    tooltip: 'Actualizar ropa de hoy',
                  ),
                ],
              ),
            ),

            // Datos médicos
            if (f.datosMedicos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
                child: Text(
                  '🩺 ${f.datosMedicos}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: sem.warningAmber,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            const SizedBox(height: AppSpacing.sm),

            // Acciones en 2 filas organizadas y cómodas
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
              child: Column(
                children: [
                  // Fila 1: Documentos Preventivos e Impresos
                  Row(
                    children: [
                      // Botón 1: Carnet SOS / Fotocheck
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _mostrarOpcionesCarnet(context, f),
                            borderRadius: AppRadii.inputRadius,
                            child: Container(
                              height: 42,
                              decoration: BoxDecoration(
                                color: sem.actionSoftBg,
                                border: Border.all(color: sem.actionPrimary, width: 1.4),
                                borderRadius: AppRadii.inputRadius,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.badge_rounded, size: 16, color: sem.actionPrimary),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Carnet SOS',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: sem.actionPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: sem.actionPrimary),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),

                      // Botón 2: Afiche PDF
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _mostrarOpcionesAfiche(context, f),
                            borderRadius: AppRadii.inputRadius,
                            child: Container(
                              height: 42,
                              decoration: BoxDecoration(
                                color: sem.emergencyCrimson.withValues(alpha: 0.08),
                                border: Border.all(color: sem.emergencyCrimson, width: 1.4),
                                borderRadius: AppRadii.inputRadius,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.picture_as_pdf_rounded, size: 16, color: sem.emergencyCrimson),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Afiche PDF',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: sem.emergencyCrimson,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: sem.emergencyCrimson),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.xs),

                  // Fila 2: Foto y Alerta Inmediata
                  Row(
                    children: [
                      // Botón 3: Actualizar Foto
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showActualizarFotoModal(f),
                          icon: Icon(
                            Icons.camera_alt_outlined,
                            size: 16,
                            color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                          ),
                          label: Text(
                            'Actualizar Foto',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.goldLight : AppColors.sidebarTop,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: isDark ? AppColors.goldLight : AppColors.goldBrass,
                              width: 1.4,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),

                      // Botón 4: Alerta SOS con Foto + GPS
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _dispararAlertaExtravio(f),
                          icon: const Icon(Icons.emergency_share_rounded, size: 16),
                          label: const Text(
                            'Alerta SOS',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                          style: AppButtonStyles.dangerButtonStyle.copyWith(
                            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 10)),
                            minimumSize: const WidgetStatePropertyAll(Size.zero),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Cinta informativa inferior para Carnets Demostrativos
            if (esDemostrativo)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 7),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.sidebarBottom : AppColors.actionSoftBg)
                      .withValues(alpha: 0.72),
                  border: Border(
                    top: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.touch_app_rounded, size: 14, color: sem.actionPrimary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Ejemplo interactivo: Toca "Carnet SOS" o "Afiche PDF" para ver el documento',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.goldLight : AppColors.kpiSteelBlue,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

  void _mostrarOpcionesCarnet(BuildContext context, FamiliarProfile f) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final sem = ctx.semantic;
        return Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            border: Border(top: BorderSide(color: sem.borderHairline)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: sem.borderHairline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
                // Header with Police Round Logo
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.sidebarTop,
                        border: Border.all(color: AppColors.goldLight, width: 1.5),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: Image.asset(AppAssets.iconCarnetSosFamilia, fit: BoxFit.contain),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Carnet Preventivo SOS',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: sem.textPrimary,
                            ),
                          ),
                          Text(
                            f.nombreCompleto,
                            style: TextStyle(
                              fontSize: 13,
                              color: sem.actionPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: sem.borderHairline),
                const SizedBox(height: AppSpacing.xs),

                // Option 1: Ver Carnet SOS
                _buildActionTile(
                  icon: Icons.visibility_rounded,
                  iconColor: sem.actionPrimary,
                  bgColor: sem.actionSoftBg,
                  title: 'Ver Carnet SOS',
                  subtitle: 'Visor interactivo con diseño adaptado a su edad y zoom',
                  onTap: () {
                    Navigator.pop(ctx);
                    MiFamiliaPdfService.abrirCarnetPdf(context, f);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),

                // Option 2: Compartir
                _buildActionTile(
                  icon: Icons.share_rounded,
                  iconColor: sem.foundEmerald,
                  bgColor: sem.foundEmerald.withValues(alpha: 0.1),
                  title: 'Compartir Carnet PDF',
                  subtitle: 'Enviar por WhatsApp o descargar el archivo digital',
                  onTap: () {
                    Navigator.pop(ctx);
                    MiFamiliaPdfService.compartirCarnetPdf(context, f);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),

                // Option 3: Guía práctica
                _buildActionTile(
                  icon: Icons.lightbulb_rounded,
                  iconColor: AppColors.goldBrass,
                  bgColor: AppColors.goldLight.withValues(alpha: 0.14),
                  title: '¿Cómo funciona el Carnet Adaptativo?',
                  subtitle: 'Diseños infantil, juvenil y adulto con QR de auxilio',
                  onTap: () {
                    Navigator.pop(ctx);
                    _mostrarGuiaCarnetDialog(context, f);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _mostrarOpcionesAfiche(BuildContext context, FamiliarProfile f) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final sem = ctx.semantic;
        return Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
            border: Border(top: BorderSide(color: sem.borderHairline)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: sem.borderHairline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
                // Header with Police Round Logo
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sem.emergencyCrimson,
                        border: Border.all(color: AppColors.goldLight, width: 1.2),
                      ),
                      padding: const EdgeInsets.all(2.5),
                      child: ClipOval(
                        child: Image.asset('assets/icons/icon_police.png', fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Afiche de Búsqueda Urgente',
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: sem.textPrimary,
                            ),
                          ),
                          Text(
                            f.nombreCompleto,
                            style: TextStyle(
                              fontSize: 13,
                              color: sem.emergencyCrimson,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: sem.borderHairline),
                const SizedBox(height: AppSpacing.xs),

                // Option 1: Ver Afiche
                _buildActionTile(
                  icon: Icons.visibility_rounded,
                  iconColor: sem.emergencyCrimson,
                  bgColor: sem.emergencyCrimson.withValues(alpha: 0.08),
                  title: 'Ver Afiche de Búsqueda',
                  subtitle: 'Formato A4 de alta resolución con foto y código QR',
                  onTap: () {
                    Navigator.pop(ctx);
                    MiFamiliaPdfService.abrirAfichePdf(context, f);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),

                // Option 2: Compartir
                _buildActionTile(
                  icon: Icons.share_rounded,
                  iconColor: sem.foundEmerald,
                  bgColor: sem.foundEmerald.withValues(alpha: 0.1),
                  title: 'Compartir Afiche PDF',
                  subtitle: 'Difundir en grupos de WhatsApp, redes sociales y descargar',
                  onTap: () {
                    Navigator.pop(ctx);
                    MiFamiliaPdfService.compartirAfichePdf(context, f);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.cardRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: AppRadii.cardRadius,
          border: Border.all(color: iconColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: AppRadii.inputRadius,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: sem.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: iconColor, size: 20),
          ],
        ),
      ),
    );
  }

  void _mostrarGuiaCarnetDialog(BuildContext context, FamiliarProfile f) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: sem.actionSoftBg,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.badge_rounded, color: sem.actionPrimary, size: 24),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Carnet Preventivo SOS',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: sem.textPrimary,
                    ),
                  ),
                  Text(
                    f.nombreCompleto,
                    style: TextStyle(fontSize: 12, color: sem.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Cómo funciona este carnet para proteger a tu familiar?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: sem.actionPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _buildGuiaPunto(
                icon: Icons.auto_awesome_rounded,
                color: sem.actionPrimary,
                titulo: '1. Diseño Adaptativo según la Edad',
                texto: '• Niños (0-11 años): Diseño "Pequeño Protegido", tierno y protector.\n• Adolescentes (12-17 años): Estilo "ID Juvenil Moderno" tecnológico que no da vergüenza portar.\n• Adultos/Seniors (18+ años): Formato formal con datos médicos y contactos de auxilio.',
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildGuiaPunto(
                icon: Icons.qr_code_scanner_rounded,
                color: sem.foundEmerald,
                titulo: '2. Código QR Inteligente de WhatsApp',
                texto: 'Cualquier policía, serenazgo o ciudadano que escanee el código QR abrirá WhatsApp de inmediato con un mensaje de auxilio preconfigurado dirigido a ti.',
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildGuiaPunto(
                icon: Icons.camera_alt_rounded,
                color: AppColors.goldBrass,
                titulo: '3. Foto Actualizada Obligatoria',
                texto: 'Garantiza que la credencial cuente con la foto más nítida y reciente para una identificación certera por parte de la Policía o serenazgo.',
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildGuiaPunto(
                icon: Icons.share_rounded,
                color: AppColors.kpiSteelBlue,
                titulo: '4. Visualización y Compartición Inmediata',
                texto: 'Puedes ver el carnet en pantalla con zoom de alta resolución o compartirlo por WhatsApp a otros familiares, cuidadores o profesores.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: isDark ? sem.textSecondary : AppColors.sidebarTop,
            ),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              MiFamiliaPdfService.abrirCarnetPdf(context, f);
            },
            icon: const Icon(Icons.visibility_rounded, size: 16),
            label: const Text('Ver Carnet SOS'),
            style: AppButtonStyles.primaryButtonStyle,
          ),
        ],
      ),
    );
  }

  Widget _buildGuiaPunto({
    required IconData icon,
    required Color color,
    required String titulo,
    required String texto,
  }) {
    final sem = context.semantic;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: sem.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                texto,
                style: TextStyle(fontSize: 11.5, color: sem.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

