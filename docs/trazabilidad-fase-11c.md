# Trazabilidad fase 11C — RF-14

La fuente vigente es RFHU(3): RF-14, HU-14.1, RN-11 y E-10. La tabla integral de fase 10 es histórica.

| Criterio | Implementación | Prueba y resultado |
| --- | --- | --- |
| HU-14.1 escenario 1 y RN-11: otras PENDIENTES con coordenadas a ≤1.000 m | Regla Haversine en Domain; lectura autorizada; tolerancia numérica acotada de 20 nm por pérdida de precisión HTTP | `proximidad_test.dart`: 0, 500, 999 y 1.000 m incluidos; 1.001 y 1.500 m excluidos. Regresión Popayán original/HTTP falló antes de corregir y pasó después. |
| Excluir referencia por ID, manual, inválidas, ASIGNADA, CANCELADA, RECOLECTADA | Domain valida identidad, estado y ubicación; Infrastructure descarta filas con coordenadas inválidas | `proximidad_test.dart`, `proximidad_paginacion_test.dart`: aprobadas. |
| HU-14.1 escenario 2: distancia y datos operativos | Panel muestra metros aproximados, materiales, antigüedad y prioridad RF-13 | `proximidad_view_test.dart` aprobada; visualización manual satisfactoria comunicada en Chrome/Supabase local. |
| HU-14.1 escenario 3 y alternativas: vacío, referencia inelegible | Botón condicional, estado vacío, carga y error | Tests de controlador/widget aprobados; `RF14-AISLADA` a más de 3.150 m de las seis pendientes GPS produjo «No hay solicitudes próximas elegibles» en el recorrido manual comunicado. |
| Filtro material y paginación no excluyen candidatas | Lectura separada sin filtro material; páginas de 500 por ID | Tests de controlador e Infrastructure con 1.001 filas: aprobados. |
| Cambio de estado o sesión durante consulta | Reconsulta por stream y descarte de resultados tardíos por generación/versión/UID | Tests de controlador/Infrastructure aprobados; el usuario comunicó navegación y limpieza de sesión satisfactorias y comprobó seis transiciones en `historial_estados`. Un episodio inicial de pérdida de selección tras asignación no se reprodujo; causa indeterminada. |
| E-10: 100 % elegibles, cero no elegibles en conjunto controlado | Comparación sin redondear con radio funcional inclusivo y margen IEEE-754/serialización de `2e-8 m`; véase [análisis del defecto](informe-fase-11c.md#corrección-del-límite-tras-validación-manual-en-windows) | Pruebas automatizadas y validación manual local comunicada satisfactorias para el conjunto controlado después de la corrección. La aceptación integral del proyecto permanece pendiente. |

No se cambian firmas existentes, RLS, RPC o migraciones. Se añade una operación de lectura al contrato Repository y su servicio de Application para evitar el filtro visual y el límite por respuesta de Supabase.

La tolerancia puede incluir distancias verdaderas hasta 20 nm por encima de 1.000 m; no se afirma igualdad matemática exacta ni se redondea la distancia para decidir. Las solicitudes a 1.001 m y 1.500 m permanecen excluidas en tests. La fuente exacta de la reducción a 15 cifras de la respuesta HTTP aún no está confirmada.

Los [estados finales y las seis transiciones observadas](informe-fase-11c.md#cierre-de-validación-manual-comunicado-por-el-usuario) proceden de consultas PostgreSQL comunicadas por el usuario, no de una nueva ejecución de Codex. Tres solicitudes permanecieron PENDIENTES sin historial en el conjunto consultado. No se infieren transiciones adicionales.
