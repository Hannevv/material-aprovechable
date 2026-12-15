import 'package:domain/domain.dart';
import 'package:test/test.dart';

final referencia = DateTime.utc(2026, 12, 14, 12);

Solicitud solicitud(
  String id,
  Duration antiguedad, {
  EstadoSolicitud estado = EstadoSolicitud.PENDIENTE,
}) => Solicitud(
  id: id,
  ciudadanoId: 'ciudadano',
  materiales: [TipoMaterial.PAPEL],
  ubicacion: Ubicacion(direccion: 'Calle ficticia'),
  fechaCreacion: referencia.subtract(antiguedad),
  estado: estado,
  recicladorId: estado == EstadoSolicitud.PENDIENTE ? null : 'reciclador',
  fechaAsignacion: estado == EstadoSolicitud.PENDIENTE ? null : referencia,
);

void main() {
  test('umbrales exactos y regla explicable de RF-13', () {
    final casos = <(Duration, NivelPrioridad, String)>[
      (Duration.zero, NivelPrioridad.BAJA, 'menos de 24 horas'),
      (
        const Duration(hours: 23, minutes: 59, seconds: 59),
        NivelPrioridad.BAJA,
        'menos de 24 horas',
      ),
      (const Duration(hours: 24), NivelPrioridad.MEDIA, 'al menos 24 horas'),
      (const Duration(hours: 48), NivelPrioridad.MEDIA, 'al menos 24 horas'),
      (
        const Duration(hours: 71, minutes: 59, seconds: 59),
        NivelPrioridad.MEDIA,
        'menos de 72 horas',
      ),
      (const Duration(hours: 72), NivelPrioridad.ALTA, '72 horas o más'),
      (const Duration(hours: 120), NivelPrioridad.ALTA, '72 horas o más'),
    ];
    for (final (edad, nivel, regla) in casos) {
      final s = solicitud('caso', edad);
      final primera = PriorizacionSolicitudes.evaluar(s, referencia);
      final segunda = PriorizacionSolicitudes.evaluar(s, referencia);
      expect(primera?.nivel, nivel, reason: '$edad');
      expect(primera?.explicacion, contains(regla), reason: '$edad');
      expect(segunda?.nivel, primera?.nivel);
      expect(segunda?.explicacion, primera?.explicacion);
      expect(s.estado, EstadoSolicitud.PENDIENTE);
      expect(s.recicladorId, isNull);
    }
  });

  test('solo pendientes reciben prioridad y umbral futuro', () {
    for (final estado in [
      EstadoSolicitud.ASIGNADA,
      EstadoSolicitud.RECOLECTADA,
      EstadoSolicitud.CANCELADA,
    ]) {
      final s = solicitud('final', const Duration(hours: 120), estado: estado);
      expect(PriorizacionSolicitudes.evaluar(s, referencia), isNull);
      expect(PriorizacionSolicitudes.siguienteUmbral(s, referencia), isNull);
    }
    final baja = solicitud('baja', const Duration(hours: 23));
    final media = solicitud('media', const Duration(hours: 48));
    expect(
      PriorizacionSolicitudes.siguienteUmbral(baja, referencia),
      referencia.add(const Duration(hours: 1)),
    );
    expect(
      PriorizacionSolicitudes.siguienteUmbral(media, referencia),
      referencia.add(const Duration(hours: 24)),
    );
    expect(
      PriorizacionSolicitudes.siguienteUmbral(
        solicitud('alta', const Duration(hours: 72)),
        referencia,
      ),
      isNull,
    );
  });

  test('ordena alta, media, baja y desempata por fecha e ID', () {
    final filas = [
      solicitud('baja', const Duration(hours: 1)),
      solicitud('media-reciente', const Duration(hours: 24)),
      solicitud('alta', const Duration(hours: 72)),
      solicitud('media-z', const Duration(hours: 48)),
      solicitud('media-a', const Duration(hours: 48)),
    ];
    filas.sort((a, b) => PriorizacionSolicitudes.comparar(a, b, referencia));
    expect(filas.map((s) => s.id), [
      'alta',
      'media-a',
      'media-z',
      'media-reciente',
      'baja',
    ]);
  });
}
