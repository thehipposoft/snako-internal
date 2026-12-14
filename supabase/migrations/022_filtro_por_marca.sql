-- Snacko Automations — filtro por marca (Snaco/Saladix) en /protocolo, pedido de
-- Snacko en la reunión del 2026-12-11 (ver prototipo-protocolo-lote.md).
--
-- product.brand ya existía en el schema desde 001_initial_schema.sql
-- (`brand text, -- 'Saladix' | 'Snacko' | 'Yari' | 'Pormás' — derivado del nombre`)
-- pero ninguna migración la había poblado todavía: quedó null en las 25 filas desde
-- el principio. Este backfill la completa a partir del nombre, siguiendo exactamente
-- el patrón que ya describía el comentario original de la columna.
--
-- Nota: el catálogo real tiene 4 marcas (Saladix, Snacko, Yari, Pormás), no 2 — Snacko
-- en la reunión solo mencionó "Snaco" y "Saladix" porque son las que usan día a día,
-- pero Yari (2 SKUs) y Pormás (1 SKU) también existen en los datos desde el principio
-- (ver 001_initial_schema.sql). Se backfillean las 4 para que ningún producto quede
-- sin marca asignada; el filtro del frontend decide cómo mostrarlas.

update product set brand = 'Saladix' where name ilike '%Saladix%';
update product set brand = 'Snacko'  where name ilike '%Snacko%';
update product set brand = 'Yari'    where name ilike '%Yari%';
update product set brand = 'Pormás'  where name ilike '%Pormás%';

-- =====================================================================
-- lot_summary: + marca (columna nueva al final, create or replace view la permite
-- porque no se toca ninguna columna existente — mismo criterio ya usado en este
-- proyecto para extender funciones sin romper llamadas existentes).
-- =====================================================================

create or replace view lot_summary as
select
  ce.lot_reference,
  ce.primary_product_id,
  p.name as product_name,
  min(ce.event_date) as fecha_desde,
  max(ce.event_date) as fecha_hasta,
  count(*) as controles,
  p.brand as marca
from control_event ce
left join product p on p.id = ce.primary_product_id
where ce.lot_reference is not null
group by ce.lot_reference, ce.primary_product_id, p.name, p.brand;
