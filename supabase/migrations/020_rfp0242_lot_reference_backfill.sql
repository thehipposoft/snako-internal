-- Snacko Automations — backfill: forzar reproceso de RFP 0242 para que lot_reference
-- llegue a control_event (2026-11-30). Corre esto DESPUÉS de 019_arcor_product_specs.sql.
--
-- Contexto: la rama de n8n para RFP 0242 tenía un bug — el nodo "Agrupar en lotes —
-- Producto envasado (stg)1" armaba el body del upsert a `stg_quality_event` con una
-- lista fija de campos copiada de Sal/Humedad, y esa lista no incluía
-- `lot_reference_raw` (aunque el Code node de normalización sí lo calculaba — ver
-- n8n-sync-pilot.md). Diego ya corrigió ese nodo en n8n (agregó `lot_reference_raw` a la
-- lista) y volvió a correr el workflow: `stg_quality_event.lot_reference_raw` ya quedó
-- bien cargado para prácticamente todas las filas de RFP 0242 (2.485 de 2.487,
-- confirmado por consulta).
--
-- El problema que queda: antes del fix, una parte de esas filas ya se habían resuelto
-- hacia `control_event` con `lot_reference = null` (el bug estaba activo en ese
-- momento). `row_hash` se calcula a partir del contenido de la planilla, no del bug del
-- nodo de agrupado — como el contenido de la planilla no cambió, el hash tampoco cambió,
-- y `resolve_stg_quality_event()` (que solo reprocesa filas donde
-- `processed_row_hash is distinct from row_hash`) nunca las vuelve a tocar sola.
-- Confirmado con una consulta: para una muestra de filas con `control_event.lot_reference`
-- null, `stg_quality_event.lot_reference_raw` ya tenía el lote real cargado, con
-- `processed_row_hash = row_hash` (al día) — quedaron resueltas "antes de tiempo" y ya
-- no se iban a corregir solas.
--
-- Fix: resetear `processed_row_hash` de las filas de RFP 0242 para que la próxima
-- corrida de `select * from resolve_stg_quality_event();` las vuelva a tomar y les
-- cargue `lot_reference` en `control_event`. Mismo patrón que usó
-- `016_sal_avg_and_by_form.sql` para el backfill de Sal. No toca filas de otros
-- formularios.
--
-- IMPORTANTE: esta migración por sí sola no hace nada visible — solo "desmarca" las
-- filas. Hace falta correr `select * from resolve_stg_quality_event();` después (una o
-- más veces, es seguro repetirlo) para que el reproceso se refleje en `control_event`.

update stg_quality_event
set processed_row_hash = null
where control_form_rfp_code = 'RFP 0242'
  and processed_row_hash is not null;
