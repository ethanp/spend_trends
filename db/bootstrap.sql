-- finances role bootstrap
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'finances') THEN
    CREATE ROLE finances LOGIN;
  END IF;
END
$$;

ALTER ROLE finances WITH REPLICATION;
