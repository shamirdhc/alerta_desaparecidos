import 'package:alerta_desaparecidos/common/failure.dart';
import 'package:alerta_desaparecidos/common/state_enum.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/core/performance/adaptive_performance_service.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';
import 'package:alerta_desaparecidos/domain/entities/historial_encontrado.dart';
import 'package:alerta_desaparecidos/domain/entities/paginated_response.dart';
import 'package:alerta_desaparecidos/domain/enums.dart';
import 'package:alerta_desaparecidos/domain/repositories/desaparecido_repository.dart';
import 'package:alerta_desaparecidos/domain/use_cases/obtener_desaparecidos_use_case.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_found_view_model.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_missing_view_model.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/executive_dashboard_components.dart';
import 'package:alerta_desaparecidos/services/cem_service.dart';
import 'package:alerta_desaparecidos/services/comisaria_matcher_service.dart';
import 'package:alerta_desaparecidos/services/mi_familia_service.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _GetCallRecord {
  final MissingFilter filter;
  final int? limit;
  final int? offset;
  final String? searchQuery;

  const _GetCallRecord({
    required this.filter,
    this.limit,
    this.offset,
    this.searchQuery,
  });
}

class _FakeDesaparecidoRepository implements DesaparecidoRepository {
  final Future<Either<Failure, PaginatedResponse<Desaparecido>>> Function(
    _GetCallRecord call,
  ) onGetDesaparecidos;
  final List<_GetCallRecord> calls = [];

  _FakeDesaparecidoRepository(this.onGetDesaparecidos);

  @override
  Future<Either<Failure, PaginatedResponse<Desaparecido>>> getDesaparecidos({
    MissingFilter filter = MissingFilter.active,
    int? limit,
    Desaparecido? lastDesaparecido,
    String? searchQuery,
    String? departamento,
    String? provincia,
    int? offset,
  }) {
    final record = _GetCallRecord(
      filter: filter,
      limit: limit,
      offset: offset,
      searchQuery: searchQuery,
    );
    calls.add(record);
    return onGetDesaparecidos(record);
  }

  @override
  Future<Either<Failure, List<Desaparecido>>> getAllDesaparecidos() async =>
      const Right([]);

  @override
  Future<Either<Failure, Desaparecido?>> getDesaparecidoById(String id) async =>
      const Right(null);

  @override
  Future<Either<Failure, List<HistorialEncontrado>>> getHistorialEncontrados({
    String? policiaId,
    String? desaparecidoId,
    DateTime? fechaInicio,
    DateTime? fechaFin,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, void>> guardarHistorialEncontrado(
    HistorialEncontrado historial,
  ) async =>
      const Right(null);

  @override
  Future<Either<Failure, void>> marcarComoEncontrado(
    String desaparecidoId, {
    DateTime? fechaEncontrado,
    String? encontradoDetalles,
  }) async =>
      const Right(null);

  @override
  Future<Either<Failure, void>> markCaseAsFound(
    String caseId,
    String details,
  ) async =>
      const Right(null);

  @override
  Future<Either<Failure, void>> reportDesaparecido(
    Desaparecido desaparecido,
  ) async =>
      const Right(null);
}

Desaparecido _makePerson(
  String id, {
  String nombres = 'Persona',
  String apellidos = 'Prueba',
  String? dni,
  String? departamento = 'LIMA',
  String estado = 'activo',
}) {
  return Desaparecido(
    id: id,
    nombres: nombres,
    apellidos: apellidos,
    dni: dni,
    departamento: departamento,
    estado: estado,
    fotoUrl: 'https://example.com/fotos/$id.jpg',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AdaptivePerformanceService.instance.setTestTier(PerformanceTier.medium);
  });

  group('Audit Regression Suite', () {
    test('ViewFoundViewModel advances offset on loadMoreFoundPeople and deduplicates in O(1)', () async {
      final repo = _FakeDesaparecidoRepository((call) async {
        final start = call.offset ?? 0;
        if (start == 0) {
          final page1 = List.generate(
            40,
            (i) => _makePerson('found-$i', nombres: 'Juan $i', estado: 'encontrado'),
          );
          return Right(PaginatedResponse(data: page1, totalCount: 60, hasMore: true));
        }
        // Incluya 1 registro duplicado en frontera + 20 nuevos registros
        final page2 = [
          _makePerson('found-39', nombres: 'Juan 39', estado: 'encontrado'),
          ...List.generate(
            20,
            (i) => _makePerson('found-${40 + i}', nombres: 'Juan ${40 + i}', estado: 'encontrado'),
          ),
        ];
        return Right(PaginatedResponse(data: page2, totalCount: 60, hasMore: false));
      });

      final vm = ViewFoundViewModel(ObtenerDesaparecidosUseCase(repo));
      await vm.getFoundPeople(forceRefresh: true);
      expect(repo.calls.last.offset, equals(0));
      expect(repo.calls.last.filter, equals(MissingFilter.found));
      expect(vm.desaparecidos.length, equals(40));

      await vm.loadMoreFoundPeople();
      expect(repo.calls.last.offset, equals(40));
      expect(vm.desaparecidos.length, equals(60));
      expect(vm.hasMoreData, isFalse);
    });

    test('ViewMissingViewModel preserves MissingFilter.found across error retry and deduplicates by id/dni', () async {
      var attempt = 0;
      final repo = _FakeDesaparecidoRepository((call) async {
        attempt++;
        if (attempt == 1) {
          return const Left(NetworkFailure('Sin conexión temporal'));
        }
        return Right(
          PaginatedResponse(
            data: [
              _makePerson('m-1', nombres: 'Maria', apellidos: 'Perez', dni: '12345678', estado: 'encontrado'),
              _makePerson('m-1', nombres: 'Maria', apellidos: 'Perez', dni: '12345678', estado: 'encontrado'),
              _makePerson('m-2', nombres: 'Maria', apellidos: 'Perez', dni: '12345678', estado: 'encontrado'),
              _makePerson('m-3', nombres: 'Carlos', apellidos: 'Soto', dni: '87654321', estado: 'encontrado'),
            ],
            totalCount: 2,
            hasMore: false,
          ),
        );
      });

      final vm = ViewMissingViewModel(ObtenerDesaparecidosUseCase(repo));
      await vm.getMissingPeople(forceRefresh: true, status: 'encontrado');
      expect(vm.state, equals(RequestState.Error));
      expect(repo.calls.first.filter, equals(MissingFilter.found));

      // Reintento incremental sin pasar `status` nuevamente
      await vm.getMissingPeople(forceRefresh: false);
      expect(vm.state, equals(RequestState.Loaded));
      expect(repo.calls.last.filter, equals(MissingFilter.found));
      expect(vm.desaparecidos.length, equals(2));
    });

    test('ComisariaMatcherService and CemService handle concurrent initialization safely via isolates', () async {
      await Future.wait([
        ComisariaMatcherService.inicializar(),
        ComisariaMatcherService.inicializar(),
        ComisariaMatcherService.inicializar(),
      ]);
      expect(ComisariaMatcherService.catalogoComisarias, isNotEmpty);

      final cemResults = await Future.wait([
        CemService.inicializar(),
        CemService.inicializar(),
      ]);
      expect(cemResults[0], isNotEmpty);
      expect(cemResults[0].length, equals(cemResults[1].length));
    });

    testWidgets('ExecutiveSkeletonCard stops repeating shimmer animation on low-tier devices', (tester) async {
      AdaptivePerformanceService.instance.setTestTier(PerformanceTier.low);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: ExecutiveSkeletonCard(height: 80),
          ),
        ),
      );

      // En gama baja, repeatIfAmbient no crea ticker infinito, así que pumpAndSettle debe completar
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      expect(find.byType(ExecutiveSkeletonCard), findsOneWidget);
    });

    test('FamiliarProfile memoizes decodedFotoBytes and safely handles malformed Base64', () {
      const valid1x1Png =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

      final profile = FamiliarProfile(
        id: 'fam-1',
        nombreCompleto: 'Ana Torres',
        parentesco: 'Hija',
        edad: 8,
        fotoBase64: valid1x1Png,
      );

      final firstRead = profile.decodedFotoBytes;
      final secondRead = profile.decodedFotoBytes;
      expect(firstRead, isNotNull);
      expect(firstRead, isNotEmpty);
      expect(identical(firstRead, secondRead), isTrue);

      final corrupted = FamiliarProfile(
        id: 'fam-bad',
        nombreCompleto: 'Pedro Ramos',
        parentesco: 'Padre',
        edad: 74,
        fotoBase64: '%%%base64-corrupto%%%',
      );
      expect(corrupted.decodedFotoBytes, isNull);
    });
  });
}
