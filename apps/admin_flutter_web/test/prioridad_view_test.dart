import 'dart:convert';
import 'dart:async';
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

class _TemporizadorFalso implements Timer {
  bool _activo = true;
  @override
  void cancel() => _activo = false;
  @override
  bool get isActive => _activo;
  @override
  int get tick => 0;
}

final _referencia = DateTime.utc(2026, 12, 14, 12);
Solicitud _solicitud(String id, int horas, {bool gps = false}) => Solicitud(
  id: id,
  ciudadanoId: 'ciudadano',
  materiales: [TipoMaterial.VIDRIO],
  ubicacion: gps
      ? Ubicacion(latitud: 2.44, longitud: -76.61)
      : Ubicacion(direccion: 'Calle ficticia'),
  fechaCreacion: _referencia.subtract(Duration(hours: horas)),
  estado: EstadoSolicitud.PENDIENTE,
);

void main() {
  late Fixture f;
  late AdminController c;
  late DateTime ahora;
  setUp(() {
    f = Fixture();
    f.auth.rol = Rol.ADMIN;
    ahora = _referencia;
    c = AdminController(
      f.authService,
      f.solicitudService,
      f.recicladorService,
      ahora: () => ahora,
      programar: (_, __) => _TemporizadorFalso(),
    );
  });
  tearDown(() async {
    c.dispose();
    await flush();
    await f.dispose();
  });

  Future<void> abrir(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await c.entrar('admin@example.com', 'clave');
    await t.pumpWidget(
      AdminApp(
        controller: c,
        maps: const MapConfig(
          'https://tiles.invalid/{z}/{x}/{y}.png',
          'Tiles de prueba',
          'test',
        ),
        tileProvider: _Tiles(),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('RF-13 muestra nivel y explicación, y ordena sin asignar', (
    t,
  ) async {
    f.solicitudes.rows = [
      _solicitud('baja', 1),
      _solicitud('alta', 72),
      _solicitud('media', 24),
    ];
    await abrir(t);
    expect(find.text('Prioridad sugerida: BAJA'), findsOneWidget);
    expect(find.text('Prioridad sugerida: MEDIA'), findsOneWidget);
    expect(find.text('Prioridad sugerida: ALTA'), findsOneWidget);
    expect(find.textContaining('menos de 24 horas'), findsWidgets);
    expect(find.textContaining('al menos 24 horas'), findsWidgets);
    expect(find.textContaining('72 horas o más'), findsWidgets);
    await t.tap(find.byType(SwitchListTile));
    await t.pump();
    expect(c.ordenarPorPrioridad, isTrue);
    final delegate =
        t.widget<ListView>(find.byType(ListView)).childrenDelegate
            as SliverChildListDelegate;
    final tarjetas = delegate.children.whereType<Card>().toList();
    expect(tarjetas.map((card) => card.key), [
      const ValueKey('solicitud-alta'),
      const ValueKey('solicitud-media'),
      const ValueKey('solicitud-baja'),
    ]);
    expect(f.solicitudes.asignaciones, 0);
    expect(f.solicitudes.cancelaciones, 0);
  });

  testWidgets('filtro y selección mapa-lista conservan prioridad sugerida', (
    t,
  ) async {
    f.solicitudes.rows = [
      _solicitud('alta', 72, gps: true),
      _solicitud('baja', 1, gps: true),
      _solicitud('manual', 24),
      solicitud(
        id: 'asignada',
        estado: EstadoSolicitud.ASIGNADA,
        materiales: [TipoMaterial.VIDRIO],
      ),
    ];
    await abrir(t);
    await c.filtrar(EstadoSolicitud.PENDIENTE, TipoMaterial.VIDRIO);
    await t.pumpAndSettle();
    c.seleccionarSolicitud('baja');
    await t.pump();
    final marcador = t.widget<IconButton>(
      find.byKey(const Key('marcador-baja')),
    );
    expect((marcador.icon as Icon).color, Colors.blue);
    c.establecerOrdenPrioridad(true);
    await t.pump();
    expect(c.solicitudSeleccionadaId, 'baja');
    expect(c.filasOperativas.map((s) => s.id), ['alta', 'manual', 'baja']);
    expect(find.text('Solicitud seleccionada: baja'), findsOneWidget);
    expect(find.text('Prioridad sugerida: BAJA'), findsWidgets);
    expect(
      t.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(2),
    );
    await c.filtrar(EstadoSolicitud.ASIGNADA, TipoMaterial.VIDRIO);
    await t.pumpAndSettle();
    expect(c.ordenarPorPrioridad, isFalse);
    expect(find.text('Solicitud asignada'), findsOneWidget);
    expect(find.textContaining('Prioridad sugerida:'), findsNothing);
  });

  testWidgets('el paso del tiempo actualiza nivel y explicación en la vista', (
    t,
  ) async {
    f.solicitudes.rows = [_solicitud('umbral', 23)];
    await abrir(t);
    expect(find.text('Prioridad sugerida: BAJA'), findsOneWidget);
    ahora = ahora.add(const Duration(hours: 1));
    c.actualizarPrioridades();
    await t.pump();
    expect(find.text('Prioridad sugerida: MEDIA'), findsOneWidget);
    expect(find.textContaining('al menos 24 horas'), findsOneWidget);
    ahora = ahora.add(const Duration(hours: 48));
    c.actualizarPrioridades();
    await t.pump();
    expect(find.text('Prioridad sugerida: ALTA'), findsOneWidget);
    expect(find.textContaining('72 horas o más'), findsOneWidget);
  });
}
