import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/core/utils/executive_and_duplicate_helpers.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/executive_dashboard_components.dart';

void main() {
  group('ExecutiveSummaryHelper', () {
    test('genera lectura ejecutiva con concentración regional y tasa de resolución', () {
      final insight = ExecutiveSummaryHelper.generate(
        activos: 40,
        localizados: 60,
        nuevos: 5,
        titleContext: 'Panorama Nacional',
        breakdown: const {
          'LIMA': 45,
          'APURIMAC': 15,
          'CUSCO': 10,
        },
      );

      expect(insight.headline, contains('Panorama Nacional'));
      expect(insight.concentrationText, contains('LIMA concentra el 64%'));
      expect(insight.coverageText, contains('60.0%'));
      expect(insight.coverageText, contains('+5 ingresos recientes'));
    });

    test('maneja escenarios sin datos acumulados de manera segura', () {
      final insight = ExecutiveSummaryHelper.generate(
        activos: 0,
        localizados: 0,
      );

      expect(insight.concentrationText, contains('no se registran casos'));
      expect(insight.advisoryText, isNotEmpty);
    });
  });

  group('DuplicateCheckHelper', () {
    const samplePool = [
      DuplicateMatchCandidate(
        id: 'doc-1',
        fullName: 'JOSÉ LUIS QUISPE MAMANI',
        dni: '71234567',
        departamento: 'APURÍMAC',
        status: 'DESAPARECIDO',
        matchReason: '',
        score: 0,
      ),
      DuplicateMatchCandidate(
        id: 'doc-2',
        fullName: 'MARÍA ELENA HUAMÁN PÉREZ',
        dni: '40998877',
        departamento: 'LIMA',
        status: 'DESAPARECIDO',
        matchReason: '',
        score: 0,
      ),
    ];

    test('detecta coincidencia exacta por DNI con puntuación máxima', () {
      final matches = DuplicateCheckHelper.findLocalMatches(
        nombres: 'OTRO',
        apellidos: 'NOMBRE',
        dni: '71234567',
        departamento: 'LIMA',
        existing: samplePool,
      );

      expect(matches, hasLength(1));
      expect(matches.first.id, 'doc-1');
      expect(matches.first.score, 1.0);
      expect(matches.first.matchReason, contains('DNI'));
    });

    test('detecta nombre completo ignorando tildes y mayúsculas', () {
      final matches = DuplicateCheckHelper.findLocalMatches(
        nombres: 'Maria Elena',
        apellidos: 'Huaman Perez',
        dni: '99999999',
        departamento: 'Lima',
        existing: samplePool,
      );

      expect(matches, hasLength(1));
      expect(matches.first.id, 'doc-2');
      expect(matches.first.score, 0.95);
    });

    test('no arroja falsos positivos ante persona distinta', () {
      final matches = DuplicateCheckHelper.findLocalMatches(
        nombres: 'CARLOS ALBERTO',
        apellidos: 'MENDOZA ROJAS',
        dni: '12345678',
        departamento: 'AREQUIPA',
        existing: samplePool,
      );

      expect(matches, isEmpty);
    });
  });

  group('ExecutiveDashboardComponents Widgets', () {
    testWidgets('renderiza PeruInteractiveDonutCard, SintrapKpiCard, ReadingCallout y Stepper en escritorio y móvil',
        (tester) async {
      final insight = ExecutiveSummaryHelper.generate(
        activos: 120,
        localizados: 80,
        nuevos: 4,
      );

      Future<void> pumpAtSize(Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    PeruInteractiveDonutCard(
                      total: 200,
                      segments: const [
                        ExecutiveSegment(
                          label: 'Activos',
                          count: 120,
                          color: AppColors.errorColor,
                        ),
                        ExecutiveSegment(
                          label: 'Ubicados',
                          count: 80,
                          color: AppColors.successColor,
                        ),
                      ],
                    ),
                    const SintrapKpiCard(
                      title: 'Alertas Vigentes',
                      subtitle: 'Casos activos',
                      value: '120',
                      icon: Icons.campaign_rounded,
                      color: AppColors.errorColor,
                    ),
                    ExecutiveReadingCallout(insight: insight),
                    const ReportFormProgressStepper(
                      steps: [
                        ReportStepStatus(
                          number: '01',
                          label: 'Identificación',
                          isComplete: true,
                        ),
                        ReportStepStatus(
                          number: '02',
                          label: 'Rasgos',
                          isComplete: false,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      await pumpAtSize(const Size(1280, 800));
      expect(find.text('200'), findsOneWidget);
      expect(find.text('LECTURA EJECUTIVA'), findsOneWidget);
      expect(find.text('1 de 2 secciones (50%)'), findsOneWidget);

      await pumpAtSize(const Size(390, 844));
      expect(find.text('ALERTAS VIGENTES'), findsOneWidget);
    });
  });
}
