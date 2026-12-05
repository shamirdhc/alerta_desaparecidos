import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../domain/entities/desaparecido.dart';
import '../../../common/assets/app_assets.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/localization/app_strings.dart';
import '../../../helpers/share_helper.dart';
import 'full_screen_image_screen.dart';
import 'missing_person_details_screen.dart';
import '../../common_widgets/app_cached_image.dart';
import '../../common_widgets/sintrap_textured_card.dart';

enum AmberSubFilter {
  todas,    // Todas las Alertas AMBER activas (/Desaparecidos/alerta_todo_emergencia)
  menores,  // Menores de Edad (/Desaparecidos/alerta_menores_emergencia)
  mujeres,  // Mujeres adultas (/Desaparecidos/alerta_mujeres_emergencia)
  hombres,  // Hombres adultos vulnerables en Alerta de Emergencia
}

/// 🚨 MÓDULO EXCLUSIVO E INDEPENDIENTE: ALERTA AMBER PERÚ
/// Réplica fiel del módulo oficial "/Desaparecidos/Index" de la Policía Nacional del Perú
/// Bajo el Decreto Legislativo N° 1428 y D.S. N° 010-2024-IN.
class AlertaAmberScreen extends StatefulWidget {
  final VoidCallback? onNavigateToGeneralCatalog;

  const AlertaAmberScreen({
    super.key,
    this.onNavigateToGeneralCatalog,
  });

  @override
  State<AlertaAmberScreen> createState() => _AlertaAmberScreenState();
}

class _AlertaAmberScreenState extends State<AlertaAmberScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  late final Stream<QuerySnapshot> _amberStream;
  AmberSubFilter _currentFilter = AmberSubFilter.todas;
  String _searchQuery = '';
  Timer? _debounceTimer;
  int _countTotal = 0;
  int _countMenores = 0;
  int _countMujeres = 0;
  int _countHombres = 0;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();
    _searchController.addListener(_onSearchChanged);
    _amberStream = FirebaseFirestore.instance
        .collection('desaparecidos')
        .where('tipo_alerta', isEqualTo: 'AMBER')
        .where('estado', isEqualTo: 'activo')
        .limit(60)
        .snapshots();
  }

  void _onSearchChanged() {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() {
          _searchQuery = _searchController.text.trim().toLowerCase();
        });
      }
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _callLinea114() async {
    final uri = Uri.parse('tel:114');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final sem = context.semantic;
    final bgColor = sem.canvasBg;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              children: [
                // 1. Cabecera Institucional de Emergencia Alerta AMBER (Fija)
                _buildAmberHeader(isDark, strings),

                // 2. Barra de Búsqueda y Sub-filtros Oficiales PNP
                _buildAmberControlDock(isDark, strings),

                // 3. Lista de Casos de Alerta AMBER (Stream en Vivo desde Firestore)
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _amberStream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return Center(
                          child: CircularProgressIndicator(
                            color: sem.emergencyCrimson,
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Error al conectar con la base de datos oficial',
                            style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];
                      final allCases = docs.map((d) {
                        final data = d.data() as Map<String, dynamic>;
                        return Desaparecido.fromMap(data, d.id);
                      }).toList();

                      // Filtro Estricto: SOLO Alertas AMBER activas (no encontradas) y vigentes (<= 3 días)
                      List<Desaparecido> amberCases =
                          allCases.where((d) => d.isAmberVigente).toList();

                      final cTot = amberCases.length;
                      final cMen = amberCases.where((d) => d.isMenor).length;
                      final cMuj = amberCases.where((d) => !d.isMenor && d.isFemenino).length;
                      final cHom = amberCases.where((d) => !d.isMenor && d.isMasculino).length;
                      if (_countTotal != cTot ||
                          _countMenores != cMen ||
                          _countMujeres != cMuj ||
                          _countHombres != cHom) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _countTotal = cTot;
                              _countMenores = cMen;
                              _countMujeres = cMuj;
                              _countHombres = cHom;
                            });
                          }
                        });
                      }

                      // Aplicar Sub-filtro Oficial PNP por edad y sexo real
                      if (_currentFilter == AmberSubFilter.menores) {
                        amberCases = amberCases.where((d) => d.isMenor).toList();
                      } else if (_currentFilter == AmberSubFilter.mujeres) {
                        amberCases = amberCases.where((d) => !d.isMenor && d.isFemenino).toList();
                      } else if (_currentFilter == AmberSubFilter.hombres) {
                        amberCases = amberCases.where((d) => !d.isMenor && d.isMasculino).toList();
                      }

                      // Aplicar Búsqueda de Texto
                      if (_searchQuery.isNotEmpty) {
                        amberCases = amberCases.where((d) {
                          final name = '${d.nombres} ${d.apellidos}'.toLowerCase();
                          final loc = '${d.departamento} ${d.provincia} ${d.distrito}'.toLowerCase();
                          final det = (d.detallesAdicionales ?? '').toLowerCase();
                          return name.contains(_searchQuery) ||
                              loc.contains(_searchQuery) ||
                              det.contains(_searchQuery);
                        }).toList();
                      }

                      // Ordenar por fecha de desaparición (más reciente primero)
                      amberCases.sort((a, b) {
                        final da = a.fechaDesaparicion ?? DateTime(2000);
                        final db = b.fechaDesaparicion ?? DateTime(2000);
                        return db.compareTo(da);
                      });

                      if (amberCases.isEmpty) {
                        return _buildEmptyAmberState(isDark, strings);
                      }

                      return FadeTransition(
                        opacity: _fadeAnimation,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isDesktop = constraints.maxWidth > 700;
                            if (isDesktop) {
                              return Align(
                                alignment: Alignment.topCenter,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 1200),
                                  child: GridView.builder(
                                    controller: _scrollController,
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 540,
                                      mainAxisExtent: 310,
                                      crossAxisSpacing: 16,
                                      mainAxisSpacing: 16,
                                    ),
                                    itemCount: amberCases.length,
                                    itemBuilder: (context, index) {
                                      final caso = amberCases[index];
                                      return _buildOfficialAmberCard(
                                        caso: caso,
                                        isDark: isDark,
                                        strings: strings,
                                        isGrid: true,
                                      );
                                    },
                                  ),
                                ),
                              );
                            }

                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 600),
                                child: ListView.builder(
                                  controller: _scrollController,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 120),
                                  itemCount: amberCases.length + 1,
                                  itemBuilder: (context, index) {
                                    if (index == amberCases.length) {
                                      return const SizedBox(height: 100); // Margen extra respiratorio para evitar solapamiento con el dock
                                    }
                                    final caso = amberCases[index];
                                    return _buildOfficialAmberCard(
                                      caso: caso,
                                      isDark: isDark,
                                      strings: strings,
                                      isGrid: false,
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 🏛️ Cabecera Institucional Ultra-Compacta: Alerta AMBER Perú
  Widget _buildAmberHeader(bool isDark, AppStrings strings) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.sidebarTop, AppColors.dangerDark],
          ),
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: Row(
          children: [
            Image.asset(AppAssets.badgeAmberAlert, width: 20, height: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      strings.isQuechua ? 'ALERTA AMBER PERÚ' : 'ALERTA AMBER PERÚ',
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: sem.emergencyCrimson,
                      borderRadius: AppRadii.badgeRadius,
                    ),
                    child: const Text(
                      'D.L. 1428',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _callLinea114,
              borderRadius: AppRadii.buttonRadius,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  gradient: AppColors.loginGoldButtonGradient,
                  borderRadius: AppRadii.buttonRadius,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.phone_in_talk_rounded, color: AppColors.obsidianNavy, size: 10),
                    SizedBox(width: 3),
                    Text(
                      '114 PNP',
                      style: TextStyle(
                        color: AppColors.obsidianNavy,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 🎛️ Barra de Búsqueda y Sub-filtros Oficiales PNP Compacta
  Widget _buildAmberControlDock(bool isDark, AppStrings strings) {
    final sem = context.semantic;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(
          bottom: BorderSide(
            color: sem.topbarBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: sem.inputFill,
              borderRadius: AppRadii.inputRadius,
              border: Border.all(
                color: sem.inputBorder,
                width: AppBorders.hairline,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 18, color: sem.eyebrowGold),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: sem.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: strings.isQuechua
                          ? 'Maskhay sutinwan otaq suyupi...'
                          : 'Buscar por nombre, vestimenta o región...',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: sem.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.clear, size: 15, color: sem.textMuted),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 5),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Llapan ($_countTotal)' : 'Todas ($_countTotal)',
                  subCountUrl: '/alerta_todo_emergencia',
                  isActive: _currentFilter == AmberSubFilter.todas,
                  badgeColor: sem.goldAccent,
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.todas),
                ),
                const SizedBox(width: 6),
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Erqekuna ($_countMenores)' : 'Menores ($_countMenores)',
                  subCountUrl: '/alerta_menores_emergencia',
                  isActive: _currentFilter == AmberSubFilter.menores,
                  badgeColor: sem.actionPrimary,
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.menores),
                ),
                const SizedBox(width: 6),
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Warmikuna ($_countMujeres)' : 'Mujeres ($_countMujeres)',
                  subCountUrl: '/alerta_mujeres_emergencia',
                  isActive: _currentFilter == AmberSubFilter.mujeres,
                  badgeColor: sem.emergencyCrimson,
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.mujeres),
                ),
                const SizedBox(width: 6),
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Qharikuna ($_countHombres)' : 'Hombres ($_countHombres)',
                  subCountUrl: '/alerta_hombres_emergencia',
                  isActive: _currentFilter == AmberSubFilter.hombres,
                  badgeColor: sem.kpiSteelBlue,
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.hombres),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubFilterChip({
    required String label,
    required String subCountUrl,
    required bool isActive,
    required Color badgeColor,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.pillRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: isActive
              ? badgeColor.withValues(alpha: isDark ? 0.24 : 0.12)
              : sem.surfaceSubtle,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(
            color: isActive ? badgeColor : sem.borderHairline,
            width: isActive ? 1.5 : AppBorders.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive) ...[
              Image.asset(AppAssets.badgeAmberAlert, width: 11, height: 11),
              const SizedBox(width: 3.5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? sem.textPrimary : sem.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 🚨 Formato Oficial de Afiche Alerta AMBER (D.L. N° 1428)
  Widget _buildOfficialAmberCard({
    required Desaparecido caso,
    required bool isDark,
    required AppStrings strings,
    bool isGrid = false,
  }) {
    final nombreCompleto = '${caso.nombres} ${caso.apellidos}'.trim().toUpperCase();
    final fechaStr = caso.fechaDesaparicion != null
        ? '${caso.fechaDesaparicion!.day.toString().padLeft(2, '0')}/${caso.fechaDesaparicion!.month.toString().padLeft(2, '0')}/${caso.fechaDesaparicion!.year}'
        : 'Reciente';

    final ubicacion = [
      if (caso.distrito != null && caso.distrito!.trim().isNotEmpty) caso.distrito!.trim().toUpperCase(),
      if (caso.provincia != null && caso.provincia!.trim().isNotEmpty) caso.provincia!.trim().toUpperCase(),
      if (caso.departamento != null && caso.departamento!.trim().isNotEmpty) caso.departamento!.trim().toUpperCase(),
    ].join(', ');

    // Extraer vestimenta y señas de detallesAdicionales si existen
    String vestimenta = '';
    String senas = '';
    if (caso.detallesAdicionales != null && caso.detallesAdicionales!.isNotEmpty) {
      final text = caso.detallesAdicionales!;
      final matchVest = RegExp(r'Vestimenta:\s*([^.\n]+)', caseSensitive: false).firstMatch(text);
      if (matchVest != null) vestimenta = matchVest.group(1)!.trim();

      final matchSenas = RegExp(r'Señas(?:\s*particulares)?:\s*([^.\n]+)', caseSensitive: false).firstMatch(text);
      if (matchSenas != null) senas = matchSenas.group(1)!.trim();
      
      if (vestimenta.isEmpty && !text.toLowerCase().contains('edad:')) {
        vestimenta = text;
      }
    }

    void openDetails() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MissingPersonDetailsScreen(desaparecido: caso),
        ),
      );
    }

    final sem = context.semantic;
    String elapsedLabel = '';
    if (caso.fechaDesaparicion != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final d = DateTime(
        caso.fechaDesaparicion!.year,
        caso.fechaDesaparicion!.month,
        caso.fechaDesaparicion!.day,
      );
      final diff = today.difference(d).inDays;
      elapsedLabel = diff <= 0
          ? 'Hoy'
          : (diff == 1 ? 'Hace 1d' : 'Hace ${diff}d');
    }

    return Semantics(
      container: true,
      label: strings.amberAlertCardSemantics(nombreCompleto, ubicacion),
      child: SintrapTexturedCard(
        margin: EdgeInsets.only(bottom: isGrid ? 0 : 12),
        showCrownStripe: false,
        borderColor: sem.emergencyCrimson.withValues(alpha: isDark ? 0.65 : 0.5),
        borderWidth: AppBorders.focus,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Barra Superior Roja Institucional compacta (sin aglomeración)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5.5),
            decoration: BoxDecoration(
              gradient: AppColors.emergencyCardGradient,
              border: Border(
                bottom: BorderSide(
                  color: AppColors.goldAmber.withValues(alpha: 0.78),
                  width: 1.6,
                ),
              ),
            ),
            child: Row(
              children: [
                Image.asset(AppAssets.badgeAmberAlert, width: 15, height: 15),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'AMBER • D.L. 1428',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                if (elapsedLabel.isNotEmpty) ...[
                  Text(
                    elapsedLabel,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(color: AppColors.goldLight, width: 0.8),
                  ),
                  child: Text(
                    caso.isMenor
                        ? 'MENOR'
                        : (caso.isFemenino ? 'MUJER' : 'HOMBRE'),
                    style: const TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Contenido del Afiche compacto: Retrato 4:5 + Datos Clave
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    final photoUrl = (caso.fotoUrl != null && caso.fotoUrl!.isNotEmpty)
                        ? caso.fotoUrl!
                        : caso.imagenFichaUrl;
                    if (photoUrl != null && photoUrl.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullScreenImageScreen(
                            imageUrl: photoUrl,
                            fallbackImageUrl: caso.imagenFichaUrl,
                            heroTag: 'amber_photo_${caso.id}',
                          ),
                        ),
                      );
                    }
                  },
                  child: Container(
                    width: 94,
                    height: 118,
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(
                        color: sem.goldAccent,
                        width: 1.4,
                      ),
                      boxShadow: AppShadows.card(isDark: isDark),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AppCachedImage(
                          imageUrl: caso.fotoUrl,
                          fallbackImageUrl: caso.imagenFichaUrl,
                          width: 94,
                          height: 118,
                          fit: BoxFit.cover,
                          memCacheWidth: 400,
                          memCacheHeight: 400,
                          placeholder: Container(
                            color: AppColors.sidebarTop,
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: sem.goldAccent,
                                ),
                              ),
                            ),
                          ),
                          errorWidget: Container(
                            color: AppColors.sidebarTop,
                            child: const Center(
                              child: Icon(Icons.person, color: Colors.white54, size: 36),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.zoom_in, color: Colors.white, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 11),

                // Datos Clave de Reconocimiento Inmediato
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombreCompleto,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: sem.emergencyCrimson,
                          letterSpacing: -0.2,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Edad y Fecha del Hecho
                      Row(
                        children: [
                          if (caso.edadCalculada != null && caso.edadCalculada! > 0) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: sem.execNoteBg,
                                borderRadius: AppRadii.badgeRadius,
                                border: Border.all(color: sem.goldAccent.withValues(alpha: 0.7)),
                              ),
                              child: Text(
                                '${caso.edadCalculada} AÑOS',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              'Desap: $fechaStr',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: sem.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Ubicación
                      if (ubicacion.isNotEmpty) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on, size: 13, color: sem.actionPrimary),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                ubicacion,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: sem.textPrimary,
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],

                      // Vestimenta compacta (máximo 2 líneas)
                      if (vestimenta.isNotEmpty) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                          decoration: BoxDecoration(
                            color: sem.execNoteBg,
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(color: sem.execNoteBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VESTIMENTA: $vestimenta',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: sem.textPrimary,
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (senas.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'SEÑAS: $senas',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: sem.eyebrowGold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Fila de Botones de Acción (compacta)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
            decoration: BoxDecoration(
              color: sem.surfaceSubtle.withValues(alpha: isDark ? 0.56 : 0.72),
              border: Border(
                top: BorderSide(
                  color: Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.55)!,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      onPressed: openDetails,
                      icon: const Icon(Icons.bolt_rounded, size: 15),
                      label: const Text(
                        'Ver Ficha',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: AppButtonStyles.goldButtonStyle.copyWith(
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 8),
                        ),
                        minimumSize: const WidgetStatePropertyAll(Size.zero),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final aficheUrl = caso.imagenFichaUrl;
                        if (aficheUrl != null && aficheUrl.isNotEmpty) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FullScreenImageScreen(
                                imageUrl: aficheUrl,
                                fallbackImageUrl: caso.fotoUrl,
                                heroTag: 'amber_afiche_${caso.id}',
                              ),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.white),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text('La ficha pública de búsqueda está en proceso de sincronización.'),
                                  ),
                                ],
                              ),
                              backgroundColor: sem.brandNavy,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                            ),
                          );
                        }
                      },
                      icon: Icon(Icons.campaign_rounded, size: 15, color: sem.emergencyCrimson),
                      label: Text(
                        'Afiche AMBER',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: sem.emergencyCrimson,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        side: BorderSide(color: sem.emergencyCrimson, width: 1.2),
                        shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: sem.surfaceCard,
                    borderRadius: AppRadii.buttonRadius,
                    border: Border.all(
                      color: sem.borderHairline,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: IconButton(
                    onPressed: () async {
                      final nombre = '${caso.nombres} ${caso.apellidos}'.trim();
                      final shareText = '🚨 ¡ALERTA AMBER PERÚ (D.L. 1428)! Se busca urgentemente a $nombre ($ubicacion). Si tienes información, llama gratis a la Línea 114. Fuente pública: ${caso.urlNotaAlertaOficial}';
                      await ShareHelper.shareCase(
                        context: context,
                        message: shareText,
                        subject: 'ALERTA AMBER: Se busca a $nombre',
                        imageUrl: caso.fotoUrl,
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 17),
                    color: sem.textSecondary,
                    tooltip: 'Compartir Alerta de Emergencia',
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  /// Estado Vacío si no hay casos con los filtros
  Widget _buildEmptyAmberState(bool isDark, AppStrings strings) {
    final sem = context.semantic;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sem.goldAccent.withValues(alpha: 0.14),
                border: Border.all(color: sem.goldAccent.withValues(alpha: 0.4)),
              ),
              padding: const EdgeInsets.all(16),
              child: Image.asset(AppAssets.badgeAmberAlert, fit: BoxFit.contain),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay Alertas AMBER activas con este filtro',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: sem.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'El Sistema de Alerta AMBER (D.L. N° 1428) se reserva exclusivamente para casos de alto riesgo inminente con activación nacional.',
              style: TextStyle(
                fontSize: 12.5,
                color: sem.textSecondary,
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            if (widget.onNavigateToGeneralCatalog != null)
              ElevatedButton.icon(
                onPressed: widget.onNavigateToGeneralCatalog,
                icon: const Icon(Icons.person_search_rounded, size: 16),
                label: const Text('Consultar Padrón General de Desaparecidos'),
                style: AppButtonStyles.dangerButtonStyle,
              ),
          ],
        ),
      ),
    );
  }
}
