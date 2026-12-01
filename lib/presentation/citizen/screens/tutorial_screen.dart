import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../common/styles/styles.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen>
    with TickerProviderStateMixin {
  late PageController _pageController;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  int _currentPage = 0;

  final List<TutorialStep> _tutorialSteps = [
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_1.png', // Imagen original del paso 1
      title: 'Sistema de Búsqueda - Herramientas Tecnológicas', // Info del paso 4
      description:
          'Conoce las herramientas tecnológicas del Sistema de Búsqueda de Personas Desaparecidas.',
      tips: [
        'Buscamos personas para reunir familias',
        'Sistema coordinado entre CEORDES y Desaparecidos en Perú',
        'Tecnología al servicio de la búsqueda',
      ],
    ),
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_2.png', // Imagen original del paso 2
      title: 'Portal Web - Información Completa', // Info del paso 5
      description:
          'Brinda información sobre personas desaparecidas. Incluye las notas de alerta, alertas AMBER, estadística y material de orientación.',
      tips: [
        'Acceso a www.desaparecidosenperu.policia.gob.pe',
        'Consulta de casos de personas desaparecidas',
        'Información estadística y material educativo',
      ],
    ),
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_3.png', // Imagen original del paso 3
      title: 'Línea Única de Atención - 114', // Info del paso 6
      description:
          'Línea única de atención en casos de desaparición de personas. Reporta y recibe información.',
      tips: [
        'Número gratuito: 114',
        'Atención especializada 24 horas',
        'Reporta casos y recibe orientación profesional',
      ],
    ),
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_4.png', // Imagen original del paso 4
      title: 'Línea 114 - Llamada Gratis', // Info del paso 1
      description:
          'Reporta la desaparición de una persona y especialistas de la PNP te orientarán para realizar tu denuncia.',
      tips: [
        'Comunica a la Línea 114 la ubicación de una persona desaparecida',
        'La PNP podrá enfocarse en otros casos con tu reporte',
        'Servicio gratuito disponible 24/7',
      ],
    ),
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_5.png', // Imagen original del paso 5
      title: 'Portal Web de Personas Desaparecidas', // Info del paso 2
      description:
          'Denuncia aquí. Registrada la denuncia, el sistema emite la Nota de Alerta en el portal web oficial.',
      tips: [
        'Escanea el código QR para acceso directo',
        'El Mininter lidera el Sistema de Búsqueda de Personas Desaparecidas',
        'Registro oficial de denuncias online',
      ],
    ),
    TutorialStep(
      image: 'assets/tutorial_web/tutorial_6.png', // Imagen original del paso 6
      title: 'Frente a Inadecuada Atención Policial', // Info del paso 3
      description:
          'Si experimentas inadecuada atención policial en casos de denuncias por desaparición, reporta tu queja.',
      tips: [
        'Central Única de Denuncias: 1818',
        'Portal web: http://denuncias.mininter.gob.pe',
        'Correo electrónico: denuncias@mininter.gob.pe',
        'App CUD 1818 disponible solo en Android',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _tutorialSteps.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goToStep(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sidebarTop,
      appBar: AppBar(
        backgroundColor: AppColors.sidebarTop,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'Tutorial Paso a Paso',
          style: TextStyle(
            color: AppColors.surfaceWhite,
            fontFamily: AppTheme.displayFontFamily,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.sidebarGradient),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Column(
              children: [
                // Progress Indicator
                Container(
                  margin: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: List.generate(
                      _tutorialSteps.length,
                      (index) => Expanded(
                        child: GestureDetector(
                          onTap: () => _goToStep(index),
                          child: Container(
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: index <= _currentPage
                                  ? AppColors.goldLight
                                  : AppColors.surfaceWhite.withValues(alpha: 0.2),
                              borderRadius: AppRadii.pillRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Page Counter
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Paso ${_currentPage + 1} de ${_tutorialSteps.length}',
                        style: const TextStyle(
                          color: AppColors.sidebarMutedFg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentColor.withValues(alpha: 0.18),
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(color: AppColors.goldSoftBorder),
                        ),
                        child: Text(
                          '${((_currentPage + 1) / _tutorialSteps.length * 100).round()}%',
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Tutorial Content
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() {
                        _currentPage = index;
                      });
                      HapticFeedback.lightImpact();
                    },
                    itemCount: _tutorialSteps.length,
                    itemBuilder: (context, index) {
                      return _buildTutorialPage(_tutorialSteps[index]);
                    },
                  ),
                ),

                // Navigation Buttons
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: _currentPage > 0
                            ? OutlinedButton.icon(
                                onPressed: _previousPage,
                                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                                label: const Text('Anterior', style: TextStyle(fontSize: 13)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.08),
                                  foregroundColor: AppColors.surfaceWhite,
                                  side: const BorderSide(color: AppColors.sidebarBorder),
                                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.buttonRadius,
                                  ),
                                ),
                              )
                            : const SizedBox(),
                      ),

                      const SizedBox(width: AppSpacing.sm),

                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _currentPage < _tutorialSteps.length - 1
                              ? _nextPage
                              : () => Navigator.pop(context),
                          icon: Icon(
                            _currentPage < _tutorialSteps.length - 1
                                ? Icons.arrow_forward_rounded
                                : Icons.check_circle_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _currentPage < _tutorialSteps.length - 1
                                ? 'Siguiente'
                                : 'Finalizar',
                            style: const TextStyle(fontSize: 13),
                          ),
                          style: AppButtonStyles.goldButtonStyle,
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

  Widget _buildTutorialPage(TutorialStep step) {
    final sem = context.semantic;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - AppSpacing.xxl,
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: MediaQuery.of(context).size.height * 0.25,
                    constraints: const BoxConstraints(
                      minHeight: 200,
                      maxHeight: 280,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: AppRadii.heroRadius,
                      border: Border.all(color: AppColors.goldSoftBorder),
                      boxShadow: AppShadows.elevated(isDark: true),
                    ),
                    child: ClipRRect(
                      borderRadius: AppRadii.heroRadius,
                      child: Image.asset(
                        step.image,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            decoration: BoxDecoration(
                              color: sem.surfaceSubtle,
                              borderRadius: AppRadii.heroRadius,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.image_not_supported_rounded,
                                    size: 40,
                                    color: sem.textMuted,
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    'Imagen no disponible',
                                    style: TextStyle(color: sem.textMuted, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  Text(
                    step.title,
                    style: const TextStyle(
                      color: AppColors.surfaceWhite,
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: AppSpacing.xs),

                  Text(
                    step.description,
                    style: const TextStyle(
                      color: AppColors.sidebarMutedFg,
                      fontSize: 13,
                      height: 1.35,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: AppSpacing.md),

                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite.withValues(alpha: 0.06),
                        borderRadius: AppRadii.heroRadius,
                        border: Border.all(
                          color: AppColors.goldSoftBorder,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.lightbulb_outline_rounded,
                                color: AppColors.goldLight,
                                size: 18,
                              ),
                              SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'Consejos importantes:',
                                  style: TextStyle(
                                    color: AppColors.surfaceWhite,
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          ...step.tips.take(3).map(
                            (tip) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '• ',
                                    style: TextStyle(
                                      color: AppColors.goldLight,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      tip,
                                      style: const TextStyle(
                                        color: AppColors.sidebarMutedFg,
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TutorialStep {
  final String image;
  final String title;
  final String description;
  final List<String> tips;

  TutorialStep({
    required this.image,
    required this.title,
    required this.description,
    required this.tips,
  });
}
