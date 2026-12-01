import 'dart:async';

/// ============================================================================
/// 🛡️ MODERN APP RESULT & ERROR HANDLING PATTERN (DART 3 SEALED HIERARCHY)
/// ============================================================================
/// Proporciona un manejo de errores funcional, tipado y exhaustivo en tiempo de
/// compilación. Elimina el uso indiscriminado de try/catch en capas de UI
/// forzando a la aplicación a manejar tanto los casos de éxito como los fallos.

sealed class AppResult<T> {
  const AppResult();

  /// Fábrica de conveniencia para un resultado exitoso
  const factory AppResult.success(T data) = Success<T>;

  /// Fábrica de conveniencia para un fallo tipado
  const factory AppResult.failure(AppFailure failure) = Failure<T>;

  /// Helpers booleanos de estado
  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  /// Extrae los datos o devuelve null si ocurrió un fallo
  T? get dataOrNull => switch (this) {
    Success(:final data) => data,
    Failure() => null,
  };

  /// Extrae el fallo o devuelve null si fue exitoso
  AppFailure? get failureOrNull => switch (this) {
    Success() => null,
    Failure(:final failure) => failure,
  };

  /// Extrae el dato o lanza una excepción en caso de fallo
  T getOrThrow() => switch (this) {
    Success(:final data) => data,
    Failure(:final failure) => throw failure,
  };

  /// Extrae el dato o un valor por defecto si ocurrió un fallo
  T getOrDefault(T defaultValue) => switch (this) {
    Success(:final data) => data,
    Failure() => defaultValue,
  };

  /// Transforma el dato si es exitoso mediante una función de mapeo
  AppResult<R> map<R>(R Function(T data) transform) => switch (this) {
    Success(:final data) => AppResult.success(transform(data)),
    Failure(:final failure) => AppResult.failure(failure),
  };

  /// Procesa ambos casos de forma exhaustiva
  R fold<R>({
    required R Function(T data) onSuccess,
    required R Function(AppFailure failure) onFailure,
  }) => switch (this) {
    Success(:final data) => onSuccess(data),
    Failure(:final failure) => onFailure(failure),
  };

  /// Ejecuta un bloque asíncrono y lo encapsula automáticamente en [AppResult]
  static Future<AppResult<R>> guard<R>(Future<R> Function() action) async {
    try {
      final value = await action();
      return AppResult.success(value);
    } on AppFailure catch (f) {
      return AppResult.failure(f);
    } catch (e, stackTrace) {
      return AppResult.failure(
        AppFailure.unknown(
          message: e.toString(),
          originalException: e,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  /// Ejecuta un bloque síncrono y lo encapsula en [AppResult]
  static AppResult<R> guardSync<R>(R Function() action) {
    try {
      final value = action();
      return AppResult.success(value);
    } on AppFailure catch (f) {
      return AppResult.failure(f);
    } catch (e, stackTrace) {
      return AppResult.failure(
        AppFailure.unknown(
          message: e.toString(),
          originalException: e,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}

/// Representa una operación completada con éxito
final class Success<T> extends AppResult<T> {
  final T data;
  const Success(this.data);

  @override
  String toString() => 'Success($data)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Success<T> && other.data == data);

  @override
  int get hashCode => data.hashCode;
}

/// Representa una operación que falló con un [AppFailure] tipado
final class Failure<T> extends AppResult<T> {
  final AppFailure failure;
  const Failure(this.failure);

  @override
  String toString() => 'Failure($failure)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Failure<T> && other.failure == failure);

  @override
  int get hashCode => failure.hashCode;
}

/// ============================================================================
/// 🚨 JERARQUÍA SELLADA DE FALLOS DEL SISTEMA (APP FAILURES)
/// ============================================================================
sealed class AppFailure implements Exception {
  final String message;
  final String? code;
  final Object? originalException;
  final StackTrace? stackTrace;

  const AppFailure({
    required this.message,
    this.code,
    this.originalException,
    this.stackTrace,
  });

  const factory AppFailure.network({
    String message,
    String? code,
    Object? originalException,
  }) = NetworkFailure;

  const factory AppFailure.server({
    String message,
    String? code,
    Object? originalException,
  }) = ServerFailure;

  const factory AppFailure.auth({
    String message,
    String? code,
    Object? originalException,
  }) = AuthFailure;

  const factory AppFailure.notFound({
    String message,
    String? code,
  }) = NotFoundFailure;

  const factory AppFailure.validation({
    required String message,
    String? field,
  }) = ValidationFailure;

  const factory AppFailure.cache({
    String message,
    Object? originalException,
  }) = CacheFailure;

  const factory AppFailure.unknown({
    required String message,
    Object? originalException,
    StackTrace? stackTrace,
  }) = UnknownFailure;

  @override
  String toString() => '$runtimeType(message: $message, code: $code)';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message = 'Error de conectividad. Operando en modo Offline-First.',
    super.code = 'NETWORK_ERROR',
    super.originalException,
  });
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    super.message = 'Error de comunicación con el servidor central.',
    super.code = 'SERVER_ERROR',
    super.originalException,
  });
}

final class AuthFailure extends AppFailure {
  const AuthFailure({
    super.message = 'No se cuenta con las credenciales o permisos suficientes.',
    super.code = 'AUTH_ERROR',
    super.originalException,
  });
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({
    super.message = 'El registro o caso solicitado no fue encontrado.',
    super.code = 'NOT_FOUND',
  });
}

final class ValidationFailure extends AppFailure {
  final String? field;
  const ValidationFailure({
    required super.message,
    this.field,
    super.code = 'VALIDATION_ERROR',
  });
}

final class CacheFailure extends AppFailure {
  const CacheFailure({
    super.message = 'Fallo en la persistencia local o lectura de base de datos interna.',
    super.code = 'CACHE_ERROR',
    super.originalException,
  });
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({
    required super.message,
    super.originalException,
    super.stackTrace,
    super.code = 'UNKNOWN',
  });
}
