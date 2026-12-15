import 'dart:async';
import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'session_controller.dart';

class AdminController extends SessionController {
  final SolicitudService solicitudes;
  final RecicladorService recicladores;
  final DateTime Function() _ahora;
  final Timer Function(Duration, void Function()) _programar;
  EstadoSolicitud estado = EstadoSolicitud.PENDIENTE;
  TipoMaterial? material;
  List<Solicitud> lista = [];
  Solicitud? proximidadReferencia;
  List<SolicitudProxima> proximas = [];
  bool cargandoProximidad = false;
  String? errorProximidad;
  int _proximidadVersion = 0;

  void cerrarProximidad() {
    _proximidadVersion++;
    proximidadReferencia = null;
    proximas = [];
    cargandoProximidad = false;
    errorProximidad = null;
    if (!cerrado) notifyListeners();
  }

  Future<void> consultarProximidad(Solicitud referencia) async {
    if (cerrado ||
        usuario == null ||
        !lista.any(
          (s) =>
              s.id == referencia.id &&
              s.estado == EstadoSolicitud.PENDIENTE &&
              s.ubicacion.tieneCoordenadas,
        ))
      return;
    proximidadReferencia = referencia;
    await _refrescarProximidad();
  }

  Future<void> _refrescarProximidad() async {
    final referencia = proximidadReferencia;
    if (referencia == null || cerrado || usuario == null) return;
    final version = ++_proximidadVersion, turno = generacion;
    cargandoProximidad = true;
    errorProximidad = null;
    notifyListeners();
    try {
      final resultado = await solicitudes.consultarProximas(referencia);
      if (cerrado || turno != generacion || version != _proximidadVersion)
        return;
      proximas = resultado;
      cargandoProximidad = false;
      notifyListeners();
    } catch (e) {
      if (cerrado || turno != generacion || version != _proximidadVersion)
        return;
      proximas = [];
      cargandoProximidad = false;
      errorProximidad = explicar(e);
      notifyListeners();
    }
  }

  late DateTime referenciaPrioridad;
  bool ordenarPorPrioridad = false;
  Timer? _temporizadorPrioridad;
  PrioridadSugerida? prioridadDe(Solicitud solicitud) =>
      PriorizacionSolicitudes.evaluar(solicitud, referenciaPrioridad);
  List<Solicitud> get filasOperativas {
    final filas = [...lista];
    if (estado == EstadoSolicitud.PENDIENTE && ordenarPorPrioridad) {
      filas.sort(
        (a, b) => PriorizacionSolicitudes.comparar(a, b, referenciaPrioridad),
      );
    }
    return filas;
  }

  void establecerOrdenPrioridad(bool valor) {
    ordenarPorPrioridad = valor && estado == EstadoSolicitud.PENDIENTE;
    actualizarPrioridades();
  }

  void actualizarPrioridades() {
    if (cerrado || usuario == null) return;
    referenciaPrioridad = _ahora().toUtc();
    _planificarUmbral();
    notifyListeners();
  }

  void _planificarUmbral() {
    _temporizadorPrioridad?.cancel();
    _temporizadorPrioridad = null;
    if (estado != EstadoSolicitud.PENDIENTE) return;
    DateTime? siguiente;
    for (final solicitud in lista) {
      final umbral = PriorizacionSolicitudes.siguienteUmbral(
        solicitud,
        referenciaPrioridad,
      );
      if (umbral != null && (siguiente == null || umbral.isBefore(siguiente))) {
        siguiente = umbral;
      }
    }
    if (siguiente == null) return;
    final turno = generacion;
    _temporizadorPrioridad = _programar(
      siguiente.difference(referenciaPrioridad),
      () {
        if (cerrado || usuario == null || turno != generacion) return;
        actualizarPrioridades();
      },
    );
  }

  String? solicitudSeleccionadaId;
  Solicitud? get solicitudSeleccionada {
    for (final solicitud in lista) {
      if (solicitud.id == solicitudSeleccionadaId) return solicitud;
    }
    return null;
  }

  void seleccionarSolicitud(String id) {
    if (!lista.any((solicitud) => solicitud.id == id)) return;
    solicitudSeleccionadaId = id;
    notifyListeners();
  }

  List<Reciclador> recicladoresLista = [];
  List<HistorialEstado> historial = [];
  String? historialId;
  bool cargandoLista = false;
  StreamSubscription<List<Solicitud>>? _lista;
  int _filtroVersion = 0, _historialVersion = 0;
  AdminController(
    AuthService auth,
    this.solicitudes,
    this.recicladores, {
    DateTime Function()? ahora,
    Timer Function(Duration, void Function())? programar,
  }) : _ahora = ahora ?? DateTime.now,
       _programar = programar ?? Timer.new,
       super(auth, {Rol.ADMIN}) {
    referenciaPrioridad = _ahora().toUtc();
  }
  @override
  void limpiarDatos() {
    _proximidadVersion++;
    proximidadReferencia = null;
    proximas = [];
    cargandoProximidad = false;
    errorProximidad = null;
    _temporizadorPrioridad?.cancel();
    _temporizadorPrioridad = null;
    unawaited(_lista?.cancel());
    _lista = null;
    lista = [];
    solicitudSeleccionadaId = null;
    recicladoresLista = [];
    historial = [];
    historialId = null;
    estado = EstadoSolicitud.PENDIENTE;
    material = null;
    ordenarPorPrioridad = false;
    cargandoLista = false;
    _filtroVersion++;
    _historialVersion++;
  }

  @override
  Future<void> cargarDatos() async {
    await observar();
    await cargarRecicladores();
  }

  Future<void> observar() async {
    cerrarProximidad();
    final turno = generacion, version = ++_filtroVersion;
    _temporizadorPrioridad?.cancel();
    _temporizadorPrioridad = null;
    lista = [];
    solicitudSeleccionadaId = null;
    cargandoLista = true;
    notifyListeners();
    final anterior = _lista;
    _lista = null;
    if (anterior != null) unawaited(anterior.cancel());
    if (cerrado || turno != generacion || version != _filtroVersion) return;
    _lista = solicitudes
        .observarSolicitudes(estado, material)
        .listen(
          (rows) {
            if (cerrado || turno != generacion || version != _filtroVersion)
              return;
            lista = rows;
            if (proximidadReferencia case final referencia?) {
              final vigente = rows
                  .where((s) => s.id == referencia.id)
                  .firstOrNull;
              if (vigente == null ||
                  vigente.estado != EstadoSolicitud.PENDIENTE ||
                  !vigente.ubicacion.tieneCoordenadas) {
                cerrarProximidad();
              } else {
                proximidadReferencia = vigente;
                unawaited(_refrescarProximidad());
              }
            }
            referenciaPrioridad = _ahora().toUtc();
            _planificarUmbral();
            if (!rows.any((s) => s.id == solicitudSeleccionadaId)) {
              solicitudSeleccionadaId = null;
            }
            errorConexion = null;
            cargandoLista = false;
            notifyListeners();
          },
          onError: (Object e) {
            if (cerrado || turno != generacion || version != _filtroVersion)
              return;
            errorConexion = explicar(e);
            cargandoLista = false;
            notifyListeners();
          },
        );
  }

  Future<void> filtrar(EstadoSolicitud e, TipoMaterial? m) async {
    estado = e;
    material = m;
    if (e != EstadoSolicitud.PENDIENTE) ordenarPorPrioridad = false;
    await observar();
  }

  Future<void> cargarRecicladores() async {
    if (usuario == null || cerrado) return;
    final turno = generacion;
    final rows = await recicladores.listar();
    if (cerrado || turno != generacion) return;
    recicladoresLista = rows;
    notifyListeners();
  }

  List<Reciclador> get asignables =>
      recicladoresLista.where((r) => r.esAsignable).toList();
  Future<void> asignar(Solicitud s, String id) => ejecutar(() async {
    exigir(
      s.estado == EstadoSolicitud.PENDIENTE,
      'Selecciona una solicitud pendiente',
    );
    exigir(
      asignables.any((r) => r.id == id),
      'Selecciona un reciclador activo',
    );
    await _resultado(solicitudes.asignar(s.id, id));
  });
  Future<void> cancelar(Solicitud s) => ejecutar(() async {
    exigir(
      s.estado == EstadoSolicitud.PENDIENTE ||
          s.estado == EstadoSolicitud.ASIGNADA,
      'La solicitud ya es final',
    );
    await _resultado(solicitudes.cancelarComoAdmin(s.id, s.estado));
  });
  Future<void> recolectar(Solicitud s) => ejecutar(() async {
    exigir(
      s.estado == EstadoSolicitud.ASIGNADA,
      'Selecciona una solicitud asignada',
    );
    await _resultado(solicitudes.marcarRecolectada(s.id));
  });
  Future<void> _resultado(Future<ResultadoTransicion> f) async {
    final turno = generacion;
    final r = await f;
    if (cerrado || turno != generacion) return;
    mensaje = r.confirmada
        ? 'Cambio confirmado'
        : 'Conflicto: el estado actual es ${r.estadoActual.name}. Revisa la vista actualizada.';
    solicitudes.reconciliarVistas();
  }

  Future<void> verHistorial(String id) => ejecutar(() async {
    historial = [];
    historialId = id;
    final turno = generacion, version = ++_historialVersion;
    final rows = await solicitudes.consultarHistorial(id);
    if (cerrado || turno != generacion || version != _historialVersion) return;
    historial = rows;
  });
  Future<void> guardarReciclador({
    Reciclador? original,
    required String nombre,
    required String documento,
    String? telefono,
    required ModalidadReciclador modalidad,
    String? correo,
    String? clave,
  }) => ejecutar(() async {
    final turno = generacion;
    if (original == null) {
      if (modalidad == ModalidadReciclador.CON_APP) {
        exigir(correo?.contains('@') ?? false, 'Correo inválido');
        exigir(
          (clave?.length ?? 0) >= 8,
          'La contraseña debe tener al menos 8 caracteres',
        );
      }
      await recicladores.registrar(
        nombre.trim(),
        documento.trim(),
        telefono,
        modalidad,
        correo: correo,
        contrasenaInicial: clave,
      );
    } else {
      await recicladores.editar(
        original.id,
        nombre.trim(),
        documento.trim(),
        telefono,
      );
    }
    if (cerrado || turno != generacion) return;
    await cargarRecicladores();
    if (cerrado || turno != generacion) return;
    mensaje = 'Reciclador guardado';
  });
  Future<void> cambiarActividad(Reciclador r) => ejecutar(() async {
    final turno = generacion;
    if (r.estado == EstadoReciclador.ACTIVO) {
      await recicladores.inactivar(r.id);
    } else {
      await recicladores.reactivar(r.id);
    }
    if (cerrado || turno != generacion) return;
    await cargarRecicladores();
    if (cerrado || turno != generacion) return;
    solicitudes.reconciliarVistas();
    mensaje = 'Estado actualizado';
  });
  Future<void> reentrar() async {
    if (await verificarSesion()) {
      actualizarPrioridades();
      solicitudes.reconciliarVistas();
      await ejecutar(cargarRecicladores);
    }
  }
}
