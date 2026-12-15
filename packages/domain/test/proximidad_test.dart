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
  test('regresión HTTP: coordenada serializada del límite de Popayán', () {
    Solicitud punto(String id, double latitud) => Solicitud(
      id: id,
      ciudadanoId: 'u',
      materiales: [TipoMaterial.CARTON],
      ubicacion: Ubicacion(latitud: latitud, longitud: -76.61),
      fechaCreacion: DateTime.utc(2026),
      estado: EstadoSolicitud.PENDIENTE,
    );
    final referencia = punto('referencia', 2.44);
    final almacenada = punto('original', 2.448993216059187);
    final recibida = punto('http', 2.44899321605919);
    expect(
      ProximidadSolicitudes.distancia(
        referencia.ubicacion,
        almacenada.ubicacion,
      ),
      lessThanOrEqualTo(1000),
    );
    expect(
      ProximidadSolicitudes.distancia(referencia.ubicacion, recibida.ubicacion),
      greaterThan(1000),
    );
    expect(
      ProximidadSolicitudes.buscar(referencia, [
        almacenada,
        recibida,
      ]).map((p) => p.solicitud.id),
      ['original', 'http'],
    );
  });
  test('tolerancia acotada; no redondea a metros para decidir', () {
    expect(ProximidadSolicitudes.dentroDelRadio(1000 - 1e-6), isTrue);
    expect(ProximidadSolicitudes.dentroDelRadio(1000), isTrue);
    expect(ProximidadSolicitudes.dentroDelRadio(1000 + 1e-8), isTrue);
    expect(ProximidadSolicitudes.dentroDelRadio(1000 + 3e-8), isFalse);
    expect(ProximidadSolicitudes.dentroDelRadio(1000 + 1e-6), isFalse);
    expect(ProximidadSolicitudes.dentroDelRadio(1001), isFalse);
    expect(ProximidadSolicitudes.dentroDelRadio(double.nan), isFalse);
  });
  test('Popayán: ambos sentidos y distancia inmediatamente fuera', () {
    Solicitud punto(String id, double lat, double lon) => Solicitud(
      id: id,
      ciudadanoId: 'u',
      materiales: [TipoMaterial.PAPEL],
      ubicacion: Ubicacion(latitud: lat, longitud: lon),
      fechaCreacion: DateTime.utc(2026),
      estado: EstadoSolicitud.PENDIENTE,
    );
    final ref = punto('ref', 2.44, -76.61);
    final deltaDentro = 999.999999 / radio * 180 / math.pi;
    final deltaFuera = 1000.000001 / radio * 180 / math.pi;
    final factorLon = math.cos(2.44 * math.pi / 180);
    final encontrados = ProximidadSolicitudes.buscar(ref, [
      punto('norte', 2.44 + deltaDentro, -76.61),
      punto('sur', 2.44 - deltaDentro, -76.61),
      punto('este', 2.44, -76.61 + deltaDentro / factorLon),
      punto('oeste', 2.44, -76.61 - deltaDentro / factorLon),
      punto('fuera-norte', 2.44 + deltaFuera, -76.61),
      punto('fuera-sur', 2.44 - deltaFuera, -76.61),
      punto('fuera-este', 2.44, -76.61 + deltaFuera / factorLon),
      punto('fuera-oeste', 2.44, -76.61 - deltaFuera / factorLon),
    ]);
    expect(encontrados.map((p) => p.solicitud.id).toSet(), {
      'norte',
      'sur',
      'este',
      'oeste',
    });
  });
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
