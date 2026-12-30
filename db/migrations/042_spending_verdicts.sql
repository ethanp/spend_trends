-- Answers to "was it worth it?" for a category: one per category per day
-- (the id is both), with the yearly cost it was given for. No foreign key,
-- so an answer outlives a merged category.

CREATE TABLE IF NOT EXISTS spending_verdicts (
    id TEXT PRIMARY KEY,
    category_id TEXT NOT NULL,
    worth TEXT NOT NULL CHECK (worth IN ('worthIt', 'notWorthIt', 'unsure')),
    note TEXT,
    yearly_cents BIGINT NOT NULL,
    answered_on BIGINT NOT NULL
);

ALTER PUBLICATION powersync ADD TABLE spending_verdicts;
