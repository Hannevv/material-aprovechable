import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:domain/domain.dart';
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

const _maps = MapConfig(
  'https://tiles.invalid/{z}/{x}/{y}.png',
  'Tiles de prueba',
  'test',
);

void main() {
  late Fixture f;
  late AdminController c;
  setUp(() {
    f = Fixture();
    f.auth.rol = Rol.ADMIN;
    c = AdminController(f.authService, f.solicitudService, f.recicladorService);
  });
  tearDown(() async {
    c.dispose();
    await flush();
    await f.dispose();
  });

  Future<void> abrir(WidgetTester t) async {
    await c.entrar('admin@example.com', 'clave');
    await t.pumpWidget(
      AdminApp(controller: c, maps: _maps, tileProvider: _Tiles()),
    );
    await t.pump();
  }

  testWidgets('HU-08.1 por defecto combina lista y mapa; manual sin marcador', (
    t,
  ) async {
    f.solicitudes.rows = [
      solicitud(id: 'gps', gps: true),
      solicitud(id: 'manual'),
      solicitud(id: 'asignada', gps: true, estado: EstadoSolicitud.ASIGNADA),
    ];
    await abrir(t);
    expect(c.estado, EstadoSolicitud.PENDIENTE);
    expect(c.lista.map((s) => s.id), ['gps', 'manual']);
    final layer = t.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(layer.markers, hasLength(1));
    expect(
      c.lista.singleWhere((s) => s.id == 'manual').ubicacion.direccion,
      'Calle 1',
    );
    expect(find.text('Solicitud asignada'), findsNothing);
  });

  testWidgets('HU-08.1 selección lista a mapa y mapa a lista muestra datos', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    f.solicitudes.rows = [
      solicitud(id: 'gps', gps: true),
      solicitud(id: 'manual'),
    ];
    await abrir(t);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ver-en-mapa-gps')));
    await t.pump();
    expect(c.solicitudSeleccionadaId, 'gps');
    expect(find.text('Solicitud seleccionada: gps'), findsOneWidget);
    final icono = t.widget<IconButton>(find.byKey(const Key('marcador-gps')));
    expect((icono.icon as Icon).color, Colors.blue);
    c.seleccionarSolicitud('manual');
    await t.pump();
    expect(c.solicitudSeleccionadaId, 'manual');
    await t.ensureVisible(find.byKey(const Key('marcador-gps')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('marcador-gps')));
    await t.pumpAndSettle();
    expect(c.solicitudSeleccionadaId, 'gps');
    expect(find.text('Solicitud seleccionada: gps'), findsOneWidget);
    expect(
      find.byKey(const GlobalObjectKey('solicitud-seleccionada')),
      findsOneWidget,
    );
  });

  testWidgets('E-03 actualiza lista y mapa; salida de filtro retira ambos', (
    t,
  ) async {
    await abrir(t);
    expect(find.text('No hay solicitudes con estos filtros.'), findsOneWidget);
    f.solicitudes.rows = [solicitud(id: 'nueva', gps: true)];
    f.solicitudes.emitir();
    await t.pumpAndSettle();
    expect(c.lista, hasLength(1));
    expect(
      t.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(1),
    );
    c.seleccionarSolicitud('nueva');
    f.solicitudes.rows = [
      solicitud(id: 'nueva', gps: true, estado: EstadoSolicitud.ASIGNADA),
    ];
    f.solicitudes.emitir();
    await t.pumpAndSettle();
    expect(c.lista, isEmpty);
    expect(c.solicitudSeleccionadaId, isNull);
    expect(find.byType(MarkerLayer), findsNothing);
    expect(find.text('No hay solicitudes con estos filtros.'), findsOneWidget);
  });

  testWidgets('filtros combinados conservan solo marcadores elegibles', (
    t,
  ) async {
    f.solicitudes.rows = [
      solicitud(id: 'metal', gps: true),
      solicitud(id: 'vidrio', gps: true, materiales: [TipoMaterial.VIDRIO]),
      solicitud(id: 'manual', materiales: [TipoMaterial.METAL]),
    ];
    await abrir(t);
    await c.filtrar(EstadoSolicitud.PENDIENTE, TipoMaterial.METAL);
    await t.pump();
    expect(c.lista.map((s) => s.id), ['metal', 'manual']);
    expect(
      t.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(1),
    );
    await c.filtrar(EstadoSolicitud.ASIGNADA, TipoMaterial.METAL);
    await t.pump();
    expect(find.byType(MarkerLayer), findsNothing);
  });

  testWidgets('estados de carga, vacío y error son distinguibles', (t) async {
    await abrir(t);
    expect(find.text('No hay solicitudes con estos filtros.'), findsOneWidget);
    c.cargandoLista = true;
    c.notifyListeners();
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('No hay solicitudes con estos filtros.'), findsNothing);
    c.cargandoLista = false;
    c.errorConexion = 'Error de conexión de prueba';
    c.notifyListeners();
    await t.pump();
    expect(find.text('Error de conexión de prueba'), findsOneWidget);
    expect(find.text('No hay solicitudes con estos filtros.'), findsNothing);
  });

  testWidgets('E-06: renderiza 200 filas y 150 marcadores en 5 segundos', (
    t,
  ) async {
    f.solicitudes.rows = [
      for (var i = 0; i < 200; i++) solicitud(id: 'solicitud-$i', gps: i < 150),
    ];
    final reloj = Stopwatch()..start();
    await abrir(t);
    await t.pumpAndSettle();
    reloj.stop();
    expect(c.lista, hasLength(200));
    expect(
      t.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(150),
    );
    // Medición de widget con datos en memoria; no reemplaza la prueba E-06
    // integral con Supabase, red estable y navegador real.
    // ignore: avoid_print
    print('E06_WIDGET_200_MS=${reloj.elapsedMilliseconds}');
    expect(reloj.elapsed, lessThanOrEqualTo(const Duration(seconds: 5)));
    final delegate =
        t.widget<ListView>(find.byType(ListView)).childrenDelegate
            as SliverChildListDelegate;
    final tarjetas = delegate.children.whereType<Card>().toList();
    expect(tarjetas, hasLength(200));
    expect(tarjetas.last.key, const ValueKey('solicitud-solicitud-199'));
  });
}
