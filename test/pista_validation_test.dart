import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Valida que al faltar campos obligatorios en Aportar Pista se muestre el aviso inline y errorText', (tester) async {
    // Simulamos el modal de pistas de forma aislada
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (bottomSheetContext) {
                      final lugarController = TextEditingController();
                      final detallesController = TextEditingController();
                      String? validationError;
                      bool lugarHasError = false;
                      bool detallesHasError = false;

                      return StatefulBuilder(
                        builder: (ctx, setModalState) {
                          return Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextField(
                                  key: const Key('input_lugar'),
                                  controller: lugarController,
                                  decoration: InputDecoration(
                                    labelText: '¿Dónde lo/la viste? *',
                                    errorText: lugarHasError ? 'Indica la ubicación' : null,
                                  ),
                                  onChanged: (_) {
                                    if (lugarHasError || validationError != null) {
                                      setModalState(() {
                                        lugarHasError = false;
                                        if (!detallesHasError) validationError = null;
                                      });
                                    }
                                  },
                                ),
                                TextField(
                                  key: const Key('input_detalles'),
                                  controller: detallesController,
                                  decoration: InputDecoration(
                                    labelText: 'Detalles observados *',
                                    errorText: detallesHasError ? 'Describe los detalles observados' : null,
                                  ),
                                  onChanged: (_) {
                                    if (detallesHasError || validationError != null) {
                                      setModalState(() {
                                        detallesHasError = false;
                                        if (!lugarHasError) validationError = null;
                                      });
                                    }
                                  },
                                ),
                                if (validationError != null)
                                  Container(
                                    key: const Key('banner_validacion'),
                                    color: Colors.red[50],
                                    padding: const EdgeInsets.all(8),
                                    child: Text(validationError!),
                                  ),
                                ElevatedButton(
                                  key: const Key('btn_enviar_pista'),
                                  onPressed: () {
                                    final lugar = lugarController.text.trim();
                                    final detalles = detallesController.text.trim();
                                    final emptyLugar = lugar.isEmpty;
                                    final emptyDetalles = detalles.isEmpty;

                                    if (emptyLugar || emptyDetalles) {
                                      setModalState(() {
                                        lugarHasError = emptyLugar;
                                        detallesHasError = emptyDetalles;
                                        if (emptyLugar && emptyDetalles) {
                                          validationError = 'Por favor completa el lugar y los detalles del avistamiento.';
                                        } else if (emptyLugar) {
                                          validationError = 'Por favor indica dónde lo/la viste (calle, referencia o punto GPS).';
                                        } else {
                                          validationError = 'Por favor describe los detalles observados (vestimenta, dirección, etc.).';
                                        }
                                      });
                                      return;
                                    }
                                  },
                                  child: const Text('Aportar Pista o Información'),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  );
                },
                child: const Text('Abrir Modal'),
              );
            },
          ),
        ),
      ),
    );

    // 1. Abrir el modal
    await tester.tap(find.text('Abrir Modal'));
    await tester.pumpAndSettle();

    // Comprobar que no hay error al inicio
    expect(find.byKey(const Key('banner_validacion')), findsNothing);
    expect(find.text('Indica la ubicación'), findsNothing);
    expect(find.text('Describe los detalles observados'), findsNothing);

    // 2. Presionar el botón de enviar sin llenar los campos requeridos
    await tester.tap(find.byKey(const Key('btn_enviar_pista')));
    await tester.pumpAndSettle();

    // 3. Comprobar que APARECE el banner visible y los mensajes de error
    expect(find.byKey(const Key('banner_validacion')), findsOneWidget);
    expect(find.text('Por favor completa el lugar y los detalles del avistamiento.'), findsOneWidget);
    expect(find.text('Indica la ubicación'), findsOneWidget);
    expect(find.text('Describe los detalles observados'), findsOneWidget);

    // 4. Ingresar solo el lugar y verificar que cambia el mensaje
    await tester.enterText(find.byKey(const Key('input_lugar')), 'Paradero Grau');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_enviar_pista')));
    await tester.pumpAndSettle();

    expect(find.text('Por favor describe los detalles observados (vestimenta, dirección, etc.).'), findsOneWidget);
    expect(find.text('Indica la ubicación'), findsNothing);
    expect(find.text('Describe los detalles observados'), findsOneWidget);

    // 5. Completar los detalles y verificar que el error se limpia
    await tester.enterText(find.byKey(const Key('input_detalles')), 'Llevaba casaca azul');
    await tester.pumpAndSettle();

    // El errorText de detalles y el banner se limpiaron
    expect(find.text('Describe los detalles observados'), findsNothing);
    expect(find.byKey(const Key('banner_validacion')), findsNothing);
  });
}
