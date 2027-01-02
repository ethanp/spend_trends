-- The role behind the access key of the Chrome extension in amazon_order_reader/.
-- It may add Whole Foods orders and the outcomes of reads, send either again, and
-- read those same columns back. It may delete nothing, and sees neither which
-- charges an order paid nor any other table.
--
-- infra/ensure-postgrest-roles.sh runs this as the admin on every deploy, after
-- infra/postgrest-roles.sql has made finances_postgrest, so it must be safe to
-- repeat. It starts in the postgres database: a new server has no finances one yet.
\set ON_ERROR_STOP on

SELECT NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'finances') AS has_no_database \gset
\if :has_no_database
\quit
\endif
\connect finances
SET client_min_messages = warning;

SELECT to_regclass('public.amazon_order_reads') IS NOT NULL AS has_order_tables \gset
\if :has_order_tables
BEGIN;

SELECT 'CREATE ROLE finances_amazon_order_reader'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'finances_amazon_order_reader')
\gexec

GRANT USAGE ON SCHEMA public TO finances_amazon_order_reader;

-- Saving an order again corrects it, since Amazon changes the total of one it has
-- yet to charge. Postgres asks for all three rights for such an upsert.
GRANT SELECT (id, ordered_on, total_cents, recognized_by, whole_foods_line),
      INSERT (id, ordered_on, total_cents, recognized_by, whole_foods_line),
      UPDATE (id, ordered_on, total_cents, recognized_by, whole_foods_line)
   ON amazon_whole_foods_orders TO finances_amazon_order_reader;
GRANT SELECT (id, started_at, finished_at, outcome, orders_on_amazon, orders_read),
      INSERT (id, started_at, finished_at, outcome, orders_on_amazon, orders_read),
      UPDATE (id, started_at, finished_at, outcome, orders_on_amazon, orders_read)
   ON amazon_order_reads TO finances_amazon_order_reader;

GRANT finances_amazon_order_reader TO finances_postgrest WITH INHERIT FALSE, SET TRUE;

COMMIT;
\else
\echo No Amazon order tables yet, so no role for the extension: the next deploy makes it.
\endif
