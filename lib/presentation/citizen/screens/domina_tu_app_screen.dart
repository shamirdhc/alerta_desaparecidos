import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../common/assets/app_assets.dart';
import '../../../common/styles/styles.dart';
import '../../../core/performance/adaptive_performance_service.dart';
import '../../common_widgets/glass_container.dart';

/// 🌟 DOMINA TU APP: GUÍA INTERACTIVA CIUDADANA Y FAMILIAR
/// Rediseñado con estética luminosa, cálida y amigable para todo público (familias, adultos mayores, jóvenes).
/// Colores accesibles, tipografía de alta legibilidad, simuladores claros y gamificación motivacional.
class DominaTuAppScreen extends StatefulWidget {
  final Function(int)? onNavigateToModule;
  final int initialModuleIndex;

  const DominaTuAppScreen({
    super.key,
    this.onNavigateToModule,
    this.initialModuleIndex = 0,
  });

  @override
  State<DominaTuAppScreen> createState() => _DominaTuAppScreenState();
}

class _DominaTuAppScreenState extends State<DominaTuAppScreen> {
  // 🏅 Claves de persistencia de medallas para los 3 pilares principales
  static const String _prefKeyPilar0 = 'domina_v3_desaparecidos';
  static const String _prefKeyPilar1 = 'domina_v3_comisarias';
  static const String _prefKeyPilar2 = 'domina_v3_familia';

  int _selectedPillar = 0; // 0: Desaparecidos & Pistas, 1: Comisarías & GPS, 2: Familia Segura
  int _currentStep = 0; // 0, 1, 2 para cada pilar

  bool _completadoDesaparecidos = false;
  bool _completadoComisarias = false;
  bool _completadoFamilia = false;

  int _xpTotal = 150;

  @override
  void initState() {
    super.initState();
    _selectedPillar = widget.initialModuleIndex.clamp(0, 2);
    _cargarProgreso();
  }

  Future<void> _cargarProgreso() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _completadoDesaparecidos = prefs.getBool(_prefKeyPilar0) ?? false;
        _completadoComisarias = prefs.getBool(_prefKeyPilar1) ?? false;
        _completadoFamilia = prefs.getBool(_prefKeyPilar2) ?? false;
        _calcularXp();
      });
    } catch (_) {}
  }

  void _calcularXp() {
    int completados = 0;
    if (_completadoDesaparecidos) completados++;
    if (_completadoComisarias) completados++;
    if (_completadoFamilia) completados++;
    _xpTotal = 150 + (completados * 150);
  }

  int get _pilaresCompletadosCount {
    int count = 0;
    if (_completadoDesaparecidos) count++;
    if (_completadoComisarias) count++;
    if (_completadoFamilia) count++;
    return count;
  }

  double get _porcentajeProgreso => (_pilaresCompletadosCount / 3.0).clamp(0.0, 1.0);

  // Paleta dinámica ejecutiva SINTRAP según el pilar seleccionado
  Color get _currentAccentColor {
    switch (_selectedPillar) {
      case 0:
        return AppColors.actionBlue;
      case 1:
        return AppColors.kpiSlateNavy;
      case 2:
      default:
        return AppColors.successColor;
    }
  }

  Color _currentLightColor(AppSemanticTheme sem, bool isDark) {
    switch (_selectedPillar) {
      case 0:
        return sem.actionSoftBg;
      case 1:
        return sem.execNoteBg;
      case 2:
      default:
        return AppColors.successColor.withValues(alpha: isDark ? 0.14 : 0.08);
    }
  }

  Future<void> _marcarPilarCompletado(int pilar) async {
    HapticFeedback.heavyImpact();
    final prefs = await SharedPreferences.getInstance();

    setState(() {
      if (pilar == 0) {
        _completadoDesaparecidos = true;
        prefs.setBool(_prefKeyPilar0, true);
      } else if (pilar == 1) {
        _completadoComisarias = true;
        prefs.setBool(_prefKeyPilar1, true);
      } else if (pilar == 2) {
        _completadoFamilia = true;
        prefs.setBool(_prefKeyPilar2, true);
      }
      _calcularXp();
    });

    if (!mounted) return;
    _mostrarModalFelicitacion(pilar);
  }

  void _mostrarModalFelicitacion(int pilar) {
    String titulo = '';
    String sub = '';
    IconData icon = Icons.verified_rounded;
    Color accentColor = AppColors.actionBlue;

    if (pilar == 0) {
      titulo = '¡Ojo de Halcón Activado!';
      sub = 'Ahora sabes cómo identificar alertas de personas desaparecidas y enviar pistas seguras para ayudar en su búsqueda sin revelar tu identidad.';
      icon = Icons.search_rounded;
      accentColor = AppColors.actionBlue;
    } else if (pilar == 1) {
      titulo = '¡Escudo Cívico 360°!';
      sub = 'Conoces cómo ubicar la comisaría más cercana por GPS y usar las líneas gratuitas de auxilio 105, 114 y 100 incluso sin saldo ni internet.';
      icon = Icons.local_police_rounded;
      accentColor = AppColors.kpiSlateNavy;
    } else {
      titulo = '¡Guardián Familiar de Oro!';
      sub = 'Has dominado el Carnet Preventivo QR y el Afiche Express de Búsqueda para proteger a tus hijos, abuelitos y seres queridos.';
      icon = Icons.family_restroom_rounded;
      accentColor = AppColors.successColor;
    }

    showDialog(
      context: context,
      builder: (ctx) {
        final sem = ctx.semantic;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AdaptiveBackdropFilter(
          sigmaX: 8,
          sigmaY: 8,
          child: AlertDialog(
            backgroundColor: sem.surfaceCard,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.modalRadius,
              side: BorderSide(color: AppColors.goldSoftBorder, width: 1.5),
            ),
            title: Column(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(alpha: 0.12),
                    border: Border.all(color: accentColor, width: 2),
                    boxShadow: AppShadows.card(isDark: isDark),
                  ),
                  child: Icon(icon, color: accentColor, size: 40),
                ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
                const SizedBox(height: 18),
                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: sem.textPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 21,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: sem.execNoteBg,
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: sem.execNoteBorder, width: 1.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stars_rounded, color: sem.goldAccent, size: 22),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        '+150 XP GANADOS',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: sem.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: AppButtonStyles.primaryButtonStyle,
                child: const Text(
                  '¡Continuar Aprendiendo!',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: sem.canvasBg,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderHero(isDark),
                  const SizedBox(height: 18),
                  _buildPillarsSelector(sem, isDark),
                  const SizedBox(height: 22),
                  _buildContextLifeCard(sem, isDark),
                  const SizedBox(height: 22),
                  _buildInteractivePhoneTutorial(sem, isDark),
                  const SizedBox(height: AppSpacing.xl),
                  _buildDirectActionButton(sem, isDark),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 1. HEADER HERO & GAMIFICACIÓN AMIGABLE
  // ==========================================
  Widget _buildHeaderHero(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadii.heroRadius,
        gradient: AppColors.policeHeroGradient,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.heroRadius,
        child: Stack(
          children: [
            Positioned(
              right: -25,
              bottom: -25,
              child: Opacity(
                opacity: 0.1,
                child: Image.asset(
                  AppAssets.iconAppPolice,
                  width: 170,
                  height: 170,
                  fit: BoxFit.contain,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.accentColor.withValues(alpha: 0.18),
                            borderRadius: AppRadii.pillRadius,
                            border: Border.all(
                              color: AppColors.goldSoftBorder,
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_user_rounded, color: AppColors.goldLight, size: 14),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'GUÍA INTERACTIVA DE USO',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.goldLight,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10.5,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 5),
                        decoration: BoxDecoration(
                          gradient: AppColors.loginGoldButtonGradient,
                          borderRadius: AppRadii.pillRadius,
                          boxShadow: AppShadows.card(isDark: true),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.stars_rounded, color: AppColors.obsidianNavy, size: 16),
                            const SizedBox(width: 5),
                            Text(
                              '$_xpTotal XP',
                              style: const TextStyle(
                                color: AppColors.obsidianNavy,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.sidebarTop,
                          border: Border.all(
                            color: AppColors.goldLight,
                            width: 1.6,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            AppAssets.iconAppPolice,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ).animate().shimmer(duration: 2.seconds, curve: Curves.easeInOut),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Domina tu Aplicación',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                color: AppColors.surfaceWhite,
                                fontWeight: FontWeight.w900,
                                fontSize: 21,
                                letterSpacing: -0.4,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Aprende a salvar vidas, ubicar auxilio policial y proteger a tu familia en minutos.',
                              style: TextStyle(
                                color: AppColors.sidebarMutedFg,
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: AppRadii.inputRadius,
                          child: LinearPercentIndicator(
                            lineHeight: 8.0,
                            percent: _porcentajeProgreso,
                            padding: EdgeInsets.zero,
                            backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.15),
                            progressColor: AppColors.goldLight,
                            animation: true,
                            animationDuration: 600,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '$_pilaresCompletadosCount de 3 Dominados',
                        style: const TextStyle(
                          color: AppColors.surfaceWhite,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 2. SELECTOR DE LOS 3 PILARES ESENCIALES
  // ==========================================
  Widget _buildPillarsSelector(AppSemanticTheme sem, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xxs, bottom: 10),
          child: Text(
            'ELIGE LA HERRAMIENTA QUE QUIERES CONOCER:',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: sem.eyebrowGold,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _buildPillarTabButton(
                sem: sem,
                isDark: isDark,
                index: 0,
                icon: Icons.person_search_rounded,
                label: 'Búsqueda',
                sublabel: '& Pistas',
                accentColor: sem.actionPrimary,
                lightBgColor: sem.actionSoftBg,
                completado: _completadoDesaparecidos,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPillarTabButton(
                sem: sem,
                isDark: isDark,
                index: 1,
                icon: Icons.local_police_rounded,
                label: 'Comisarías',
                sublabel: '& Radar GPS',
                accentColor: sem.kpiSlateNavy,
                lightBgColor: sem.execNoteBg,
                completado: _completadoComisarias,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPillarTabButton(
                sem: sem,
                isDark: isDark,
                index: 2,
                icon: Icons.family_restroom_rounded,
                label: 'Mi Familia',
                sublabel: 'Carnet & QR',
                accentColor: sem.foundEmerald,
                lightBgColor: sem.foundEmerald.withValues(alpha: isDark ? 0.14 : 0.08),
                completado: _completadoFamilia,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPillarTabButton({
    required AppSemanticTheme sem,
    required bool isDark,
    required int index,
    required IconData icon,
    required String label,
    required String sublabel,
    required Color accentColor,
    required Color lightBgColor,
    required bool completado,
  }) {
    final bool isSelected = _selectedPillar == index;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() {
          _selectedPillar = index;
          _currentStep = 0;
        });
      },
      child: AnimatedContainer(
        duration: AppDurations.normal,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: AppSpacing.xs),
        decoration: BoxDecoration(
          color: isSelected ? lightBgColor : sem.surfaceCard,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: isSelected ? accentColor : sem.borderHairline,
            width: isSelected ? 1.8 : AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  icon,
                  color: isSelected ? accentColor : sem.textMuted,
                  size: 28,
                ),
                if (completado)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check, size: 10, color: AppColors.surfaceWhite),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                color: sem.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            Text(
              sublabel,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected ? accentColor : sem.textMuted,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 3. TARJETA DE CONTEXTO DE VIDA (¿POR QUÉ Y CUÁNDO?)
  // ==========================================
  Widget _buildContextLifeCard(AppSemanticTheme sem, bool isDark) {
    String tituloContexto = '';
    String subtextoContexto = '';
    List<Map<String, String>> situaciones = [];
    Color accentColor = _currentAccentColor;
    Color lightBg = _currentLightColor(sem, isDark);
    IconData iconHeader = Icons.lightbulb_rounded;

    if (_selectedPillar == 0) {
      iconHeader = Icons.person_search_rounded;
      tituloContexto = '¿En qué momentos debes usar esta función y por qué?';
      subtextoContexto =
          'Esta herramienta une la solidaridad ciudadana con la búsqueda activa. Es vital en dos situaciones cotidianas:';
      situaciones = [
        {
          'emoji': '🚨',
          'titulo': 'Cuando un ser querido no regresa a casa',
          'desc':
              'No tienes que esperar 24 horas (eso es un mito). Conoce las alertas activadas de inmediato y difunde la ficha de búsqueda con foto nítida en redes y grupos de WhatsApp.',
        },
        {
          'emoji': '👁️',
          'titulo': 'Cuando ves a alguien vulnerable o desorientado en la calle',
          'desc':
              'En el transporte, paradero, mercado o plaza. Si ves a un menor de edad o abuelito que parece extraviado, puedes aportar datos de forma 100% confidencial y sin dar tu nombre.',
        },
      ];
    } else if (_selectedPillar == 1) {
      iconHeader = Icons.local_police_rounded;
      tituloContexto = '¿Por qué y cuándo debes consultar esta sección?';
      subtextoContexto =
          'En una urgencia real, buscar una dirección en internet quita minutos de vida. Este módulo te da auxilio inmediato:';
      situaciones = [
        {
          'emoji': '🧭',
          'titulo': 'Urgencia en un lugar desconocido o de noche',
          'desc':
              'Si estás fuera de tu barrio o de viaje en otra provincia y sufres un asalto, extravío o agresión, el GPS te muestra qué comisaría está a menos de 500 metros y el teléfono de la guardia.',
        },
        {
          'emoji': '🛡️',
          'titulo': 'Casos de Violencia Familiar y Auxilio a la Mujer (CEM)',
          'desc':
              'Encuentra el Centro Emergencia Mujer (CEM) más próximo con asistencia legal, psicológica y médica especializada.',
        },
        {
          'emoji': '📞',
          'titulo': 'Sin saldo ni megas en tu teléfono celular',
          'desc':
              'Las líneas 105 (PNP), 114 (Desaparecidos) y 100 (CEM) son 100% gratuitas por ley nacional y funcionan con marcación en un solo toque.',
        },
      ];
    } else {
      iconHeader = Icons.family_restroom_rounded;
      tituloContexto = '¿Por qué cada familia debe tener listo este carnet?';
      subtextoContexto =
          'El pánico de perder de vista a un niño o a un adulto mayor bloquea la mente. Esta herramienta previene antes de que ocurra una emergencia:';
      situaciones = [
        {
          'emoji': '🎪',
          'titulo': 'Antes de ir a ferias, terminales, playas o viajes',
          'desc':
              'Registras preventivamente la foto reciente y señas particulares (lunares, cicatrices, talla). Queda guardado seguro en la memoria de tu celular sin consumir internet.',
        },
        {
          'emoji': '⚡',
          'titulo': 'Los primeros 10 minutos críticos si se extravía',
          'desc':
              'En lugar de buscar fotos viejas en tu galería, generas el Carnet SOS con Código QR y el Afiche de Búsqueda Express en 5 segundos para compartirlo de inmediato.',
        },
      ];
    }

    String visualAssetPath = AppAssets.thumbPistasComunidad;
    if (_selectedPillar == 1) {
      visualAssetPath = AppAssets.thumbComisariaGps;
    } else if (_selectedPillar == 2) {
      visualAssetPath = AppAssets.mockupCarnetSos3D;
    }

    return _FriendlyCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadii.modal,
      borderColor: accentColor.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 110,
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
              image: DecorationImage(
                image: AssetImage(visualAssetPath),
                fit: BoxFit.cover,
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppRadii.heroRadius,
                gradient: LinearGradient(
                  colors: [
                    AppColors.obsidianNavy.withValues(alpha: 0.78),
                    AppColors.obsidianNavy.withValues(alpha: 0.15),
                  ],
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                ),
              ),
              padding: const EdgeInsets.all(AppSpacing.sm),
              alignment: Alignment.bottomLeft,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                    decoration: BoxDecoration(
                      color: AppColors.sidebarTop,
                      borderRadius: AppRadii.badgeRadius,
                      border: Border.all(color: AppColors.goldSoftBorder),
                    ),
                    child: Text(
                      _selectedPillar == 0
                          ? 'MÓDULO DE BÚSQUEDA'
                          : (_selectedPillar == 1 ? 'RADAR Y AUXILIO GPS' : 'KIT FAMILIAR SEGURO'),
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontWeight: FontWeight.w900,
                        fontSize: 10.5,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: lightBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: accentColor.withValues(alpha: 0.45), width: 1.5),
                ),
                child: Icon(iconHeader, color: accentColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PROPÓSITO HUMANO Y FAMILIAR',
                      style: TextStyle(
                        color: sem.eyebrowGold,
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tituloContexto,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: sem.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            subtextoContexto,
            style: TextStyle(
              color: sem.textSecondary,
              fontSize: 15,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ...situaciones.map(
            (sit) => Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                borderRadius: AppRadii.heroRadius,
                border: Border.all(color: sem.borderHairline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sit['emoji']!, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sit['titulo']!,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: sem.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          sit['desc']!,
                          style: TextStyle(
                            color: sem.textSecondary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 4. TUTORIAL INTERACTIVO CON SMARTPHONE MOCKUP
  // ==========================================
  Widget _buildInteractivePhoneTutorial(AppSemanticTheme sem, bool isDark) {
    final Color accentColor = _currentAccentColor;

    return _FriendlyCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadii.modal,
      borderColor: sem.borderHairline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'TUTORIAL PASO A PASO',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: sem.eyebrowGold,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(color: sem.borderHairline),
                ),
                child: Text(
                  'Paso ${_currentStep + 1} de 3',
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              _buildStepIndicatorPill(sem: sem, step: 0, label: _getStepLabel(0)),
              const SizedBox(width: AppSpacing.xs),
              _buildStepIndicatorPill(sem: sem, step: 1, label: _getStepLabel(1)),
              const SizedBox(width: AppSpacing.xs),
              _buildStepIndicatorPill(sem: sem, step: 2, label: _getStepLabel(2)),
            ],
          ),
          const SizedBox(height: 18),

          AnimatedSwitcher(
            duration: AppDurations.medium,
            child: Column(
              key: ValueKey('step_header_${_selectedPillar}_$_currentStep'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getCurrentStepTitle(),
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: sem.textPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 18.5,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _getCurrentStepDescription(),
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          Center(
            child: _buildSmartphoneMockup(sem, isDark),
          ),
          const SizedBox(height: AppSpacing.lg),

          Row(
            children: [
              if (_currentStep > 0)
                Expanded(
                  flex: 1,
                  child: OutlinedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() => _currentStep--);
                    },
                    style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.arrow_back_rounded, size: 18),
                          SizedBox(width: 6),
                          Text(
                            'Anterior',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_currentStep > 0) const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    if (_currentStep < 2) {
                      setState(() => _currentStep++);
                    } else {
                      _marcarPilarCompletado(_selectedPillar);
                    }
                  },
                  style: _currentStep == 2
                      ? ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successColor,
                          foregroundColor: AppColors.surfaceWhite,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.sm),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: AppRadii.heroRadius),
                        )
                      : ElevatedButton.styleFrom(
                          backgroundColor: accentColor,
                          foregroundColor: AppColors.surfaceWhite,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.sm),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: AppRadii.heroRadius),
                        ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _currentStep == 2
                              ? '¡Completar y Ganar +150 XP!'
                              : 'Siguiente Paso',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _currentStep == 2
                              ? Icons.check_circle_rounded
                              : Icons.arrow_forward_rounded,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicatorPill({
    required AppSemanticTheme sem,
    required int step,
    required String label,
  }) {
    final bool isCurrent = _currentStep == step;
    final bool isPassed = _currentStep > step;
    final Color accentColor = _currentAccentColor;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _currentStep = step);
        },
        child: AnimatedContainer(
          duration: AppDurations.normal,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isCurrent
                ? accentColor.withValues(alpha: 0.12)
                : (isPassed
                    ? sem.foundEmerald.withValues(alpha: 0.12)
                    : sem.surfaceSubtle),
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: isCurrent
                  ? accentColor
                  : (isPassed ? sem.foundEmerald : sem.borderHairline),
              width: isCurrent ? 2.0 : AppBorders.hairline,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isPassed) ...[
                Icon(Icons.check, size: 14, color: sem.foundEmerald),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Text(
                'Paso ${step + 1}',
                style: TextStyle(
                  color: isCurrent
                      ? accentColor
                      : (isPassed ? sem.foundEmerald : sem.textSecondary),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getStepLabel(int step) {
    if (_selectedPillar == 0) {
      if (step == 0) return '1. Filtrar';
      if (step == 1) return '2. Ficha HD';
      return '3. Aportar Pista';
    } else if (_selectedPillar == 1) {
      if (step == 0) return '1. Radar GPS';
      if (step == 1) return '2. Comisaría';
      return '3. Líneas 105/114';
    } else {
      if (step == 0) return '1. Registro';
      if (step == 1) return '2. Carnet QR';
      return '3. Afiche Express';
    }
  }

  String _getCurrentStepTitle() {
    if (_selectedPillar == 0) {
      if (_currentStep == 0) return '1. Filtra Alertas por tu Región';
      if (_currentStep == 1) return '2. Revisa la Ficha y Señas Particulares';
      return '3. Aporta una Pista 100% Confidencial';
    } else if (_selectedPillar == 1) {
      if (_currentStep == 0) return '1. Radar GPS de Comisarías Cercanas';
      if (_currentStep == 1) return '2. Contacto Directo con la Central de Auxilio';
      return '3. Marcación Gratuita 105, 114 y 100 sin saldo';
    } else {
      if (_currentStep == 0) return '1. Registro Preventivo con Foto Reciente';
      if (_currentStep == 1) return '2. Carnet Digital con Código QR de Emergencia';
      return '3. Genera el Afiche de Búsqueda Express';
    }
  }

  String _getCurrentStepDescription() {
    if (_selectedPillar == 0) {
      if (_currentStep == 0) {
        return 'Al abrir la pantalla, selecciona tu departamento (ej. Apurímac o Lima) para visualizar únicamente los casos reportados en tu zona de tránsito diario.';
      }
      if (_currentStep == 1) {
        return 'Toca la tarjeta de la persona para ampliar la fotografía en alta calidad. Fíjate en los detalles: cicatrices, lunares, tatuajes y la ropa exacta con la que fue vista por última vez.';
      }
      return 'Si reconoces a la persona, presiona "Aportar Pista". Tu número de teléfono, DNI o identidad NUNCA serán revelados. La patrulla del sector recibe el aviso al instante.';
    } else if (_selectedPillar == 1) {
      if (_currentStep == 0) {
        return 'Tu celular calcula automáticamente la distancia en metros a las comisarías y centros CEM de tu entorno, mostrándote la ruta más rápida.';
      }
      if (_currentStep == 1) {
        return 'Al seleccionar la comisaría, obtienes el número directo de la mesa de guardia y patrullaje de tu barrio, sin pasar por largas derivaciones.';
      }
      return 'En extrema urgencia, la botonera de emergencia te comunica gratis con la Central 105 (Policía), 114 (Desaparecidos) y 100 (Violencia Familiar) sin necesidad de megas.';
    } else {
      if (_currentStep == 0) {
        return 'Ingresa una foto nítida de frente de tu hijo, abuelito o familiar, registrando su tipo de sangre y señas únicas. Los datos quedan en tu propio teléfono, 100% privados.';
      }
      if (_currentStep == 1) {
        return 'El sistema genera una credencial digital con Código QR de emergencia. Si la persona se extravía, la Policía en la comisaría escanea este QR e inicia la denuncia en 10 segundos.';
      }
      return 'Si el familiar no aparece, pulsa "Generar Afiche". Obtendrás el cartel de búsqueda en formato A4 listo para imprimir o enviar por WhatsApp de inmediato.';
    }
  }

  // ==========================================
  // 5. VECTOR SMARTPHONE FRAME MOCKUP
  // ==========================================
  Widget _buildSmartphoneMockup(AppSemanticTheme sem, bool isDark) {
    return Container(
      width: 310,
      height: 480,
      decoration: BoxDecoration(
        color: isDark ? AppColors.sidebarMid : AppColors.borderSubtle,
        borderRadius: BorderRadius.circular(36),
        border: Border.all(
          color: isDark ? AppColors.sidebarBorder : AppColors.borderMedium,
          width: 6,
        ),
        boxShadow: AppShadows.elevated(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: AppColors.canvasSubtleRefined,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    _buildSimulatedStatusBar(),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: _buildSimulatedScreenContent(),
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              top: AppSpacing.xs,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 80,
                  height: 16,
                  decoration: BoxDecoration(
                    color: AppColors.sidebarTop,
                    borderRadius: AppRadii.inputRadius,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(right: AppSpacing.xs),
                        child: CircleAvatar(
                          radius: 3,
                          backgroundColor: AppColors.goldLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            _buildPulsingHotspotOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildSimulatedStatusBar() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '9:41',
          style: TextStyle(
            color: AppColors.textColorPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        Row(
          children: [
            Icon(Icons.signal_cellular_alt_rounded, color: AppColors.textColorPrimary, size: 13),
            SizedBox(width: AppSpacing.xxs),
            Icon(Icons.wifi_rounded, color: AppColors.textColorPrimary, size: 13),
            SizedBox(width: AppSpacing.xxs),
            Icon(Icons.battery_full_rounded, color: AppColors.textColorPrimary, size: 15),
          ],
        ),
      ],
    );
  }

  Widget _buildSimulatedScreenContent() {
    if (_selectedPillar == 0) {
      return _buildDesaparecidosSimulatedScreen();
    } else if (_selectedPillar == 1) {
      return _buildComisariasSimulatedScreen();
    } else {
      return _buildFamiliaSimulatedScreen();
    }
  }

  // A. SIMULACIÓN DE DESAPARECIDOS & PISTAS
  Widget _buildDesaparecidosSimulatedScreen() {
    if (_currentStep == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: AppColors.actionBlue, width: 1.5),
            ),
            child: const Row(
              children: [
                Icon(Icons.location_on_rounded, color: AppColors.actionBlue, size: 16),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Apurímac (Abancay)',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textColorPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.xxs),
                Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textColorSecondary, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadii.inputRadius,
                  child: Image.asset(
                    AppAssets.thumbMenorEdad,
                    width: 50,
                    height: 60,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.circle, color: AppColors.errorColor, size: 8),
                          SizedBox(width: AppSpacing.xxs),
                          Text(
                            'ALERTA ACTIVA',
                            style: TextStyle(
                              color: AppColors.errorColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Lucía Quispe M. (15a)',
                        style: TextStyle(
                          color: AppColors.textColorPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        'Vista por última vez: Tamburco',
                        style: TextStyle(color: AppColors.textColorSecondary, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadii.inputRadius,
                  child: Image.asset(
                    AppAssets.thumbAdultoMayor,
                    width: 50,
                    height: 55,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Carlos Mendoza (72a)',
                        style: TextStyle(
                          color: AppColors.textColorPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        'Desorientado / Casaca azul',
                        style: TextStyle(color: AppColors.textColorSecondary, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else if (_currentStep == 1) {
      return Column(
        children: [
          Container(
            width: double.infinity,
            height: 140,
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.actionBlue, width: 1.5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.person, color: AppColors.textColorMuted, size: 70),
                Positioned(
                  bottom: AppSpacing.xs,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
                    decoration: BoxDecoration(
                      color: AppColors.sidebarTop,
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(color: AppColors.goldSoftBorder),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_in, color: AppColors.goldLight, size: 14),
                        SizedBox(width: AppSpacing.xxs),
                        Text(
                          'Foto HD',
                          style: TextStyle(
                            color: AppColors.surfaceWhite,
                            fontSize: 11,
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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.actionSoftBg,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SEÑAS PARTICULARES:',
                  style: TextStyle(color: AppColors.actionBlue, fontWeight: FontWeight.w900, fontSize: 11),
                ),
                SizedBox(height: AppSpacing.xxs),
                Text(
                  '• Cicatriz pequeña en la frente derecha\n• Vestía polera roja con capucha y zapatillas blancas\n• Talla aprox. 1.58m',
                  style: TextStyle(
                    color: AppColors.textColorPrimary,
                    fontSize: 11.5,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: AppColors.successColor.withValues(alpha: 0.4), width: 1.2),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_rounded, color: AppColors.successColor, size: 20),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Pista 100% Cifrada y Anónima (No pedimos DNI)',
                    style: TextStyle(
                      color: AppColors.textColorPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: AppColors.borderInput),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿Dónde y cómo la viste?',
                  style: TextStyle(color: AppColors.textColorSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 6),
                Text(
                  'La vi cerca del mercado central de Abancay en el paradero con polera roja...',
                  style: TextStyle(color: AppColors.textColorPrimary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.successColor,
              borderRadius: AppRadii.tileRadius,
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.send_rounded, color: AppColors.surfaceWhite, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Enviar Pista de Ayuda',
                    style: TextStyle(color: AppColors.surfaceWhite, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
  }

  // B. SIMULACIÓN DE COMISARÍAS & GPS 360°
  Widget _buildComisariasSimulatedScreen() {
    if (_currentStep == 0) {
      return Column(
        children: [
          Container(
            width: double.infinity,
            height: 120,
            decoration: BoxDecoration(
              color: AppColors.actionSoftBg,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: AppColors.borderSubtle, width: 1.5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.kpiSlateNavy.withValues(alpha: 0.35), width: 1.5),
                  ),
                ),
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.kpiSlateNavy.withValues(alpha: 0.15),
                    border: Border.all(color: AppColors.kpiSlateNavy, width: 2),
                  ),
                  child: const Icon(Icons.my_location_rounded, color: AppColors.kpiSlateNavy, size: 22),
                ),
                Positioned(
                  top: 15,
                  right: 40,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.xxs),
                    decoration: const BoxDecoration(
                      color: AppColors.sidebarTop,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.local_police_rounded, color: AppColors.goldLight, size: 18),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: const Row(
              children: [
                Icon(Icons.shield_rounded, color: AppColors.kpiSlateNavy, size: 24),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comisaría PNP Bellavista',
                        style: TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      Text(
                        'A solo 350 metros • Abierto 24h',
                        style: TextStyle(color: AppColors.successColor, fontWeight: FontWeight.w700, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else if (_currentStep == 1) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.borderSubtle, width: 1.5),
            ),
            child: Column(
              children: [
                const Row(
                  children: [
                    Icon(Icons.badge_rounded, color: AppColors.kpiSlateNavy, size: 28),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Comisaría Sectorial',
                            style: TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          Text(
                            'Guardia y Patrullero de Turno',
                            style: TextStyle(color: AppColors.textColorSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: AppColors.actionSoftBg,
                    borderRadius: AppRadii.inputRadius,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Teléfono de Guardia:',
                        style: TextStyle(color: AppColors.textColorSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '(083) 321-222',
                        style: TextStyle(color: AppColors.kpiSlateNavy, fontWeight: FontWeight.w900, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: AppColors.primaryColor,
                    borderRadius: AppRadii.tileRadius,
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: AppColors.surfaceWhite, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Llamar a la Guardia Ahora',
                          style: TextStyle(color: AppColors.surfaceWhite, fontWeight: FontWeight.w900, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.emergencyLight,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: AppColors.errorColor.withValues(alpha: 0.35), width: 1.2),
            ),
            child: const Row(
              children: [
                Icon(Icons.sim_card_alert_rounded, color: AppColors.errorColor, size: 18),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'FUNCIONAN SIN SALDO NI INTERNET',
                    style: TextStyle(color: AppColors.errorColor, fontWeight: FontWeight.w900, fontSize: 10.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _buildQuickCallItem(number: '105', title: 'Central 105 Emergencias', color: AppColors.errorColor),
          const SizedBox(height: 6),
          _buildQuickCallItem(number: '114', title: 'Línea 114 Desaparecidos', color: AppColors.actionBlue),
          const SizedBox(height: 6),
          _buildQuickCallItem(number: '100', title: 'Centro Emergencia Mujer (CEM)', color: AppColors.kpiMutedPurple),
        ],
      );
    }
  }

  Widget _buildQuickCallItem({required String number, required String title, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadii.tileRadius,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: AppRadii.badgeRadius,
            ),
            child: Text(
              number,
              style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w700, fontSize: 11.5),
            ),
          ),
          Icon(Icons.phone_forwarded_rounded, color: color, size: 16),
        ],
      ),
    );
  }

  // C. SIMULACIÓN DE FAMILIA SEGURA (CARNET Y AFICHE)
  Widget _buildFamiliaSimulatedScreen() {
    if (_currentStep == 0) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.successColor.withValues(alpha: 0.45), width: 1.5),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadii.tileRadius,
                  child: Image.asset(
                    AppAssets.thumbMenorEdad,
                    width: 56,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mateo (Hijo menor, 8a)',
                        style: TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w900, fontSize: 13.5),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Sangre: O+ • Talla: 1.25m',
                        style: TextStyle(color: AppColors.textColorSecondary, fontSize: 11),
                      ),
                      Text(
                        'Lunar pequeño en cuello',
                        style: TextStyle(color: AppColors.successColor, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: AppRadii.tileRadius,
              border: Border.all(color: AppColors.successColor.withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.offline_pin_rounded, color: AppColors.successColor, size: 18),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Guardado seguro en tu celular (100% privado y sin internet)',
                    style: TextStyle(color: AppColors.textColorPrimary, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else if (_currentStep == 1) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadii.heroRadius,
              border: Border.all(color: AppColors.successColor, width: 1.8),
            ),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'CARNET FAMILIA SEGURA',
                      style: TextStyle(color: AppColors.successColor, fontWeight: FontWeight.w900, fontSize: 11),
                    ),
                    Icon(Icons.verified_user_rounded, color: AppColors.successColor, size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 70,
                      height: 70,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.qr_code_2_rounded, color: AppColors.obsidianNavy, size: 58),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MATEO QUISPE',
                            style: TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          Text(
                            'Código de Emergencia:',
                            style: TextStyle(color: AppColors.textColorSecondary, fontSize: 10),
                          ),
                          Text(
                            'AUTORIDAD O FAMILIA ESCANEA AQUÍ',
                            style: TextStyle(color: AppColors.successColor, fontWeight: FontWeight.w900, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.warningLight,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: AppColors.goldSoftBorder, width: 1.5),
            ),
            child: Column(
              children: [
                const Text(
                  '¡SE BUSCA! ALERTA INMEDIATA',
                  style: TextStyle(color: AppColors.warningColor, fontWeight: FontWeight.w900, fontSize: 11.5),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 55,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: const Icon(Icons.face_rounded, color: AppColors.textColorMuted, size: 36),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MATEO (8 AÑOS)',
                            style: TextStyle(color: AppColors.textColorPrimary, fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                          Text(
                            'Llamar urgente al 114 o a su familia',
                            style: TextStyle(color: AppColors.textColorSecondary, fontSize: 10, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.successColor,
              borderRadius: AppRadii.tileRadius,
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.share_rounded, color: AppColors.surfaceWhite, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Compartir en WhatsApp (5 seg)',
                    style: TextStyle(color: AppColors.surfaceWhite, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
  }

  // --- HOTSPOT PULSANTE INTERACTIVO ("TOCA AQUÍ") ---
  Widget _buildPulsingHotspotOverlay() {
    double topPos = 110;
    double leftPos = 40;
    String mensaje = 'Toca aquí';

    if (_selectedPillar == 0) {
      if (_currentStep == 0) {
        topPos = 70;
        leftPos = 120;
        mensaje = '👇 Elige tu región';
      } else if (_currentStep == 1) {
        topPos = 150;
        leftPos = 90;
        mensaje = '👇 Amplía la foto';
      } else {
        topPos = 210;
        leftPos = 80;
        mensaje = '👇 Pulsa para aportar';
      }
    } else if (_selectedPillar == 1) {
      if (_currentStep == 0) {
        topPos = 110;
        leftPos = 120;
        mensaje = '👇 Comisaría a 350m';
      } else if (_currentStep == 1) {
        topPos = 190;
        leftPos = 90;
        mensaje = '👇 Llama directo';
      } else {
        topPos = 120;
        leftPos = 110;
        mensaje = '👇 Toca 105 o 114 gratis';
      }
    } else {
      if (_currentStep == 0) {
        topPos = 90;
        leftPos = 100;
        mensaje = '👇 Guarda datos y foto';
      } else if (_currentStep == 1) {
        topPos = 130;
        leftPos = 70;
        mensaje = '👇 QR de Emergencia';
      } else {
        topPos = 175;
        leftPos = 75;
        mensaje = '👇 Enviar por WhatsApp';
      }
    }

    return Positioned(
      top: topPos,
      left: leftPos,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.sidebarTop,
              borderRadius: AppRadii.pillRadius,
              border: Border.all(color: AppColors.goldLight, width: 1.5),
              boxShadow: AppShadows.card(isDark: true),
            ),
            child: Text(
              mensaje,
              style: const TextStyle(
                color: AppColors.goldLight,
                fontWeight: FontWeight.w900,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accentColor.withValues(alpha: 0.35),
              border: Border.all(color: AppColors.goldBrass, width: 2.5),
            ),
            child: const Center(
              child: CircleAvatar(
                radius: 4,
                backgroundColor: AppColors.goldBrass,
              ),
            ),
          )
              .animate(
                onPlay: (c) {
                  if (context.perf.enableAmbientAnimations) {
                    c.repeat(reverse: true);
                  }
                },
              )
              .scale(
                begin: const Offset(0.85, 0.85),
                end: const Offset(1.25, 1.25),
                duration: 900.ms,
                curve: Curves.easeInOut,
              ),
        ],
      ),
    );
  }

  // ==========================================
  // 6. BOTÓN DE ACCIÓN DIRECTA (PROBAR EN LA APP)
  // ==========================================
  Widget _buildDirectActionButton(AppSemanticTheme sem, bool isDark) {
    String tituloBoton = '';
    String subBoton = '';
    Color colorGradiente = _currentAccentColor;
    int targetModuleIndex = 1;

    if (_selectedPillar == 0) {
      tituloBoton = 'Ir a Personas Desaparecidas';
      subBoton = 'Explora las alertas reales y prueba el aporte de pistas';
      colorGradiente = sem.actionPrimary;
      targetModuleIndex = 1;
    } else if (_selectedPillar == 1) {
      tituloBoton = 'Abrir Central 360° y Comisarías';
      subBoton = 'Verifica las comisarías y centros CEM en tu zona con GPS';
      colorGradiente = sem.kpiSlateNavy;
      targetModuleIndex = 6;
    } else {
      tituloBoton = 'Crear Carnet en Mi Familia Segura';
      subBoton = 'Registra hoy a tus seres queridos y ten listo su carnet QR';
      colorGradiente = sem.foundEmerald;
      targetModuleIndex = 4;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadii.modalRadius,
        color: sem.surfaceCard,
        border: Border.all(color: colorGradiente.withValues(alpha: 0.45), width: 1.5),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.modalRadius,
          onTap: () {
            HapticFeedback.heavyImpact();
            widget.onNavigateToModule?.call(targetModuleIndex);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: colorGradiente.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: colorGradiente.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Icon(Icons.rocket_launch_rounded, color: colorGradiente, size: 26),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tituloBoton,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: sem.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 16.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subBoton,
                        style: TextStyle(
                          color: sem.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, color: sem.goldAccent, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta ejecutiva SINTRAP reutilizable para DominaTuAppScreen
class _FriendlyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;

  const _FriendlyCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.borderRadius = AppRadii.modal,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? sem.borderHairline,
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: child,
    );
  }
}
