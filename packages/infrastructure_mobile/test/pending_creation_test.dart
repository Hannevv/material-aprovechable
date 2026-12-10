import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infrastructure_mobile/infrastructure_mobile.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferencesAsyncPlatform? originalPlatform;
  setUp(() {
    originalPlatform = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() {
    SharedPreferencesAsyncPlatform.instance = originalPlatform;
  });
  test('la intención conserva UID, datos y clave tras recrear el adaptador', () async {
    final first = PreferenciasCreacionPendienteStore();
    final p = CreacionPendiente('u', 'intento-1',
        [TipoMaterial.PAPEL, TipoMaterial.METAL], 'Texto',
        Ubicacion(direccion: 'Calle 1'));
    await first.guardar(p);
    final restored = await PreferenciasCreacionPendienteStore().leer('u');
    expect(restored?.operacionId, 'intento-1');
    expect(restored?.materiales, [TipoMaterial.PAPEL, TipoMaterial.METAL]);
    expect(restored?.ubicacion.direccion, 'Calle 1');
    expect(await first.leer('otro'), isNull);
    await first.eliminar('u', 'otra-clave');
    expect(await first.leer('u'), isNotNull);
    await first.eliminar('u', 'intento-1');
    expect(await first.leer('u'), isNull);
  });
}
