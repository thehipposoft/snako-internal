-- Snacko Automations — especificaciones oficiales de Arcor para los 4 productos
-- "Saladix" (RFP 0242, control de producto envasado), recibidas y confirmadas el
-- 2026-11-26. Corre esto DESPUÉS de 018_rfp0224_cp_threshold.sql.
--
-- Confirmado con Diego (consulta sobre volumen real en RFP 0242 + listado de
-- `product`): estos 4 SKUs son, por lejos, los de mayor volumen en producto
-- envasado (309-532 controles cada uno, contra 131 o menos para el resto del
-- catálogo, que es la línea "Snacko" — otra marca, fuera de esta tanda de specs).
-- Mapeo nombre de ficha Arcor -> product.name:
--   Papa Frita Original 18x130G   (90101015317) -> '130 g Clásica Saladix'      (id 1)
--   Papa Frita Original 30x80G    (90101015316) -> '80 g Clásica Saladix'       (id 2)
--   Papa Frita Cheddar 30x72G     (90101015315) -> '72 g Cheddar Saladix'       (id 3)
--   Papa Frita Crema & Cebolla 30x72G (90101015314) -> '72 g Crema&cebolla Saladix' (id 4)
--
-- Nota: '72 g Cheddar Saladix' ya tenía estos mismos valores cargados (del
-- protocolo APT 0201 de ejemplo, ver 001_initial_schema.sql/011_rfp0242_real_structure.sql)
-- — la ficha Arcor los confirma exactamente, así que acá se reafirman con upsert, no
-- cambian. Lo nuevo es extender peso neto / rotura crítica / defectos / categóricos de
-- envasado a los otros 3 productos, que no tenían ninguna spec propia.
--
-- Lo que las fichas Arcor NO traen (sigue sin spec, ver phase1-source-analysis-and-data-model.md §14):
-- Humedad% y Sal% por producto, y límites de Rotura Mayor %/Rebanada %.

-- Peso neto (L.I.E./Óptimo/L.S.E.) y Rotura Crítica % (L.S.E.) — RFP 0242.
insert into parameter_spec (product_id, param_key, lie, optimo, lse)
select p.id, x.param_key, x.lie, x.optimo, x.lse
from product p
join (values
  ('130 g Clásica Saladix',       'peso_neto_g',        124.15::numeric, 130.00::numeric, 135.85::numeric),
  ('130 g Clásica Saladix',       'rotura_critica_pct',  null,            null,            25),
  ('80 g Clásica Saladix',        'peso_neto_g',         75.5,            80.0,            84.5),
  ('80 g Clásica Saladix',        'rotura_critica_pct',  null,            null,            25),
  ('72 g Cheddar Saladix',        'peso_neto_g',         67.5,            72.0,            76.5),
  ('72 g Cheddar Saladix',        'rotura_critica_pct',  null,            null,            25),
  ('72 g Crema&cebolla Saladix',  'peso_neto_g',         67.5,            72.0,            76.5),
  ('72 g Crema&cebolla Saladix',  'rotura_critica_pct',  null,            null,            25)
) as x(product_name, param_key, lie, optimo, lse) on p.name = x.product_name
on conflict (product_id, param_key) do update
  set lie = excluded.lie, optimo = excluded.optimo, lse = excluded.lse;

-- Defectos (% Papa Verde / Manchada / Puntos oscuros) — mismos parámetros que ya
-- existen en el formulario de Humedad (001_initial_schema.sql), misma spec para los
-- 4 productos (confirmado por las 4 fichas Arcor, valores idénticos en cada una).
insert into parameter_spec (product_id, param_key, lie, optimo, lse)
select p.id, x.param_key, null, null, x.lse
from product p
join (values
  ('pf_verdes_pct', 4::numeric),
  ('pf_manchadas_pct', 10::numeric),
  ('pf_puntos_oscuros_pct', 20::numeric)
) as x(param_key, lse) on true
where p.name in (
  '130 g Clásica Saladix', '80 g Clásica Saladix',
  '72 g Cheddar Saladix', '72 g Crema&cebolla Saladix'
)
on conflict (product_id, param_key) do update
  set lie = excluded.lie, optimo = excluded.optimo, lse = excluded.lse;

-- Categóricos de envasado (Hermeticidad, fechado, envase abierto) — mismo criterio en
-- las 4 fichas Arcor ("Ausencia de burbujas"/"Presencia de fechado legible"/"Ausencia
-- de envase abierto"), mismo vocabulario que ya usa 011_rfp0242_real_structure.sql
-- para Cheddar ('Ok'/'Ausencia').
insert into parameter_spec (product_id, param_key, expected_text)
select p.id, x.param_key, x.expected_text
from product p
join (values
  ('hermeticidad', 'Ok'),
  ('control_fechado', 'Ok'),
  ('envase_abierto_longitudinal', 'Ausencia'),
  ('envase_abierto_transversal', 'Ausencia')
) as x(param_key, expected_text) on true
where p.name in (
  '130 g Clásica Saladix', '80 g Clásica Saladix',
  '72 g Cheddar Saladix', '72 g Crema&cebolla Saladix'
)
on conflict (product_id, param_key) do update
  set expected_text = excluded.expected_text;
