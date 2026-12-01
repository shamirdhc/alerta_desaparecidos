import 'device_capability_snapshot.dart';
import 'device_capability_probe_stub.dart'
    if (dart.library.js_interop) 'device_capability_probe_web.dart'
    if (dart.library.io) 'device_capability_probe_io.dart';

/// Obtiene las capacidades reales del dispositivo actual sin bloquear el arranque de UI.
Future<DeviceHardwareSnapshot> probeDeviceHardware() =>
    platformProbeDeviceHardware();
