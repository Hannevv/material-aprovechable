# Fase 11C — proximidad geográfica RF-14

## Base y diseño

`feat/rf14-proximidad-geografica` nace de `develop` en `385b828b59a914ed4e01c6289579384324a9aa89`, cuya base funcional coincide con `master` en `097458e9205ecb0191677674f61154cf1470ad01`. El árbol inicial estaba limpio. No se integra RF-14 en esas ramas.

Domain calcula distancia superficial aproximada con Haversine y radio terrestre de 6.371.000 m. Compara el valor sin redondear con **1.000 m inclusivos y la tolerancia numérica acotada descrita abajo**; `toStringAsFixed(1)` se usa solo al presentar. Excluye la referencia por ID, por lo que otra solicitud a 0 m sí aparece. Ordena distancia ascendente e ID para empates. No calcula rutas ni altera prioridades, estados, asignaciones o historial.

La lista RF-08 puede filtrar materiales y la API Supabase limita filas. Application solicita una lectura independiente de todas las pendientes; Infrastructure recorre páginas de 500 ordenadas por ID y cursor `id > último_id`, con RLS y verificación de UID antes/después de cada página. Descarta coordenadas ausentes o inválidas antes de mapear entidades. Se amplían los contratos con una operación de lectura sin cambiar firmas existentes. No hay migraciones, RPC, dependencias ni extensiones PostgreSQL nuevas.

El controlador ADMIN distingue carga, vacío y error. Reconsulta ante señales del stream existente; cierra la consulta si la referencia deja la vista. Descarta respuestas tardías al cambiar filtro, sesión o consulta. La interfaz reutiliza selección/lista/mapa de RF-08 y prioridad de RF-13. No hay polling. Las páginas no comparten una instantánea transaccional: una escritura concurrente puede producir una vista transitoria hasta la siguiente reconciliación. E-10 automatizado usa un conjunto estable; una garantía de instantánea exigiría una consulta transaccional en servidor.

## Corrección del límite tras validación manual en Windows

**Evidencia comunicada por el usuario:** con ADMIN en Chrome y Supabase local, la referencia `e122dbad-7198-48ed-b326-d1d4a8136ed2` estaba en `(2.44, -76.61)` y la candidata `RF14-1000M`, `7cbde827-986a-4a6f-89fc-611c9c584093`, quedó fuera pese a ser PENDIENTE. Las otras candidatas a 0/500/999 m entraron, las de 1.001/1.500 m y la manual quedaron fuera; otra solicitud RF-08 a 746,4 m entró. Materiales, distancia, antigüedad, prioridad y orden se mostraron correctamente. El usuario preparó ocho solicitudes ficticias y solo ajustó coordenadas en su base local; no reinició Supabase ni cambió código.

PostgreSQL almacenó `2.448993216059187`; el HTTP 200 de PostgREST entregó `2.44899321605919`. Con la primera representación el cálculo reproducido da `999.99999999996044 m`; con la segunda da `1000.0000000002699 m`. Codex confirmó que redondear el primer número a **15 cifras significativas** produce exactamente la representación HTTP, pero no pudo atribuir el redondeo a un componente/configuración concreto sin servidor local. La regresión nueva falló antes del arreglo: solo devolvía la candidata de la coordenada original, omitiendo la recibida por HTTP. La ruta `FakeGateway` → `solicitudDe` → Domain se ensayó después con los datos HTTP exactos.

Se evaluaron tres opciones. Preservar todos los dígitos mediante una proyección SQL/texto o RPC requeriría nueva interfaz de backend y validación de seguridad; no se justifica aún para la escala observada. Reordenar Haversine no recupera bits ausentes de la coordenada recibida y puede mover el error de signo sin resolver la causa. Se adoptó una tolerancia **explícita de `2e-8 m` (20 nanómetros)** solo al decidir elegibilidad; las distancias presentadas y el radio funcional siguen siendo 1.000 m. A latitud/longitud de Popayán, redondear cada coordenada a 15 cifras puede introducir errores del orden de nanómetros, además del redondeo IEEE-754 del cálculo. El caso observado difiere en `2.70e-10 m`; el margen acotado cubre ese error y posibles redondeos de ambas coordenadas sin alcanzar 1 micrómetro, y es muy inferior a la precisión física de GPS. **No garantiza igualdad matemática exacta:** una distancia verdadera entre 1.000 m y 1.000,00000002 m podría incluirse. El margen no se presenta como autorización para ampliar el radio operativo.

Las pruebas nuevas verifican coordenadas originales y HTTP, valores inmediatamente a ambos lados de 1.000 m, ambos lados del margen, norte/sur/este/oeste en Popayán, y los casos originales. La corrección no altera filtros, paginación, estados ni asignaciones. **En el checkpoint de corrección, E-10 permanecía pendiente de repetición manual** para confirmar `RF14-1000M` incluido y `RF14-1001M`/`RF14-1500M` fuera.

Regresión ejecutada después de la corrección, con Flutter 3.38.3/Dart 3.10.1: Domain **29/29**; Application **4/4**; Infrastructure Supabase **27 aprobadas y 1 omitida**; Infrastructure Mobile **5/5**; móvil **26 aprobadas y 2 omitidas**; panel Web **35/35**. Total **126 aprobadas y 3 omitidas**, frente a la línea base de 122/3. Los seis `pub get --enforce-lockfile` pasaron sin modificar lockfiles y los seis análisis estáticos terminaron sin problemas. `git diff --check` pasó. El build Web release terminó correctamente en 42,8 s y generó build/web. Se intentó `dart test --platform chrome` para la regresión Domain: compiló JavaScript, pero Chromium no arrancó por configuración defectuosa del helper SUID sandbox del contenedor; no se desactivó el sandbox ni se cuenta esa prueba como aprobada. No hay Supabase CLI local disponible en este workspace, así que no se reprodujo una respuesta real PostgREST aquí; el test de Infrastructure inyecta la representación HTTP proporcionada por el usuario.

Sobre las peticiones repetidas observadas en DevTools: el código consulta al suscribirse, al reconectar, en cambios Postgres y al volver al foreground/reentrar; una consulta de proximidad abierta vuelve a leer tras cada emisión del stream de lista, incluso si el filtro visual devuelve las mismas filas. La consulta de proximidad no emite una señal Realtime ni se invoca desde `build`, así que no se halló un ciclo propio de RF-14 ni evidencia suficiente de suscripciones duplicadas. Se mantiene la revisión de volumen/latencia con trazas reales como pendiente; no se alteró el mecanismo de reconciliación en esta corrección.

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

Tres `LIVE_FIXTURES` omitidas en el entorno Codex; E-06 integral con 200 solicitudes/≤5 s; medición real cuantitativa de sincronización; GPS físico; reloj cliente RF-13; aceptación integral RF/HU/QAW. RF-15/RF-16 permanecen fuera del alcance. El cierre manual de RF-14/E-10 se registra a continuación; no equivale a aceptación integral del proyecto.

## Reanudar la validación en el clon Windows existente

No recrees Supabase, cuentas ni las ocho solicitudes. En PowerShell, detén primero `flutter run` del **panel** con `q`; confirma que tu clon no tenga cambios propios antes de actualizar. `git pull --ff-only` se detendrá si hay cambios incompatibles, sin sobrescribirlos.

```powershell
Set-Location C:\src\material-aprovechable-rf14
git status --short
git switch feat/rf14-proximidad-geografica
git fetch origin
git pull --ff-only origin feat/rf14-proximidad-geografica
git log -1 --oneline
Set-Location .\apps\admin_flutter_web
flutter run -d chrome --web-hostname localhost --web-port 3000 --dart-define-from-file=../../config/local/web.json
```

Mantén Supabase local activo; no uses `db reset`, no reapliques migraciones y no reinicies el móvil, cuyo código no cambió. En el panel ADMIN, abre `RF14-REFERENCIA` y consulta proximidad. `RF14-1000M` (CARTON) debe aparecer aun con filtro visual PAPEL; `RF14-1001M` y `RF14-1500M` deben permanecer fuera. `RF14-0000M`, `RF14-0500M`, `RF14-0999M` deben aparecer y `RF14-SIN-GPS` no. Otra solicitud RF-08 cercana puede aparecer legítimamente. Comprueba también el orden de distancias. Para el vacío, selecciona una pendiente GPS **realmente aislada** si ya existe; si no existe, deja ese recorrido manual pendiente en vez de alterar las coordenadas del conjunto de borde. Para referencia sin coordenadas o no PENDIENTE, verifica que no se ofrece la acción. Usa controles autorizados para asignar/cancelar una candidata ficticia y comprueba su retirada; cierra consulta y sesión. Antes y después, haz una consulta SQL **solo de lectura** por los UUID ficticios a `public.solicitudes` (estado, reciclador, fechas, coordenadas) y `public.historial_estados` para comprobar que abrir proximidad no creó mutaciones; las transiciones que ejecutes deliberadamente sí cambian esos campos. No copies datos de producción ni claves al informe.

Una captura anterior expuso accidentalmente un token ADMIN **local**. No lo pegues aquí ni lo incluyas en nuevas capturas. Si aún está vigente y tienes el valor localmente, revoca sus *refresh tokens* con `POST /auth/v1/logout?scope=global` contra **tu Supabase loopback**, usando el token mediante entrada oculta local y la clave pública de `config/local/web.json`. El siguiente ejemplo no lo guarda en archivo ni historial de PowerShell:

```powershell
Set-Location C:\src\material-aprovechable-rf14
$cfg = Get-Content config\local\web.json -Raw | ConvertFrom-Json
$api = [Uri]$cfg.SUPABASE_URL
if ($api.Host -notin @('127.0.0.1','localhost')) { throw 'Solo API local' }
$secure = Read-Host 'Token ADMIN local expuesto' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $jwt = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  Invoke-RestMethod -Method Post -Uri "$($cfg.SUPABASE_URL)/auth/v1/logout?scope=global" -Headers @{ apikey = $cfg.SUPABASE_ANON_KEY; Authorization = "Bearer $jwt" }
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
  Remove-Variable jwt,secure -ErrorAction SilentlyContinue
}
```

Después, cierra sesión en el panel y vuelve a iniciar con credenciales locales. El botón de salida del SDK actualmente usa alcance **local** por defecto, por lo que no sustituye necesariamente la revocación global de tokens de renovación. Si el JWT expuesto ya expiró o la petición falla, realiza la revocación desde una operación administrativa confiable de tu Supabase local; no coloques `service_role` en Flutter ni lo compartas. Revocar refresh tokens **no invalida de inmediato** un JWT de acceso emitido: puede seguir siendo válido hasta su vencimiento (configuración local: 3.600 s). Evita publicar nuevas capturas con encabezados de autorización.

## Cierre de validación manual comunicado por el usuario

El usuario comunicó que la fase 11C se validó satisfactoriamente en **Windows, Supabase local, Chrome y emulador Android**, sobre `feat/rf14-proximidad-geografica` en `53a4f54facc1613051e404aae3276e7a880512aa`, sin modificar código ni restablecer la base. Esta es evidencia **reportada por el usuario**; Codex no tuvo acceso a su clon, base, consola, capturas ni trazas originales durante este cierre. No se contabiliza como nueva ejecución automatizada de Codex.

La comunicación de cierre confirma los escenarios manuales de límites geográficos, consulta sin candidatas, integración de prioridad RF-13, independencia del filtro visual de material, navegación y limpieza de sesión. También confirma la revisión de transiciones en `historial_estados`. Se registra el resultado del conjunto controlado local como satisfactorio para RF-14/HU-14.1/RN-11/E-10; **no se extrapola a una tasa estadística general** ni a la aceptación integral RF/HU/QAW. Las pruebas automatizadas y sus tres omisiones `LIVE_FIXTURES` conservan el estado indicado arriba.

Durante la validación se observó inicialmente una pérdida de selección después de asignar una solicitud. En intentos posteriores **no volvió a reproducirse**. La causa raíz quedó **indeterminada**; no se atribuye el incidente a RF-14 ni se declara corregido por un cambio de código. Si reaparece, conviene registrar filtro activo, referencia, ID seleccionado, momento de la transición y eventos de reconciliación para aislarlo.

**Estados finales comprobados por el usuario en PostgreSQL:**

| Solicitud ficticia | Estado final |
| --- | --- |
| `RF14-REFERENCIA` (`e122dbad-7198-48ed-b326-d1d4a8136ed2`) | CANCELADA |
| `RF14-0000M` | ASIGNADA |
| `RF14-0500M` | RECOLECTADA |
| `RF14-0999M` | CANCELADA |
| `RF14-1000M` (`7cbde827-986a-4a6f-89fc-611c9c584093`) | PENDIENTE |
| `RF14-1001M` | CANCELADA |
| `RF14-1500M` | PENDIENTE |
| `RF14-SIN-GPS` | PENDIENTE |

**Seis transiciones observadas en `historial_estados` por el usuario:** `RF14-0000M`, PENDIENTE→ASIGNADA (ADMIN); `RF14-0500M`, PENDIENTE→ASIGNADA y ASIGNADA→RECOLECTADA (ADMIN en ambas); `RF14-0999M`, `RF14-1001M` y `RF14-REFERENCIA`, PENDIENTE→CANCELADA (CIUDADANO en las tres). Ambas filas de `RF14-0500M` conservaron el mismo `reciclador_id`; las asignaciones usaron el reciclador ficticio `00000000-0000-0000-0000-00000000000d`. `RF14-1000M`, `RF14-1500M` y `RF14-SIN-GPS` permanecieron PENDIENTES y **no mostraron transiciones** en el historial consultado. No se atribuyen otras transiciones. Tras cancelarse por el CIUDADANO, `RF14-REFERENCIA` dejó de ser elegible.

El estado vacío se comprobó con `RF14-AISLADA` (`75a49929-2f83-4869-896d-805c0ba331f6`), PENDIENTE. En la base **local de ensayo** el usuario cambió intencionalmente sus coordenadas de `(2.451, -76.62)` a `(2.48, -76.62)`. Una consulta SQL situó las seis solicitudes pendientes con coordenadas disponibles a **más de 3.150 m**; la interfaz mostró «No hay solicitudes próximas elegibles». Ese ajuste de datos ficticios forma parte de la preparación del escenario vacío, no de la corrección del límite de `RF14-1000M`.
