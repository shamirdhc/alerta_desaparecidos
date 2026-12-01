import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';
import 'package:alerta_desaparecidos/presentation/citizen/widgets/case_details/dynamic_afiche_card.dart';

void main() {
  final sampleActiveCase = Desaparecido(
    id: 'pnp_NDk4ODM4MTQ_',
    nombres: 'NIDIA GABRIELA',
    apellidos: 'BENITES QUISPE',
    fechaNacimiento: DateTime(2011, 5, 10),
    sexo: 'FEMENINO',
    dni: 'DEN-001',
    fechaDesaparicion: DateTime(2026, 11, 24),
    departamento: 'APURÍMAC',
    provincia: 'ANDAHUAYLAS',
    distrito: 'ANDAHUAYLAS',
    fotoUrl: '',
    imagenFichaUrl: '',
    unidadACargo: 'DEPINCRI ANDAHUAYLAS',
    detallesAdicionales: 'Caso de prueba',
    telefonoContacto: '114',
    fechaCreacion: DateTime(2026, 11, 25),
    estado: 'activo',
  );

  testWidgets(
      'DynamicAficheCard renders real case data with no hardcoded placeholder',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 720));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 330,
            child: DynamicAficheCard(
              desaparecido: sampleActiveCase,
              locationLabel: 'ANDAHUAYLAS, APURÍMAC',
              ageYears: 15,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('NIDIA GABRIELA BENITES QUISPE'), findsOneWidget);
    expect(find.textContaining('15 años'), findsOneWidget);
    expect(find.textContaining('MARÍA FERNANDA FLORES'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DynamicAficheCard handles long names and compact preview mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    final longNameFoundCase = Desaparecido(
      id: 'pnp_long',
      nombres: 'MARIA DEL CARMEN ELIZABETH',
      apellidos: 'CHUQUIHUANCAHUAMÁN VILLANUEVA DE LOS RÍOS',
      sexo: 'FEMENINO',
      dni: '',
      fechaDesaparicion: DateTime(2026, 11, 20),
      departamento: 'CUSCO',
      provincia: 'CUSCO',
      distrito: 'SAN SEBASTIÁN',
      fotoUrl: '',
      unidadACargo: 'PNP',
      detallesAdicionales: '',
      telefonoContacto: '114',
      fechaCreacion: DateTime(2026, 11, 21),
      estado: 'encontrado',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.25)),
          child: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 330,
                  child: DynamicAficheCard(
                    desaparecido: longNameFoundCase,
                    locationLabel: 'SAN SEBASTIÁN, CUSCO',
                    ageYears: 32,
                  ),
                ),
                const SizedBox(height: 12),
                DynamicAficheCard(
                  desaparecido: longNameFoundCase,
                  locationLabel: 'SAN SEBASTIÁN, CUSCO',
                  ageYears: 32,
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('PERSONA UBICADA CON ÉXITO'), findsNWidgets(2));
    expect(find.textContaining('MARÍA FERNANDA FLORES'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
