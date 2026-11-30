-- Snacko Automations — umbral de Compuestos Polares (CP) confirmado por Snacko
-- (2026-11-26, respuesta directa de Snacko vía Diego): el límite máximo permitido
-- es 20% de CP. Corre esto DESPUÉS de 017_rfp0242_lot_reference.sql.
--
-- Contexto: RFP 0224 ("Control de campos polares en tanques externos") se dejó
-- sin parameter_spec en 012_rfp0224_campos_polares.sql porque no había umbral
-- confirmado (no lo inventamos — ver phase1-source-analysis-and-data-model.md
-- §10, pregunta 7). Es un control de calidad del ACEITE, no de línea/producto,
-- así que el umbral aplica igual sin importar qué producto se esté envasando en
-- ese momento — por eso product_id queda NULL (parameter_spec ya soporta esto:
-- "null = aplica a todos los productos", ver 001_initial_schema.sql).
--
-- Nota: esta es la primera fila de parameter_spec con product_id NULL. El
-- `unique (product_id, param_key)` de la tabla no sirve como guarda de
-- idempotencia acá (en Postgres, NULL nunca es igual a NULL a los efectos de un
-- unique/on conflict), así que se borra-y-reinserta en vez de usar
-- `on conflict` — seguro para correr más de una vez.
--
-- Importante: esto SOLO carga el dato de la especificación. La sección
-- "Campos polares (tanques externos)" del dashboard sigue oculta (ver
-- dashboard-general.md, feedback de Florencia 2026-11-21, pendiente de
-- confirmar el alcance exacto de "este control no es necesario") y
-- campos_polares_readings() (013) todavía no calcula cumplimiento contra este
-- umbral — queda listo para cuando se retome esa sección.

delete from parameter_spec
where product_id is null
  and param_key in ('tanque_1_cp', 'tanque_2_cp', 'tanque_3_cp', 'tanque_4_cp', 'tanque_5_cp');

insert into parameter_spec (product_id, param_key, lse)
values
  (null, 'tanque_1_cp', 20),
  (null, 'tanque_2_cp', 20),
  (null, 'tanque_3_cp', 20),
  (null, 'tanque_4_cp', 20),
  (null, 'tanque_5_cp', 20);
