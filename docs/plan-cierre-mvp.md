# Plan de cierre del MVP

Base de priorización: [brechas](brechas-mvp.md) y [matriz integral](trazabilidad-integral-rf-hu-qaw.md). Este plan no implementa cambios ni presupone resultados de pruebas pendientes.

| Orden | Trabajo propuesto | Dependencia y criterio de cierre |
|---|---|---|
| 1 | Incorporar DOCX RF/HU/QAW corregidos y cotejar ID, texto y alcance | Requiere archivos autoritativos. Actualizar la matriz si hay diferencias; resolver contradicciones antes de aceptación. |
| 2 | Obtener política jurídica oficial y habilitar registro público | Depende de aprobación organizacional. Mantener `politica: null` hasta recibirla; luego probar registro, aceptación, Auth y perfil real. |
| 3 | Medir E-06 con 200 solicitudes y mapa | Depende de entorno de ensayo reproducible y datos de prueba. Registrar tiempos reales, hardware/red y resultado frente a ≤5 s; corregir únicamente un fallo medido. |
| 4 | Validar E-03 y RF-05 en sesión reciclador continuamente abierta | Depende de backend Realtime y dos sesiones reales. Medir retirada tras cambio invisible por RLS y acordar criterio; diseñar señal adicional solo si la latencia observada incumple ese criterio. |
| 5 | Ensayar E-04 con corte de red/reinicio y GPS real Android | Depende de dispositivo/emulador, permisos y backend local. Registrar intención persistida, reconsulta, reintento con misma clave, ausencia de duplicados y comportamiento GPS/manual. iOS se agenda en macOS/Xcode. |
| 6 | Definir y ensayar revisión operativa para alta CON_APP incierta | Depende de escenario de fallo controlado de Auth/SQL. Documentar consulta, compensación segura y límites sin exponer service_role. |
| 7 | Decidir si adaptar `LIVE_FIXTURES` y completar evidencia transversal | Depende del resultado del cotejo autoritativo y de las pruebas anteriores. No contar skips como pases. Preparar entonces aceptación RF/HU/QAW con acta y evidencias. |

**Clasificación actual: MVP funcional con pendientes relevantes.** Las funciones centrales de creación, asignación, recolección, cancelación, historial, gestión y control de acceso tienen implementación y evidencia backend/cliente comunicada. El registro público espera la política aprobada; E-06 no tiene medición; GPS físico, latencia de retirada por RLS y el cotejo con requisitos autoritativos siguen abiertos. No se declara aceptación integral ni se modifica el producto en esta fase.
