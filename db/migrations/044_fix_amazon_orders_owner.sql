-- 043 ran as viant, because it has ALTER PUBLICATION, so viant owned both tables
-- and PostgREST answered 401 to the Chrome extension and to the app's uploads.
-- Naming ALTER PUBLICATION here makes migrate.sh run this as viant too: only the
-- owner can give a table away.

ALTER TABLE amazon_whole_foods_orders OWNER TO finances;
ALTER TABLE amazon_order_reads OWNER TO finances;
