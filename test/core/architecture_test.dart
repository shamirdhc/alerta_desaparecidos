import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/core/architecture/architecture.dart';

void main() {
  group('Modern Architecture Components Tests', () {
    test('AppResult: handles success and failure with Dart 3 Pattern Matching', () {
      const AppResult<int> successResult = AppResult.success(42);
      expect(successResult.isSuccess, isTrue);
      expect(successResult.isFailure, isFalse);
      expect(successResult.dataOrNull, equals(42));
      expect(successResult.getOrDefault(0), equals(42));

      // Exhaustive switch expression
      final mapped = switch (successResult) {
        Success(:final data) => 'Data: $data',
        Failure(:final failure) => 'Error: ${failure.message}',
      };
      expect(mapped, equals('Data: 42'));

      // Test Failure
      const AppResult<int> failureResult = AppResult.failure(
        AppFailure.network(message: 'Sin conexión a internet'),
      );
      expect(failureResult.isSuccess, isFalse);
      expect(failureResult.isFailure, isTrue);
      expect(failureResult.dataOrNull, isNull);
      expect(failureResult.getOrDefault(100), equals(100));

      final failureMapped = switch (failureResult) {
        Success(:final data) => 'Data: $data',
        Failure(:final failure) => 'Error: ${failure.message}',
      };
      expect(failureMapped, equals('Error: Sin conexión a internet'));
    });

    test('AppResult.guard: catches exceptions and converts to Failure', () async {
      final result = await AppResult.guard<String>(() async {
        throw Exception('Fallo forzado en red');
      });

      expect(result.isFailure, isTrue);
      expect(result.failureOrNull, isA<UnknownFailure>());
      expect(result.failureOrNull?.message, contains('Fallo forzado en red'));
    });

    test('SmartMemoryCache: stores, retrieves with TTL and evicts LRU correctly', () async {
      final cache = SmartMemoryCache<String, String>(
        defaultTtl: const Duration(seconds: 2),
        maxCapacity: 2,
      );

      // 1. Set and Get
      cache.set('key1', 'valor1');
      expect(cache.get('key1'), equals('valor1'));
      expect(cache.hits, equals(1));

      // 2. Cache miss
      expect(cache.get('key_inexistente'), isNull);
      expect(cache.misses, equals(1));
      expect(cache.hitRatio, equals(50.0));

      // 3. LRU eviction with maxCapacity = 2
      cache.set('key2', 'valor2');
      // Touch key1
      cache.get('key1');
      // Insert 3rd item -> key2 was touched least recently, so key2 should be evicted!
      cache.set('key3', 'valor3');

      expect(cache.get('key1'), equals('valor1'));
      expect(cache.get('key3'), equals('valor3'));
      expect(cache.get('key2'), isNull); // key2 evicted!
    });

    test('SmartMemoryCache.getOrFetch: caches async result', () async {
      final cache = SmartMemoryCache<String, int>();
      int executionCount = 0;

      Future<int> expensiveOperation() async {
        executionCount++;
        return 999;
      }

      final res1 = await cache.getOrFetch('calc', expensiveOperation);
      final res2 = await cache.getOrFetch('calc', expensiveOperation);

      expect(res1, equals(999));
      expect(res2, equals(999));
      expect(executionCount, equals(1)); // Executed only once!
    });

    test('AppEventBus: publishes and receives domain events reactively', () async {
      final bus = AppEventBus();
      PistaAportadaEvent? receivedEvent;

      final sub = bus.on<PistaAportadaEvent>().listen((event) {
        receivedEvent = event;
      });

      bus.fire(PistaAportadaEvent(
        caseId: 'CASO_123',
        pistaId: 'PISTA_456',
        hasCoordinates: true,
      ));

      // Give stream microtask a cycle to dispatch
      await Future.delayed(const Duration(milliseconds: 50));

      expect(receivedEvent, isNotNull);
      expect(receivedEvent?.caseId, equals('CASO_123'));
      expect(receivedEvent?.pistaId, equals('PISTA_456'));
      expect(receivedEvent?.hasCoordinates, isTrue);

      await sub.cancel();
    });

    test('UiState: evaluates state flags correctly', () {
      const stateLoading = UiState<String>.loading(message: 'Cargando...');
      expect(stateLoading.isLoading, isTrue);
      expect(stateLoading.isSuccess, isFalse);

      const stateSuccess = UiState<String>.success('Datos cargados');
      expect(stateSuccess.isSuccess, isTrue);
      expect(stateSuccess.dataOrNull, equals('Datos cargados'));

      const stateError = UiState<String>.error('Error 500');
      expect(stateError.isError, isTrue);
      expect(stateError.dataOrNull, isNull);
    });
  });
}
