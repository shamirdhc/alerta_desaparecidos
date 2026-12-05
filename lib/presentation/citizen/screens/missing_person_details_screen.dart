import 'package:alerta_desaparecidos/presentation/citizen/screens/full_screen_image_screen.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/comment_bubble.dart';
import '../../common_widgets/glass_container.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../domain/entities/desaparecido.dart';
import 'package:intl/intl.dart';
import '../../../helpers/share_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async'; // Importar para StreamSubscription
import 'package:url_launcher/url_launcher.dart';
import '../../../services/connectivity_service.dart';
import '../../../services/gps_location_service.dart';
import '../../../services/gemini_comment_moderator_service.dart';
import '../../../services/session_service.dart';
import '../../../services/spectator_mode_service.dart';
import '../../../services/ugc_safety_service.dart';
import '../../common_widgets/legal_disclaimer_dialog.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/styles/app_theme.dart';
import '../../../services/comisaria_matcher_service.dart';

import 'comisarias_screen.dart';
import 'agenda_policial.dart';
import '../../../common/localization/app_strings.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/app_cached_image.dart';
import '../../../common/utils/geo_maps_helper.dart';
import '../../../common/assets/app_assets.dart';

import '../widgets/case_details/case_comisaria_card.dart';
import '../widgets/case_details/case_spectator_banner.dart';
import '../widgets/case_details/dynamic_afiche_card.dart';
import '../../../core/architecture/architecture.dart';
import '../../../core/utils/app_logger.dart';
class MissingPersonDetailsScreen extends StatefulWidget {
  final Desaparecido desaparecido;
  final bool autoOpenPista;
  final bool autoOpenShare;

  const MissingPersonDetailsScreen({
    super.key,
    required this.desaparecido,
    this.autoOpenPista = false,
    this.autoOpenShare = false,
  });

  @override
  // Corregir el nombre aquí - debe coincidir con la clase de abajo
  _MissingPersonDetailsScreenState createState() =>
      _MissingPersonDetailsScreenState();
}

// La clase State debe tener el guión bajo al inicio
class _MissingPersonDetailsScreenState extends State<MissingPersonDetailsScreen>
    with TickerProviderStateMixin {
  late PageController _pageController;
  int _currentPage = 0;
  bool _isLoading = false;
  bool _isSubmittingComment =
      false; // Nueva variable para el estado de carga del comentario
  bool _hasCommentInput = false;
  final TextEditingController _commentController = TextEditingController();
  // Add a list to store comments
  List<DocumentSnapshot> _allComments = [];
  List<DocumentSnapshot> _comments = [];
  StreamSubscription? _commentsSubscription; // Variable para la suscripción
  late AnimationController _inputAnimationController;
  late ScrollController _scrollController;

  // Estado de la Comisaría a Cargo resuelta dinámicamente desde el Prontuario Nacional
  ComisariaMatchResult? _comisariaInfo;
  bool _isLoadingComisaria = true;
  bool _showDetailedInfo = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentPage);
    UgcSafetyService.instance.ensureLoaded().then((_) {
      if (mounted) _applyCommentFilters();
    });
    UgcSafetyService.instance.addListener(_onSafetyListChanged);
    _subscribeToComments();
    _scrollController = ScrollController();
    _resolverComisaria();

    if (widget.autoOpenPista) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showReportSightingModal();
        }
      });
    } else if (widget.autoOpenShare) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _shareDetails();
        }
      });
    }

    // Inicializar animación para el campo de entrada
    _inputAnimationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
  }

  Future<void> _resolverComisaria() async {
    try {
      final res = await ComisariaMatcherService.resolverComisaria(
        unidadACargo: widget.desaparecido.unidadACargo,
        departamento: widget.desaparecido.departamento,
        provincia: widget.desaparecido.provincia,
        distrito: widget.desaparecido.distrito,
        detallesAdicionales: widget.desaparecido.detallesAdicionales,
      );
      if (mounted) {
        setState(() {
          _comisariaInfo = res;
          _isLoadingComisaria = false;
        });
      }
    } catch (e) {
      debugPrint('Error resolviendo comisaría: $e');
      if (mounted) {
        setState(() => _isLoadingComisaria = false);
      }
    }
  }

  @override
  void dispose() {
    UgcSafetyService.instance.removeListener(_onSafetyListChanged);
    _pageController.dispose();
    _commentController.dispose();
    _commentsSubscription?.cancel(); // Cancelar la suscripción
    _inputAnimationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _shareDetails() async {
    // Mostrar modal simplificado con solo 2 opciones
    await _showShareOptionsModal();
  }

  Future<void> _showShareOptionsModal() async {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final sem = context.semantic;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
            minHeight: MediaQuery.of(context).size.height * 0.45,
          ),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: sem.borderHairline),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sem.borderHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sem.kpiSteelBlue.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.share_rounded,
                          size: 32,
                          color: isDark ? sem.goldAccent : sem.kpiSteelBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '¡Ayuda a difundir!',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Elige cómo quieres compartir esta información',
                        style: TextStyle(
                          fontSize: 15,
                          color: sem.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                  // Vista previa dinámica del Afiche Digital Oficial (con datos reales del caso)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: DynamicAficheCard(
                      desaparecido: widget.desaparecido,
                      locationLabel: _formatLocation(),
                      ageYears: widget.desaparecido.fechaNacimiento != null
                          ? _calcularEdad(widget.desaparecido.fechaNacimiento!)
                          : null,
                      compact: true,
                    ),
                  ),

                  // Tres botones principales
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        _buildShareButton(
                          icon: Icons.chat,
                          title: 'Compartir en WhatsApp',
                          subtitle: 'Formato optimizado para WhatsApp',
                          color: AppColors.successColor,
                          onTap: () => _shareWhatsApp(),
                        ),

                        const SizedBox(height: 15),

                        _buildShareButton(
                          icon: Icons.share,
                          title: 'Compartir en Redes Sociales',
                          subtitle:
                              'Formato optimizado para Facebook, Instagram, etc.',
                          color: AppColors.actionBlue,
                          onTap: () => _shareSocialMedia(),
                        ),

                      ],
                    ),
                  ),

                  // Footer con mensaje motivacional
                  Container(
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: sem.execNoteBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sem.execNoteBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.favorite, color: sem.emergencyCrimson, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tu ayuda puede marcar la diferencia. Cada compartir cuenta.',
                            style: TextStyle(
                              fontSize: 14,
                              color: sem.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
      },
    );
  }

  Widget _buildShareButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.semantic.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.semantic.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  // Compartir directamente a WhatsApp
  Future<void> _shareWhatsApp() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final whatsappText = _generateWhatsAppText();
      final String? imageUrl = (widget.desaparecido.imagenFichaUrl != null &&
              widget.desaparecido.imagenFichaUrl!.isNotEmpty)
          ? widget.desaparecido.imagenFichaUrl
          : (widget.desaparecido.fotoUrl != null &&
                  widget.desaparecido.fotoUrl!.isNotEmpty
              ? widget.desaparecido.fotoUrl
              : null);

      await ShareHelper.shareWhatsApp(
        context: context,
        message: whatsappText,
        imageUrl: imageUrl,
      );
    } catch (e) {
      debugPrint('Error al compartir en WhatsApp: $e');
      _showErrorMessage('Error al compartir en WhatsApp');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Compartir optimizado para redes sociales
  Future<void> _shareSocialMedia() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final socialText = _generateSocialMediaText();
      final String? imageUrl = (widget.desaparecido.imagenFichaUrl != null &&
              widget.desaparecido.imagenFichaUrl!.isNotEmpty)
          ? widget.desaparecido.imagenFichaUrl
          : (widget.desaparecido.fotoUrl != null &&
                  widget.desaparecido.fotoUrl!.isNotEmpty
              ? widget.desaparecido.fotoUrl
              : null);
      final nombreCompleto =
          '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}'.trim();

      await ShareHelper.shareCase(
        context: context,
        message: socialText,
        subject: 'Alerta de Búsqueda: Se busca a $nombreCompleto',
        imageUrl: imageUrl,
      );
    } catch (e) {
      debugPrint('Error al preparar para redes sociales: $e');
      _showErrorMessage('Error al preparar para redes sociales');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Modal interactivo y ágil: ¿Lo viste? Aportar pista confidencial a la PNP
  Future<void> _showReportSightingModal() async {
    final strings = AppStrings.of(context);
    final TextEditingController lugarController = TextEditingController();
    final TextEditingController detallesController = TextEditingController();
    final TextEditingController contactoController = TextEditingController();
    String momentoSeleccionado = 'Hoy';
    bool isLocating = false;
    bool isSubmitting = false;
    String? validationError;
    bool lugarHasError = false;
    bool detallesHasError = false;

    final opcionesMomento = [
      {'id': 'Hoy', 'label': strings.isQuechua ? 'Kunan' : 'Hoy'},
      {'id': 'Ayer', 'label': strings.isQuechua ? 'Qayna' : 'Ayer'},
      {'id': 'Esta semana', 'label': strings.isQuechua ? 'Kay simana' : 'Esta semana'},
      {'id': 'Hace días', 'label': strings.isQuechua ? 'Ñawpaq' : 'Hace días'},
    ];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.88,
                    ),
                decoration: BoxDecoration(
                  color: context.semantic.surfaceCard,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
                ),
                child: Builder(
                  builder: (sheetCtx) {
                    final sem = sheetCtx.semantic;
                    return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: sem.borderHairline,
                            borderRadius: AppRadii.pillRadius,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: sem.actionSoftBg,
                              borderRadius: AppRadii.tileRadius,
                            ),
                            child: Icon(
                              Icons.remove_red_eye_rounded,
                              color: sem.brandNavy,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.isQuechua ? 'Pakasqa Pista Quy' : 'Aportar Pista Confidencial',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  strings.isQuechua
                                      ? 'Yanapayniyki maskaypi ancha allinmi'
                                      : 'Tu aporte ayuda en la búsqueda comunitaria',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: sem.foundEmerald.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(
                            color: sem.foundEmerald.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.shield_outlined, color: sem.foundEmerald, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                strings.isQuechua
                                    ? '100% Pakasqa willakuy. Sutiykiqa manam rikukunqachu.'
                                    : 'Información 100% reservada. No se expondrá tu identidad.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sem.foundEmerald,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        strings.isQuechua ? '¿Maypitaq rikurqanki? *' : '¿Dónde lo/la viste? *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: lugarController,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: sem.textPrimary,
                        ),
                        onChanged: (val) {
                          if (lugarHasError || validationError != null) {
                            setModalState(() {
                              lugarHasError = false;
                              if (!detallesHasError) {
                                validationError = null;
                              }
                            });
                          }
                        },
                        decoration: InputDecoration(
                          hintText: strings.isQuechua
                              ? 'Kayhinata: Tren Grau sayanapi, plazapi...'
                              : 'Ej: Paradero tren Grau, parque central, etc.',
                          hintStyle: TextStyle(
                            color: sem.textMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(
                            Icons.location_on_outlined,
                            size: 20,
                            color: sem.actionPrimary,
                          ),
                          errorText: lugarHasError
                              ? (strings.isQuechua ? 'Maypi rikusqaykita churay' : 'Indica la ubicación')
                              : null,
                          suffixIcon: isLocating
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                )
                              : IconButton(
                                  icon: Icon(Icons.my_location_rounded, color: sem.actionPrimary),
                                  tooltip: 'Usar mi ubicación GPS',
                                  onPressed: () async {
                                    setModalState(() => isLocating = true);
                                    try {
                                      final loc = await GpsLocationService.getCurrentLocation();
                                      if (loc != null) {
                                        final dept = loc.departamento.isNotEmpty ? loc.departamento : '';
                                        final prov = loc.provincia.isNotEmpty ? ', ${loc.provincia}' : '';
                                        lugarController.text = '$dept$prov (GPS: ${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)})';
                                        lugarHasError = false;
                                        if (!detallesHasError) {
                                          validationError = null;
                                        }
                                      }
                                    } catch (e) {
                                      debugPrint('Error obteniendo ubicación: $e');
                                    } finally {
                                      setModalState(() => isLocating = false);
                                    }
                                  },
                                ),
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
                            borderSide: BorderSide(
                              color: sem.inputFocusBorder,
                              width: AppBorders.focus,
                            ),
                          ),
                          filled: true,
                          fillColor: sem.inputFill,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      if (lugarController.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              GeoMapsHelper.openGoogleMaps(lugarController.text.trim());
                            },
                            borderRadius: AppRadii.buttonRadius,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: sem.actionSoftBg,
                                borderRadius: AppRadii.buttonRadius,
                                border: Border.all(
                                  color: sem.actionPrimary.withValues(alpha: 0.45),
                                  width: AppBorders.hairline,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.map_rounded, size: 16, color: sem.actionPrimary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      GeoMapsHelper.getLabelForGeoref(lugarController.text.trim()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: sem.actionPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.open_in_new_rounded, size: 14, color: sem.actionPrimary),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      Text(
                        strings.isQuechua ? '¿Hayk’aqtaq rikurqanki? *' : '¿Cuándo fue el avistamiento? *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: opcionesMomento.map((item) {
                          final opcionId = item['id']!;
                          final opcionLabel = item['label']!;
                          final isSel = momentoSeleccionado == opcionId;
                          return ChoiceChip(
                            label: Text(opcionLabel),
                            selected: isSel,
                            selectedColor: sem.brandNavy,
                            backgroundColor: sem.surfaceSubtle,
                            labelStyle: TextStyle(
                              color: isSel ? Colors.white : sem.textPrimary,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12.5,
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setModalState(() => momentoSeleccionado = opcionId);
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      Text(
                        strings.isQuechua
                            ? 'Rikusqayki willakuykuna (Pacha, kaynin, ima) *'
                            : 'Detalles observados (Vestimenta, estado, etc.) *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: detallesController,
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: sem.textPrimary,
                        ),
                        onChanged: (val) {
                          if (detallesHasError || validationError != null) {
                            setModalState(() {
                              detallesHasError = false;
                              if (!lugarHasError) {
                                validationError = null;
                              }
                            });
                          }
                        },
                        decoration: InputDecoration(
                          hintText: strings.isQuechua
                              ? 'Kayhinata: Anqas casacawan, yana mochilawan, chincha ladoman purisharqa...'
                              : 'Ej: Llevaba casaca azul, mochila negra, caminaba en dirección al norte...',
                          hintStyle: TextStyle(
                            color: sem.textMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                          errorText: detallesHasError
                              ? (strings.isQuechua ? 'Rikusqayki willakuykunata qillqay' : 'Describe los detalles observados')
                              : null,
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
                            borderSide: BorderSide(
                              color: sem.inputFocusBorder,
                              width: AppBorders.focus,
                            ),
                          ),
                          filled: true,
                          fillColor: sem.inputFill,
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                      const SizedBox(height: 14),

                      Text(
                        strings.isQuechua
                            ? 'Teléfono utaq WhatsApp (Munaspaqa)'
                            : 'Teléfono o WhatsApp de contacto (Opcional)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: contactoController,
                        keyboardType: TextInputType.phone,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: sem.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: strings.isQuechua
                              ? 'Kayhinata: 999888777 (Munaspaqa, tapunasuykipaq)'
                              : 'Ej: 999888777 (Opcional, por si se requiere contactarte)',
                          hintStyle: TextStyle(
                            color: sem.textMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(
                            Icons.phone_outlined,
                            size: 20,
                            color: sem.actionPrimary,
                          ),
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
                            borderSide: BorderSide(
                              color: sem.inputFocusBorder,
                              width: AppBorders.focus,
                            ),
                          ),
                          filled: true,
                          fillColor: sem.inputFill,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (validationError != null) ...[
                        AnimatedContainer(
                          duration: AppDurations.fast,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson.withValues(alpha: isDark ? 0.20 : 0.08),
                            borderRadius: AppRadii.tileRadius,
                            border: Border.all(
                              color: sem.emergencyCrimson.withValues(alpha: 0.45),
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: sem.emergencyCrimson.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.warning_amber_rounded,
                                  color: sem.emergencyCrimson,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  validationError!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: sem.emergencyCrimson,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  setModalState(() {
                                    validationError = null;
                                    lugarHasError = false;
                                    detallesHasError = false;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(Icons.close, size: 16, color: sem.emergencyCrimson),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.send_rounded, color: Colors.white),
                          label: Text(
                            isSubmitting
                                ? (strings.isQuechua ? 'Willakuyta kachashan...' : 'Enviando información...')
                                : (strings.isQuechua ? 'Pistata utaq Willakuyta Quy' : 'Aportar Pista o Información'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          style: AppButtonStyles.primaryButtonStyle.copyWith(
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final lugar = lugarController.text.trim();
                                  final detalles = detallesController.text.trim();
                                  final contacto = contactoController.text.trim();

                                  final bool emptyLugar = lugar.isEmpty;
                                  final bool emptyDetalles = detalles.isEmpty;

                                  if (emptyLugar || emptyDetalles) {
                                    setModalState(() {
                                      lugarHasError = emptyLugar;
                                      detallesHasError = emptyDetalles;
                                      if (emptyLugar && emptyDetalles) {
                                        validationError = strings.isQuechua
                                            ? 'Ama hina kaspa, maypi rikusqaykita hinaspa willakuykunata hunt’achiy.'
                                            : 'Por favor completa el lugar y los detalles del avistamiento.';
                                      } else if (emptyLugar) {
                                        validationError = strings.isQuechua
                                            ? 'Ama hina kaspa, maypi rikusqaykita willay (ñan, referencia utaq GPS).'
                                            : 'Por favor indica dónde lo/la viste (calle, referencia o punto GPS).';
                                      } else {
                                        validationError = strings.isQuechua
                                            ? 'Ama hina kaspa, rikusqayki willakuykunata sut’inchay (pacha, niraq).'
                                            : 'Por favor describe los detalles observados (vestimenta, dirección, etc.).';
                                      }
                                    });
                                    return;
                                  }

                                  setModalState(() => isSubmitting = true);
                                  try {
                                    // Moderación de la pista con IA y filtros locales anti-revictimización
                                    final modResult = await GeminiCommentModeratorService.moderateComment('$lugar. $detalles');
                                    if (!modResult.aprobado) {
                                      setModalState(() => isSubmitting = false);
                                      if (context.mounted) {
                                        await showDialog(
                                          context: context,
                                          builder: (ctx) {
                                            final dlgSem = ctx.semantic;
                                            return AlertDialog(
                                            backgroundColor: dlgSem.surfaceCard,
                                            shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
                                            title: Row(
                                              children: [
                                                Icon(Icons.shield_outlined, color: dlgSem.emergencyCrimson, size: 24),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Pista no admitida',
                                                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: dlgSem.textPrimary),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  modResult.motivo,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    height: 1.4,
                                                    fontWeight: FontWeight.w600,
                                                    color: dlgSem.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                Container(
                                                  padding: const EdgeInsets.all(10),
                                                  decoration: BoxDecoration(
                                                    color: dlgSem.emergencyCrimson.withValues(alpha: 0.08),
                                                    borderRadius: AppRadii.badgeRadius,
                                                    border: Border.all(color: dlgSem.emergencyCrimson.withValues(alpha: 0.35)),
                                                  ),
                                                  child: Text(
                                                    'Norma Comunitaria: No se permiten especulaciones ofensivas, juicios morales ni revictimización de la persona desaparecida.',
                                                    style: TextStyle(fontSize: 12, color: dlgSem.emergencyCrimson),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.of(ctx).pop(),
                                                child: const Text(
                                                  'Entendido y corregir',
                                                  style: TextStyle(fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                            ],
                                          );
                                          },
                                        );
                                      }
                                      return;
                                    }
                                    if (!context.mounted) return;
                                    final acceptedLegal = await LegalDisclaimerDialog.checkAndShow(
                                      context,
                                      phoneNumber: contacto,
                                    );
                                    if (!acceptedLegal || !context.mounted) {
                                      setModalState(() => isSubmitting = false);
                                      return;
                                    }

                                    final user = await SessionService.ensureFirebaseAuth();
                                    final currentUid = user?.uid;
                                    if (currentUid == null || currentUid.isEmpty) {
                                      if (!context.mounted) return;
                                      setModalState(() => isSubmitting = false);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('No se pudo verificar la sesión. Intenta nuevamente.'),
                                          backgroundColor: AppColors.errorColor,
                                        ),
                                      );
                                      return;
                                    }
                                    String remitente = 'Ciudadano Colaborador';

                                    try {
                                      final userDoc = await FirebaseFirestore.instance
                                          .collection('ciudadanos')
                                          .doc(currentUid)
                                          .get();
                                      if (userDoc.exists) {
                                        final d = userDoc.data();
                                        final nom = '${d?['nombres'] ?? ''} ${d?['apellidos'] ?? ''}'.trim();
                                        if (nom.isNotEmpty) remitente = nom;
                                      }
                                    } catch (_) {}

                                    final contactoStr = contacto.isNotEmpty ? '\n• Contacto: Protegido en Bandeja PNP' : '';
                                    final pistaTexto = '📍 PISTA DE AVISTAMIENTO CIUDADANO:\n'
                                        '• Lugar: $lugar\n'
                                        '• Momento: $momentoSeleccionado\n'
                                        '• Detalles: $detalles$contactoStr';

                                    final latLng = GeoMapsHelper.extractLatLng(lugar);
                                    final mapsUrl = GeoMapsHelper.getGoogleMapsUrl(lugar);

                                    if (widget.desaparecido.id != null) {
                                      // Guardar en subcolección de comentarios del caso para el equipo PNP
                                      final docRef = await FirebaseFirestore.instance
                                          .collection('desaparecidos')
                                          .doc(widget.desaparecido.id)
                                          .collection('comments')
                                          .add({
                                        'text': pistaTexto,
                                        'tipo': 'pista_avistamiento',
                                        'lugar_visto': lugar,
                                        'momento_visto': momentoSeleccionado,
                                        'detalles': detalles,
                                        'phoneNumber': 'Reservado PNP',
                                        'userId': currentUid,
                                        'userName': '$remitente (Pista)',
                                        'timestamp': FieldValue.serverTimestamp(),
                                        'createdAt': DateTime.now().toIso8601String(),
                                        'estado_moderacion': 'pendiente',
                                        'unidad_a_cargo': widget.desaparecido.unidadACargo ?? 'Línea 114 de Ayuda',
                                        if (latLng != null) 'latitude': latLng['lat'],
                                        if (latLng != null) 'longitude': latLng['lng'],
                                        if (mapsUrl != null) 'google_maps_url': mapsUrl,
                                      });
                                      AppEventBus().fire(PistaAportadaEvent(
                                        caseId: widget.desaparecido.id!,
                                        pistaId: docRef.id,
                                        hasCoordinates: latLng != null,
                                      ));
                                    }

                                    // Guardar en colección central de pistas urgentes
                                    await FirebaseFirestore.instance.collection('pistas_urgentes').add({
                                      'desaparecidoId': widget.desaparecido.id ?? '',
                                      'nombreDesaparecido': '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}'.trim(),
                                      'notaAlerta': widget.desaparecido.id ?? '',
                                      'lugarVisto': lugar,
                                      'momentoVisto': momentoSeleccionado,
                                      'detalles': detalles,
                                      'contacto': contacto,
                                      'fechaRegistro': FieldValue.serverTimestamp(),
                                      'estado': 'pendiente',
                                      'unidadACargo': widget.desaparecido.unidadACargo ?? 'Línea 114 de Ayuda',
                                      if (latLng != null) 'latitude': latLng['lat'],
                                      if (latLng != null) 'longitude': latLng['lng'],
                                      if (mapsUrl != null) 'googleMapsUrl': mapsUrl,
                                    });

                                    if (bottomSheetContext.mounted) {
                                      Navigator.pop(bottomSheetContext);
                                    }
                                    if (mounted) {
                                      _showSuccessMessage(strings.isQuechua
                                          ? '¡Pista kachasqaña! Ancha allinmi maskaypi yanapasqayki 🤝'
                                          : '¡Pista enviada! Muchas gracias por colaborar en la búsqueda 🤝');
                                    }
                                  } catch (e) {
                                    debugPrint('Error al enviar pista: $e');
                                    if (mounted) {
                                      setModalState(() {
                                        isSubmitting = false;
                                        validationError = strings.isQuechua
                                            ? 'Manam atikunchu willakuy kachayta. Kaqmanta kallpachakuy.'
                                            : 'No se pudo enviar la pista en este momento. Inténtalo nuevamente.';
                                      });
                                    }
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  },
);
},
);
}

  // Función para calcular la edad basada en la fecha de nacimiento
  int _calcularEdad(DateTime fechaNacimiento) {
    final hoy = DateTime.now();
    int edad = hoy.year - fechaNacimiento.year;

    // Ajustar si aún no ha cumplido años este año
    if (hoy.month < fechaNacimiento.month ||
        (hoy.month == fechaNacimiento.month && hoy.day < fechaNacimiento.day)) {
      edad--;
    }

    return edad;
  }

  // Texto optimizado para WhatsApp - Máximo impacto
  String _generateWhatsAppText() {
    final edad =
        widget.desaparecido.fechaNacimiento != null
            ? ' (${_calcularEdad(widget.desaparecido.fechaNacimiento!)} años)'
            : '';
    final sexoIcon =
        widget.desaparecido.sexo?.toLowerCase() == 'masculino'
            ? '👨'
            : widget.desaparecido.sexo?.toLowerCase() == 'femenino'
            ? '👩'
            : '👤';
    final String telContactoInfo = (_comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto)
        ? '${_comisariaInfo!.nombreOficial}: ${_comisariaInfo!.telefono}'
        : 'Línea Gratuita 114 / Central 105';

    return '🚨 *URGENTE - PERSONA DESAPARECIDA* 🚨\n\n'
        '$sexoIcon *${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}*$edad\n\n'
        '📅 *Desaparecido desde:* ${widget.desaparecido.fechaDesaparicion != null ? DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaDesaparicion!) : 'Fecha no especificada'}\n'
        '📍 *Última ubicación conocida:*\n${_formatLocation()}\n\n'
        '${widget.desaparecido.detallesAdicionales != null && widget.desaparecido.detallesAdicionales!.isNotEmpty ? '📝 *Información importante:*\n${widget.desaparecido.detallesAdicionales}\n\n' : ''}'
        '📞 *¿Lo has visto? Contacta:*\n$telContactoInfo\n\n'
        '🚨 *Línea de Ayuda Desaparecidos: 114 | Emergencias: 105*\n\n'
        '🌐 *Ficha de alerta con foto y mapa interactivo:*\n${(widget.desaparecido.id ?? "").isNotEmpty ? "https://pnpalerta.web.app/caso/${widget.desaparecido.id}" : "https://pnpalerta.web.app"}\n\n'
        '🙏 *¡TU AYUDA ES VITAL!*\n'
        '💚 *Comparte este mensaje*\n'
        '👀 *Mantente alerta*\n'
        '📢 *Cada compartir cuenta*\n\n'
        '_"Una familia te necesita. Ayúdanos a traerle a casa."_';
  }

  // Texto optimizado para redes sociales - Máximo alcance
  String _generateSocialMediaText() {
    final edad =
        widget.desaparecido.fechaNacimiento != null
            ? ' (${_calcularEdad(widget.desaparecido.fechaNacimiento!)} años)'
            : '';
    final sexoIcon =
        widget.desaparecido.sexo?.toLowerCase() == 'masculino'
            ? '👨'
            : widget.desaparecido.sexo?.toLowerCase() == 'femenino'
            ? '👩'
            : '👤';
    final String telContactoInfo = (_comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto)
        ? '${_comisariaInfo!.nombreOficial}: ${_comisariaInfo!.telefono}'
        : 'Línea Gratuita 114 / Central 105';

    return '🚨 #URGENTE #PersonaDesaparecida #AyudaAEncontrar\n\n'
        '🔍 *BÚSQUEDA ACTIVA* 🔍\n\n'
        '$sexoIcon *${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}*$edad\n\n'
        '📅 Desaparecido/a desde: ${widget.desaparecido.fechaDesaparicion != null ? DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaDesaparicion!) : 'Fecha no especificada'}\n'
        '📍 Última ubicación: ${_formatLocation()}\n\n'
        '${widget.desaparecido.detallesAdicionales != null && widget.desaparecido.detallesAdicionales!.isNotEmpty ? '📝 Información clave: ${widget.desaparecido.detallesAdicionales}\n\n' : ''}'
        '📞 Información: $telContactoInfo\n'
        '🚨 Ayuda y Emergencias: 114 / 105\n\n'
        '🌐 Ficha de alerta y mapa interactivo: ${(widget.desaparecido.id ?? "").isNotEmpty ? "https://pnpalerta.web.app/caso/${widget.desaparecido.id}" : "https://pnpalerta.web.app"}\n\n'
        '🔄 *¡COMPARTE AHORA!* 🔄\n'
        '👥 *Etiqueta a tus contactos*\n'
        '📢 *Difunde en tus historias*\n'
        '💪 *Juntos podemos encontrarle*\n\n'
        '#EncontremosJuntos #PeruSolidario #FamiliasUnidas\n'
        '#CompartePorFavor #CadaCompartirCuenta #AyudaSocial\n'
        '#BusquedaActiva #SolidaridadPeruana #UnidosPorEllos';
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.surfaceWhite),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.successColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: AppColors.surfaceWhite),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Función auxiliar para formatear la ubicación
  String _formatLocation() {
    final List<String> locationParts = [];

    if (widget.desaparecido.distrito != null &&
        widget.desaparecido.distrito!.isNotEmpty) {
      locationParts.add(widget.desaparecido.distrito!);
    }
    if (widget.desaparecido.provincia != null &&
        widget.desaparecido.provincia!.isNotEmpty) {
      locationParts.add(widget.desaparecido.provincia!);
    }
    if (widget.desaparecido.departamento != null &&
        widget.desaparecido.departamento!.isNotEmpty) {
      locationParts.add(widget.desaparecido.departamento!);
    }

    return locationParts.isNotEmpty
        ? locationParts.join(', ')
        : 'Ubicación no especificada';
  }

  void _onSafetyListChanged() {
    if (mounted) {
      _applyCommentFilters();
    }
  }

  void _applyCommentFilters() {
    final visibleDocs = _allComments.where((doc) {
      final data = doc.data() as Map<String, dynamic>? ?? const {};
      return UgcSafetyService.instance.shouldDisplayComment(
        commentId: doc.id,
        authorUserId: (data['userId'] ?? '').toString(),
        moderationStatus: data['estado_moderacion']?.toString(),
      );
    }).toList();

    setState(() {
      _comments = visibleDocs;
    });
  }

  // Method to fetch comments from Firestore (now uses a stream)
  void _subscribeToComments() {
    if (widget.desaparecido.id == null) {
      AppLogger.error('MissingPersonDetailsScreen', '❌ [ERROR] ID de persona desaparecida es nulo');
      return;
    }

    final collectionPath = 'desaparecidos/${widget.desaparecido.id}/comments';
    AppLogger.debug('MissingPersonDetailsScreen', '🔍 [DEBUG] Ruta de lectura: $collectionPath');

    _commentsSubscription = FirebaseFirestore.instance
        .collection('desaparecidos')
        .doc(widget.desaparecido.id)
        .collection('comments')
        .where('estado_moderacion', isEqualTo: 'aprobado')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .listen(
      (snapshot) {
        _allComments = snapshot.docs;
        _applyCommentFilters();
      },
      onError: (error) {
        AppLogger.error('MissingPersonDetailsScreen', '❌ [ERROR] Error en stream de comentarios: $error');
      },
    );
  }

  Future<void> _confirmReportComment({
    required String commentId,
    required String authorUserId,
    required String authorUserName,
    required String commentText,
  }) async {
    final sem = context.semantic;
    const reasons = [
      'Acoso, insulto o difamación',
      'Información falsa o maliciosa',
      'Spam o estafa',
      'Contenido grave / Seguridad infantil (CSAE)',
    ];
    String selectedReason = reasons.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: sem.surfaceCard,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
          title: Row(
            children: [
              Icon(Icons.flag_rounded, color: sem.emergencyCrimson),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Reportar Comentario',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selecciona el motivo del reporte. El mensaje se ocultará de tu vista y será revisado por moderación.',
                style: TextStyle(fontSize: 12.5, color: sem.textSecondary),
              ),
              const SizedBox(height: 10),
              ...reasons.map(
                (r) => RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: r,
                  groupValue: selectedReason,
                  title: Text(r, style: const TextStyle(fontSize: 13)),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedReason = v);
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: sem.emergencyCrimson,
                foregroundColor: Colors.white,
              ),
              child: const Text('Enviar Reporte'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    await UgcSafetyService.instance.reportComment(
      caseId: widget.desaparecido.id ?? '',
      commentId: commentId,
      reportedUserId: authorUserId,
      reportedUserName: authorUserName,
      commentText: commentText,
      reason: selectedReason,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Comentario reportado y ocultado de tu pantalla.'),
          backgroundColor: sem.brandNavy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmBlockUser({
    required String authorUserId,
    required String authorUserName,
  }) async {
    final sem = context.semantic;
    final cleanName = authorUserName.trim().isNotEmpty ? authorUserName.trim() : 'este usuario';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
        title: Row(
          children: [
            Icon(Icons.block_rounded, color: sem.emergencyCrimson),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Bloquear Usuario',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          'Dejarás de ver de forma inmediata todos los comentarios publicados por $cleanName en la aplicación.',
          style: TextStyle(fontSize: 13, color: sem.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: sem.emergencyCrimson,
              foregroundColor: Colors.white,
            ),
            child: const Text('Bloquear'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await UgcSafetyService.instance.blockUser(
      authorUserId,
      targetUserName: cleanName,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Usuario bloqueado. Sus comentarios ya no son visibles.'),
          backgroundColor: sem.brandNavy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // Función para abrir el mapa interno de comisarías enfocado en la dependencia a cargo y trazar ruta
  Future<void> _openComisariaFinder() async {
    final query = _comisariaInfo?.nombreOficial ??
        CaseComisariaCard.resolveTerritorialFallback(widget.desaparecido);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ComisariasScreen(
          initialSearchQuery: query,
          initialDepartamento: _comisariaInfo?.departamento ?? widget.desaparecido.departamento,
          initialDistrito: _comisariaInfo?.distrito ?? widget.desaparecido.distrito,
        ),
      ),
    );
  }

  // Función para abrir el Directorio Nacional de Comisarías PNP
  void _openAgendaPolicial() {
    final query = _comisariaInfo?.nombreOficial ??
        CaseComisariaCard.resolveTerritorialFallback(widget.desaparecido);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AgendaPolicialScreen(
          initialSearchQuery: query,
          initialDepartamento: _comisariaInfo?.departamento ?? widget.desaparecido.departamento,
          initialProvincia: _comisariaInfo?.provincia ?? widget.desaparecido.provincia,
        ),
      ),
    );
  }



  // Función para llamar directamente a la Comisaría a cargo con su teléfono oficial (NUNCA familiares)
  Future<void> _callComisariaDirecto() async {
    // Si tenemos teléfono verificado de la comisaría
    if (_comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto) {
      final uri = Uri.parse('tel:${_comisariaInfo!.telefonoLimpio}');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        _showSuccessMessage('Llamando a ${_comisariaInfo!.nombreOficial}... 📞');
        return;
      }
    }

    // NUNCA llamar a números de familiares por seguridad (prevenir extorsión de malos elementos).
    // Se comunica de inmediato con la Línea Gratuita 114 PNP de Personas Desaparecidas.
    final uri114 = Uri.parse('tel:114');
    if (await canLaunchUrl(uri114)) {
      await launchUrl(uri114);
      _showSuccessMessage('Comunicando con Línea Gratuita 114... 📞');
      return;
    }

    // Modal informativo si no hay celular directo en el prontuario
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) {
        final sem = ctx.semantic;
        return AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
        title: Row(
          children: [
            Icon(Icons.local_police_rounded, color: sem.brandNavy),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Contacto de Auxilio',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: sem.textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _comisariaInfo?.nombreOficial ??
                  CaseComisariaCard.resolveTerritorialFallback(widget.desaparecido),
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: sem.textPrimary),
            ),
            const SizedBox(height: 6),
            if (_comisariaInfo != null && _comisariaInfo!.direccion.isNotEmpty) ...[
              Text(
                '📍 Dirección: ${_comisariaInfo!.direccion}',
                style: TextStyle(color: sem.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              _comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto
                  ? '📞 Teléfono de guardia: ${_comisariaInfo!.telefono}'
                  : 'ℹ️ Esta dependencia no cuenta con teléfono directo registrado. Te recomendamos llamar a la Línea Gratuita 114 o a la Central 105.',
              style: TextStyle(
                color: _comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto
                    ? sem.foundEmerald
                    : sem.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          if (_comisariaInfo != null && _comisariaInfo!.tieneTelefonoDirecto)
            ElevatedButton.icon(
              icon: const Icon(Icons.phone, size: 15),
              label: Text('Llamar ${_comisariaInfo!.telefono}'),
              style: ElevatedButton.styleFrom(backgroundColor: sem.foundEmerald, foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(ctx);
                launchUrl(Uri.parse('tel:${_comisariaInfo!.telefonoLimpio}'));
              },
            )
          else
            ElevatedButton.icon(
              icon: const Icon(Icons.emergency, size: 15),
              label: const Text('Llamar Línea 114'),
              style: AppButtonStyles.dangerButtonStyle,
              onPressed: () {
                Navigator.pop(ctx);
                _callPNP114();
              },
            ),
        ],
      );
      },
    );
  }

  // Función para llamar al 114 (PNP)
  Future<void> _callPNP114() async {
    try {
      const phoneNumber = '114';
      final uri = Uri.parse('tel:$phoneNumber');

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        _showSuccessMessage('Llamando al 114... 📞');
      } else {
        _showErrorMessage('No se pudo iniciar la llamada');
      }
    } catch (e) {
      AppLogger.error('MissingPersonDetailsScreen', 'Error al llamar al 114: $e');
      _showErrorMessage('Error al intentar llamar al 114');
    }
  }

  // Helper para sanitizar a solo nombres (sin apellidos) para la privacidad ciudadana
  String _sanitizeOnlyNames(String raw, [String? apellidos]) {
    String clean = raw.trim();
    if (apellidos != null && apellidos.trim().isNotEmpty) {
      clean = clean.replaceAll(RegExp(RegExp.escape(apellidos.trim()), caseSensitive: false), '').trim();
    }
    if (clean.isEmpty) return 'Ciudadano';
    final parts = clean.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'Ciudadano';

    String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + (s.length > 1 ? s.substring(1).toLowerCase() : '');

    if (parts.length == 1) {
      return cap(parts[0]);
    }

    // Detección de nombres compuestos válidos (ej: "Juan Carlos", "María José", "Ana María")
    const compoundPrefixes = {'juan', 'maria', 'maría', 'jose', 'josé', 'ana', 'luis', 'victor', 'víctor'};
    const compoundSeconds = {
      'carlos', 'jose', 'josé', 'maria', 'maría', 'luis', 'manuel', 'antonio',
      'fernando', 'david', 'eduardo', 'paula', 'sofia', 'sofía', 'elena', 'belen',
      'belén', 'inés', 'ines', 'alberto', 'miguel', 'angel', 'ángel', 'alexander',
      'guillermo', 'alonso', 'gabriel', 'pablo', 'daniel'
    };

    final firstLower = parts[0].toLowerCase();
    final secondLower = parts[1].toLowerCase();

    if (compoundPrefixes.contains(firstLower) && compoundSeconds.contains(secondLower)) {
      return '${cap(parts[0])} ${cap(parts[1])}';
    }

    // Por defecto, solo el primer nombre para asegurar 100% que no se muestre el apellido
    return cap(parts[0]);
  }

  // Method to submit a new comment to Firestore with Gemini AI Instant Moderation
  Future<void> _submitComment() async {
    if (SpectatorModeService.isSpectator) {
      SpectatorModeService.showLimitationModal(
        context,
        actionTitle: 'Enviar Pistas o Comentarios',
        description: 'Para garantizar la veracidad y seriedad de las pistas sobre personas desaparecidas, debes iniciar sesión con tu cuenta Google o llamar a la Línea Gratuita 114.',
      );
      return;
    }

    final commentText = _commentController.text.trim();
    
    if (commentText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, escribe un comentario antes de enviar'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isSubmittingComment = true;
    });

    try {
      // 1. Resolver identidad del ciudadano garantizando autenticación Firebase (anónima si aplica)
      final user = await SessionService.ensureFirebaseAuth();
      final prefs = await SharedPreferences.getInstance();

      String citizenUid = user?.uid ?? prefs.getString('citizen_uid') ?? '';
      if (citizenUid.isEmpty) {
        final phone = prefs.getString('user_phone') ?? prefs.getString('phoneNumber') ?? '';
        citizenUid = phone.isNotEmpty
            ? 'citizen_$phone'
            : 'citizen_${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('citizen_uid', citizenUid);
      }

      // 2. Verificar conectividad (en móvil)
      if (!kIsWeb && !await ConnectivityService.hasInternetConnection()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sin conexión a internet. Verifica tu conexión.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // 3. Obtener datos del ciudadano con fallback local inmediato
      Map<String, dynamic>? userData;
      if (user != null) {
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(user.uid)
              .get()
              .timeout(const Duration(seconds: 4));
          if (userDoc.exists) {
            userData = userDoc.data();
          }
        } catch (_) {}
      }

      if (userData == null) {
        final localNombres = prefs.getString('user_nombres') ?? prefs.getString('user_name') ?? 'Ciudadano';
        final localPhone = prefs.getString('user_phone') ?? prefs.getString('phoneNumber') ?? '';
        userData = {
          'nombres': localNombres,
          'apellidos': prefs.getString('user_apellidos') ?? '',
          'telefono': localPhone,
          'celular': localPhone,
        };
        // Auto-crear en background silencioso si hay usuario Firebase autenticado
        if (user != null) {
          try {
            FirebaseFirestore.instance.collection('ciudadanos').doc(user.uid).set(userData, SetOptions(merge: true));
          } catch (_) {}
        }
      }
      String phoneNumber = 'Sin número';
      if (userData['telefono'] != null && userData['telefono'].toString().trim().isNotEmpty) {
        phoneNumber = userData['telefono'].toString().trim();
      } else if (userData['celular'] != null && userData['celular'].toString().trim().isNotEmpty) {
        phoneNumber = userData['celular'].toString().trim();
      }
      
      // SOLAMENTE NOMBRES - NUNCA APELLIDOS (privacidad estricta)
      final rawNombres = userData['nombres'] as String? ?? '';
      final rawApellidos = userData['apellidos'] as String? ?? '';
      final soloNombres = _sanitizeOnlyNames(rawNombres, rawApellidos);
      
      // Verificar si el usuario está vetado
      if (userData['vetado'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No tienes permisos para comentar'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // 4. 🤖 MODERACIÓN INSTANTÁNEA CON GEMINI IA
      final moderation = await GeminiCommentModeratorService.moderateComment(commentText);

      if (!moderation.aprobado) {
        if (mounted) {
          await showDialog(
            context: context,
            builder: (ctx) {
              final dlgSem = ctx.semantic;
              return AlertDialog(
              backgroundColor: dlgSem.surfaceCard,
              shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
              title: Row(
                children: [
                  Icon(Icons.shield_outlined, color: dlgSem.emergencyCrimson, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Comentario no admitido',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: dlgSem.textPrimary),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    moderation.motivo,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: dlgSem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: dlgSem.emergencyCrimson.withValues(alpha: 0.08),
                      borderRadius: AppRadii.badgeRadius,
                      border: Border.all(color: dlgSem.emergencyCrimson.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      'Norma Comunitaria: No se permiten insultos, revictimización, especulaciones ofensivas ni juicios morales hacia la persona desaparecida o sus familiares.',
                      style: TextStyle(fontSize: 12, color: dlgSem.emergencyCrimson),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text(
                    'Entendido y corregir',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
            },
          );
        }
        return;
      }

      // 5. Verificación de advertencia legal única (Art. 368 Código Penal)
      if (!mounted) return;
      final acceptedLegal = await LegalDisclaimerDialog.checkAndShow(
        context,
        phoneNumber: phoneNumber,
      );
      if (!acceptedLegal || !mounted) {
        return;
      }

      if (user == null) {
        if (mounted) {
          _showErrorMessage('No se pudo autenticar la sesión para publicar el comentario.');
        }
        return;
      }

      // 6. Guardar comentario aprobado instantáneamente por IA (nunca exponer teléfono en doc público)
      final commentData = {
        'text': commentText,
        'timestamp': FieldValue.serverTimestamp(),
        'userId': user.uid,
        'phoneNumber': 'Protegido PNP',
        'userName': soloNombres, // SÓLO NOMBRES (sin apellidos)
        'nombres': soloNombres,  // SÓLO NOMBRES (sin apellidos)
        'createdAt': DateTime.now().toIso8601String(),
        'estado_moderacion': 'aprobado', // Validado en ese instante por Gemini IA
        'moderado_por': 'gemini_ia',
        'unidad_a_cargo': widget.desaparecido.unidadACargo ?? 'Línea 114 de Ayuda',
      };

      final commentRef = await FirebaseFirestore.instance
          .collection('desaparecidos')
          .doc(widget.desaparecido.id)
          .collection('comments')
          .add(commentData)
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw Exception('Timeout al guardar comentario'),
          );

      if (widget.desaparecido.id != null) {
        AppEventBus().fire(PistaAportadaEvent(
          caseId: widget.desaparecido.id!,
          pistaId: commentRef.id,
        ));
      }

      _commentController.clear();
      _hasCommentInput = false;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: AppColors.goldLight, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Comentario verificado por IA y publicado.'),
                ),
              ],
            ),
            backgroundColor: context.semantic.brandNavy,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
          ),
        );

        // Desplazamiento automático al inicio de los comentarios (los más actuales primero)
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && _scrollController.hasClients) {
            _scrollController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        String errorMessage = 'Error al enviar comentario';
        switch (e.code) {
          case 'permission-denied':
            errorMessage = 'No tienes permisos para comentar en este caso';
            break;
          case 'unavailable':
            errorMessage = 'Servicio no disponible. Inténtalo más tarde';
            break;
          case 'deadline-exceeded':
            errorMessage = 'La operación tardó demasiado. Inténtalo de nuevo';
            break;
          default:
            errorMessage = 'Error: ${e.message}';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error inesperado: ${e.toString()}'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingComment = false;
        });
      }
    }
  }

  Widget _buildImageErrorCard({
    required bool isNotaAlerta,
    required bool isDark,
    required Color primaryColor,
  }) {
    final nombre = widget.desaparecido.nombres.trim();
    final inicial = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'P';
    final apellidos = widget.desaparecido.apellidos.trim();

    return Container(
      height: double.infinity,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isNotaAlerta
                      ? AppColors.errorColor.withValues(alpha: 0.2)
                      : primaryColor.withValues(alpha: 0.2),
                  border: Border.all(
                    color: isNotaAlerta
                        ? AppColors.errorColor.withValues(alpha: 0.65)
                        : AppColors.goldSoftBorder,
                    width: 2.5,
                  ),
                ),
                child: Center(
                  child: isNotaAlerta
                      ? const Icon(
                          Icons.article_rounded,
                          size: 34,
                          color: AppColors.goldLight,
                        )
                      : Text(
                          inicial,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isNotaAlerta ? 'AFICHE DE ALERTA' : '$nombre $apellidos',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(
                    color: AppColors.goldSoftBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_rounded,
                      size: 14,
                      color: isNotaAlerta ? AppColors.errorColor : AppColors.accentColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isNotaAlerta
                          ? 'Ficha oficial en proceso de digitalización'
                          : 'Fotografía registrada en la alerta',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Ficha Nacional de Búsqueda',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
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
    final strings = AppStrings.of(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isFound = (widget.desaparecido.estado ?? '').trim().toLowerCase() == 'encontrado';
    final MaterialColor primaryColor = isFound ? Colors.green : Colors.blue;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: context.semantic.canvasBg,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: 'Volver',
          ),
        title: Text(
          isFound
              ? (strings.isQuechua ? 'Tarisqa Runa' : 'Persona Encontrada')
              : (strings.isQuechua ? 'Chinkasqa Runa' : 'Alerta de Búsqueda'),
          style: const TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: isFound
                ? const LinearGradient(
                    colors: [AppColors.sidebarTop, AppColors.successColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : AppColors.policeHeroGradient,
          ),
        ),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.share_rounded, color: Colors.white, size: 18),
              ),
              onPressed: _shareDetails,
              tooltip: strings.share,
            )
          else
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          // 📜 Contenido Principal Compacto
          Positioned.fill(
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 210),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. HERO FOTOGRÁFICO COMPACTO Y NÍTIDO
                      _buildCompactPhotoHero(isFound, primaryColor, isDark),
                      const SizedBox(height: 12),

                      // 2. RESUMEN DE IDENTIDAD Y SEÑAS CLAVE
                      _buildCompactIdentityCard(isFound, primaryColor, strings),
                      const SizedBox(height: 12),

                      // 2.5 BANNER DIFUSIÓN: AFICHE DIGITAL OFICIAL 3D
                      _buildAficheDigitalBanner(isDark),
                      const SizedBox(height: 12),

                      // 3. BARRA DE ACCIÓN RÁPIDA (APORTAR PISTA ANÓNIMA)
                      _buildCompactActionStrip(strings),
                      const SizedBox(height: 14),

                      // 4. FEED DE PISTAS Y COMENTARIOS COMUNITARIOS
                      _buildCompactCommentsSection(strings),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 💬 CAJA DE COMENTARIOS FLOTANTE EN LA PARTE INFERIOR
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildCompactBottomCommentBar(context, isDark),
          ),
        ],
      ),
    ),
  );
}

  // ========================================================
  // 1. HERO FOTOGRÁFICO INTELIGENTE (ROSTRO HD + AFICHE OFICIAL PNP)
  // ========================================================
  Widget _buildCompactPhotoHero(
    bool isFound,
    MaterialColor primaryColor,
    bool isDark,
  ) {
    final bool hasFoto = widget.desaparecido.fotoUrl != null &&
        widget.desaparecido.fotoUrl!.trim().isNotEmpty;
    final String? fichaRaw = widget.desaparecido.imagenFichaUrl?.trim();
    final bool isNotaAlertaReal = fichaRaw != null &&
        fichaRaw.isNotEmpty &&
        fichaRaw != widget.desaparecido.fotoUrl?.trim() &&
        !fichaRaw.contains('/archivos/sistema_denuncias/imagenes/') &&
        !fichaRaw.contains('/archivos/fotos_desaparecidos/');
    final bool hasFicha = isNotaAlertaReal;
    final String? hdPortraitFallback = (!hasFicha &&
            fichaRaw != null &&
            fichaRaw.contains('/archivos/sistema_denuncias/imagenes/'))
        ? fichaRaw
        : null;

    if (!hasFoto && !hasFicha) {
      return Container(
        height: 330,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: _buildDynamicAficheSlide(isFound, isDark, primaryColor),
      );
    }

    // Configuración dinámica e inteligente de pestañas (NUNCA mostrar "Sin Foto")
    final String tab0Label = hasFoto
        ? 'Fotografía'
        : (hasFicha ? 'Ficha de Referencia' : 'Información de Búsqueda');
    final IconData tab0Icon = hasFoto
        ? Icons.face_rounded
        : (hasFicha ? Icons.assignment_turned_in_rounded : Icons.info_outline_rounded);

    final String tab1Label = hasFoto
        ? (hasFicha
            ? (widget.desaparecido.isAlertaAmber ? 'Afiche AMBER' : 'Ficha Pública')
            : 'Afiche Digital QR')
        : 'Afiche Digital QR';
    final IconData tab1Icon = (hasFoto && hasFicha)
        ? (widget.desaparecido.isAlertaAmber ? Icons.campaign_rounded : Icons.assignment_rounded)
        : Icons.qr_code_2_rounded;

    final bool showingZoomableMedia =
        (_currentPage == 0 && (hasFoto || hasFicha)) || (_currentPage == 1 && hasFicha);

    final sem = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: sem.surfaceSubtle,
            borderRadius: AppRadii.tileRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildImagePillTab(
                  index: 0,
                  icon: tab0Icon,
                  label: tab0Label,
                  isSelected: _currentPage == 0,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _buildImagePillTab(
                  index: 1,
                  icon: tab1Icon,
                  label: tab1Label,
                  isSelected: _currentPage == 1,
                  isDark: isDark,
                ),
              ),
            ],
          ),
        ),

        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openCurrentSlideFullScreen,
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity != null) {
              if (details.primaryVelocity! < -200 && _currentPage == 0) {
                setState(() => _currentPage = 1);
              } else if (details.primaryVelocity! > 200 && _currentPage == 1) {
                setState(() => _currentPage = 0);
              }
            }
          },
          child: Container(
            height: 330,
            decoration: BoxDecoration(
              color: _currentPage == 1 && hasFicha ? Colors.white : AppColors.sidebarTop,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(
                color: sem.borderHairline,
                width: AppBorders.hairline,
              ),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: ClipRRect(
              borderRadius: AppRadii.heroRadius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Slide Activo Dinámico (Jamás muestra mockups con datos ajenos)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: KeyedSubtree(
                      key: ValueKey<int>(_currentPage),
                      child: _currentPage == 0
                          ? (hasFoto
                              ? _buildPhotoHeroSlide(
                                  widget.desaparecido.fotoUrl!,
                                  isDark,
                                  primaryColor,
                                  fallbackUrl: hdPortraitFallback,
                                )
                              : (hasFicha
                                  ? _buildFichaHeroSlide(widget.desaparecido.imagenFichaUrl!, isDark, primaryColor)
                                  : _buildDynamicAficheSlide(isFound, isDark, primaryColor)))
                          : ((hasFoto && hasFicha)
                              ? _buildFichaHeroSlide(widget.desaparecido.imagenFichaUrl!, isDark, primaryColor)
                              : _buildDynamicAficheSlide(isFound, isDark, primaryColor)),
                    ),
                  ),

                  if (showingZoomableMedia)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24, width: 0.8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fullscreen_rounded, color: Colors.white, size: 14),
                            SizedBox(width: 3),
                            Text(
                              'Toca para agrandar',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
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
        ),
      ],
    );
  }

  void _openCurrentSlideFullScreen() {
    final bool hasFoto = widget.desaparecido.fotoUrl != null &&
        widget.desaparecido.fotoUrl!.trim().isNotEmpty;
    final String? fichaRaw = widget.desaparecido.imagenFichaUrl?.trim();
    final bool hasFicha = fichaRaw != null &&
        fichaRaw.isNotEmpty &&
        fichaRaw != widget.desaparecido.fotoUrl?.trim() &&
        !fichaRaw.contains('/archivos/sistema_denuncias/imagenes/') &&
        !fichaRaw.contains('/archivos/fotos_desaparecidos/');

    // Si no tiene foto de rostro pero sí tiene ficha policial, el slide 0 es la ficha
    if (!hasFoto && hasFicha) {
      if (_currentPage == 0) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FullScreenImageScreen(
              imageUrl: widget.desaparecido.imagenFichaUrl!,
            ),
          ),
        );
      } else {
        _shareDetails();
      }
      return;
    }

    if (_currentPage == 1 && !hasFicha) {
      _shareDetails();
      return;
    }

    String? targetImg;
    String? fallbackImg;

    if (_currentPage == 0) {
      targetImg = widget.desaparecido.fotoUrl;
      fallbackImg = (fichaRaw != null && fichaRaw.isNotEmpty) ? fichaRaw : null;
    } else {
      targetImg = widget.desaparecido.imagenFichaUrl;
      fallbackImg = widget.desaparecido.fotoUrl;
    }

    if (targetImg != null && targetImg.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FullScreenImageScreen(
            imageUrl: targetImg!,
            fallbackImageUrl: fallbackImg,
          ),
        ),
      );
    }
  }

  /// Slide dinámico personalizado con los datos REALES de esta persona desaparecida
  /// (reemplaza por completo el antiguo mockup estático con nombres ajenos).
  Widget _buildDynamicAficheSlide(
    bool isFound,
    bool isDark,
    MaterialColor primaryColor,
  ) {
    return DynamicAficheCard(
      desaparecido: widget.desaparecido,
      locationLabel: _formatLocation(),
      ageYears: widget.desaparecido.fechaNacimiento != null
          ? _calcularEdad(widget.desaparecido.fechaNacimiento!)
          : null,
      onTap: _shareDetails,
    );
  }

  /// Tarjeta / Banner institucional para difusión rápida con enlace y QR real
  Widget _buildAficheDigitalBanner(bool isDark) {
    final fullName = '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}'.trim().toUpperCase();
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _shareDetails,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.accentColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.buttonRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const Icon(Icons.qr_code_2_rounded, color: AppColors.accentColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIFUSIÓN SOLIDARIA CON ENLACE Y QR',
                      style: TextStyle(
                        color: AppColors.accentColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Compartir alerta ciudadana de $fullName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.accentColor,
                  borderRadius: AppRadii.buttonRadius,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Compartir',
                      style: TextStyle(
                        color: AppColors.obsidianNavy,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward_ios_rounded, color: AppColors.obsidianNavy, size: 10),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoHeroSlide(
    String photoUrl,
    bool isDark,
    MaterialColor primaryColor, {
    String? fallbackUrl,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openCurrentSlideFullScreen,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: AppColors.sidebarTop,
        child: AppCachedImage(
          imageUrl: photoUrl,
          fallbackImageUrl: fallbackUrl,
          fit: BoxFit.cover,
          memCacheWidth: 1000,
          memCacheHeight: 1200,
          errorWidget: _buildImageErrorCard(
            isNotaAlerta: false,
            isDark: isDark,
            primaryColor: primaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildFichaHeroSlide(String fichaUrl, bool isDark, MaterialColor primaryColor) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openCurrentSlideFullScreen,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.white,
        child: AppCachedImage(
          imageUrl: fichaUrl,
          fit: BoxFit.contain,
          memCacheWidth: 1200,
          memCacheHeight: 1800,
          errorWidget: _buildImageErrorCard(
            isNotaAlerta: true,
            isDark: isDark,
            primaryColor: primaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildImagePillTab({
    required int index,
    required IconData icon,
    required String label,
    required bool isSelected,
    required bool isDark,
  }) {
    final sem = context.semantic;
    return InkWell(
      onTap: () {
        setState(() {
          _currentPage = index;
        });
      },
      borderRadius: AppRadii.buttonRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? sem.brandNavy : Colors.transparent,
          borderRadius: AppRadii.buttonRadius,
          border: isSelected
              ? Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppColors.goldLight : sem.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : sem.textSecondary,
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // 2. RESUMEN COMPACTO DE IDENTIDAD Y SEÑAS
  // ========================================================
  Widget _buildCompactIdentityCard(
    bool isFound,
    MaterialColor primaryColor,
    AppStrings strings,
  ) {
    final sem = context.semantic;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String nombreCompleto =
        '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}'.trim();
    final String ubicacion = [
      if (widget.desaparecido.distrito != null && widget.desaparecido.distrito!.trim().isNotEmpty)
        widget.desaparecido.distrito!.trim(),
      if (widget.desaparecido.provincia != null && widget.desaparecido.provincia!.trim().isNotEmpty)
        widget.desaparecido.provincia!.trim(),
    ].join(', ');

    final String fechaStr = widget.desaparecido.fechaDesaparicion != null
        ? DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaDesaparicion!)
        : '';

    final String senas = widget.desaparecido.detallesAdicionales?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  color: isFound ? sem.foundEmerald : sem.emergencyCrimson,
                  borderRadius: AppRadii.pillRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isFound ? Icons.check_circle : Icons.warning_rounded, color: Colors.white, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      isFound ? 'ENCONTRADO' : 'DESAPARECIDO',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.desaparecido.fechaDesaparicion != null &&
                  DateTime.now().difference(widget.desaparecido.fechaDesaparicion!).inHours >= 0 &&
                  DateTime.now().difference(widget.desaparecido.fechaDesaparicion!).inHours < 72 &&
                  !isFound)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: AppColors.accentColor,
                    borderRadius: AppRadii.pillRadius,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer_rounded, color: AppColors.obsidianNavy, size: 12),
                      SizedBox(width: 3),
                      Text(
                        '< 72H CRÍTICO',
                        style: TextStyle(
                          color: AppColors.obsidianNavy,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              if (widget.desaparecido.isAlertaAmber)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                  decoration: BoxDecoration(
                    gradient: AppColors.loginGoldButtonGradient,
                    borderRadius: AppRadii.pillRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(AppAssets.badgeAmberAlert, width: 13, height: 13),
                      const SizedBox(width: 4),
                      const Text(
                        'ALERTA AMBER (D.L. 1428)',
                        style: TextStyle(
                          color: AppColors.obsidianNavy,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: sem.brandNavy,
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(color: AppColors.goldSoftBorder, width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(AppAssets.badgeVerificadoOficial, width: 12, height: 12),
                      const SizedBox(width: 4),
                      Text(
                        widget.desaparecido.isMenor ? 'ALERTA DE MENOR' : 'FICHA DE BÚSQUEDA',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (widget.desaparecido.isAlertaAmber) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sem.execNoteBg,
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: sem.emergencyCrimson.withValues(alpha: 0.45), width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(AppAssets.badgeAmberAlert, width: 22, height: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'DIFUSIÓN MASIVA DE EMERGENCIA (D.L. N° 1428)',
                          style: TextStyle(
                            color: sem.emergencyCrimson,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Alerta solidaria de máxima prioridad por desaparición de niña, niño, adolescente o mujer en riesgo (referencia D.L. N° 1428).',
                    style: TextStyle(
                      color: sem.textSecondary,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  nombreCompleto,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: sem.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (widget.desaparecido.edadCalculada != null && widget.desaparecido.edadCalculada! > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: sem.borderHairline),
                  ),
                  child: Text(
                    '${widget.desaparecido.edadCalculada} años',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: sem.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (ubicacion.isNotEmpty)
                _buildCompactPill(Icons.location_on_rounded, ubicacion, sem.actionPrimary),
              if (fechaStr.isNotEmpty)
                _buildCompactPill(Icons.calendar_today_rounded, 'Desap: $fechaStr', sem.textSecondary),
              _buildCompactPill(
                Icons.local_police_rounded,
                _comisariaInfo?.nombreOficial ??
                    CaseComisariaCard.resolveTerritorialFallback(widget.desaparecido),
                sem.brandNavy,
              ),
            ],
          ),

          if (senas.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: sem.execNoteBg,
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: sem.execNoteBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.accessibility_new_rounded,
                    size: 16,
                    color: sem.eyebrowGold,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SEÑAS / VESTIMENTA: $senas',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: sem.textPrimary,
                        height: 1.3,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),
          InkWell(
            onTap: () => setState(() => _showDetailedInfo = !_showDetailedInfo),
            borderRadius: AppRadii.buttonRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _showDetailedInfo ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: sem.actionPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _showDetailedInfo
                        ? 'Ocultar datos de jurisdicción'
                        : '📋 Ver datos de comisaría y auxilio',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: sem.actionPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showDetailedInfo) ...[
            const SizedBox(height: 6),
            CaseComisariaCard(
              desaparecido: widget.desaparecido,
              comisariaInfo: _comisariaInfo,
              isLoadingComisaria: _isLoadingComisaria,
              onCallComisaria: _callComisariaDirecto,
              onOpenDirectorio: _openAgendaPolicial,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactPill(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppRadii.buttonRadius,
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // 3. BARRA DE ACCIÓN RÁPIDA (APORTE DE PISTAS + BOTONES)
  // ========================================================
  Widget _buildCompactActionStrip(AppStrings strings) {
    final sem = context.semantic;
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _showReportSightingModal,
            icon: const Icon(Icons.remove_red_eye_rounded, size: 18, color: Colors.white),
            label: const Text(
              'APORTAR PISTA ANÓNIMA',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
                color: Colors.white,
                letterSpacing: 0.4,
              ),
            ),
            style: AppButtonStyles.primaryButtonStyle.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        _buildCircleActionButton(
          icon: Icons.share_rounded,
          color: sem.actionPrimary,
          tooltip: 'Compartir',
          onTap: _shareDetails,
        ),
        const SizedBox(width: 6),

        _buildCircleActionButton(
          icon: Icons.phone_in_talk_rounded,
          color: sem.foundEmerald,
          tooltip: 'Llamar a la Comisaría',
          onTap: _callComisariaDirecto,
        ),
        const SizedBox(width: 6),

        _buildCircleActionButton(
          icon: Icons.map_rounded,
          color: sem.brandNavy,
          tooltip: 'Ver en Mapa',
          onTap: _openComisariaFinder,
        ),
      ],
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.tileRadius,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
              boxShadow: AppShadows.card(isDark: isDark),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }

  // ========================================================
  // 4. FEED DE PISTAS Y COMENTARIOS COMUNITARIOS
  // ========================================================
  Widget _buildCompactCommentsSection(AppStrings strings) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: AppColors.policeCardGradient,
                  borderRadius: AppRadii.buttonRadius,
                  border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                ),
                child: const Icon(Icons.forum_rounded, color: AppColors.goldLight, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pistas y Colaboración (${_comments.length})',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: sem.textPrimary,
                      ),
                    ),
                    Text(
                      'Escribe pistas sobre su paradero o mensajes de aliento',
                      style: TextStyle(fontSize: 11.5, color: sem.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: sem.foundEmerald.withValues(alpha: 0.12),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: sem.foundEmerald.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 12, color: sem.foundEmerald),
                    const SizedBox(width: 2),
                    Text(
                      'En vivo',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: sem.foundEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_comments.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                borderRadius: AppRadii.tileRadius,
                border: Border.all(color: sem.borderHairline),
              ),
              child: Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sem.surfaceCard,
                        shape: BoxShape.circle,
                        border: Border.all(color: sem.borderHairline),
                      ),
                      child: Icon(Icons.volunteer_activism_rounded, color: sem.textMuted, size: 28),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '¡Sé el primero en aportar una pista!',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: sem.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Si viste a esta persona o tienes datos sobre su vestimenta, escribe abajo. Tu pista es confidencial y segura.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: sem.textSecondary, height: 1.35),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _comments.length,
              itemBuilder: (context, index) {
                final currentUser = FirebaseAuth.instance.currentUser;
                final comment = _comments[index];
                final data = comment.data() as Map<String, dynamic>;

                final isOwn = currentUser != null && data['userId'] == currentUser.uid;
                final authorUid = (data['userId'] ?? '').toString();
                final authorName = (data['userName'] ?? 'Ciudadano').toString();
                final text = (data['text'] ?? '').toString();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CommentBubble(
                    text: text,
                    timestamp: data['timestamp'] as Timestamp?,
                    phoneNumber: data['phoneNumber'] ?? '',
                    userId: authorUid,
                    isCurrentUser: isOwn,
                    userName: data['userName'] as String?,
                    estadoModeracion: data['estado_moderacion'] as String?,
                    onReportComment: isOwn
                        ? null
                        : () => _confirmReportComment(
                              commentId: comment.id,
                              authorUserId: authorUid,
                              authorUserName: authorName,
                              commentText: text,
                            ),
                    onBlockUser: (isOwn || authorUid.isEmpty)
                        ? null
                        : () => _confirmBlockUser(
                              authorUserId: authorUid,
                              authorUserName: authorName,
                            ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ========================================================
  // 5. CAJA DE COMENTARIOS FLOTANTE FIJA
  // ========================================================
  Widget _buildCompactBottomCommentBar(BuildContext context, bool isDark) {
    final sem = context.semantic;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
          child: AdaptiveBackdropFilter(
            sigmaX: 14,
            sigmaY: 14,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: sem.topbarBg.withValues(alpha: 0.96),
                border: Border(
                  top: BorderSide(
                    color: sem.topbarBorder,
                    width: AppBorders.hairline,
                  ),
                ),
                boxShadow: AppShadows.bottomBar(isDark: isDark),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (SpectatorModeService.isSpectator)
                      const CaseSpectatorBanner()
                    else ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildQuickChip('📍 Lo vi por...', 'Lo vi por '),
                            _buildQuickChip('🕒 Aprox a las...', 'Aprox a las '),
                            _buildQuickChip('👕 Iba vestido con...', 'Iba vestido con '),
                            _buildQuickChip('🚗 Con quién / vehículo...', 'Iba con / vehículo '),
                            _buildQuickChip('💙 Ánimo a la familia', 'Mucha fuerza y oraciones a la familia. '),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      Container(
                        decoration: BoxDecoration(
                          color: sem.surfaceCard,
                          borderRadius: AppRadii.heroRadius,
                          border: Border.all(
                            color: _hasCommentInput ? sem.inputFocusBorder : sem.inputBorder,
                            width: _hasCommentInput ? AppBorders.focus : AppBorders.hairline,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 12, bottom: 11),
                              child: Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: _hasCommentInput ? sem.actionPrimary : sem.textMuted,
                                size: 19,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _commentController,
                                enabled: !_isSubmittingComment,
                                cursorColor: sem.actionPrimary,
                                keyboardType: TextInputType.multiline,
                                minLines: 1,
                                maxLines: 3,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  color: sem.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: InputDecoration(
                                  hintText: _isSubmittingComment
                                      ? 'Revisando con IA y enviando...'
                                      : 'Escribe tu pista o mensaje colaborativo...',
                                  hintStyle: TextStyle(
                                    color: sem.textMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 11,
                                  ),
                                ),
                                onChanged: (value) {
                                  final has = value.trim().isNotEmpty;
                                  if (has != _hasCommentInput) {
                                    setState(() => _hasCommentInput = has);
                                  }
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(5),
                              child: InkWell(
                                onTap: (_isSubmittingComment || !_hasCommentInput)
                                    ? null
                                    : _submitComment,
                                borderRadius: AppRadii.tileRadius,
                                child: AnimatedContainer(
                                  duration: AppDurations.fast,
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: _hasCommentInput ? sem.brandNavy : sem.surfaceSubtle,
                                    borderRadius: AppRadii.tileRadius,
                                    border: _hasCommentInput
                                        ? Border.all(color: AppColors.goldSoftBorder)
                                        : null,
                                  ),
                                  child: Center(
                                    child: _isSubmittingComment
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Icon(
                                            Icons.send_rounded,
                                            color: _hasCommentInput ? AppColors.goldLight : sem.textMuted,
                                            size: 18,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: sem.foundEmerald.withValues(alpha: 0.10),
                              borderRadius: AppRadii.badgeRadius,
                              border: Border.all(color: sem.foundEmerald.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.auto_awesome, color: sem.foundEmerald, size: 10),
                                const SizedBox(width: 3),
                                Text(
                                  'Asistente IA Activo',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: sem.foundEmerald,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Privacidad protegida • Identidad reservada',
                              style: TextStyle(
                                fontSize: 11,
                                color: sem.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Widget helper para chips interactivos de colaboración rápida
  Widget _buildQuickChip(String label, String insertText) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.pillRadius,
          onTap: () {
            if (_commentController.text.trim().isEmpty) {
              _commentController.text = insertText;
            } else {
              _commentController.text = '${_commentController.text.trim()} $insertText';
            }
            _commentController.selection = TextSelection.fromPosition(
              TextPosition(offset: _commentController.text.length),
            );
            setState(() {
              _hasCommentInput = _commentController.text.trim().isNotEmpty;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
            decoration: BoxDecoration(
              color: sem.surfaceSubtle,
              borderRadius: AppRadii.pillRadius,
              border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sem.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
