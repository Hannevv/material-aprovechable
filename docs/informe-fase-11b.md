# Fase 11B — priorización asistida RF-13

## Alcance y checkpoints de entrada

Se continuó en `feat/rf13-priorizacion-solicitudes`, creada desde `develop` en `d189ff2140ee6a7faa797540dde39210e951b27e`. Al recuperar la ejecución interrumpida había cambios RF-13 sin commit, que se conservaron. `master` y `origin/master` permanecían en `6333f6beb39a2db10e90306a8db79be2d3e35b63`. No se fusionó RF-13 con `develop` o `master`.

El cierre de fase 11A está documentado en [su informe](informe-fase-11a.md): los cinco escenarios HU-08.1 y el recorrido E-03 fueron comunicados como satisfactorios por el usuario en Windows el 14-12-2026; E-06 integral (200 solicitudes con backend y navegador reales en ≤5 s) continúa pendiente. El lockfile de `apps/mobile_flutter` recibió ocho dependencias transitivas faltantes por `shared_preferences` en el commit `c7f55ac`; el de `packages/infrastructure_mobile` recibió doce en `c2724e2`. Se reprodujeron con Flutter 3.38.3/Dart 3.10.1, sin `pub upgrade`. RF-08 entró en `develop` mediante merge explícito `161e7e3`, y `develop` quedó publicado en `d189ff2`. La rama RF-08 se conservó.

## Diseño y decisiones

`PriorizacionSolicitudes` es una regla pura de Domain. Solo evalúa solicitudes PENDIENTE con la antigüedad de `fechaCreacion`: BAJA antes de 24 horas, MEDIA desde 24 hasta antes de 72 y ALTA desde 72. Devuelve nivel y explicación. No lee coordenadas, materiales, cantidad, usuario ni reciclador. No persiste el nivel y no modifica estado, asignación ni historial.

El controlador ADMIN toma una referencia UTC al recibir la lista autorizada y la comparte para la evaluación y el ordenamiento de esa representación. Ordena una copia: ALTA, MEDIA, BAJA; en igualdad, creación más antigua y luego ID. La opción de ordenar se ofrece solo en PENDIENTE; conserva la selección por ID y los marcadores de RF-08. La lista no cambia de filtro ni se crea una colección paralela para el mapa. En modo de prioridad la tarjeta seleccionada conserva su posición según el orden; el detalle seleccionado permanece visible. Fuera de ese modo se conserva el comportamiento de RF-08 que adelanta la tarjeta seleccionada.

Para el paso del tiempo se programa **un temporizador para el próximo umbral**, calculado entre las solicitudes pendientes visibles. Al dispararse se obtiene una referencia nueva, se notifica a la UI y se programa el siguiente umbral. Stream, reentrada/foreground y reconexión mantienen la reconciliación existente; el temporizador se cancela al cambiar de filtro, sesión o destruir el controlador. No hay polling periódico ni nueva llamada de red por el temporizador.

La hora proviene del reloj local del navegador, convertida a UTC. La fecha de creación procede del backend. Esto permite una actualización sin contrato nuevo, pero un reloj de cliente desajustado adelanta o atrasa los umbrales; un cambio manual del reloj también puede posponer el próximo temporizador hasta que ocurra una reentrada/stream. Una hora obtenida del servidor requeriría una nueva consulta o contrato y quedó fuera del cambio autorizado. No se presenta la hora local como autoritativa del backend.

No se cambiaron contratos de repositorios, SQL, migraciones, RLS, RPC, Edge Functions ni app móvil. Los parámetros opcionales de reloj/temporizador del constructor del controlador preservan sus invocaciones existentes y permiten pruebas deterministas.

## Archivos del incremento

| Archivo | Cambio |
| --- | --- |
| `packages/domain/lib/src/prioridad.dart` | Nueva regla y nivel sugerido. |
| `packages/domain/lib/domain.dart` | Exporta la regla. |
| `packages/domain/test/prioridad_test.dart` | Umbrales, exclusión, explicación, determinismo y orden. |
| `apps/admin_flutter_web/lib/presentation/admin_controller.dart` | Referencia UTC, temporizador, orden opcional y limpieza de sesión. |
| `apps/admin_flutter_web/lib/presentation/admin_app.dart` | Control de orden y presentación de prioridad en tarjeta/detalle. |
| `apps/admin_flutter_web/lib/presentation/ui_common.dart` | `PrioridadInfo`. |
| `apps/admin_flutter_web/test/prioridad_controller_test.dart` | Transición sin Realtime, orden y limpieza. |
| `apps/admin_flutter_web/test/prioridad_view_test.dart` | Nivel/explicación/orden, filtros, mapa y tiempo. |
| `apps/admin_flutter_web/test/operational_view_test.dart` | Viewport controlado en un escenario RF-08 para mantener montada la tarjeta tras crecer su contenido. Sin cambio de expectativa funcional. |
| `docs/trazabilidad-fase-11b.md`, `docs/informe-fase-11b.md`, `docs/trazabilidad-integral-rf-hu-qaw.md` | Trazabilidad actual, informe y enlace desde auditoría histórica. |

## Trazabilidad y E-09

La [matriz específica](trazabilidad-fase-11b.md) relaciona RF-13, los cuatro escenarios HU-13.1, RN-10, los alternativos y E-09 con código y pruebas. Los casos controlados aplican la misma regla, datos y referencia UTC dos veces y obtienen el mismo nivel y explicación en todos los límites ensayados. Las pruebas de controlador y widget comprueban que la explicación se muestra y no ocurre asignación automática. En el checkpoint de implementación `e358b95`, **E-09 estaba verificado para el conjunto unitario/widget controlado**; la validación posterior con ADMIN autenticado y backend local se registra abajo. No se infiere el cumplimiento integral de E-09 a partir del build.

## Pruebas ejecutadas en este workspace

Flutter 3.38.3 stable, Dart 3.10.1, Linux; dependencias restauradas sin `pub upgrade`. Todos los comandos se ejecutaron en el directorio del paquete/app indicado. Las suites anteriores a esta fase se citan solo como historial en el informe de 11A.

| Comprobación | Resultado real |
| --- | --- |
| `dart test` en `packages/domain` | **24/24**; tres pruebas nuevas de prioridad. |
| `dart analyze` en `packages/domain` | Sin problemas. |
| `dart test` en `packages/application` | **4/4**. |
| `dart analyze` en `packages/application` | Sin problemas. |
| `dart test` en `packages/infrastructure_supabase` | **23 aprobadas, 1 omitida** (`LIVE_FIXTURES` requiere servicios reales). |
| `dart analyze` en `packages/infrastructure_supabase` | Sin problemas. |
| `flutter test --no-pub` en `packages/infrastructure_mobile` | **5/5**. |
| `flutter analyze --no-pub` en `packages/infrastructure_mobile` | Sin problemas. |
| `flutter analyze --no-pub` en `apps/mobile_flutter` | Sin problemas. |
| `flutter test --no-pub` en `apps/mobile_flutter` | **26 aprobadas, 2 omitidas** por `LIVE_FIXTURES`. |
| `flutter test --no-pub --reporter expanded` en `apps/admin_flutter_web` | **31/31**: 19 pruebas históricas del panel, 6 RF-08 y 6 RF-13. E-06 de widget midió **359 ms** para 200 filas/150 marcadores en la suite final; no representa E-06 integral. |
| `flutter analyze --no-pub` en `apps/admin_flutter_web` | Sin problemas. |
| `flutter build web --release --no-pub` en `apps/admin_flutter_web` | Correcto, `build/web`. |
| `git diff --check` | Sin errores. |

La regresión del panel incluye asignación, cancelación, recolección, historial, filtros, selección bidireccional y sincronización de RF-08. Las suites de infraestructura/móvil cubren la creación idempotente existente. Las pruebas nuevas usan reloj y temporizador inyectados; no hay esperas arbitrarias. La suite completa del panel se volvió a ejecutar tras ajustar el viewport de un test previo y el ancho del control de orden. Durante la primera corrida completa fallaron tres tests de widget por desplazamientos/elementos desmontados; tras esos ajustes, 31/31 pasaron. No se interpretan esas primeras fallas como defectos del backend.

**Evidencia funcional ejecutada por Codex en el checkpoint de implementación:** resultados de pruebas automáticas y aserciones de widget sobre texto visible, orden de tarjetas, marcadores, selección y ausencia de mutación. El build Web fue generado. Codex no levantó Supabase local en esa ejecución ni obtuvo una captura de navegador autenticado de RF-13. La captura anterior de RF-08 en [evidencias de 11A](evidencias/fase-11a/vista-operativa-widget.png) no demuestra RF-13. No se presentan capturas simuladas como recorrido real.

## Cierre manual comunicado por el usuario

El usuario comunicó una validación satisfactoria en Windows con Flutter Web en Chrome, aplicación móvil en emulador Android y Supabase **local**, con ADMIN autenticado. Estos resultados **no son ejecuciones de Codex**; no se adjuntaron capturas originales para auditarlas aquí. Se crearon tres solicitudes ficticias desde móvil y se ajustó únicamente su `fecha_creacion` con SQL local para simular 1, 25 y 73 horas. No se modificó código fuente, no se reinició ni restableció Supabase y el árbol de su clon terminó limpio en `e358b95d14bf02fc3b4f31bf3cc4c283f827c20c`.

| Escenarios manuales comunicados como aprobados | Observación |
| --- | --- |
| 1–4: BAJA, MEDIA, ALTA y explicación de cada nivel | El panel ADMIN mostró los niveles y sus causas para las antigüedades preparadas. |
| 5–6: orden por prioridad y por antigüedad | Se comprobó el orden de cinco solicitudes. El desempate por UUID **solo** tiene prueba automática, no manual. |
| 7–10: lista→mapa, mapa→lista, selección al ordenar y filtros | Se conservó la correspondencia y la selección en la vista RF-08. |
| 11–13: exclusión de ASIGNADA, CANCELADA y RECOLECTADA | No participaron en la priorización de pendientes. |
| 14–15: BAJA→MEDIA a las 24 h y MEDIA→ALTA a las 72 h | Ambas transiciones se observaron durante la espera **sin actualizar manualmente el panel**. |
| 16–17: ausencia de cambios automáticos de estado e integridad del repositorio | PostgreSQL confirmó las tres solicitudes aún PENDIENTE; el clon conservó el commit esperado y árbol limpio. |

Las descripciones ficticias tenían tabulaciones iniciales, lo que dificultó las primeras consultas SQL; no alteró el cálculo de RF-13. El usuario no comunicó medición de latencia ni una serie estadística adicional. E-09 queda **satisfecho en el conjunto controlado automatizado y en este recorrido manual local comunicado**: niveles y explicaciones observados, dos transiciones sin refresco y ausencia de cambios automáticos. La exigencia formal de 100 % se limita a los casos controlados ejecutados; no se extrapola a todas las condiciones de operación. La dependencia del reloj del cliente permanece. E-06 integral y las pruebas `LIVE_FIXTURES` omitidas siguen pendientes.

## Validación manual en Windows

Usa **un clon nuevo** para no sobrescribir cambios de tu clon existente. Los siguientes comandos no borran la base ni hacen `db reset`; `supabase start` aplica migraciones al iniciar y `supabase migration up --local` aplica solo las pendientes. Trabaja exclusivamente con Supabase local y cuentas/solicitudes ficticias.

```powershell
Set-Location C:\src
git clone https://github.com/Hannevv/material-aprovechable.git material-aprovechable-rf13
Set-Location .\material-aprovechable-rf13
git switch --track origin/feat/rf13-priorizacion-solicitudes
git log -1 --oneline
supabase start
supabase migration up --local
supabase status
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r supabase\tests\requirements.txt
.\.venv\Scripts\python.exe scripts\local\preparar.py configurar
```

Si usas Python 3.12, sustituye `-3.13` por `-3.12`. Sigue [la guía completa de Windows](ejecucion-local-windows.md) para instalar Flutter 3.38.3, Dart 3.10.1 (incluido), Supabase CLI 3.2.0 y Docker Desktop; para crear un ADMIN **local ficticio** (`.\.venv\Scripts\python.exe scripts\local\preparar.py admin`) si aún no existe; y para iniciar Edge y el emulador. No ejecutes `supabase db reset --local`: **elimina cuentas y solicitudes de la instancia local**. No ejecutes `git clean` ni `git reset` sobre tus otros clones.

```powershell
Set-Location C:\src\material-aprovechable-rf13\apps\admin_flutter_web
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 3000 --dart-define-from-file=../../config/local/web.json
```

Abre `http://localhost:3000`, entra con el ADMIN ficticio y verifica el reloj y zona horaria del PC. Para probar la regla con pocos registros, crea tres solicitudes ficticias desde la app móvil con un CIUDADANO de tu Supabase local (consulta la sección «Ejecutar móvil Android» de la guía). Si la política de tratamiento continúa en `null`, el autorregistro público permanece deshabilitado por diseño: utiliza un ciudadano ficticio ya creado en tu instancia local; **no coloques texto jurídico inventado**. Usa tres descripciones identificables, como `RF13-BAJA`, `RF13-MEDIA`, `RF13-ALTA`. Evita datos personales reales.

Para preparar antigüedades sin esperar 72 horas, **solo en una base local de ensayo** puedes actualizar `fecha_creacion` de las tres solicitudes ficticias. Esta operación **modifica datos existentes**: confirma previamente los UUID de prueba y no la ejecutes sobre otro proyecto. En PowerShell, desde la raíz del clon, identifica el contenedor y consulta las filas:

```powershell
$dbContainer = (docker ps --filter "name=supabase_db_material-aprovechable" --format "{{.Names}}" | Select-Object -First 1)
if (-not $dbContainer) { throw 'No se encontró la base Supabase local del proyecto' }
docker exec $dbContainer psql -U postgres -d postgres -c "select id, descripcion_material, estado, fecha_creacion from public.solicitudes where descripcion_material like 'RF13-%' order by fecha_creacion;"
```

Sustituye cada UUID por el que acabas de comprobar. **Cada `UPDATE` cambia la fecha de una solicitud**; los márgenes 1/25/73 horas evitan un cruce de umbral durante la observación. No alteres una solicitud que ya no esté PENDIENTE:

```powershell
docker exec $dbContainer psql -U postgres -d postgres -c "update public.solicitudes set fecha_creacion = now() - interval '1 hour' where id = 'UUID_BAJA' and estado = 'PENDIENTE' and descripcion_material = 'RF13-BAJA';"
docker exec $dbContainer psql -U postgres -d postgres -c "update public.solicitudes set fecha_creacion = now() - interval '25 hours' where id = 'UUID_MEDIA' and estado = 'PENDIENTE' and descripcion_material = 'RF13-MEDIA';"
docker exec $dbContainer psql -U postgres -d postgres -c "update public.solicitudes set fecha_creacion = now() - interval '73 hours' where id = 'UUID_ALTA' and estado = 'PENDIENTE' and descripcion_material = 'RF13-ALTA';"
```

`UPDATE fecha_creacion` directo es preparación artificial de datos locales y puede no generar la misma señal Realtime que una operación de producto. En el panel usa el botón **Actualizar** o vuelve a entrar a Solicitudes para consultar de nuevo. Comprueba BAJA/MEDIA/ALTA y sus explicaciones, activa «Ordenar por prioridad» y verifica ALTA→MEDIA→BAJA; con igual nivel verifica que la más antigua precede. Selecciona una solicitud GPS desde lista y mapa y comprueba que la selección persiste al ordenar; una solicitud de dirección manual debe seguir solo en la lista. Cambia el filtro a ASIGNADA y comprueba que no aparece ninguna prioridad sugerida. Para un cambio de estado real usa los controles ADMIN y verifica que la solicitud sale del conjunto PENDIENTE; no realices asignaciones automáticas. Verifica que las acciones manuales de asignar/cancelar/recolectar e historial siguen disponibles con sus permisos.

El paso de 24 y 72 horas exactas está probado con reloj controlado en unitarias. Si deseas observarlo en navegador sin esperar, prepara una solicitud ficticia a ~23 h 58 min y mantén abierta la vista hasta cruzar 24 h; la etiqueta debe pasar de BAJA a MEDIA sin recarga ni evento de base de datos. Repite a ~71 h 58 min para MEDIA→ALTA. Este ensayo usa el reloj de tu PC: si está desajustado, registra el desfase como limitación y no declares E-09 integral. Anota navegador/versión, estado de red, hora del PC, UUID ficticios, niveles antes/después y si hubo acciones automáticas. No uses producción ni datos reales.

## Riesgos y pendientes

- E-09 cuenta con pruebas controladas de Codex y un recorrido manual local satisfactorio comunicado por el usuario. No hay capturas originales accesibles aquí ni una muestra estadística mayor; el desempate UUID y los límites exactos siguen respaldados por pruebas automáticas.
- El reloj cliente puede tener desfase respecto del servidor. No se añadió endpoint de hora; requeriría autorización por cambiar contrato. El temporizador no consulta al backend.
- E-06 integral continúa pendiente de 200 solicitudes reales y cronometraje extremo a extremo. E-03 cuenta con un recorrido real satisfactorio comunicado por el usuario, sin latencia medida.
- Se mantienen pendientes de fases previas el GPS físico y las pruebas con `LIVE_FIXTURES`/infraestructura real que aquí se omitieron. La política de tratamiento permanece `null`; no se habilitó registro público con texto ficticio.
- RF-14, RF-15 y RF-16 no se iniciaron. La aceptación integral RF/HU/QAW tampoco.

## Checkpoint de implementación y cierre

La implementación RF-13 se publicó en `feat/rf13-priorizacion-solicitudes` como `e358b95d14bf02fc3b4f31bf3cc4c283f827c20c`; ese es el checkpoint que el usuario validó manualmente con árbol limpio. El cierre documental y la integración autorizada se registran en el [informe de integración RF-08/RF-13](integracion-rf08-rf13.md). La guía de validación anterior queda como procedimiento reproducible, no como evidencia de ejecución por Codex.
