import 'dart:async';
import 'package:domain/domain.dart';
import 'package:infrastructure_supabase/infrastructure_supabase.dart';
import 'package:test/test.dart';
import 'fake_gateway.dart';

void main() {
  test(
    'respuesta JSON redondeada llega a Domain y conserva el límite',
    () async {
      final g = FakeGateway()
        ..rows = [
          {
            ...solicitudRow(),
            'id': '7cbde827-986a-4a6f-89fc-611c9c584093',
            'direccion': null,
            'latitud': 2.44899321605919,
            'longitud': -76.61,
            'solicitud_materiales': [
              {'tipo_material': 'CARTON'},
            ],
          },
        ];
      final repo = SupabaseSolicitudRepository(g);
      final referencia = solicitudDe({
        ...solicitudRow(),
        'id': 'e122dbad-7198-48ed-b326-d1d4a8136ed2',
        'direccion': null,
        'latitud': 2.44,
        'longitud': -76.61,
      });
      final candidatas = await repo.listarPendientesParaProximidad();
      expect(candidatas.single.ubicacion.latitud, 2.44899321605919);
      expect(
        ProximidadSolicitudes.buscar(
          referencia,
          candidatas,
        ).map((p) => p.solicitud.id),
        ['7cbde827-986a-4a6f-89fc-611c9c584093'],
      );
      await repo.dispose();
      await g.dispose();
    },
  );
  test('consulta todas las páginas pendientes sin filtro visual', () async {
    final g = FakeGateway();
    final ids = List.generate(1001, (i) => i.toString().padLeft(4, '0'));
    final vistos = <String?>[];
    g.reader = () async {
      final q = g.query!;
      expect(q.filtros, {'estado': 'PENDIENTE'});
      expect(q.orden, 'id');
      expect(q.limite, 500);
      vistos.add(q.idMayorQue);
      return ids
          .where(
            (id) => q.idMayorQue == null || id.compareTo(q.idMayorQue!) > 0,
          )
          .take(500)
          .map(
            (id) => {
              ...solicitudRow(),
              'id': id,
              'direccion': null,
              'latitud': 2.44,
              'longitud': -76.61,
            },
          )
          .toList();
    };
    final repo = SupabaseSolicitudRepository(g);
    final rows = await repo.listarPendientesParaProximidad();
    expect(rows, hasLength(1001));
    expect(rows.last.id, '1000');
    expect(vistos, [null, '0499', '0999']);
    await repo.dispose();
    await g.dispose();
  });
  test('filtra coordenadas ausentes o inválidas antes del dominio', () async {
    final g = FakeGateway()
      ..rows = [
        solicitudRow(),
        {
          ...solicitudRow(),
          'id': 'invalida',
          'direccion': null,
          'latitud': 91.0,
          'longitud': 0.0,
        },
        {
          ...solicitudRow(),
          'id': 'valida',
          'direccion': null,
          'latitud': 2.44,
          'longitud': -76.61,
        },
      ];
    final repo = SupabaseSolicitudRepository(g);
    expect((await repo.listarPendientesParaProximidad()).map((s) => s.id), [
      'valida',
    ]);
    await repo.dispose();
    await g.dispose();
  });
  test(
    'cambio de identidad durante página descarta datos anteriores',
    () async {
      final g = FakeGateway();
      final pending = Completer<List<Map<String, dynamic>>>();
      final entered = Completer<void>();
      g.reader = () {
        entered.complete();
        return pending.future;
      };
      final repo = SupabaseSolicitudRepository(g);
      final check = expectLater(
        repo.listarPendientesParaProximidad(),
        throwsA(isA<Fallo>()),
      );
      await entered.future;
      g.user = 'otra';
      pending.complete([
        {
          ...solicitudRow(),
          'direccion': null,
          'latitud': 2.44,
          'longitud': -76.61,
        },
      ]);
      await check;
      await repo.dispose();
      await g.dispose();
    },
  );
}
