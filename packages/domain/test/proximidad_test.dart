import 'dart:math' as math;
import 'package:domain/domain.dart';
import 'package:test/test.dart';

const radio = 6371000.0;
Solicitud s(
  String id,
  double? metros, {
  EstadoSolicitud estado = EstadoSolicitud.PENDIENTE,
}) => Solicitud(
  id: id,
  ciudadanoId: 'u',
  materiales: [TipoMaterial.PAPEL],
  ubicacion: metros == null
      ? Ubicacion(direccion: 'Manual')
      : Ubicacion(latitud: 0, longitud: metros / radio * 180 / math.pi),
  fechaCreacion: DateTime.utc(2026),
  estado: estado,
  recicladorId: estado == EstadoSolicitud.PENDIENTE ? null : 'r',
  fechaAsignacion: estado == EstadoSolicitud.PENDIENTE
      ? null
      : DateTime.utc(2026, 1, 2),
);

void main() {
  test('E-10 radio inclusivo, cero metros, estados y exclusiones', () {
    final referencia = s('ref', 0);
    final candidatas = [
      referencia,
      s('cero', 0),
      s('500', 500),
      s('999', 999),
      s('1000', 1000),
      s('1001', 1001),
      s('1500', 1500),
      s('manual', null),
      s('asignada', 10, estado: EstadoSolicitud.ASIGNADA),
      s('cancelada', 10, estado: EstadoSolicitud.CANCELADA),
      s('recolectada', 10, estado: EstadoSolicitud.RECOLECTADA),
    ];
    final uno = ProximidadSolicitudes.buscar(referencia, candidatas);
    final dos = ProximidadSolicitudes.buscar(referencia, candidatas);
    expect(uno.map((p) => p.solicitud.id), ['cero', '500', '999', '1000']);
    expect(dos.map((p) => p.solicitud.id), uno.map((p) => p.solicitud.id));
    expect(uno.map((p) => p.distanciaMetros.round()), [0, 500, 999, 1000]);
    expect(candidatas.map((s) => s.estado), [
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.PENDIENTE,
      EstadoSolicitud.ASIGNADA,
      EstadoSolicitud.CANCELADA,
      EstadoSolicitud.RECOLECTADA,
    ]);
  });
  test('referencia no elegible y coordenadas inválidas', () {
    expect(
      ProximidadSolicitudes.buscar(s('manual', null), [s('otro', 0)]),
      isEmpty,
    );
    expect(
      ProximidadSolicitudes.buscar(
        s('final', 0, estado: EstadoSolicitud.ASIGNADA),
        [s('otro', 0)],
      ),
      isEmpty,
    );
    expect(
      () => Ubicacion(latitud: 91, longitud: 0),
      throwsA(isA<Exception>()),
    );
    expect(
      () => Ubicacion(latitud: double.nan, longitud: 0),
      throwsA(isA<Exception>()),
    );
  });
}
