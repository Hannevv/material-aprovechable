# Fase 11A — vista operativa RF-08

## Estado y alcance

- Repositorio: `material-aprovechable`, remoto `origin` en `https://github.com/Hannevv/material-aprovechable.git`.
- Referencias verificadas al inicio: `origin/master` en `6333f6beb39a2db10e90306a8db79be2d3e35b63` y `origin/audit/rf-hu-qaw` en `a1491b0cd4bde9bccbca11c6835eb1f3b58f1238`. El árbol de trabajo estaba limpio. Se creó `feat/rf08-vista-operativa` desde el checkpoint de auditoría `a1491b0`; no se fusionó con `master` ni se publicó.
- Alcance implementado: vista operativa de ADMIN de RF-08/HU-08.1. RF-13, RF-14, RF-15 y RF-16 no se implementaron. No se cambiaron SQL, RPC, RLS, Edge Functions, contratos de Domain/Application ni migraciones.

## Decisiones técnicas

La vista usa la misma lista filtrada que entrega `AdminController` para construir tarjetas y marcadores. No mantiene una colección geográfica separada. El `OperationalMap` muestra un solo mapa con las solicitudes que tienen coordenadas. Las que tienen solo dirección manual permanecen en la lista. El identificador seleccionado vive en el controlador, se limpia al cerrar o cambiar sesión, al cambiar filtro y cuando el stream deja de incluir la solicitud. Al seleccionar una tarjeta con coordenadas se identifica su marcador; al seleccionar un marcador se muestra el detalle operativo y la tarjeta correspondiente se ubica al comienzo de la lista visible. Este orden de presentación no cambia el orden ni el resultado del repositorio.

Se conservaron `ChangeNotifier`, el stream y la reconsulta autorizada al reconectar, volver al foreground o reentrar a la vista. No se agregó polling. Los estados de carga, resultado vacío y error de conexión se distinguen para evitar que un error parezca un resultado sin solicitudes. La selección no crea nuevas rutas ni modifica permisos.

## Trazabilidad y evidencia

| Requisito | Implementación | Prueba ejecutada | Estado |
| --- | --- | --- | --- |
| RF-08 / HU-08.1, escenario 1 | Filtro inicial `PENDIENTE`, lista y mapa conjunto; dirección manual solo en lista | `HU-08.1 por defecto combina lista y mapa; manual sin marcador` | Funcional en widget |
| HU-08.1, escenario 2 | Filtros por estado y material, combinables; la misma lista alimenta el mapa | `filtros combinados conservan solo marcadores elegibles`; pruebas previas de filtros en `screens_test.dart` | Funcional en widget |
| HU-08.1, escenario 3 | `Ver en mapa` selecciona, desplaza y resalta el marcador | `HU-08.1 selección lista a mapa y mapa a lista muestra datos` | Funcional en widget |
| HU-08.1, escenario 4 | Marcador selecciona solicitud; detalle y tarjeta asociada al comienzo de la lista | Misma prueba de selección bidireccional | Funcional en widget |
| HU-08.1, escenario 5 / E-03 | El stream actualiza filas y marcadores; una solicitud que sale del filtro se retira de ambos; reconciliación al reentrar ya existente | `E-03 actualiza lista y mapa; salida de filtro retira ambos`; `reentrada reconsulta sin polling` | Validado con stream falso; latencia de servidor real no medida |
| Excepciones HU-08.1 | Manual sin marcador, filtro vacío, salida de filtro, carga y error | Pruebas de vista operativa y `estados de carga, vacío y error son distinguibles` | Funcional en widget |
| E-06 | Vista de 200 solicitudes pendientes, 150 con coordenadas y 50 de dirección manual | `E-06: renderiza 200 filas y 150 marcadores en 5 segundos` | **Solo medición de widgets; E-06 integral pendiente** |

La [captura de la vista operativa](evidencias/fase-11a/vista-operativa-widget.png) procede del renderizador Flutter con datos ficticios (`gps`, `manual`) y un proveedor de mosaicos simulado. Muestra el filtro inicial, el mapa conjunto, la tarjeta con coordenadas y la tarjeta con dirección manual. Es evidencia visual de widget; el fondo gris del mapa y los datos simulados no representan una sesión de producción. La captura se generó mediante un test temporal de golden; la generación produjo el PNG, pero ese test temporal se detuvo por timeout durante su cierre y no se cuenta entre las pruebas aprobadas.

## Herramientas, medición y pruebas reales

El entorno es Linux en contenedor. Se preparó Flutter **3.38.3 stable** y Dart **3.10.1** fuera del repositorio (`/tmp`), conforme a `docs/ejecucion-local-windows.md`. Las dependencias se restauraron con `pub get` sin actualización deliberada. El paquete `infrastructure_mobile` regeneró su lockfile al resolver dependencias para Linux; se restauró inmediatamente el archivo original porque no forma parte de RF-08.

Línea base aislada: se exportó `a1491b0` a `/tmp/rf08-base`, se ejecutó `flutter pub get` y la suite del panel: **19/19 aprobadas**. No se atribuyen a esta ejecución las pruebas históricas de Windows, Edge o backend real.

Después de implementar RF-08 se ejecutaron:

| Comprobación | Resultado real |
| --- | --- |
| `flutter analyze --no-pub` en `apps/admin_flutter_web` | Sin problemas |
| `flutter test --no-pub --concurrency=1 --reporter expanded` en `apps/admin_flutter_web` | **25/25 aprobadas**: 19 existentes + 6 nuevas |
| `dart test` en `packages/domain` | **21/21 aprobadas** |
| `dart test` en `packages/application` | **4/4 aprobadas** |
| `dart test` en `packages/infrastructure_supabase` | **23 aprobadas, 1 omitida** por requerir `LIVE_FIXTURES` |
| `flutter test --no-pub` en `packages/infrastructure_mobile` | **5/5 aprobadas** |
| `flutter build web --release --no-pub` | Compilación correcta (`build/web`), sin prueba de navegador autenticado en esta fase |

El ensayo de widgets E-06 usó exactamente 200 objetos `Solicitud` controlados: 150 con coordenadas y 50 con dirección manual, todos pendientes. El cronómetro `Stopwatch` comenzó antes de la entrada del controlador y terminó tras `pumpAndSettle`; verificó 200 filas de modelo, 200 tarjetas configuradas (incluida la última) y 150 marcadores. En la última suite completa midió **376 ms**. Se ejecutó en el proceso de pruebas Flutter de Linux, con repositorio falso en memoria y mosaicos PNG falsos. No hubo conexión de red ni navegador real, por lo que la medición **no satisface por sí sola E-06**, cuyo límite de 5 segundos se cuenta desde la apertura de la consulta bajo conexión estable e incluye obtención de datos. Para cerrar E-06 se requiere Supabase local o de ensayo, 200 filas autorizadas, navegador, red estable y cronometraje extremo a extremo. En este workspace hay aproximadamente 6 GB libres, no está instalado Supabase CLI y la guía del proyecto recomienda decenas de GB para su distribución Docker; no se usaron servicios de producción ni datos reales.

Las regresiones de asignación, cancelación, recolección e historial pasaron dentro de las 19 pruebas existentes del panel. La ruta de creación idempotente no se modificó; sus adaptadores y reconciliación están cubiertos por las 23 pruebas aprobadas de `infrastructure_supabase`. La prueba `live_test.dart` fue omitida por carecer de `LIVE_FIXTURES`; no se afirma nueva validación SQL/RLS/Edge. Las pruebas móviles de interfaz y backend Python no se repitieron porque sus artefactos no cambiaron.

## Riesgos, limitaciones y cierre

- E-06 integral sigue **pendiente de validación**, igual que la latencia real de E-03/Postgres Changes con servidor y red. La suite de widgets comprueba propagación funcional del stream, no entrega de eventos por RLS.
- El mapa depende de un proveedor de mosaicos configurado y de su conectividad. Si no hay coordenadas o falta configuración/atribución, la interfaz informa el motivo.
- Marcadores con coordenadas idénticas pueden superponerse visualmente; las tarjetas y la selección mantienen sus identificadores independientes. No se añadió agrupación ni geocodificación.
- No se resolvieron los hallazgos ajenos a 11A de RF-05, RF-06 y RF-12. El registro público continúa condicionado al texto jurídico real de la política de tratamiento.

**Estado RF-08 al cierre de 11A:** implementación funcional de la vista y los cinco escenarios de HU-08.1 con pruebas de widget aprobadas; cumplimiento de rendimiento E-06 y sincronización E-03 extremo a extremo aún no acreditado. El checkpoint de implementación es un commit local en `feat/rf08-vista-operativa`; no hay push ni merge. La identificación del commit y el estado final del árbol se consignan en la entrega de la fase.
