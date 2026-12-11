import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:domain/domain.dart';
import 'package:geolocator/geolocator.dart';

class GeolocalizacionStrategy implements UbicacionStrategy {
  final GeolocatorPlatform platform;
  GeolocalizacionStrategy({GeolocatorPlatform? platform})
    : platform = platform ?? GeolocatorPlatform.instance;
  @override
  Future<Ubicacion> obtenerUbicacion() async {
    if (!await platform.isLocationServiceEnabled())
      throw const Fallo(
        TipoFallo.validacion,
        'GPS no disponible; utilice dirección manual',
      );
    var permiso = await platform.checkPermission();
    if (permiso == LocationPermission.denied)
      permiso = await platform.requestPermission();
    if (permiso == LocationPermission.denied ||
        permiso == LocationPermission.deniedForever ||
        permiso == LocationPermission.unableToDetermine)
      throw const Fallo(
        TipoFallo.autorizacion,
        'Sin permiso GPS; utilice dirección manual',
      );
    final p = await platform.getCurrentPosition(
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 15),
      ),
    );
    return Ubicacion(latitud: p.latitude, longitud: p.longitude);
  }
}


/// Almacena solo la intención pendiente; nunca tokens, sesión ni contraseña.
class PreferenciasCreacionPendienteStore implements CreacionPendienteStore {
  final SharedPreferencesAsync preferencias;
  PreferenciasCreacionPendienteStore([SharedPreferencesAsync? preferencias])
      : preferencias = preferencias ?? SharedPreferencesAsync();
  String _clave(String uid) => 'creacion_pendiente_$uid';
  @override
  Future<CreacionPendiente?> leer(String uid) async {
    final raw = await preferencias.getString(_clave(uid));
    if (raw == null) return null;
    final d = jsonDecode(raw) as Map<String, dynamic>;
    return CreacionPendiente(uid, d['id'] as String,
      (d['materiales'] as List).map((v) => TipoMaterial.values.byName(v as String)).toList(),
      d['descripcion'] as String?, Ubicacion(direccion: d['direccion'] as String?,
        latitud: (d['latitud'] as num?)?.toDouble(),
        longitud: (d['longitud'] as num?)?.toDouble()));
  }
  @override
  Future<void> guardar(CreacionPendiente p) => preferencias.setString(_clave(p.uid),
    jsonEncode({'id':p.operacionId, 'materiales':p.materiales.map((m)=>m.name).toList(),
      'descripcion':p.descripcion,'direccion':p.ubicacion.direccion,
      'latitud':p.ubicacion.latitud,'longitud':p.ubicacion.longitud}));
  @override
  Future<void> eliminar(String uid, String id) async {
    final actual = await leer(uid);
    if (actual?.operacionId == id) await preferencias.remove(_clave(uid));
  }
}
