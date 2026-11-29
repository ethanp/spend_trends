-- Saved retirement scenarios: a note labelling a snapshot of the
-- assumptions (JSON, same shape as retirement_settings) and the FIRE age
-- they gave when saved. Recalling one writes its assumptions back into
-- retirement_settings.

CREATE TABLE IF NOT EXISTS retirement_scenarios (
    id TEXT PRIMARY KEY,
    note TEXT NOT NULL,
    fire_age INTEGER,
    assumptions_json TEXT NOT NULL,
    saved_on BIGINT NOT NULL
);

ALTER PUBLICATION powersync ADD TABLE retirement_scenarios;
