# Fase 11C — proximidad geográfica RF-14

## Base y diseño

`feat/rf14-proximidad-geografica` nace de `develop` en `385b828b59a914ed4e01c6289579384324a9aa89`, cuya base funcional coincide con `master` en `097458e9205ecb0191677674f61154cf1470ad01`. El árbol inicial estaba limpio. No se integra RF-14 en esas ramas.

Domain calcula distancia superficial aproximada con Haversine y radio terrestre de 6.371.000 m. Compara el valor sin redondear con **1.000 m inclusivos**; `toStringAsFixed(1)` se usa solo al presentar. Excluye la referencia por ID, por lo que otra solicitud a 0 m sí aparece. Ordena distancia ascendente e ID para empates. No calcula rutas ni altera prioridades, estados, asignaciones o historial.

La lista RF-08 puede filtrar materiales y la API Supabase limita filas. Application solicita una lectura independiente de todas las pendientes; Infrastructure recorre páginas de 500 ordenadas por ID y cursor `id > último_id`, con RLS y verificación de UID antes/después de cada página. Descarta coordenadas ausentes o inválidas antes de mapear entidades. Se amplían los contratos con una operación de lectura sin cambiar firmas existentes. No hay migraciones, RPC, dependencias ni extensiones PostgreSQL nuevas.

El controlador ADMIN distingue carga, vacío y error. Reconsulta ante señales del stream existente; cierra la consulta si la referencia deja la vista. Descarta respuestas tardías al cambiar filtro, sesión o consulta. La interfaz reutiliza selección/lista/mapa de RF-08 y prioridad de RF-13. No hay polling. Las páginas no comparten una instantánea transaccional: una escritura concurrente puede producir una vista transitoria hasta la siguiente reconciliación. E-10 automatizado usa un conjunto estable; una garantía de instantánea exigiría una consulta transaccional en servidor.

## Archivos y trazabilidad

Nuevos: `packages/domain/lib/src/proximidad.dart`, `packages/domain/test/proximidad_test.dart`, `packages/infrastructure_supabase/test/proximidad_paginacion_test.dart`, `apps/admin_flutter_web/test/proximidad_controller_test.dart`, `apps/admin_flutter_web/test/proximidad_view_test.dart`, este informe y `trazabilidad-fase-11c.md`.

Modificados: `packages/domain/lib/domain.dart`, `packages/domain/lib/src/contracts.dart`, `packages/application/lib/application.dart`, `packages/infrastructure_supabase/lib/src/gateway.dart`, `packages/infrastructure_supabase/lib/src/repositories.dart`, `apps/admin_flutter_web/lib/presentation/admin_controller.dart`, `apps/admin_flutter_web/lib/presentation/admin_app.dart`, `test_support/fakes.dart` y `docs/trazabilidad-integral-rf-hu-qaw.md`. La [matriz 11C](trazabilidad-fase-11c.md) detalla RF-14/HU-14.1/RN-11/E-10.

## Comprobaciones ejecutadas

Flutter 3.38.3/Dart 3.10.1 en Linux. `pub get --enforce-lockfile` pasó en los seis proyectos sin modificar lockfiles. `dart analyze`/`flutter analyze --no-pub` no encontró problemas en ninguno. `flutter build web --release --no-pub` terminó con `✓ Built build/web`.

| Proyecto | Suite | Resultado |
| --- | --- | --- |
| Domain | `dart test` | 26/26 |
| Application | `dart test` | 4/4 |
| Infrastructure Supabase | `dart test` | 26 aprobadas, 1 omitida (`LIVE_FIXTURES`) |
| Infrastructure Mobile | `flutter test --no-pub` | 5/5 |
| App móvil | `flutter test --no-pub` | 26 aprobadas, 2 omitidas (`LIVE_FIXTURES`) |
| Panel Web | `flutter test --no-pub` | 35/35 |

Las pruebas nuevas cubren 0/500/999/1.000/1.001/1.500 m, estados/coordenadas excluidos, otro material bajo filtro activo, tres páginas con 1.001 registros, cambio de UID durante lectura, actualización por cambio de estado, carga/error y respuesta tardía. **E-10 cumple en el conjunto controlado automatizado**; no se ejecutó con Supabase real ni se obtuvo captura autenticada de RF-14 en este entorno. E-06 de widget no sustituye la medición integral.

## Validación manual en Windows

Usa un clon independiente, Supabase local y cuentas/solicitudes ficticias. Instala las versiones y prepara ADMIN según [la guía Windows](ejecucion-local-windows.md). **No ejecutes `supabase db reset`: elimina datos locales.** `supabase start` y `supabase migration up --local` aplican solo migraciones pendientes.

```powershell
Set-Location C:\src
git clone https://github.com/Hannevv/material-aprovechable.git material-aprovechable-rf14
Set-Location .\material-aprovechable-rf14
git switch --track origin/feat/rf14-proximidad-geografica
supabase start
supabase migration up --local
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r supabase\tests\requirements.txt
.\.venv\Scripts\python.exe scripts\local\preparar.py configurar
Set-Location .\apps\admin_flutter_web
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 3000 --dart-define-from-file=../../config/local/web.json
```

Sustituye `-3.13` por `-3.12` si corresponde. Crea solicitudes ficticias desde móvil con un ciudadano local existente: la política `null` sigue impidiendo autorregistro público. En una base local de ensayo, usa como referencia **(latitud 2.44, longitud -76.61)** y candidatas en la misma longitud con latitud `2.44 + metros / 6371000 × 180 / π`. Para 500/999/1.000/1.001/1.500 m, suma aproximadamente `0.0044966080`, `0.0089842228`, `0.0089932161`, `0.0090022093`, `0.0134898241` a la latitud. Conserva suficiente precisión decimal para los límites. Si preparas fechas/coordenadas por SQL, consulta primero los UUID y confirma el contenedor local: **cada UPDATE modifica datos existentes**. No uses producción ni cambies estados por SQL para simular acciones del producto.

En el panel ADMIN, filtra por el material de la referencia y verifica que una candidata PENDIENTE de otro material dentro del radio aparece. Comprueba referencia, distancias, materiales, antigüedad, prioridad, vacío para referencia aislada y cierre. Asigna/cancela una candidata mediante los controles autorizados y observa su salida tras reconciliar. Cierra sesión y comprueba que no queda resultado previo.

## Pendientes

Validación manual RF-14/E-10 con Supabase real; tres `LIVE_FIXTURES` omitidas; E-06 integral con 200 solicitudes/≤5 s; medición real de sincronización; GPS físico; reloj cliente RF-13; aceptación integral RF/HU/QAW. RF-15/RF-16 permanecen fuera del alcance.
