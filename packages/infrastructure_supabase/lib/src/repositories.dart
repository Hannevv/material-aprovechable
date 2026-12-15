import 'dart:math';
import 'dart:async';
import 'package:domain/domain.dart';
import 'gateway.dart';
import 'models.dart';
import 'errors.dart';
import 'observer.dart';

class SupabaseUsuarioRepository implements UsuarioRepository {
  final Gateway db;
  SupabaseUsuarioRepository(this.db);
  @override
  Future<Usuario> obtenerActual() async {
    final uid = db.uid;
    if (uid == null) throw const Fallo(TipoFallo.autorizacion, 'Sin sesión');
    return obtenerPorUid(uid);
  }

  @override
  Future<Usuario> obtenerPorUid(String uid) => proteger(() async {
    if (uid != db.uid)
      throw const Fallo(
        TipoFallo.autorizacion,
        'Correo de terceros no disponible',
      );
    final rows = await db.leer(Consulta('usuarios', filtros: {'uid': uid}));
    if (rows.isEmpty)
      throw const Fallo(TipoFallo.autorizacion, 'Perfil pendiente');
    final user = usuarioDe(rows.single, db.correo ?? '');
    if (user.rol == Rol.RECICLADOR) {
      final r = await db.leer(
        Consulta('recicladores', filtros: {'usuario_uid': uid}),
      );
      if (r.isEmpty || r.single['estado'] != 'ACTIVO')
        throw const Fallo(TipoFallo.autorizacion, 'Cuenta no habilitada');
    }
    return user;
  });
}

class SupabaseAuthRepository implements AuthRepository {
  final Gateway db;
  final UsuarioRepository usuarios;
  SupabaseAuthRepository(this.db, this.usuarios);
  @override
  String? get uidActual => db.uid;
  @override
  Stream<String?> get sesiones => db.sesiones;
  @override
  Future<Usuario> registrarCiudadano(
    String nombre,
    String correo,
    String clave,
    bool acepta,
  ) => proteger(() async {
    exigir(acepta, 'Aceptación requerida');
    // Si Auth ya confirmó y solo falló el perfil, no repetir signUp.
    if (db.uid == null) {
      await db.registrar(correo, clave);
    } else if (db.correo?.toLowerCase() != correo.toLowerCase()) {
      throw const Fallo(TipoFallo.autorizacion, 'Sesión distinta');
    }
    await db.rpc('crear_perfil_ciudadano', {
      'nombre': nombre,
      'fecha_aceptacion_politica': DateTime.now().toUtc().toIso8601String(),
    });
    return usuarios.obtenerActual();
  }, mutacion: true);
  @override
  Future<Usuario> iniciarSesion(String correo, String clave) =>
      proteger(() async {
        await db.ingresar(correo, clave);
        try {
          return await usuarios.obtenerActual();
        } catch (_) {
          await db.salir();
          rethrow;
        }
      });
  @override
  Future<void> cerrarSesion() => proteger(() => db.salir());
}

class SupabaseSolicitudRepository implements SolicitudRepository {
  final Gateway db;
  final StreamController<void> _reconciliaciones =
      StreamController<void>.broadcast();
  // El Composition Root/vista futura invoca al volver al foreground o reentrar.
  @override
  void reconciliarVistas() {
    if (!_reconciliaciones.isClosed) _reconciliaciones.add(null);
  }

  Future<void> dispose() => _reconciliaciones.close();
  final CreacionPendienteStore? pendientes;
  SupabaseSolicitudRepository(this.db, {this.pendientes});
  void _exigirIdentidad(String uid) {
    if (db.uid != uid) {
      throw const Fallo(TipoFallo.autorizacion, 'La sesión cambió');
    }
  }
  String _nuevoId() {
    final b = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
  }
  Future<List<Solicitud>> _listar({
    Map<String, Object> filtros = const {},
  }) async => (await db.leer(
    Consulta(
      'solicitudes',
      columnas: '*,solicitud_materiales(tipo_material)',
      filtros: filtros,
      orden: 'fecha_creacion',
      ascendente: false,
    ),
  )).map(solicitudDe).toList();
  @override
  Future<List<Solicitud>> listarPendientesParaProximidad() => proteger(
    () async {
      final uid = db.uid;
      if (uid == null) throw const Fallo(TipoFallo.autorizacion, 'Sin sesión');
      final resultado = <Solicitud>[];
      String? ultimoId;
      while (true) {
        _exigirIdentidad(uid);
        final pagina = await db.leer(
          Consulta(
            'solicitudes',
            columnas: '*,solicitud_materiales(tipo_material)',
            filtros: {'estado': 'PENDIENTE'},
            orden: 'id',
            idMayorQue: ultimoId,
            limite: 500,
          ),
        );
        _exigirIdentidad(uid);
        resultado.addAll(
          pagina
              .where((row) {
                final lat = row['latitud'], lon = row['longitud'];
                return lat is num &&
                    lon is num &&
                    lat.toDouble().isFinite &&
                    lon.toDouble().isFinite &&
                    lat >= -90 &&
                    lat <= 90 &&
                    lon >= -180 &&
                    lon <= 180;
              })
              .map(solicitudDe),
        );
        if (pagina.length < 500) break;
        ultimoId = pagina.last['id'] as String;
      }
      _exigirIdentidad(uid);
      return resultado;
    },
  );
  Future<Solicitud> _enviar(CreacionPendiente p) async {
    _exigirIdentidad(p.uid);
    Map<String, dynamic> row;
    try {
      row = await proteger(() => db.rpc('crear_solicitud_idempotente', {
      'operacion_id': p.operacionId,
      'materiales': p.materiales.map((v) => v.name).toList(),
      'descripcion': p.descripcion,
      'direccion': p.ubicacion.direccion,
      'latitud': p.ubicacion.latitud,
      'longitud': p.ubicacion.longitud,
      }), mutacion: true);
    } on Fallo catch (e) {
      _exigirIdentidad(p.uid);
      if (e.tipo == TipoFallo.validacion || e.tipo == TipoFallo.autorizacion) {
        await pendientes?.eliminar(p.uid, p.operacionId);
      } else {
        throw const Fallo(TipoFallo.noConfirmado,
            'Estamos verificando si la solicitud fue registrada');
      }
      rethrow;
    }
    _exigirIdentidad(p.uid);
    final result = solicitudDe({...row, 'solicitud_materiales': p.materiales.toSet()
      .map((v) => {'tipo_material': v.name}).toList()});
    await pendientes?.eliminar(p.uid, p.operacionId);
    _exigirIdentidad(p.uid);
    reconciliarVistas();
    return result;
  }

  @override
  Future<CreacionPendiente?> creacionPendiente() async {
    final uid = db.uid;
    if (uid == null || pendientes == null) return null;
    final pendiente = await pendientes!.leer(uid);
    _exigirIdentidad(uid);
    return pendiente;
  }

  @override
  Future<Solicitud> crear(List<TipoMaterial> m, String? d, Ubicacion u) async {
    final uid = db.uid;
    if (uid == null) throw const Fallo(TipoFallo.autorizacion, 'Sin sesión');
    final anterior = await pendientes?.leer(uid);
    _exigirIdentidad(uid);
    if (anterior != null) throw const Fallo(
      TipoFallo.noConfirmado, 'Existe una creación pendiente de reconciliación');
    final p = CreacionPendiente(uid, _nuevoId(), List.unmodifiable(m), d, u);
    // Fallar cerrado: no enviar nada si la intención no pudo guardarse.
    if (pendientes == null) throw const Fallo(TipoFallo.servicio, 'Almacenamiento local no disponible');
    await pendientes!.guardar(p);
    _exigirIdentidad(uid);
    return _enviar(p);
  }

  @override
  Future<Solicitud> reintentarCreacionPendiente() async {
    final p = await creacionPendiente();
    if (p == null) throw const Fallo(TipoFallo.validacion, 'No hay creación pendiente');
    return _enviar(p); // Misma intención y mismos datos, nunca una solicitud nueva.
  }

  @override
  Future<List<Solicitud>> reconciliarCreacionNoConfirmada() => proteger(() async {
    final uid = db.uid;
    if (uid == null) throw const Fallo(TipoFallo.autorizacion, 'Sin sesión');
    final p = await pendientes?.leer(uid);
    _exigirIdentidad(uid);
    final rows = await _listar(filtros: {'ciudadano_uid': uid});
    _exigirIdentidad(uid);
    // La ausencia no prueba que una petición anterior no siga en vuelo.
    if (p != null && rows.any((s) => s.operacionId == p.operacionId)) {
      await pendientes!.eliminar(uid, p.operacionId);
      _exigirIdentidad(uid);
    }
    return rows;
  });
  @override
  Future<Solicitud> obtenerPorId(String id) => proteger(() async {
    final uid = db.uid;
    if (uid == null) throw const Fallo(TipoFallo.autorizacion, 'Sin sesión');
    final rows = await _listar(filtros: {'id': id});
    _exigirIdentidad(uid);
    if (rows.isEmpty)
      throw const Fallo(TipoFallo.autorizacion, 'No autorizado');
    return rows.single;
  });
  Future<ResultadoTransicion> _cambio(String n, Map<String, dynamic> a) =>
      proteger(() async {
        final resultado = resultadoDe(await db.rpc(n, a));
        reconciliarVistas();
        return resultado;
      }, mutacion: true);
  @override
  Future<ResultadoTransicion> asignar(String id, String rid) =>
      _cambio('asignar_solicitud', {'solicitud_id': id, 'reciclador_id': rid});
  @override
  Future<ResultadoTransicion> marcarRecolectada(String id) =>
      _cambio('marcar_recolectada', {'solicitud_id': id});
  @override
  Future<ResultadoTransicion> cancelar(String id, EstadoSolicitud e) => _cambio(
    'cancelar_solicitud',
    {'solicitud_id': id, 'estado_esperado': e.name},
  );
  @override
  Stream<List<Solicitud>> observarMisSolicitudes() => observarAutorizado(
    db,
    () => _listar(filtros: {'ciudadano_uid': db.uid ?? ''}),
    reconciliar: _reconciliaciones.stream,
  );
  @override
  Stream<List<Solicitud>> observarMisAsignaciones() => observarAutorizado(
    db,
    () => _listar(filtros: {'estado': 'ASIGNADA'}),
    reconciliar: _reconciliaciones.stream,
  );
  @override
  Stream<List<Solicitud>> observarPorFiltro(
    EstadoSolicitud e,
    TipoMaterial? m,
  ) => observarAutorizado(db, () async {
    // El filtro de material se aplica en el servidor mediante relación !inner.
    if (m == null) return _listar(filtros: {'estado': e.name});
    final rows = await db.leer(
      Consulta(
        'solicitudes',
        columnas:
            '*,solicitud_materiales(tipo_material),coincidencia:solicitud_materiales!inner(tipo_material)',
        filtros: {'estado': e.name, 'coincidencia.tipo_material': m.name},
        orden: 'fecha_creacion',
        ascendente: false,
      ),
    );
    return rows.map(solicitudDe).toList();
  }, reconciliar: _reconciliaciones.stream);
}

class SupabaseHistorialRepository implements HistorialRepository {
  final Gateway db;
  SupabaseHistorialRepository(this.db);
  @override
  Future<List<HistorialEstado>> listarPorSolicitud(String id) => proteger(
    () async => (await db.leer(
      Consulta(
        'historial_estados',
        filtros: {'solicitud_id': id},
        orden: 'fecha_hora',
      ),
    )).map(historialDe).toList(),
  );
}

class SupabaseRecicladorRepository implements RecicladorRepository {
  final Gateway db;
  SupabaseRecicladorRepository(this.db);
  @override
  Future<Reciclador> registrarConApp(
    String n,
    String d,
    String? t,
    String c,
    String p,
  ) => proteger(() async {
    final r = await db.edge('crear_reciclador_con_app', {
      'nombre': n,
      'documento': d,
      'telefono': t,
      'correo': c,
      'contrasena_inicial': p,
    });
    return recicladorDe(Map<String, dynamic>.from(r['reciclador']));
  }, mutacion: true);
  @override
  Future<Reciclador> registrarSinApp(String n, String d, String? t) => proteger(
    () async => recicladorDe(
      await db.rpc('crear_reciclador_sin_app', {
        'nombre': n,
        'documento': d,
        'telefono': t,
      }),
    ),
    mutacion: true,
  );
  @override
  Future<void> actualizar(String id, String n, String d, String? t) =>
      proteger(() async {
        await db.rpc('actualizar_reciclador', {
          'reciclador_id': id,
          'nombre': n,
          'documento': d,
          'telefono': t,
        });
      }, mutacion: true);
  @override
  Future<void> cambiarEstado(String id, EstadoReciclador e) =>
      proteger(() async {
        await db.rpc('cambiar_estado_reciclador', {
          'reciclador_id': id,
          'estado': e.name,
        });
      }, mutacion: true);
  @override
  Future<List<Reciclador>> listar() => proteger(
    () async => (await db.leer(
      const Consulta('recicladores', orden: 'nombre'),
    )).map(recicladorDe).toList(),
  );
  @override
  Future<Reciclador> obtenerPorId(String id) => proteger(() async {
    final rows = await db.leer(Consulta('recicladores', filtros: {'id': id}));
    if (rows.isEmpty)
      throw const Fallo(TipoFallo.autorizacion, 'No autorizado');
    return recicladorDe(rows.single);
  });
  @override
  Future<bool> existeDocumento(String d) => proteger(
    () async => (await db.leer(
      Consulta('recicladores', filtros: {'documento': d}),
    )).isNotEmpty,
  );
}
