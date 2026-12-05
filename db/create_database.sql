-- Run as postgres/viant superuser once to create the finances database.
-- Example (after sync-app-db.sh, from infra/):
--   docker exec -i <postgres> psql -U viant -d postgres < finances/create_database.sql
-- Source of truth: Flutter/finances/db/create_database.sql

SELECT 'CREATE DATABASE finances OWNER finances'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'finances')\gexec

GRANT ALL PRIVILEGES ON DATABASE finances TO finances;
