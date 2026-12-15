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

**Estado al checkpoint original de implementación:** los cinco escenarios de HU-08.1 tenían pruebas de widget aprobadas; E-03 aún no contaba con recorrido real comunicado y E-06 seguía sin ensayo integral. El commit fue `7be9b9fe69d1257a37b70d3b3cf70d434d3bd7a5` en `feat/rf08-vista-operativa`, publicado posteriormente en GitHub.

## Cierre posterior a la validación manual de Windows — 2026-12-14

Esta sección registra **resultados comunicados por el usuario**, realizados en su clon independiente `C:\src\material-aprovechable-rf08`; Codex no tuvo acceso a ese clon ni a las capturas originales. No se confunden con las pruebas automatizadas anteriores ni con la captura de widget simulado de este repositorio. El usuario informó Supabase CLI 3.2.0 local real, Flutter 3.38.3/Dart 3.10.1 (framework `19074d12f7`, canal `[user-branch]`, origen desconocido), Python 3.13, Docker Desktop, Chrome y emulador Android API 37. Reutilizó la base local sin resetearla y no usó datos personales reales. Las coordenadas GPS procedieron de simulación ADB; GPS físico permanece pendiente.

Se crearon cuatro solicitudes ficticias desde la app móvil: A (Papel y Vidrio, GPS, PENDIENTE), B (Vidrio, dirección manual, PENDIENTE), C (Plástico y Vidrio, GPS, finalmente ASIGNADA) y D (Metal, GPS, finalmente CANCELADA). La descripción textual de A, `RF08-A GPS papel plastico`, no correspondía a los materiales **registrados** Papel y Vidrio. El usuario cotejó los materiales en móvil y web y ajustó solo la expectativa manual del filtro: no se editó el registro ni el código. El filtro `PENDIENTE + PLASTICO` mostró solo C entre las solicitudes de prueba; `PENDIENTE + VIDRIO` mostró A, B y C antes de la asignación.

| Historia y escenario oficial | Resultado manual comunicado | Evidencia disponible para Codex |
| --- | --- | --- |
| HU-08.1, **Escenario 1: Vista por defecto** — «Cuando el ADMIN abre la vista operativa», muestra las solicitudes «Pendiente» en la lista y marcadores para las que poseen coordenadas. | A, B y C visibles; A y C en mapa; filtro inicial PENDIENTE y material sin restricción. **Satisfactorio.** | Confirmación directa del usuario; capturas mencionadas, archivos originales no accesibles. |
| HU-08.1, **Escenario 2: Filtros operativos** — al seleccionar uno o ambos filtros, lista y mapa muestran únicamente solicitudes que cumplen los criterios. | Combinaciones de estado/material correctas; C pasó de PENDIENTE a ASIGNADA y apareció bajo `ASIGNADA + VIDRIO` con marcador. **Satisfactorio.** | Confirmación directa del usuario. |
| HU-08.1, **Escenario 3: Relación lista–mapa** — al seleccionar en lista una solicitud con coordenadas, puede identificar su ubicación correspondiente en el mapa. | «Ver en mapa» centró y resaltó el marcador correspondiente. **Satisfactorio.** | Confirmación directa del usuario. |
| HU-08.1, **Escenario 4: Selección desde el mapa** — al seleccionar un marcador, se presentan los datos operativos y puede identificarse la solicitud en la lista. | Detalle y tarjeta asociados resaltados; cambio de selección correcto. **Satisfactorio.** | Confirmación directa del usuario. |
| HU-08.1, **Escenario 5: Actualización automática** — un cambio relevante en la vista abierta se refleja sin recarga manual. | Creación y cancelación de D aparecieron y se retiraron de lista/mapa sin recarga. **Satisfactorio.** | Creación respaldada por capturas comunicadas, no accesibles; retirada confirmada directamente por el usuario. |

La numeración y los enunciados Dado/Cuando/Entonces vigentes de HU-08.1 son:

1. **Escenario 1: Vista por defecto.** «Dado que existen solicitudes registradas / Cuando el ADMIN abre la vista operativa / Entonces el sistema muestra las solicitudes «Pendiente» en la lista y representa mediante marcadores aquellas que posean coordenadas.»
2. **Escenario 2: Filtros operativos.** «Dado que existen solicitudes con diferentes estados y tipos de material / Cuando el ADMIN selecciona uno o ambos filtros / Entonces la lista y el mapa muestran únicamente las solicitudes que cumplen los criterios seleccionados.»
3. **Escenario 3: Relación lista–mapa.** «Dado que una solicitud posee coordenadas / Cuando el ADMIN selecciona la solicitud en la lista / Entonces puede identificar su ubicación correspondiente en el mapa.»
4. **Escenario 4: Selección desde el mapa.** «Dado que una solicitud se encuentra representada mediante un marcador / Cuando el ADMIN selecciona el marcador / Entonces el sistema presenta sus datos operativos y permite identificar la solicitud correspondiente en la lista.»
5. **Escenario 5: Actualización automática.** «Dado que el ADMIN mantiene abierta la vista correspondiente / Cuando se produce un cambio relevante en una solicitud visible bajo el filtro activo / Entonces el sistema actualiza la información sin requerir una recarga manual.»

Los casos alternativos observados incluyen B en la lista con dirección manual y sin marcador; C dejó el filtro de pendientes al asignarse a un reciclador activo SIN_APP. Los estados vacío, error y carga continúan cubiertos por pruebas de widget, no por el recorrido manual comunicado.

**E-03:** la medida oficial pide que, en el 100 % de las pruebas, una solicitud nueva aparezca automáticamente en la lista y, si tiene coordenadas, también en el mapa, sin recarga manual. El usuario comunicó **una ejecución local real satisfactoria**: con el panel abierto y tres solicitudes de prueba/dos marcadores, creó D desde el móvil y observó cuatro solicitudes/tres marcadores sin recarga; al cancelarla, D salió de ambas representaciones sin recarga. Esto acredita funcionalmente el recorrido observado, no una tasa estadística más amplia ni un tiempo de entrega: **no se cronometró**. El riesgo de retirada invisible para RECICLADOR por RLS, ajeno a este recorrido ADMIN, continúa pendiente.

**E-06:** **pendiente**. La medición automatizada de 376 ms solo cubre widgets con repositorio en memoria. No hubo ensayo real de 200 solicitudes con lista y mapa completos en máximo cinco segundos bajo conexión estable.

**Reproducibilidad de dependencias:** el usuario encontró ocho entradas transitivas nuevas en `apps/mobile_flutter/pubspec.lock` después de `flutter pub get` en Windows y no descartó el cambio. Codex reprodujo **exactamente las mismas ocho entradas**, sin cambios de versiones existentes, en una copia aislada del checkpoint `7be9b9f` con Flutter 3.38.3/Dart 3.10.1. La fuente es `infrastructure_mobile` → dependencia directa `shared_preferences: ^2.5.3` → variantes de plataforma; `file 7.0.1` llega por las variantes Linux/Windows. El lockfile versionado estaba incompleto respecto del `pubspec.yaml` ya existente. Se corrigió solo ese lockfile en el commit independiente `c7f55ac3d1314ea02ca535880839acfbb93f2dc4`, sin `flutter pub upgrade`. En el checkout de Codex, `flutter pub get` ya no produjo más cambios; `flutter analyze --no-pub` pasó sin problemas y `flutter test --no-pub --concurrency=1 --reporter expanded` aprobó **26 pruebas y omitió 2** por `LIVE_FIXTURES`. Esta validación del lockfile no afirma ejecución en el clon Windows del usuario.

Durante la preparación de `develop`, Codex comprobó también el lockfile propio de `packages/infrastructure_mobile` en la misma copia aislada. `flutter pub get` reprodujo **12 entradas transitivas ausentes**, las ocho relacionadas con `shared_preferences` y cuatro adicionales de `path_provider`/`platform`, sin retirar ni actualizar versiones ya fijadas. Se corrigió únicamente ese lockfile en el commit independiente `c2724e2` de `develop`; después `flutter pub get` no generó otro diff, `flutter analyze --no-pub` terminó sin problemas y `flutter test --no-pub --concurrency=1 --reporter expanded` aprobó **5/5** pruebas del paquete. No se atribuye esta comprobación al Windows del usuario.

RF-08/HU-08.1 quedan **validados funcionalmente para los escenarios manuales comunicados y para los widgets automatizados**. La aceptación de E-06, GPS físico y cualquier métrica de latencia E-03 no se infiere de estos resultados.
