-- The Retirement tab's assumptions: projection_settings becomes
-- retirement_settings and its one row's id follows. The powersync
-- publication tracks the table, so it keeps syncing under the new name.
--
-- init.sql runs on every provision and now creates retirement_settings, so
-- by the time this runs an empty one may already exist; it is dropped, but
-- only while empty, so the saved assumptions can never be lost to it.

DO $$
BEGIN
    IF to_regclass('projection_settings') IS NULL THEN
        RETURN;
    END IF;
    IF to_regclass('retirement_settings') IS NOT NULL THEN
        IF EXISTS (SELECT 1 FROM retirement_settings) THEN
            RAISE EXCEPTION 'retirement_settings already holds rows';
        END IF;
        DROP TABLE retirement_settings;
    END IF;
    ALTER TABLE projection_settings RENAME TO retirement_settings;
END
$$;

UPDATE retirement_settings SET id = 'retirement' WHERE id = 'retirement_projection';
