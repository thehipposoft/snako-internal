-- Snacko Automations — tres pedidos "rápidos" de la reunión con Snacko del 2026-12-11
-- (ver dashboard-general.md, sección "Feedback de reunión con Snacko (2026-12-11...)").
-- Corre esto DESPUÉS de 020_rfp0242_lot_reference_backfill.sql.
--
-- 1) Filtro de producto en "Promedios por parámetro y línea": de un producto a varios
--    (selección múltiple ad-hoc, sin "grupos" guardados). quality_parameter_averages()
--    cambia p_product_id bigint por p_product_ids bigint[] — cambia el TIPO de un
--    parámetro existente, así que hace falta dropear y recrear (create or replace no
--    lo permite para esto).
-- 2) Filtro de responsable en "Controles por responsable": antes no existía ninguno.
--    quality_by_employee() gana un p_employee_ids bigint[] default null al final —
--    mismo patrón que usó quality_parameter_averages() para sumar p_product_id en
--    016 (parámetro nuevo con default, compatible con create or replace, no rompe
--    las llamadas existentes sin ese argumento).
-- 3) Sacar "Código de equipo"/"Velocidad cinta de freidor" (Humedad, RFP 0243) de las
--    vistas de parámetros — Snacko no los usa para nada, es ruido visual. El dato se
--    sigue guardando en measurements/control_event igual; esto solo afecta las
--    funciones de LECTURA que alimentan el dashboard: quality_parameter_averages() y
--    deviation_detail_range() (de la que cuelgan deviation_by_parameter_range() y
--    deviation_by_corrective_action_range(), que no necesitan tocarse aparte porque
--    llaman a deviation_detail_range() y no seleccionan esas columnas).

-- =====================================================================
-- 1) quality_parameter_averages: p_product_id bigint -> p_product_ids bigint[]
-- =====================================================================

drop function if exists quality_parameter_averages(date, date, bigint);

create function quality_parameter_averages(
  p_date_from date default null,
  p_date_to date default null,
  p_product_ids bigint[] default null
)
returns table (
  control_form_id bigint,
  rfp_code text,
  form_name text,
  param_key text,
  label text,
  unit text,
  sort_order integer,
  line_name text,
  avg_value numeric,
  n bigint
)
language sql stable as $$
  select
    cem.control_form_id,
    cf.rfp_code,
    cf.name as form_name,
    cem.param_key,
    cem.label,
    cem.unit,
    cem.sort_order,
    coalesce(cec.line_name, 'Sin asignar') as line_name,
    round(avg(cem.value_numeric), 2) as avg_value,
    count(cem.value_numeric) as n
  from control_event_compliance cec
  join control_event_measurement cem on cem.control_event_id = cec.control_event_id
  join control_form cf on cf.id = cem.control_form_id
  where cem.value_numeric is not null
    and cem.param_key not in ('codigo_equipo', 'velocidad_cinta')
    and (p_date_from is null or cec.event_date >= p_date_from)
    and (p_date_to is null or cec.event_date <= p_date_to)
    and (p_product_ids is null or cem.primary_product_id = any(p_product_ids))
  group by cem.control_form_id, cf.rfp_code, cf.name, cem.param_key, cem.label, cem.unit, cem.sort_order, cec.line_name
  order by cem.control_form_id, cem.sort_order, cem.param_key, cec.line_name;
$$;

-- =====================================================================
-- 2) quality_by_employee: + p_employee_ids bigint[] default null (nuevo, al final)
-- =====================================================================

create or replace function quality_by_employee(
  p_date_from date default null,
  p_date_to date default null,
  p_employee_ids bigint[] default null
)
returns table (
  employee_name text,
  total_controles bigint,
  conformes bigint,
  pct_cumplimiento numeric
)
language sql stable as $$
  select
    coalesce(employee_name, 'Sin asignar') as employee_name,
    count(*) as total_controles,
    count(*) filter (where compliant) as conformes,
    round(100.0 * count(*) filter (where compliant) / nullif(count(*), 0), 1) as pct_cumplimiento
  from control_event_compliance
  where (p_date_from is null or event_date >= p_date_from)
    and (p_date_to is null or event_date <= p_date_to)
    and (p_employee_ids is null or employee_id = any(p_employee_ids))
  group by employee_name
  order by total_controles desc
  limit 10;
$$;

-- Nota: el `limit 10` ya estaba en la versión original (009_date_range_filters.sql) — no es
-- parte de este cambio, se mantiene igual. Cuando se filtra por un grupo chico de personas
-- (ej. 2-3 responsables) el límite no debería notarse en la práctica.

-- =====================================================================
-- 3) Sacar "Código de equipo"/"Velocidad cinta de freidor" de las vistas de parámetros
-- =====================================================================

create or replace function deviation_detail_range(p_date_from date default null, p_date_to date default null)
returns table (
  control_event_id bigint,
  event_date date,
  event_time time,
  rfp_code text,
  form_name text,
  param_key text,
  label text,
  unit text,
  value_numeric numeric,
  lie numeric,
  optimo numeric,
  lse numeric,
  line_name text,
  shift_name text,
  employee_name text,
  product_name text,
  corrective_action text,
  remuestreado boolean,
  liberado boolean
)
language sql stable as $$
  select
    ce.id as control_event_id,
    ce.event_date,
    ce.event_time,
    cf.rfp_code,
    cf.name as form_name,
    cem.param_key,
    cem.label,
    cem.unit,
    cem.value_numeric,
    ps.lie,
    ps.optimo,
    ps.lse,
    pl.name as line_name,
    s.name as shift_name,
    e.full_name as employee_name,
    p.name as product_name,
    ce.corrective_action,
    (r.id is not null) as remuestreado,
    r.released as liberado
  from control_event ce
  join control_form cf on cf.id = ce.control_form_id
  join control_event_measurement cem on cem.control_event_id = ce.id
  left join parameter_spec ps
    on ps.param_key = cem.param_key
   and ps.product_id = ce.primary_product_id
  left join production_line pl on pl.id = ce.line_id
  left join shift s on s.id = ce.shift_id
  left join employee e on e.id = ce.employee_id
  left join product p on p.id = ce.primary_product_id
  left join resample r on r.control_event_id = ce.id
  where ce.compliant = false
    and ce.lot_reference is null
    and cem.param_key not in ('codigo_equipo', 'velocidad_cinta')
    and (p_date_from is null or ce.event_date >= p_date_from)
    and (p_date_to is null or ce.event_date <= p_date_to)
  order by ce.event_date desc, ce.event_time desc, ce.id desc;
$$;

-- returns table no cambió acá (misma forma que 010_param_averages_and_deviation_time.sql),
-- así que create or replace alcanza — no hace falta dropear.
