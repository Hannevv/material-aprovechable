import 'dart:convert';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_admin/presentation/admin_app.dart';
import 'package:material_admin/presentation/admin_controller.dart';
import 'package:material_admin/presentation/ui_common.dart';
import '../../../test_support/fakes.dart';

class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    ),
  );
}

Solicitud s(String id, double? lon) => Solicitud(
  id: id,
  ciudadanoId: 'u',
  materiales: [TipoMaterial.PAPEL],
  ubicacion: lon == null
      ? Ubicacion(direccion: 'Manual')
      : Ubicacion(latitud: 0, longitud: lon),
  fechaCreacion: DateTime.utc(2026),
  estado: EstadoSolicitud.PENDIENTE,
);

void main() {
  testWidgets('consulta informativa muestra distancia, datos y cierre', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final f = Fixture()..auth.rol = Rol.ADMIN;
    final c = AdminController(
      f.authService,
      f.solicitudService,
      f.recicladorService,
    );
    addTearDown(() async {
      c.dispose();
      await flush();
      await f.dispose();
    });
    f.solicitudes.rows = [s('ref', 0), s('cerca', 0.001), s('manual', null)];
    await c.entrar('admin@example.com', 'clave');
    await t.pumpWidget(
      AdminApp(
        controller: c,
        maps: const MapConfig(
          'https://tiles.invalid/{z}/{x}/{y}.png',
          'Prueba',
          'test',
        ),
        tileProvider: _Tiles(),
      ),
    );
    await t.pumpAndSettle();
    c.seleccionarSolicitud('ref');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('consultar-proximidad')), findsOneWidget);
    await t.tap(find.byKey(const Key('consultar-proximidad')));
    await t.pumpAndSettle();
    expect(find.text('Solicitudes próximas a ref'), findsOneWidget);
    expect(find.byKey(const Key('proxima-cerca')), findsOneWidget);
    expect(find.byKey(const Key('proxima-manual')), findsNothing);
    expect(find.textContaining('Prioridad sugerida:'), findsWidgets);
    await t.tap(find.byKey(const Key('cerrar-proximidad')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('panel-proximidad')), findsNothing);
    c.seleccionarSolicitud('manual');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('consultar-proximidad')), findsNothing);
  });
}
