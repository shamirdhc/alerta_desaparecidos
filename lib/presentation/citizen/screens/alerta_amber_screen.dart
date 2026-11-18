import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../domain/entities/desaparecido.dart';
import '../../../common/assets/app_assets.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/localization/app_strings.dart';
import '../../../helpers/share_helper.dart';
import 'full_screen_image_screen.dart';
import 'missing_person_details_screen.dart';
import '../../common_widgets/app_cached_image.dart';

enum AmberSubFilter {
  todas,    // Todas las Alertas AMBER activas (/Desaparecidos/alerta_todo_emergencia)
  menores,  // Menores de Edad (/Desaparecidos/alerta_menores_emergencia)
  mujeres,  // Mujeres víctimas de violencia (/Desaparecidos/alerta_mujeres_emergencia)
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

  AmberSubFilter _currentFilter = AmberSubFilter.todas;
  String _searchQuery = '';
  Timer? _debounceTimer;
  int _countTotal = 6;
  int _countMenores = 3;
  int _countMujeres = 3;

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
    final bgColor = isDark ? const Color(0xFF090D16) : AppColors.backgroundColor;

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
                    stream: FirebaseFirestore.instance
                        .collection('desaparecidos')
                        .where('tipo_alerta', isEqualTo: 'AMBER')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFF59E0B),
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

                      // Filtro Estricto: SOLO Casos con Alerta AMBER legítima (D.L. 1428)
                      List<Desaparecido> amberCases = allCases.where((d) => d.isAlertaAmber).toList();

                      final cTot = amberCases.length;
                      final cMen = amberCases.where((d) => d.isMenor).length;
                      final cMuj = amberCases.where((d) => !d.isMenor).length;
                      if (_countTotal != cTot || _countMenores != cMen || _countMujeres != cMuj) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            setState(() {
                              _countTotal = cTot;
                              _countMenores = cMen;
                              _countMujeres = cMuj;
                            });
                          }
                        });
                      }

                      // Aplicar Sub-filtro Oficial PNP
                      if (_currentFilter == AmberSubFilter.menores) {
                        amberCases = amberCases.where((d) => d.isMenor).toList();
                      } else if (_currentFilter == AmberSubFilter.mujeres) {
                        amberCases = amberCases.where((d) => !d.isMenor).toList();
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
                                      mainAxisExtent: 440,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                    Color(0xFF2E1308),
                  ]
                : const [
                    Color(0xFF7C1E10),
                    Color(0xFF9A3412),
                    Color(0xFFC2410C),
                  ],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFEA580C).withValues(alpha: isDark ? 0.15 : 0.22),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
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
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(6),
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
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.phone_in_talk_rounded, color: Colors.black87, size: 10),
                    SizedBox(width: 3),
                    Text(
                      '114 PNP',
                      style: TextStyle(
                        color: Colors.black87,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Campo de Búsqueda Rápida
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 18, color: Color(0xFFF59E0B)),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: strings.isQuechua
                          ? 'Maskhay sutinwan otaq suyupi...'
                          : 'Buscar por nombre, vestimenta o región...',
                      hintStyle: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white38 : Colors.grey.shade500,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 15),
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

          // Sub-filtros Oficiales PNP compactos con conteo en vivo
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Llapan ($_countTotal)' : 'Todas ($_countTotal)',
                  subCountUrl: '/alerta_todo_emergencia',
                  isActive: _currentFilter == AmberSubFilter.todas,
                  badgeColor: const Color(0xFFF59E0B),
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.todas),
                ),
                const SizedBox(width: 6),
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Erqekuna ($_countMenores)' : 'Menores ($_countMenores)',
                  subCountUrl: '/alerta_menores_emergencia',
                  isActive: _currentFilter == AmberSubFilter.menores,
                  badgeColor: const Color(0xFF38BDF8),
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.menores),
                ),
                const SizedBox(width: 6),
                _buildSubFilterChip(
                  label: strings.isQuechua ? 'Warmikuna ($_countMujeres)' : 'Mujeres ($_countMujeres)',
                  subCountUrl: '/alerta_mujeres_emergencia',
                  isActive: _currentFilter == AmberSubFilter.mujeres,
                  badgeColor: const Color(0xFFEC4899),
                  onTap: () => setState(() => _currentFilter = AmberSubFilter.mujeres),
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

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isActive
              ? badgeColor.withValues(alpha: isDark ? 0.3 : 0.18)
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? badgeColor : (isDark ? Colors.white12 : Colors.grey.shade300),
            width: isActive ? 1.5 : 1,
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
                fontWeight: isActive ? FontWeight.w900 : FontWeight.w600,
                color: isActive
                    ? (isDark ? Colors.white : const Color(0xFF78350F))
                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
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

    return Container(
      margin: EdgeInsets.only(bottom: isGrid ? 0 : 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF59E0B),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.2 : 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Barra Superior Roja Institucional de la Alerta AMBER
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFB91C1C), Color(0xFFDC2626), Color(0xFF991B1B)],
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
              ),
            ),
            child: Row(
              children: [
                Image.asset(AppAssets.badgeAmberAlert, width: 18, height: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'ALERTA DE EMERGENCIA • D.L. N° 1428',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFDE68A), width: 0.8),
                  ),
                  child: Text(
                    caso.isMenor ? 'MENOR' : 'MUJER',
                    style: const TextStyle(
                      color: Color(0xFFFDE68A),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Contenido del Afiche: Foto Prominente + Datos Clave
          Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Fotografía en Primer Plano (Aspect Ratio 3:4)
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
                    width: 110,
                    height: 145,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFF59E0B),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AppCachedImage(
                          imageUrl: caso.fotoUrl,
                          fallbackImageUrl: caso.imagenFichaUrl,
                          width: 105,
                          height: 135,
                          fit: BoxFit.cover,
                          memCacheWidth: 400,
                          memCacheHeight: 400,
                          placeholder: Container(
                            color: const Color(0xFF1E293B),
                            child: const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                          ),
                          errorWidget: Container(
                            color: const Color(0xFF1E293B),
                            child: const Center(
                              child: Icon(Icons.person, color: Colors.white54, size: 40),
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
                            child: const Icon(Icons.zoom_in, color: Colors.white, size: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Datos Clave de Reconocimiento Inmediato
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nombre en Rojo Institucional
                      Text(
                        nombreCompleto,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C), // Alto contraste WCAG
                          letterSpacing: -0.2,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Edad y Fecha del Hecho
                      Row(
                        children: [
                          if (caso.edadCalculada != null && caso.edadCalculada! > 0) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFF59E0B)),
                              ),
                              child: Text(
                                '${caso.edadCalculada} AÑOS',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              'Desap: $fechaStr',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : const Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Ubicación
                      if (ubicacion.isNotEmpty) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.location_on, size: 14, color: Color(0xFF0284C7)),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                ubicacion,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],

                      // Vestimenta destacada
                      if (vestimenta.isNotEmpty) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VESTIMENTA: $vestimenta',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                  height: 1.25,
                                ),
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (senas.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'SEÑAS: $senas',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFB45309),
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

          // 2.5 Franja Táctica de Reporte Rápido Línea 114 PNP
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.red.withValues(alpha: isDark ? 0.35 : 0.25),
              ),
            ),
            child: Row(
              children: [
                Image.asset(AppAssets.iconLinea114, width: 16, height: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.isQuechua
                        ? '¿Rikurqankichu? Waqyay 114 PNP (Mana qollqellapaq)'
                        : '¿Tienes información? Llama gratis al 114 PNP (24 horas)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                    ),
                  ),
                ),
                InkWell(
                  onTap: _callLinea114,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 11),
                        SizedBox(width: 3),
                        Text(
                          'LLAMAR',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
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

          // 3. Fila de Botones de Acción (Formato Oficial)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : const Color(0xFFF8FAFC),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                ),
              ),
            ),
            child: Row(
              children: [
                // 1. Botón Principal: Ver Ficha Detallada
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ElevatedButton.icon(
                      onPressed: openDetails,
                      icon: const Icon(Icons.bolt_rounded, size: 16, color: Colors.black),
                      label: const Text(
                        'Ver Ficha',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.black,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // 2. Botón Secundario: Afiche Oficial AMBER Cuadrado (Directo en App)
                Expanded(
                  child: SizedBox(
                    height: 38,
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
                              content: Row(
                                children: const [
                                  Icon(Icons.info_outline, color: Colors.white),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text('El afiche oficial se encuentra en proceso de digitalización por la PNP.'),
                                  ),
                                ],
                              ),
                              backgroundColor: const Color(0xFF1E293B),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.campaign_rounded, size: 15, color: Color(0xFFDC2626)),
                      label: const Text(
                        'Afiche AMBER',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        side: const BorderSide(color: Color(0xFFDC2626), width: 1.2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // 3. Botón Cuadrado Alineado: Compartir
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? Colors.white12 : Colors.grey.shade300,
                      width: 1,
                    ),
                  ),
                  child: IconButton(
                    onPressed: () async {
                      final nombre = '${caso.nombres} ${caso.apellidos}'.trim();
                      final shareText = '🚨 ¡ALERTA AMBER PERÚ (D.L. 1428)! Se busca urgentemente a $nombre ($ubicacion). Si tienes información, llama de inmediato al 114 de la PNP. Ver detalles: ${caso.urlNotaAlertaOficial}';
                      await ShareHelper.shareCase(
                        context: context,
                        message: shareText,
                        subject: 'ALERTA AMBER: Se busca a $nombre',
                        imageUrl: caso.fotoUrl,
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 17),
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                    tooltip: 'Compartir Alerta de Emergencia',
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Estado Vacío si no hay casos con los filtros
  Widget _buildEmptyAmberState(bool isDark, AppStrings strings) {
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
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
              ),
              padding: const EdgeInsets.all(16),
              child: Image.asset(AppAssets.badgeAmberAlert, fit: BoxFit.contain),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay Alertas AMBER activas con este filtro',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'El Sistema de Alerta AMBER (D.L. N° 1428) se reserva exclusivamente para casos de alto riesgo inminente con activación nacional.',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? Colors.white60 : const Color(0xFF64748B),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
