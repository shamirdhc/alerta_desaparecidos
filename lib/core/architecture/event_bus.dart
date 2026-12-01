import 'dart:async';

/// ============================================================================
/// 📡 REACTIVE DOMAIN EVENT BUS (DESACOPLAMIENTO DE COMPONENTES)
/// ============================================================================
/// Permite que diferentes partes de la aplicación (UI, servicios de segundo plano,
/// moderador de IA, notificaciones) se comuniquen sin acoplarse directamente.
/// Implementa el patrón Observer mediante Streams tipados de Dart.

class AppEventBus {
  static final AppEventBus _instance = AppEventBus._internal();
  factory AppEventBus() => _instance;
  AppEventBus._internal();

  final StreamController<AppDomainEvent> _controller =
      StreamController<AppDomainEvent>.broadcast();

  /// Publica un evento de dominio al bus global
  void fire(AppDomainEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  /// Suscribe a eventos de un tipo específico [T]
  Stream<T> on<T extends AppDomainEvent>() {
    return _controller.stream.where((event) => event is T).cast<T>();
  }

  /// Cierra el stream (generalmente en pruebas o teardown)
  void dispose() {
    _controller.close();
  }
}

/// ============================================================================
/// 🏷️ JERARQUÍA DE EVENTOS DE DOMINIO DEL ECOSISTEMA PNP
/// ============================================================================
abstract class AppDomainEvent {
  final DateTime timestamp = DateTime.now();
}

/// Disparado cuando un ciudadano aporta una pista o comentario verificado
class PistaAportadaEvent extends AppDomainEvent {
  final String caseId;
  final String pistaId;
  final bool hasCoordinates;

  PistaAportadaEvent({
    required this.caseId,
    required this.pistaId,
    this.hasCoordinates = false,
  });
}

/// Disparado cuando la Policía actualiza el estado de un caso (e.g. "Ubicado")
class CasoActualizadoEvent extends AppDomainEvent {
  final String caseId;
  final String nuevoEstado;

  CasoActualizadoEvent({
    required this.caseId,
    required this.nuevoEstado,
  });
}

/// Disparado cuando se genera o actualiza un Carnet SOS de Mi Familia Segura
class CarnetSosGeneradoEvent extends AppDomainEvent {
  final String familiarId;
  final String nombreCompleto;

  CarnetSosGeneradoEvent({
    required this.familiarId,
    required this.nombreCompleto,
  });
}

/// Disparado cuando el sistema OTA detecta una nueva versión disponible
class NuevaVersionDisponibleEvent extends AppDomainEvent {
  final String version;
  final int buildNumber;

  NuevaVersionDisponibleEvent({
    required this.version,
    required this.buildNumber,
  });
}
