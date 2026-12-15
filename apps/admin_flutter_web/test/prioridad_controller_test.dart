import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:domain/domain.dart';
import 'package:material_admin/presentation/admin_controller.dart';
import '../../../test_support/fakes.dart';

class _TemporizadorManual implements Timer {
  final Duration espera;
  final void Function() accion;
  bool _activo = true;
  int _veces = 0;
  _TemporizadorManual(this.espera, this.accion);
  @override
  void cancel() => _activo = false;
  @override
  bool get isActive => _activo;
  @override
  int get tick => _veces;
  void disparar() {
    if (!_activo) return;
    _activo = false;
    _veces++;
    accion();
  }
}

Solicitud _solicitud(String id, DateTime creacion, {bool gps = false}) =>
    Solicitud(
      id: id,
      ciudadanoId: 'ciudadano',
      materiales: [TipoMaterial.VIDRIO],
      ubicacion: gps
          ? Ubicacion(latitud: 2.44, longitud: -76.61)
          : Ubicacion(direccion: 'Calle ficticia'),
      fechaCreacion: creacion,
      estado: EstadoSolicitud.PENDIENTE,
    );

void main() {
  late Fixture f;
  late AdminController c;
  late DateTime ahora;
  late List<_TemporizadorManual> temporizadores;
  setUp(() {
    f = Fixture();
    f.auth.rol = Rol.ADMIN;
    ahora = DateTime.utc(2026, 12, 14, 12);
    temporizadores = [];
    c = AdminController(
      f.authService,
      f.solicitudService,
      f.recicladorService,
      ahora: () => ahora,
      programar: (espera, accion) {
        final timer = _TemporizadorManual(espera, accion);
        temporizadores.add(timer);
        return timer;
      },
    );
  });
  tearDown(() async {
    c.dispose();
    await flush();
    await f.dispose();
  });

  test('cruza 24 y 72 horas sin evento Realtime ni mutación', () async {
    f.solicitudes.rows = [
      _solicitud('baja', ahora.subtract(const Duration(hours: 23))),
      _solicitud('media', ahora.subtract(const Duration(hours: 60))),
    ];
    await c.entrar('admin@example.com', 'clave');
    await flush();
    expect(c.prioridadDe(c.lista.first)?.nivel, NivelPrioridad.BAJA);
    expect(temporizadores.last.espera, const Duration(hours: 1));

    ahora = ahora.add(const Duration(hours: 1));
    temporizadores.last.disparar();
    expect(c.prioridadDe(c.lista.first)?.nivel, NivelPrioridad.MEDIA);
    expect(temporizadores.last.espera, const Duration(hours: 11));

    ahora = ahora.add(const Duration(hours: 11));
    temporizadores.last.disparar();
    expect(c.prioridadDe(c.lista.last)?.nivel, NivelPrioridad.ALTA);
    expect(f.solicitudes.asignaciones, 0);
    expect(f.solicitudes.cancelaciones, 0);
    expect(f.solicitudes.recolecciones, 0);
    expect(
      c.lista.map((s) => s.estado),
      everyElement(EstadoSolicitud.PENDIENTE),
    );
  });

  test('orden estable, selección conservada y limpieza de sesión', () async {
    f.solicitudes.rows = [
      _solicitud('baja', ahora.subtract(const Duration(hours: 1)), gps: true),
      _solicitud('media-z', ahora.subtract(const Duration(hours: 48))),
      _solicitud('alta', ahora.subtract(const Duration(hours: 72))),
      _solicitud('media-a', ahora.subtract(const Duration(hours: 48))),
    ];
    await c.entrar('admin@example.com', 'clave');
    await flush();
    c.seleccionarSolicitud('baja');
    c.establecerOrdenPrioridad(true);
    expect(c.filasOperativas.map((s) => s.id), [
      'alta',
      'media-a',
      'media-z',
      'baja',
    ]);
    expect(c.solicitudSeleccionadaId, 'baja');
    expect(c.ordenarPorPrioridad, isTrue);
    await c.filtrar(EstadoSolicitud.ASIGNADA, null);
    await flush();
    expect(c.ordenarPorPrioridad, isFalse);
    expect(c.lista, isEmpty);
    await c.salir();
    expect(c.solicitudSeleccionadaId, isNull);
    expect(c.lista, isEmpty);
    expect(temporizadores.every((t) => !t.isActive), isTrue);
  });

  test('reentrada actualiza referencia temporal sin polling', () async {
    f.solicitudes.rows = [
      _solicitud('umbral', ahora.subtract(const Duration(hours: 23))),
    ];
    await c.entrar('admin@example.com', 'clave');
    await flush();
    ahora = ahora.add(const Duration(hours: 1));
    await c.reentrar();
    expect(c.prioridadDe(c.lista.single)?.nivel, NivelPrioridad.MEDIA);
    expect(f.solicitudes.reconciliaciones, 1);
  });
}
