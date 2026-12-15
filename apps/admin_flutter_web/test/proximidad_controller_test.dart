import 'dart:async';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_admin/presentation/admin_controller.dart';
import '../../../test_support/fakes.dart';

Solicitud s(
  String id,
  double? lon,
  TipoMaterial material, {
  EstadoSolicitud estado = EstadoSolicitud.PENDIENTE,
}) => Solicitud(
  id: id,
  ciudadanoId: 'u',
  materiales: [material],
  ubicacion: lon == null
      ? Ubicacion(direccion: 'Manual')
      : Ubicacion(latitud: 0, longitud: lon),
  fechaCreacion: DateTime.utc(2026),
  estado: estado,
  recicladorId: estado == EstadoSolicitud.PENDIENTE ? null : 'r',
  fechaAsignacion: estado == EstadoSolicitud.PENDIENTE
      ? null
      : DateTime.utc(2026, 1, 2),
);

void main() {
  late Fixture f;
  late AdminController c;
  setUp(() {
    f = Fixture()..auth.rol = Rol.ADMIN;
    c = AdminController(f.authService, f.solicitudService, f.recicladorService);
  });
  tearDown(() async {
    c.dispose();
    await flush();
    await f.dispose();
  });

  test(
    'otro material entra; candidato que deja pendiente sale al reconciliar',
    () async {
      final referencia = s('ref', 0, TipoMaterial.PAPEL);
      f.solicitudes.rows = [referencia, s('metal', 0.001, TipoMaterial.METAL)];
      await c.entrar('admin@example.com', 'clave');
      await flush();
      await c.filtrar(EstadoSolicitud.PENDIENTE, TipoMaterial.PAPEL);
      await flush();
      expect(c.lista.map((s) => s.id), ['ref']);
      await c.consultarProximidad(referencia);
      expect(c.proximas.map((p) => p.solicitud.id), ['metal']);
      f.solicitudes.rows = [
        referencia,
        s('metal', 0.001, TipoMaterial.METAL, estado: EstadoSolicitud.ASIGNADA),
      ];
      f.solicitudes.emitir();
      await flush();
      expect(c.proximas, isEmpty);
      expect(f.solicitudes.asignaciones, 0);
      expect(f.solicitudes.cancelaciones, 0);
      await c.salir();
      expect(c.proximidadReferencia, isNull);
    },
  );

  test('referencia no elegible y salida del filtro cierran consulta', () async {
    final referencia = s('ref', 0, TipoMaterial.PAPEL);
    f.solicitudes.rows = [referencia, s('manual', null, TipoMaterial.PAPEL)];
    await c.entrar('admin@example.com', 'clave');
    await flush();
    await c.consultarProximidad(f.solicitudes.rows.last);
    expect(c.proximidadReferencia, isNull);
    await c.consultarProximidad(referencia);
    expect(c.proximidadReferencia?.id, 'ref');
    await c.filtrar(EstadoSolicitud.ASIGNADA, null);
    expect(c.proximidadReferencia, isNull);
  });
  test(
    'carga, error y respuesta tardía no filtran datos a otra sesión',
    () async {
      final referencia = s('ref', 0, TipoMaterial.PAPEL);
      f.solicitudes.rows = [referencia];
      await c.entrar('admin@example.com', 'clave');
      await flush();
      f.solicitudes.proximidadFalla = true;
      await c.consultarProximidad(referencia);
      expect(c.errorProximidad, isNotNull);
      f.solicitudes.proximidadFalla = false;
      final pendiente = Completer<List<Solicitud>>();
      f.solicitudes.proximidadPendiente = pendiente;
      final consulta = c.consultarProximidad(referencia);
      expect(c.cargandoProximidad, isTrue);
      await c.salir();
      pendiente.complete([s('ajena', 0.001, TipoMaterial.METAL)]);
      await consulta;
      expect(c.proximas, isEmpty);
      expect(c.proximidadReferencia, isNull);
    },
  );
}
