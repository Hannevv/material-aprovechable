# Validación Windows de creación idempotente

Registro consolidado el **2026-12-11** para `wip/creacion-idempotente`. La fecha exacta de cada ejecución y los logs originales de Windows no se adjuntaron. Los resultados de esta sección fueron comunicados por la persona que ejecutó las pruebas en su PC; este documento no representa una nueva ejecución en el workspace. Base: `c871afaa6105421fba323978498d5582e0eabf4f`. Última corrección funcional revisada antes de este registro: `ea103a81e4db812031f71908031cdb9163e9a24e`.

## Herramientas y entorno comunicados

- Windows, Docker Desktop y Supabase CLI **3.2.0**.
- PostgreSQL local `127.0.0.1:54322` y API local `127.0.0.1:54321`; estas direcciones son del PC de prueba.
- Flutter/Dart para análisis y suites de apps/paquetes. La versión exacta de Flutter usada en estas ejecuciones no se informó.
- Python para las suites backend y Auth/PostgREST.

## Pruebas comunicadas como ejecutadas

| Área | Comando o comprobación | Resultado comunicado |
|---|---|---|
| Móvil, `apps/mobile_flutter` | `flutter analyze`; `flutter test` | Análisis sin issues; **26 aprobadas, 2 omitidas** por `LIVE_FIXTURES`. Pasó la regresión de creación ambigua. |
| Domain | `dart analyze`; `dart test` | Análisis sin issues; **21 aprobadas**. |
| Application | Análisis y pruebas Dart | Sin issues; **4 aprobadas**. |
| Infrastructure Supabase | `dart analyze`; `dart test` | Sin issues; **23 aprobadas, 1 live omitida**. Se corrigió la entrega tardía de datos de A tras cambio de sesión a B. |
| Infrastructure Mobile | `flutter analyze`; `flutter test` | Sin issues; **5 aprobadas**. El test de `SharedPreferencesAsync` usa backend en memoria compatible. |
| Panel ADMIN, `apps/admin_flutter_web` | `flutter analyze`; `flutter test` | Sin issues; **19 aprobadas**. |
| Migraciones | `supabase db reset` | Aplicación completa desde cero, incluida `20261210000100_creacion_idempotente.sql`. |
| Backend PostgreSQL | `ALLOW_LOCAL_TEST_RESET=1` y `python supabase/tests/backend_test.py` | **Ran 30 tests; OK**. Incluyó RLS, permisos, RPC, concurrencia, estados, rollback, aislamiento y creación idempotente con materiales. |
| Auth/PostgREST | `python supabase/tests/auth_http_test.py` | **Ran 5 tests; OK**. Incluyó Auth, API de creación/cancelación, protección de rol y bloqueo de DML directo. |
| Edge Function | `supabase functions serve crear_reciclador_con_app` | Arrancó en la ruta local `/functions/v1/crear_reciclador_con_app` con `verify_jwt=true`; no se usó `--no-verify-jwt`. No se comunicó una nueva suite automatizada de Edge para este incremento. |

Los 30 tests backend cubrieron la ruta repetida de `operacion_id`: misma operación y payload devuelve la misma solicitud sin duplicar materiales; payload diferente se rechaza; también se verificaron aislamiento por ciudadano, rollback por material inválido y ausencia de historial inicial. La unicidad es `(ciudadano_uid, operacion_id)`, con `NULL` permitido en solicitudes históricas. La RPC mantiene sus nombres públicos para las llamadas nombradas de PostgREST.

## Recorrido manual integrado comunicado

1. Se preparó un ADMIN local con `scripts/local/preparar.py admin` y se inició sesión en Flutter Web.
2. Desde el panel se creó un RECICLADOR `CON_APP` y `ACTIVO` mediante la Edge Function; apareció en el listado y pudo iniciar sesión en la aplicación móvil Android.
3. La política oficial no estaba disponible: `politica: null` mantuvo bloqueado el registro público ciudadano. Para la prueba se creó una cuenta Auth de prueba y su perfil con la RPC real `crear_perfil_ciudadano`.
4. El ciudadano creó una solicitud `PENDIENTE`; ADMIN la asignó al reciclador; el reciclador la marcó `RECOLECTADA`; ADMIN visualizó el estado final.

Es un recorrido manual comunicado, separado de las suites automatizadas. No acredita GPS real, builds de distribución ni aceptación integral.

## Omisiones y límites

- Las dos pruebas móviles y la prueba live de Infrastructure Supabase con `LIVE_FIXTURES` fueron **omitidas**, no aprobadas. El harness histórico requiere puertos 54324–54328, JWT sintéticos, proxy y servicios separados; no es portable directamente al Supabase CLI estándar. La integración actual se comprobó mediante CLI, suites backend/HTTP y recorrido manual.
- La intención local contiene `operacion_id`, UID, materiales, descripción y ubicación. Se guarda antes de enviar, sobrevive reinicios normales y se elimina al reconciliar una solicitud confirmada. Una respuesta ambigua bloquea nuevas intenciones; si la consulta no encuentra solicitud, conserva la intención y reintenta con la misma clave. No se guardan contraseñas ni tokens. Borrar datos, desinstalar o sufrir un fallo físico de almacenamiento queda fuera de la garantía; SharedPreferences no es almacenamiento cifrado.
- Permanecen sin validación en esta evidencia GPS real, compilaciones de distribución Android/iOS, ejecución automatizada de `LIVE_FIXTURES` con CLI estándar y aceptación integral RF/HU/QAW.

Observaciones no bloqueantes comunicadas: existen versiones nuevas de algunas dependencias Flutter/Dart; `geolocator_android` emite un warning de API deprecada; Supabase advierte que `auth.email.enable_signup` quedará deprecado; la suite Python mostró algunos `ResourceWarning` históricos de conexiones psycopg. No se actualizaron dependencias para este cierre.

## Auditoría del checkpoint

Antes de editar esta evidencia, `git status` indicó árbol limpio y rama sincronizada con `origin/wip/creacion-idempotente`; `git diff` y `git diff --check` no mostraron cambios. La auditoría final de documentación, exclusión de archivos locales y estado remoto se registra en el cierre de la rama. Este documento no incorpora credenciales, claves administrativas, tokens ni salidas completas de `supabase status`.
