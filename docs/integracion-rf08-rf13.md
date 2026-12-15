# Integración controlada de RF-08 y RF-13

## Referencias y alcance

Verificación del 2026-12-15, antes de actualizar `master`: `origin/master` en `6333f6beb39a2db10e90306a8db79be2d3e35b63`, `origin/develop` en `d189ff2140ee6a7faa797540dde39210e951b27e`, `origin/feat/rf08-vista-operativa` en `ccf2fe3d077be9438527159bb096002e877bdd28` y checkpoint RF-13 publicado en `origin/feat/rf13-priorizacion-solicitudes` en `e358b95d14bf02fc3b4f31bf3cc4c283f827c20c`. El árbol estaba limpio. Se verificó por ascendencia que RF-08 ya estaba en `develop` mediante `161e7e3` (`--no-ff`). El cierre documental manual de RF-13 se registró después en `9e1a2d2423e73df6229213b1d381f397aa99c22a`, sin cambiar código.

RF-13 se integró en `develop` con merge explícito `828e435` (`merge: integrate RF-13 assisted prioritization`). No hubo conflictos. Se comprobó por ascendencia que las ramas RF-08 y RF-13 están incluidas. El incremento combinado conserva la vista lista/mapa de RF-08, su sincronización y selección, y agrega el cálculo y orden sugerido de RF-13. No se modificaron contratos, migraciones, RLS, RPC ni Edge Function durante este cierre.

## Evidencia manual y automatizada

Los **17 escenarios manuales de RF-13** fueron comunicados como aprobados por el usuario en su Windows con Chrome, emulador Android y Supabase local. El detalle, la preparación de tres solicitudes ficticias, las transiciones observadas sin recarga y las limitaciones están en el [informe 11B](informe-fase-11b.md#cierre-manual-comunicado-por-el-usuario) y su [matriz](trazabilidad-fase-11b.md). Codex no ejecutó ese recorrido ni recibió capturas originales. La validación manual RF-08 y E-03 comunicada anteriormente consta en el [informe 11A](informe-fase-11a.md). E-06 integral continúa pendiente.

Tras el merge en `develop`, Codex ejecutó las siguientes comprobaciones **en este workspace Linux**, con Flutter 3.38.3/Dart 3.10.1. Para cada paquete se ejecutó `dart pub get --enforce-lockfile` o `flutter pub get --enforce-lockfile`, según corresponda. **Los seis pasaron y los seis `pubspec.lock` versionados quedaron sin cambios**. No se ejecutó `pub upgrade`.

| Proyecto | Suite ejecutada | Resultado | Análisis estático |
| --- | --- | --- | --- |
| `packages/domain` | `dart test --reporter expanded` | 24/24 | `dart analyze`: sin problemas |
| `packages/application` | `dart test --reporter expanded` | 4/4 | `dart analyze`: sin problemas |
| `packages/infrastructure_supabase` | `dart test --reporter expanded` | 23 aprobadas, 1 omitida por `LIVE_FIXTURES` | `dart analyze`: sin problemas |
| `packages/infrastructure_mobile` | `flutter test --no-pub --reporter expanded` | 5/5 | `flutter analyze --no-pub`: sin problemas |
| `apps/mobile_flutter` | `flutter test --no-pub --reporter expanded` | 26 aprobadas, 2 omitidas por `LIVE_FIXTURES` | `flutter analyze --no-pub`: sin problemas |
| `apps/admin_flutter_web` | `flutter test --no-pub --reporter expanded` | 31/31 | `flutter analyze --no-pub`: sin problemas |

`flutter build web --release --no-pub` en `apps/admin_flutter_web` terminó con `✓ Built build/web`. El test RF-08 de 200 filas/150 marcadores midió 439 ms **solo en widgets con datos simulados**; no sustituye E-06 integral bajo red/backend reales. Las 31 pruebas del panel incluyen RF-08, RF-13, filtros, selección lista/mapa y regresiones de asignación, cancelación, recolección e historial. Las pruebas de móvil e infraestructura cubren las rutas existentes de creación idempotente; no se modificó esa funcionalidad. `git diff --check` no informó errores.

## Límites del cierre

- `LIVE_FIXTURES` reales (una prueba de Infrastructure Supabase y dos del móvil) permanecen omitidas en esta ejecución. Tampoco se ejecutó la suite Python de backend ni una nueva sesión de navegador autenticado por Codex durante este cierre.
- E-09 tiene pruebas controladas y recorrido Windows comunicado satisfactorio. Su referencia temporal usa el reloj del cliente; si difiere del servidor puede alterar el nivel visible. El desempate por UUID está probado automáticamente, no manualmente.
- E-06 requiere la medición completa de 200 solicitudes con Supabase/navegador reales en máximo cinco segundos; sigue pendiente. GPS físico y aceptación integral RF/HU/QAW siguen pendientes.
- No se reinició ni restableció Supabase. No se usaron datos de producción ni se ejecutó despliegue público del producto. RF-14, RF-15 y RF-16 no forman parte de este cierre.

Los hashes finales de `develop`, `master` y la etiqueta publicada se verifican y comunican en la entrega de integración; el commit del informe forma parte de `develop` antes de fusionarlo en `master`.
