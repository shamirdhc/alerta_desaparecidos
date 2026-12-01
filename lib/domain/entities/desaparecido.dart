import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class Desaparecido extends Equatable {
  final String? id;
  // final String nombreCompleto; // Eliminado
  final String nombres; // Nuevo campo
  final String apellidos; // Nuevo campo
  final String? sexo;
  final String? dni;
  final String? telefonoContacto;
  final DateTime? fechaNacimiento; // <<< ASEGÚRATE DE TENER ESTA LÍNEA
  final DateTime? fechaDesaparicion;
  final String? departamento; // Cambiado de GeoPoint a campos específicos
  final String? provincia;
  final String? distrito;
  final String? detallesAdicionales;
  final String? _estado;
  final DateTime? fechaEncontrado;
  final String? encontradoDetalles; // NUEVO CAMPO AGREGADO
  final String? fotoUrl;
  final String? imagenFichaUrl;
  final String? portalUrl;
  final String? notaAlertaUrl;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;
  final String? tipoAlerta; // 'AMBER', 'NOTA_MENOR', 'NOTA_MUJER', 'NOTA_HOMBRE', etc.
  final DateTime? amberActivadaEn;
  final DateTime? amberExpiraEn;
  // Campos de Jerarquía Policial y Unidad a Cargo
  final String? unidadACargo;
  final String? depitptimId;
  final String? depitptimNombre;
  final String? unidadRegistradora;
  final DateTime? fechaReasignacionDepitptim;
  final int? commentsCount;

  const Desaparecido({
    this.id,
    // required this.nombreCompleto, // Eliminado
    required this.nombres, // Nuevo campo
    required this.apellidos, // Nuevo campo
    this.sexo,
    this.dni,
    this.telefonoContacto,
    this.fechaNacimiento,
    this.fechaDesaparicion,
    this.departamento, // Nuevo campo
    this.provincia, // Nuevo campo
    this.distrito, // Nuevo campo
    this.detallesAdicionales,
    String? estado,
    this.fechaEncontrado,
    this.encontradoDetalles, // NUEVO CAMPO AGREGADO
    this.fotoUrl,
    this.imagenFichaUrl,
    this.portalUrl,
    this.notaAlertaUrl,
    this.fechaCreacion,
    this.fechaActualizacion,
    this.tipoAlerta,
    this.amberActivadaEn,
    this.amberExpiraEn,
    this.unidadACargo,
    this.depitptimId,
    this.depitptimNombre,
    this.unidadRegistradora,
    this.fechaReasignacionDepitptim,
    this.commentsCount,
  }) : _estado = estado ?? 'activo';

  String? get estado => _estado;
  bool get tieneFoto => fotoUrl != null && fotoUrl!.trim().isNotEmpty;
  bool get tieneFicha => imagenFichaUrl != null && imagenFichaUrl!.trim().isNotEmpty;

  /// Determina si el caso corresponde formalmente a una Alerta AMBER / Alerta de Emergencia
  /// bajo el Decreto Legislativo N° 1428 (Máxima difusión pública nacional en portal PNP).
  bool get isAlertaAmber {
    if (tipoAlerta != null && tipoAlerta!.trim().isNotEmpty) {
      return tipoAlerta!.trim().toUpperCase() == 'AMBER';
    }
    if (portalUrl != null && portalUrl!.contains('/alerta/')) {
      return true;
    }
    if (detallesAdicionales != null) {
      final det = detallesAdicionales!.toLowerCase();
      if (det.contains('alerta amber') || det.contains('alerta de emergencia')) {
        return true;
      }
    }
    return false;
  }

  /// Indica si el género registrado es estrictamente femenino.
  bool get isFemenino {
    final s = (sexo ?? '').trim().toLowerCase();
    return s == 'femenino' || s == 'f' || s == 'mujer';
  }

  /// Indica si el género registrado es estrictamente masculino.
  bool get isMasculino {
    final s = (sexo ?? '').trim().toLowerCase();
    return s == 'masculino' || s == 'm' || s == 'hombre';
  }

  /// Indica si la Alerta AMBER está activa (no ubicada) y dentro de su vigencia de 3 días.
  bool get isAmberVigente {
    if (!isAlertaAmber) return false;
    final st = (_estado ?? 'activo').trim().toLowerCase();
    if (st != 'activo') return false;
    final now = DateTime.now();
    if (amberExpiraEn != null) {
      return !now.isAfter(amberExpiraEn!);
    }
    if (amberActivadaEn != null) {
      return now.difference(amberActivadaEn!).inHours <= 72;
    }
    if (fechaDesaparicion != null) {
      return now.difference(fechaDesaparicion!).inDays <= 3;
    }
    return true;
  }

  /// Indica si es menor de edad cronológico (menor de 18 años).
  bool get isMenor => (edadCalculada != null && edadCalculada! > 0 && edadCalculada! < 18);

  /// URL canónica al portal oficial de la PNP distinguiendo Alerta AMBER de Nota de Alerta ordinaria
  String get urlNotaAlertaOficial {
    final rawCode = (id?.replaceFirst('pnp_', '').replaceAll('_', '') ?? '').trim();
    final formattedCode = rawCode.isNotEmpty
        ? (rawCode.toLowerCase().endsWith('%3d') ? rawCode : '$rawCode%3d')
        : '';
    if (isAlertaAmber) {
      if (portalUrl != null && portalUrl!.trim().isNotEmpty) return portalUrl!;
      if (formattedCode.isNotEmpty) {
        return 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/$formattedCode';
      }
    }
    if (notaAlertaUrl != null && notaAlertaUrl!.trim().isNotEmpty) {
      return notaAlertaUrl!;
    }
    if (portalUrl != null && portalUrl!.trim().isNotEmpty) {
      return portalUrl!;
    }
    final rawDni = (dni ?? rawCode).trim();
    final isHombre = (sexo ?? '').trim().toLowerCase() == 'masculino';
    final path = isMenor
        ? 'nota_alerta_menor'
        : (isHombre ? 'nota_alerta_hombre' : 'nota_alerta_mujer');
    if (rawDni.isNotEmpty) {
      return 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/$path?id=$rawDni';
    }
    return 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/Buscar';
  }

  /// Retorna la edad calculada ya sea desde fechaNacimiento o extrayéndola
  /// automáticamente desde detallesAdicionales ("Edad: XX años").
  int? get edadCalculada {
    int? ageFromDetalles;
    if (detallesAdicionales != null && detallesAdicionales!.isNotEmpty) {
      final match = RegExp(r'Edad:\s*(\d+)', caseSensitive: false).firstMatch(detallesAdicionales!);
      if (match != null) {
        final parsed = int.tryParse(match.group(1)!);
        if (parsed != null && parsed >= 0 && parsed <= 120) {
          ageFromDetalles = parsed;
        }
      }
    }

    if (fechaNacimiento != null) {
      final now = DateTime.now();
      int age = now.year - fechaNacimiento!.year;
      if (now.month < fechaNacimiento!.month ||
          (now.month == fechaNacimiento!.month && now.day < fechaNacimiento!.day)) {
        age--;
      }
      // Si la fecha de nacimiento da <= 0 pero en detalles viene una edad válida, preferir detalles
      if (age <= 0 && ageFromDetalles != null && ageFromDetalles > 0) {
        return ageFromDetalles;
      }
      // Si la fecha de nacimiento es de este año o futura (posible error de importación)
      if (fechaNacimiento!.year >= now.year && ageFromDetalles != null) {
        return ageFromDetalles;
      }
      if (age > 0 && age <= 120) return age;
      if (age == 0) {
        if (ageFromDetalles != null) return ageFromDetalles;
        // Solo retornar 0 si nació en los últimos 365 días (lactante)
        if (fechaNacimiento!.isAfter(DateTime(now.year - 1))) {
          return 0;
        }
      }
    }
    return ageFromDetalles;
  }

  Desaparecido copyWith({
    String? id,
    // String? nombreCompleto, // Eliminado
    String? nombres, // Nuevo campo
    String? apellidos, // Nuevo campo
    String? sexo,
    String? dni,
    String? telefonoContacto,
    DateTime? fechaNacimiento,
    DateTime? fechaDesaparicion,
    String? departamento,
    String? provincia,
    String? distrito,
    String? detallesAdicionales,
    String? estado,
    DateTime? fechaEncontrado,
    String? encontradoDetalles, // NUEVO CAMPO AGREGADO
    String? fotoUrl,
    String? imagenFichaUrl,
    String? portalUrl,
    String? notaAlertaUrl,
    DateTime? fechaCreacion,
    DateTime? fechaActualizacion,
    String? tipoAlerta,
    DateTime? amberActivadaEn,
    DateTime? amberExpiraEn,
    String? unidadACargo,
    String? depitptimId,
    String? depitptimNombre,
    String? unidadRegistradora,
    DateTime? fechaReasignacionDepitptim,
    int? commentsCount,
  }) {
    return Desaparecido(
      id: id ?? this.id,
      // nombreCompleto: nombreCompleto ?? this.nombreCompleto, // Eliminado
      nombres: nombres ?? this.nombres, // Nuevo campo
      apellidos: apellidos ?? this.apellidos, // Nuevo campo
      sexo: sexo ?? this.sexo,
      dni: dni ?? this.dni,
      telefonoContacto: telefonoContacto ?? this.telefonoContacto,
      fechaNacimiento: fechaNacimiento ?? this.fechaNacimiento,
      fechaDesaparicion: fechaDesaparicion ?? this.fechaDesaparicion,
      departamento: departamento ?? this.departamento,
      provincia: provincia ?? this.provincia,
      distrito: distrito ?? this.distrito,
      detallesAdicionales: detallesAdicionales ?? this.detallesAdicionales,
      estado: estado ?? _estado,
      fechaEncontrado: fechaEncontrado ?? this.fechaEncontrado,
      encontradoDetalles:
          encontradoDetalles ?? this.encontradoDetalles, // NUEVO CAMPO AGREGADO
      fotoUrl: fotoUrl ?? this.fotoUrl,
      imagenFichaUrl: imagenFichaUrl ?? this.imagenFichaUrl,
      portalUrl: portalUrl ?? this.portalUrl,
      notaAlertaUrl: notaAlertaUrl ?? this.notaAlertaUrl,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaActualizacion: fechaActualizacion ?? this.fechaActualizacion,
      tipoAlerta: tipoAlerta ?? this.tipoAlerta,
      amberActivadaEn: amberActivadaEn ?? this.amberActivadaEn,
      amberExpiraEn: amberExpiraEn ?? this.amberExpiraEn,
      unidadACargo: unidadACargo ?? this.unidadACargo,
      depitptimId: depitptimId ?? this.depitptimId,
      depitptimNombre: depitptimNombre ?? this.depitptimNombre,
      unidadRegistradora: unidadRegistradora ?? this.unidadRegistradora,
      fechaReasignacionDepitptim:
          fechaReasignacionDepitptim ?? this.fechaReasignacionDepitptim,
      commentsCount: commentsCount ?? this.commentsCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      // 'nombre_completo': nombreCompleto, // Eliminado
      'nombres': nombres, // Nuevo campo
      'apellidos': apellidos, // Nuevo campo
      'sexo': sexo,
      'dni': dni,
      'telefono_contacto': telefonoContacto,
      'fecha_nacimiento':
          fechaNacimiento != null ? Timestamp.fromDate(fechaNacimiento!) : null,
      'fecha_desaparicion':
          fechaDesaparicion != null
              ? Timestamp.fromDate(fechaDesaparicion!)
              : null,
      'departamento': departamento, // Nuevo campo
      'provincia': provincia, // Nuevo campo
      'distrito': distrito, // Nuevo campo
      'detalles_adicionales': detallesAdicionales,
      'estado': _estado,
      'fecha_encontrado':
          fechaEncontrado != null ? Timestamp.fromDate(fechaEncontrado!) : null,
      'encontrado_detalles': encontradoDetalles, // NUEVO CAMPO AGREGADO
      'foto_url': fotoUrl,
      'imagen_ficha_url': imagenFichaUrl,
      'portal_url': portalUrl,
      'nota_alerta_url': notaAlertaUrl,
      'tipo_alerta': tipoAlerta,
      if (amberActivadaEn != null)
        'amber_activada_en': Timestamp.fromDate(amberActivadaEn!),
      if (amberExpiraEn != null)
        'amber_expira_en': Timestamp.fromDate(amberExpiraEn!),
      'fecha_creacion':
          fechaCreacion != null ? Timestamp.fromDate(fechaCreacion!) : null,
      'fecha_actualizacion':
          fechaActualizacion != null
              ? Timestamp.fromDate(fechaActualizacion!)
              : null,
      'unidad_a_cargo': unidadACargo,
      'depitptim_id': depitptimId,
      'depitptim_nombre': depitptimNombre,
      'unidad_registradora': unidadRegistradora,
      'fecha_reasignacion_depitptim':
          fechaReasignacionDepitptim != null
              ? Timestamp.fromDate(fechaReasignacionDepitptim!)
              : null,
      if (commentsCount != null) 'commentsCount': commentsCount,
    };
  }

  static DateTime? _parseDateTime(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    if (val is String && val.trim().isNotEmpty) {
      return DateTime.tryParse(val.trim());
    }
    if (val is int) {
      return DateTime.fromMillisecondsSinceEpoch(val);
    }
    return null;
  }

  static String? _parseString(dynamic val) {
    if (val == null) return null;
    final str = val.toString().trim();
    return str.isEmpty ? null : str;
  }

  factory Desaparecido.fromMap(Map<String, dynamic> map, String? id) {
    final rawFoto = map['foto_url'] ?? map['fotoUrl'] ?? map['foto'];
    final rawFicha = map['imagen_ficha_url'] ?? map['imagenFichaUrl'] ?? map['imagenFicha'];
    String? parsedFoto = _parseString(rawFoto);
    String? parsedFicha = _parseString(rawFicha);

    // Salvaguarda 1: Si foto_url apunta a un afiche/ficha (_nota.jpg o /fichas/), NUNCA es foto de rostro
    if (parsedFoto != null && (parsedFoto.toLowerCase().contains('_nota.jpg') || parsedFoto.toLowerCase().contains('/fichas/'))) {
      if (parsedFicha == null || parsedFicha.isEmpty) {
        parsedFicha = parsedFoto;
      }
      parsedFoto = null;
    }

    // Salvaguarda 2: Si foto y ficha apuntan a la misma URL, discriminar por tipo de archivo
    if (parsedFoto != null && parsedFicha != null) {
      final baseFoto = parsedFoto.split('?').first.trim().toLowerCase();
      final baseFicha = parsedFicha.split('?').first.trim().toLowerCase();

      if (baseFoto == baseFicha) {
        if (baseFoto.contains('_nota.jpg') || baseFoto.contains('/fichas/')) {
          parsedFoto = null;
        } else {
          parsedFicha = null;
        }
      }
    }

    // Normalización de unidad a cargo para garantizar comisaría territorial y evitar DEPINCRI, Familia, etc.
    final rawComisariaOficial = _parseString(map['comisaria_oficial'] ?? map['comisariaOficial']);
    String? parsedUnidad = rawComisariaOficial ?? _parseString(map['unidad_a_cargo'] ?? map['unidadACargo']);
    final rawDetalles = _parseString(map['detalles_adicionales'] ?? map['detallesAdicionales']);
    final rawDistrito = _parseString(map['distrito']);

    // Si la unidad oficial viene de la Nota de Alerta PNP (ej. COMISARIA..., DEPINCRI..., REGPOL...),
    // respetamos la dependencia real o extraemos la comisaría específica si incluye prefijo administrativo.
    if (parsedUnidad != null) {
      final uUp = parsedUnidad.toUpperCase().trim();
      final regComEspecifica = RegExp(r"(COMISAR[IÍ]A\s+[^-–]+)$", caseSensitive: false);
      final matchComEsp = regComEspecifica.firstMatch(uUp);
      if (matchComEsp != null && (uUp.contains("DIVOPUS") || uUp.contains("DIVPOL") || uUp.contains("REGPOL"))) {
        // Conserva el nombre exacto de la comisaría sin el prefijo burocrático largo
        parsedUnidad = matchComEsp.group(1)!.trim();
      } else if (uUp.contains("DIVOPUS") && !uUp.contains("COMISAR")) {
        if (rawDistrito != null && rawDistrito.trim().isNotEmpty) {
          parsedUnidad = 'COMISARÍA PNP ${rawDistrito.trim().toUpperCase()}';
        } else if (map['provincia'] != null && map['provincia'].toString().trim().isNotEmpty) {
          parsedUnidad = 'COMISARÍA PNP ${map['provincia'].toString().trim().toUpperCase()}';
        } else {
          parsedUnidad = 'Comisaría PNP de la Jurisdicción';
        }
      }
    }

    if (parsedUnidad == null ||
        parsedUnidad.trim().isEmpty ||
        parsedUnidad.trim().toLowerCase() == 'policía nacional del perú' ||
        parsedUnidad.trim().toLowerCase() == 'policia nacional del peru' ||
        parsedUnidad.trim().toLowerCase() == 'dirctptim - pnp' ||
        parsedUnidad.trim().toLowerCase() == 'dirctptim') {
      if (rawDetalles != null && rawDetalles.isNotEmpty) {
        final regExpCom = RegExp(r'Comisar[ií]a:\s*([^.\n]+)', caseSensitive: false);
        final matchCom = regExpCom.firstMatch(rawDetalles);
        if (matchCom != null && matchCom.group(1)?.trim().isNotEmpty == true) {
          parsedUnidad = 'COMISARÍA PNP ${matchCom.group(1)!.trim().toUpperCase()}';
        } else {
          final regExpJur = RegExp(r'Jurisdicci[oó]n:\s*([^.\n]+)', caseSensitive: false);
          final matchJur = regExpJur.firstMatch(rawDetalles);
          if (matchJur != null && matchJur.group(1)?.trim().isNotEmpty == true) {
            parsedUnidad = 'COMISARÍA PNP ${matchJur.group(1)!.trim().toUpperCase()}';
          }
        }
      }
      if (parsedUnidad == null ||
          parsedUnidad.toLowerCase().contains('policía nacional') ||
          parsedUnidad.toLowerCase().contains('policia nacional') ||
          parsedUnidad.toLowerCase().contains('dirctptim')) {
        if (rawDistrito != null && rawDistrito.trim().isNotEmpty) {
          parsedUnidad = 'COMISARÍA PNP ${rawDistrito.trim().toUpperCase()}';
        } else {
          parsedUnidad = 'División de Búsqueda PNP (Línea 114)';
        }
      }
    }

    return Desaparecido(
      id: id,
      nombres: (map['nombres'] ?? map['nombre'] ?? '').toString().trim(),
      apellidos: (map['apellidos'] ?? '').toString().trim(),
      sexo: _parseString(map['sexo']),
      dni: _parseString(map['dni'] ?? map['documentoIdentidad']),
      telefonoContacto: _parseString(map['telefono_contacto'] ?? map['telefonoContacto']),
      fechaNacimiento: _parseDateTime(map['fecha_nacimiento'] ?? map['fechaNacimiento']),
      fechaDesaparicion: _parseDateTime(map['fecha_desaparicion'] ?? map['fechaDesaparicion']),
      departamento: _parseString(map['departamento']),
      provincia: _parseString(map['provincia']),
      distrito: _parseString(map['distrito']),
      detallesAdicionales: _parseString(map['detalles_adicionales'] ?? map['detallesAdicionales']),
      estado: _parseString(map['estado']) ?? 'activo',
      fechaEncontrado: _parseDateTime(map['fecha_encontrado'] ?? map['fechaEncontrado'] ?? map['fecha_aparicion']),
      encontradoDetalles: _parseString(map['encontrado_detalles'] ?? map['encontradoDetalles'] ?? map['origen_ubicacion']),
      fotoUrl: parsedFoto,
      imagenFichaUrl: parsedFicha,
      portalUrl: _parseString(map['portal_url'] ?? map['url_portal_pnp'] ?? map['portalUrl']),
      notaAlertaUrl: _parseString(map['nota_alerta_url'] ?? map['notaAlertaUrl']),
      fechaCreacion: _parseDateTime(map['fecha_creacion'] ?? map['fechaCreacion']),
      fechaActualizacion: _parseDateTime(map['fecha_actualizacion'] ?? map['fechaActualizacion']),
      tipoAlerta: _parseString(map['tipo_alerta'] ?? map['tipoAlerta']),
      amberActivadaEn: _parseDateTime(
        map['amber_activada_en'] ?? map['amberActivadaEn'],
      ),
      amberExpiraEn: _parseDateTime(
        map['amber_expira_en'] ??
            map['amberExpiraEn'] ??
            map['fecha_expiracion_amber'],
      ),
      unidadACargo: parsedUnidad,
      depitptimId: _parseString(map['depitptim_id'] ?? map['depitptimId']),
      depitptimNombre: _parseString(map['depitptim_nombre'] ?? map['depitptimNombre']),
      unidadRegistradora: _parseString(map['unidad_registradora'] ?? map['unidadRegistradora']),
      fechaReasignacionDepitptim: _parseDateTime(map['fecha_reasignacion_depitptim'] ?? map['fechaReasignacionDepitptim']),
      commentsCount: map['commentsCount'] is num
          ? (map['commentsCount'] as num).toInt()
          : int.tryParse(map['commentsCount']?.toString() ?? ''),
    );
  }

  @override
  List<Object?> get props => [
    id,
    // nombreCompleto, // Eliminado
    nombres, // Nuevo campo
    apellidos, // Nuevo campo
    sexo,
    dni,
    telefonoContacto,
    fechaNacimiento,
    fechaDesaparicion,
    departamento,
    provincia,
    distrito,
    detallesAdicionales,
    _estado,
    fechaEncontrado,
    encontradoDetalles, // NUEVO CAMPO AGREGADO
    fotoUrl,
    imagenFichaUrl,
    portalUrl,
    notaAlertaUrl,
    tipoAlerta,
    amberActivadaEn,
    amberExpiraEn,
    fechaCreacion,
    fechaActualizacion,
    unidadACargo,
    depitptimId,
    depitptimNombre,
    unidadRegistradora,
    fechaReasignacionDepitptim,
    commentsCount,
  ];
}
