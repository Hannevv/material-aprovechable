# Trazabilidad fase 11C — RF-14

La fuente vigente es RFHU(3): RF-14, HU-14.1, RN-11 y E-10. La tabla integral de fase 10 es histórica.

| Criterio | Implementación | Prueba y resultado |
| --- | --- | --- |
| HU-14.1 escenario 1 y RN-11: otras PENDIENTES con coordenadas a ≤1.000 m | Regla Haversine en Domain; consulta de pendientes paginada y autorizada | `proximidad_test.dart`: 0, 500, 999 y 1.000 m incluidos; 1.001 y 1.500 m excluidos. |
| Excluir referencia por ID, manual, inválidas, ASIGNADA, CANCELADA, RECOLECTADA | Domain valida identidad, estado y ubicación; Infrastructure descarta filas con coordenadas inválidas | `proximidad_test.dart`, `proximidad_paginacion_test.dart`: aprobadas. |
| HU-14.1 escenario 2: distancia y datos operativos | Panel muestra metros aproximados, materiales, antigüedad y prioridad RF-13 | `proximidad_view_test.dart`: aprobada; recorrido real pendiente. |
| HU-14.1 escenario 3 y alternativas: vacío, referencia inelegible | Botón condicional, estado vacío, carga y error | Tests de controlador y widget: aprobados. |
| Filtro material y paginación no excluyen candidatas | Lectura separada sin filtro material; páginas de 500 por ID | Tests de controlador e Infrastructure con 1.001 filas: aprobados. |
| Cambio de estado o sesión durante consulta | Reconsulta por stream y descarte de resultados tardíos por generación/versión/UID | Tests de controlador e Infrastructure: aprobados. |
| E-10: 100 % elegibles, cero no elegibles en conjunto controlado | Comparación sin redondear con radio inclusivo | Cumple en conjunto automatizado estable; pendiente Supabase real. |

No se cambian firmas existentes, RLS, RPC o migraciones. Se añade una operación de lectura al contrato Repository y su servicio de Application para evitar el filtro visual y el límite por respuesta de Supabase.
