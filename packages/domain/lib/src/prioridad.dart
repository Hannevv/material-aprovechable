import 'models.dart';

enum NivelPrioridad { BAJA, MEDIA, ALTA }

class PrioridadSugerida {
  final NivelPrioridad nivel;
  final String explicacion;
  const PrioridadSugerida(this.nivel, this.explicacion);
}

/// Regla pura: solo la antigüedad de una solicitud pendiente determina el nivel.
abstract final class PriorizacionSolicitudes {
  static const _media = Duration(hours: 24);
  static const _alta = Duration(hours: 72);

  static PrioridadSugerida? evaluar(Solicitud solicitud, DateTime referencia) {
    if (solicitud.estado != EstadoSolicitud.PENDIENTE) return null;
    final antiguedad = referencia.toUtc().difference(
      solicitud.fechaCreacion.toUtc(),
    );
    if (antiguedad >= _alta) {
      return const PrioridadSugerida(
        NivelPrioridad.ALTA,
        'La solicitud pendiente tiene 72 horas o más desde su creación.',
      );
    }
    if (antiguedad >= _media) {
      return const PrioridadSugerida(
        NivelPrioridad.MEDIA,
        'La solicitud pendiente tiene al menos 24 horas y menos de 72 horas desde su creación.',
      );
    }
    return const PrioridadSugerida(
      NivelPrioridad.BAJA,
      'La solicitud pendiente tiene menos de 24 horas desde su creación.',
    );
  }

  static DateTime? siguienteUmbral(Solicitud solicitud, DateTime referencia) {
    if (solicitud.estado != EstadoSolicitud.PENDIENTE) return null;
    final creacion = solicitud.fechaCreacion.toUtc();
    final ahora = referencia.toUtc();
    final media = creacion.add(_media);
    if (ahora.isBefore(media)) return media;
    final alta = creacion.add(_alta);
    if (ahora.isBefore(alta)) return alta;
    return null;
  }

  /// Alta primero; a igual nivel, más antigua primero y luego ID estable.
  static int comparar(Solicitud a, Solicitud b, DateTime referencia) {
    final nivelA = evaluar(a, referencia)?.nivel.index ?? -1;
    final nivelB = evaluar(b, referencia)?.nivel.index ?? -1;
    final nivel = nivelB.compareTo(nivelA);
    if (nivel != 0) return nivel;
    final fecha = a.fechaCreacion.compareTo(b.fechaCreacion);
    return fecha != 0 ? fecha : a.id.compareTo(b.id);
  }
}
