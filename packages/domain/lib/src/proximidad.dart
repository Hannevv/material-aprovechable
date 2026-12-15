import 'dart:math' as math;
import 'models.dart';

class SolicitudProxima {
  final Solicitud solicitud;
  final double distanciaMetros;
  const SolicitudProxima(this.solicitud, this.distanciaMetros);
}

abstract final class ProximidadSolicitudes {
  static const radioMetros = 1000.0;
  // Acota el error de serializar coordenadas de Popayán a ~15 cifras
  // significativas y el redondeo del cálculo IEEE-754. No cubre 1 mm.
  static const toleranciaNumericaMetros = 2e-8;
  static const _radioTerrestre = 6371000.0;

  static bool dentroDelRadio(double metros) =>
      metros.isFinite && metros <= radioMetros + toleranciaNumericaMetros;

  static double distancia(Ubicacion a, Ubicacion b) {
    final lat1 = a.latitud! * math.pi / 180;
    final lat2 = b.latitud! * math.pi / 180;
    final dLat = lat2 - lat1;
    final dLon = (b.longitud! - a.longitud!) * math.pi / 180;
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
    return 2 * _radioTerrestre * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  static List<SolicitudProxima> buscar(
    Solicitud referencia,
    Iterable<Solicitud> candidatas,
  ) {
    if (referencia.estado != EstadoSolicitud.PENDIENTE ||
        !referencia.ubicacion.tieneCoordenadas ||
        !referencia.ubicacion.esValida)
      return const [];
    final resultado = <SolicitudProxima>[];
    for (final candidata in candidatas) {
      if (candidata.id == referencia.id ||
          candidata.estado != EstadoSolicitud.PENDIENTE ||
          !candidata.ubicacion.tieneCoordenadas ||
          !candidata.ubicacion.esValida)
        continue;
      final metros = distancia(referencia.ubicacion, candidata.ubicacion);
      if (dentroDelRadio(metros))
        resultado.add(SolicitudProxima(candidata, metros));
    }
    resultado.sort((a, b) {
      final distancia = a.distanciaMetros.compareTo(b.distanciaMetros);
      return distancia != 0
          ? distancia
          : a.solicitud.id.compareTo(b.solicitud.id);
    });
    return List.unmodifiable(resultado);
  }
}
