import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/peru_puzzle_map_card.dart';
import 'package:alerta_desaparecidos/services/peru_department_stats_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PeruPuzzleMap 25 Jurisdictions & Stats', () {
    test('loads exact 24 departments + Callao geometry and seed baseline', () async {
      final geo = await PeruDepartmentStatsService.loadPuzzleGeometry();
      expect(geo.pieces.length, equals(25));
      expect(geo.byKey.containsKey('CALLAO'), isTrue);
      expect(geo.byKey.containsKey('APURÍMAC'), isTrue);
      for (final piece in geo.pieces) {
        expect(piece.rings, isNotEmpty);
      }

      final seed = await PeruDepartmentStatsService.loadSeedBaseline();
      expect(seed.departamentos.length, equals(25));
      expect(seed.nacional.activos, greaterThan(0));
      expect(seed.nacional.ubicadosAnio, greaterThan(0));
      expect(seed.nacional.amberActivos, greaterThan(0));

      final merged = PeruDepartmentStatsService.mergeAmberFromBaseline(
        PeruDepartmentStatsService.emptySnapshot(),
        seed,
      );
      expect(merged.nacional.amberActivos, equals(seed.nacional.amberActivos));

      expect(
        PeruDepartmentStatsService.normalizeToCanonical('PROVINCIA CONSTITUCIONAL DEL CALLAO'),
        equals('CALLAO'),
      );
      expect(
        PeruDepartmentStatsService.normalizeToCanonical('APURIMAC'),
        equals('APURÍMAC'),
      );
      expect(
        PeruDepartmentStatsService.normalizeToCanonical('CUZCO'),
        equals('CUSCO'),
      );
    });

    testWidgets('defaults to user department (Apurímac), updates legend on Callao pill tap and ComboBox change', (tester) async {
      final geo = await tester.runAsync(() => PeruDepartmentStatsService.loadPuzzleGeometry());
      final seed = await tester.runAsync(() => PeruDepartmentStatsService.loadSeedBaseline());
      expect(geo, isNotNull);
      expect(seed, isNotNull);
      String? currentSelection = 'APURÍMAC';

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) {
                  return PeruPuzzleMapSection(
                    snapshot: seed!,
                    selectedDepartment: currentSelection,
                    userHomeDepartment: 'APURÍMAC',
                    onSelectDepartment: (dep) {
                      setState(() => currentSelection = dep);
                    },
                    onExploreActiveTap: () {},
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Permitir microtasks y animación de elevación
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Apurímac'), findsOneWidget);
      expect(find.text('TU DEPARTAMENTO'), findsOneWidget);
      expect(find.text('Desaparecidos activos'), findsOneWidget);
      expect(find.text('Ubicados en ${seed!.anioActual}'), findsOneWidget);
      expect(find.text('Ver desaparecidos en Apurímac'), findsOneWidget);

      // Tocando el chip táctil del Callao actualiza pieza seleccionada, ComboBox y leyenda
      final callaoChip = find.byKey(const Key('callao_puzzle_chip'));
      expect(callaoChip, findsOneWidget);
      await tester.ensureVisible(callaoChip);
      await tester.tap(callaoChip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(currentSelection, equals('CALLAO'));
      expect(find.text('Jurisdicción CALLAO • Corte acumulado ${seed.anioActual}'), findsOneWidget);
      expect(find.text('LEYENDA REGIONAL'), findsOneWidget);
      expect(find.text('Ver desaparecidos en Callao'), findsOneWidget);

      // Tocando directamente sobre el polígono de LORETO en el rompecabezas 3D
      final canvasFinder = find.byKey(const Key('peru_puzzle_canvas'));
      await tester.ensureVisible(canvasFinder);
      final box = tester.renderObject<RenderBox>(canvasFinder);
      final topLeft = box.localToGlobal(Offset.zero);
      final size = box.size;
      const pad = 16.0;
      final availW = (size.width - pad * 2).clamp(40.0, 2000.0);
      final availH = (size.height - pad * 2).clamp(40.0, 2000.0);
      final scale = (availW / geo!.viewBoxWidth) < (availH / geo.viewBoxHeight)
          ? (availW / geo.viewBoxWidth)
          : (availH / geo.viewBoxHeight);
      final drawnW = geo.viewBoxWidth * scale;
      final drawnH = geo.viewBoxHeight * scale;
      final extraLeftRoom = ((size.width - drawnW) * 0.18).clamp(0.0, 22.0);
      final offsetX = (size.width - drawnW) / 2 + extraLeftRoom;
      final offsetY = (size.height - drawnH) / 2 + 2.0;

      final loretoCenter = geo.byKey['LORETO']!.center;
      final loretoGlobal = Offset(
        topLeft.dx + loretoCenter.dx * scale + offsetX,
        topLeft.dy + loretoCenter.dy * scale + offsetY,
      );
      await tester.tapAt(loretoGlobal);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(currentSelection, equals('LORETO'));
      expect(find.text('Jurisdicción LORETO • Corte acumulado ${seed.anioActual}'), findsOneWidget);
      expect(find.text('Ver desaparecidos en Loreto'), findsOneWidget);

      // Cambiando mediante el ComboBox de Loreto -> Piura (desplegado bajo Loreto en el menú)
      final dropdownBtn = find.byType(DropdownButton<String>);
      await tester.ensureVisible(dropdownBtn);
      await tester.pump();
      await tester.tap(dropdownBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final piuraMenuItem = find.text('Piura', skipOffstage: false).last;
      await tester.ensureVisible(piuraMenuItem);
      await tester.pump();
      await tester.tap(piuraMenuItem);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(currentSelection, equals('PIURA'));
      expect(find.text('Jurisdicción PIURA • Corte acumulado ${seed.anioActual}'), findsOneWidget);

      // Volviendo a vista nacional desde el chip rápido
      final nationalChip = find.byKey(const Key('national_puzzle_chip'));
      await tester.ensureVisible(nationalChip);
      await tester.tap(nationalChip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(currentSelection, isNull);
      expect(find.text('Todo el Perú'), findsOneWidget);
      expect(find.text('VISTA NACIONAL'), findsOneWidget);
    });
  });
}
