# Auditoría integral RF/HU/QAW del MVP

> **Actualización posterior:** la tabla y el conteo siguientes conservan la auditoría de fase 10 sobre `master` en `6333f6b`. El estado de RF-08/HU-08.1 tras la fase 11A y la validación manual comunicada el 2026-12-14 está en [informe de fase 11A](informe-fase-11a.md). La implementación, las pruebas y la validación manual comunicada de RF-13/HU-13.1/RN-10/E-09 están en la [trazabilidad de fase 11B](trazabilidad-fase-11b.md) y el [informe de fase 11B](informe-fase-11b.md). El cierre de integración RF-08/RF-13 consta en su [informe](integracion-rf08-rf13.md). No se debe interpretar el conteo histórico como el estado actual del MVP ni como aceptación integral.

Base: `master` en `6333f6beb39a2db10e90306a8db79be2d3e35b63`. Auditoría documental y de código del 2026-12-11; **no se ejecutaron suites nuevas**. Los documentos DOCX corregidos declarados autoritativos en la conversación no están versionados ni accesibles en este workspace; por eso el inventario verificable procede de `README.md`, `docs/trazabilidad.md`, `docs/trazabilidad-fases-8-9.md`, contratos, código, pruebas y evidencias. Los ID 01.1–12.1 se interpretan como HU según esas matrices. No se inventan requisitos adicionales ni se certifica equivalencia con los DOCX ausentes.

**Criterio:** CUMPLIDO requiere implementación y prueba/evidencia razonable; PARCIAL indica limitación concreta; NO VERIFICADO indica ausencia de medición o ejecución suficiente; NO CUMPLIDO requiere incumplimiento demostrado. Las suites de Windows son resultados comunicados por quien las ejecutó, registrados en [validación Windows](evidencias/creacion-idempotente/validacion-windows.md), no nuevas ejecuciones de esta auditoría. Las evidencias históricas de [fases 5–7](informe-fases-5-7.md) y [8–9](informe-fases-8-9.md) se distinguen de esa validación. `LIVE_FIXTURES` omitidos en Windows no se cuentan como aprobados allí.

Abreviaturas de rutas en la tabla: **M** = `apps/mobile_flutter/lib/presentation/`; **W** = `apps/admin_flutter_web/lib/presentation/`; **S** = `supabase/migrations/`; **B** = `supabase/tests/backend_test.py`; **MT/WT** = tests de la app móvil/web; **IS** = `packages/infrastructure_supabase/`; **V** = evidencia Windows citada arriba; **F89/F57** = informes históricos citados arriba. Los nombres de pruebas indicados se encuentran en esos archivos.

| ID | Requisito / historia | Implementación | Prueba | Evidencia | Estado |
|---|---|---|---|---|---|
| RF-01 | Registro y autenticación por rol | Auth, `crear_perfil_ciudadano`, M/W `session_controller.dart` | B `test_profile_requires_acceptance`; MT registro/login; WT acceso | V; F89; política entregada nula | PARCIAL |
| RF-02 | Autorización y aislamiento | S `seguridad.sql`, RPC, Edge; guards UI | B `test_rls_isolation_and_materials`, `test_no_direct_dml_for_any_client`; Auth HTTP | V 30/30 y 5/5 | CUMPLIDO |
| RF-03 | Crear solicitud con materiales y ubicación | S `registro.sql`, `creacion_idempotente.sql`; M `mobile_controller.dart`; Domain Strategy | B `test_creacion_idempotente_por_ciudadano_y_materiales`; MT GPS simulado/manual | V; GPS real pendiente | PARCIAL |
| RF-04 | Consultar solicitudes propias | RLS SELECT, IS `repositories.dart`/`observer.dart`, M lista | B `test_rls_isolation_and_materials`; MT Stream/lista | V; F89 | CUMPLIDO |
| RF-05 | Reciclador consulta asignaciones propias mientras ACTIVO | RLS, IS Observer, M vista reciclador | B `test_recycler_visible_only_active_assigned`; MT y live histórico | V; F57 retirada invisible documentada | PARCIAL |
| RF-06 | Reciclador marca recolectada | S `transiciones.sql`, M controlador | B `test_recycler_recollection_and_history`, `test_recollection_waits_for_inactivation`; MT | V; F89 | CUMPLIDO |
| RF-07 | Administración de recicladores | S `registro.sql`/`alta_con_app.sql`, Edge, W | B gestión/modalidad; WT; Edge integración histórica; recorrido manual | V; F57/F89 | CUMPLIDO |
| RF-08 | Panel ADMIN de solicitudes, filtros y mapa | W `admin_controller.dart`/`admin_app.dart`, IS filtro | WT filtros/mapa; Chromium histórico | F89; sin carga E-06 | PARCIAL |
| RF-09 | Asignación manual a reciclador activo | S `transiciones.sql`, W controlador | B `test_concurrent_assignment_e08`, `test_assignment_waits_for_inactivation`; WT | V; F89 | CUMPLIDO |
| RF-10 | Cierre administrativo permitido | S `transiciones.sql`, W controlador | B `test_concurrent_final_transitions`, `test_final_states_no_reopen`; WT | V; F89 | CUMPLIDO |
| RF-11 | Historial de cambios | `historial_estados`, RPC, W historial | B `test_recycler_recollection_and_history`, `test_rollback_when_history_insert_fails`; WT | V; F89 | CUMPLIDO |
| RF-12 | Cancelación ciudadana PENDIENTE | `cancelar_solicitud(solicitud_id,estado_esperado)`, M controlador | B `test_cancel_owner_and_expected_state`, `test_concurrent_assignment_cancel`; MT | V; F89 | CUMPLIDO |
| HU-01.1 | Ciudadano se registra y acepta política | M registro, Auth/RPC; `assets/config.json` | MT política/contraseña; B perfil | V; `politica: null` bloquea registro público por decisión vigente | PARCIAL |
| HU-01.2 | Iniciar sesión según rol | M/W sesión, Auth | MT/WT login y rol; Auth HTTP | V; F89 | CUMPLIDO |
| HU-01.3 | Cerrar sesión y limpiar estado | M/W sesiones, IS Observer | MT/WT logout/cambio; IS `test('logout vacía…')` | V; F89 | CUMPLIDO |
| HU-02.1 | Acceso a recursos solo autorizado | RLS, grants, RPC, Edge, guards | B DML/rol; Auth HTTP; WT rechazo | V; F89 | CUMPLIDO |
| HU-03.1 | Solicitud con uno/varios materiales, descripción y GPS/manual | M formulario, Domain ubicación, RPC idempotente | MT límites 0/250/>250, GPS fake/manual; B atomicidad | V; GPS físico pendiente | PARCIAL |
| HU-04.1 | Ciudadano consulta sus solicitudes | RLS y M lista/Stream | B aislamiento; MT lista/reentrada | V; F89 | CUMPLIDO |
| HU-05.1 | Reciclador ve asignadas y ubicación | RLS ACTIVO/ASIGNADA; M lista/mapa | B visibilidad; MT mapa/dirección; IS reconciliación | V; F57 limitación RLS | PARCIAL |
| HU-06.1 | Reciclador recolecta asignación propia | RPC, M confirmación | B ajena/inactivo/final; MT | V; F89 | CUMPLIDO |
| HU-07.1 | ADMIN registra CON_APP y SIN_APP | Edge, RPC interna/SIN_APP, W gestión | B modalidad; Edge 7 históricas; WT; recorrido manual | V; F57/F89 | CUMPLIDO |
| HU-07.2 | ADMIN consulta recicladores | RLS ADMIN, W lista | B gestión; WT | V; F89 | CUMPLIDO |
| HU-07.3 | ADMIN edita datos permitidos | RPC `actualizar_reciclador`, W | B `test_recycler_management_and_inactivation`; WT | V; F89 | CUMPLIDO |
| HU-07.4 | ADMIN inactiva/reactiva | RPC `cambiar_estado_reciclador`, W | B inactivación/carreras; WT | V; F89 | CUMPLIDO |
| HU-08.1 | ADMIN filtra y localiza solicitudes | W filtros/mapa, IS consultas | WT combinados/mapa; Chromium histórico | F89; E-06 sin medición | PARCIAL |
| HU-09.1 | ADMIN asigna manualmente | RPC, W | B carreras y activo; WT | V; F89 | CUMPLIDO |
| HU-10.1 | ADMIN cancela/recolecta con precondición | RPC, W snapshot esperado | B estados finales/concurrencia; WT | V; F89 | CUMPLIDO |
| HU-11.1 | ADMIN consulta historial | tabla/RLS, IS repositorio, W | B historial/rollback; WT | V; F89 | CUMPLIDO |
| HU-12.1 | Ciudadano cancela propia PENDIENTE | RPC, M confirmación | B propietario/conflicto; MT | V; F89 | CUMPLIDO |
| E-01 | Acceso ADMIN exclusivo | RLS/RPC/Edge y W guard | B/HTTP, WT, Chromium histórico | V; F89 | CUMPLIDO |
| E-02 | Aislamiento de datos y rechazo sin filtración | RLS, grants, RPC | B aislamiento/DML/ajeno; Auth HTTP | V | CUMPLIDO |
| E-03 | Sincronización de vistas | Postgres Changes `S/20261118000600_realtime.sql`, IS Observer, ciclo de vida UI | IS reconexión/canal; live histórico WebSocket | F57/F89; retirada invisible por RLS | PARCIAL |
| E-04 | Desconexión y creación sin parcial/duplicado | RPC transaccional idempotente, intención durable local | B rollback/idempotencia; MT ambigüedad/reinicio; live histórico respuesta perdida | V; F89; no prueba física de corte/reinicio dispositivo | PARCIAL |
| E-05 | Recolección ajena rechazada | RLS/RPC `marcar_recolectada` | B `test_recycler_recollection_and_history`; live histórico | V; F89 | CUMPLIDO |
| E-06 | 200 solicitudes y mapa ≤5 s | W lista/filtros e índices backend | Sin ensayo de carga/latencia de 200; solo funcional | F89 declara ausencia de medición | NO VERIFICADO |
| E-07 | Inactivación impide operaciones | RLS/RPC y bloqueo de perfil | B `test_recollection_waits_for_inactivation`, asignación/inactivación; MT | V; F89 | CUMPLIDO |
| E-08 | Asignaciones concurrentes conservan integridad | RPC bloqueos/estado, historial | B `test_concurrent_assignment_e08` y carreras relacionadas | V 30/30; F57 | CUMPLIDO |

## Reglas transversales comprobadas

- **Estados:** `PENDIENTE→ASIGNADA/CANCELADA`, `ASIGNADA→RECOLECTADA/CANCELADA`; finales sin reapertura. La autoridad está en `transiciones.sql`, no en State Flutter. B `test_final_states_no_reopen` y pruebas de carreras cubren rechazo y estado esperado.
- **Historial:** `historial_estados` registra anterior/nuevo, ejecutor, rol, fecha y reciclador asociado en la misma transacción; B verifica rollback ante fallo de inserción y ausencia de historial inicial. El panel lo consulta cronológicamente.
- **Seguridad:** `auth.uid()` determina propietario; roles protegidos, RLS y grants limitan lecturas/DML; Edge guarda `service_role` en servidor. Rechazos de no autorizados no devuelven estado; conflictos autorizados pueden devolver estado actual. Las pruebas backend/HTTP y Edge históricas sustentan estas afirmaciones.
- **Idempotencia:** `(ciudadano_uid, operacion_id)` UNIQUE con `NULL` histórico permitido; `ON CONFLICT ON CONSTRAINT`; misma intención/datos retorna la misma solicitud, datos distintos se rechazan. Intención local persiste reinicios normales, con límites documentados en [creación idempotente](creacion-idempotente.md). IS descarta resultados tardíos tras cambio de UID.
- **Realtime:** suscripción como señal y reconsulta RLS autorizada al reconectar, foreground, reentrada y tras operaciones; no hay polling permanente. Un estado final oculto por RLS puede quedar temporalmente en pantalla mientras no haya señal disponible. No se garantiza latencia de actualización continua.
- **Calidad sin ID adicional:** disponibilidad, rendimiento de producción, GPS físico, accesibilidad integral y operación remota no tienen ensayo suficiente en esta evidencia. Mantenibilidad cuenta con separación Domain/Application/Infrastructure y análisis estático comunicado, sin métrica formal de mantenibilidad.

## Alcance excluido

Rutas automáticas, asignación automática, IA, chat, pagos, recompensas, push, correo, recuperación/cambio de contraseña, geocodificación, agenda, reasignación, catálogo dinámico, estadísticas avanzadas, múltiples organizaciones, multitenencia, medición de toneladas y medición de ingresos están fuera del MVP por instrucción actual. No se cuentan como RF/HU incumplidos. No hay ID propio para ellos en el inventario accesible.

**Conteo de 37 ID encontrados:** 12 RF (8 CUMPLIDO, 4 PARCIAL), 17 HU (13 CUMPLIDO, 4 PARCIAL), 8 E/QAW (5 CUMPLIDO, 2 PARCIAL, 1 NO VERIFICADO). Total: **26 CUMPLIDO, 10 PARCIAL, 0 NO CUMPLIDO, 0 FUERA DE ALCANCE, 1 NO VERIFICADO**. La limitación de fuentes autoritativas puede modificar este inventario cuando se adjunten los DOCX corregidos.
