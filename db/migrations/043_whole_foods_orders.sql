-- Whole Foods orders charged through Amazon, and the daily reads that found
-- them, written by the Chrome extension in amazon_order_reader/. A bank pull
-- matches them to charges, whose bank text says only Amazon.
--
-- The extension saves an order again on every read, by its Amazon number, and
-- never sends labeled_transaction_ids, which belongs to the app.

CREATE TABLE IF NOT EXISTS amazon_whole_foods_orders (
    id TEXT PRIMARY KEY,
    ordered_on TEXT NOT NULL CHECK (ordered_on ~ '^\d{4}-\d{2}-\d{2}$'),
    total_cents INTEGER,
    recognized_by TEXT NOT NULL CHECK (recognized_by IN ('storeId', 'productText')),
    whole_foods_line TEXT,
    labeled_transaction_ids TEXT NOT NULL DEFAULT '[]'
);

CREATE TABLE IF NOT EXISTS amazon_order_reads (
    id TEXT PRIMARY KEY,
    started_at BIGINT NOT NULL,
    finished_at BIGINT NOT NULL,
    outcome TEXT NOT NULL,
    orders_on_amazon INTEGER,
    orders_read INTEGER NOT NULL
);

ALTER PUBLICATION powersync ADD TABLE amazon_whole_foods_orders, amazon_order_reads;

-- The label's own rule: "whole foods" is shorter than "amazon mktpl", so without
-- it a labeled "AMAZON MKTPLACE PMTS" charge would stay in Shopping.
INSERT INTO categorization_rules (id, match_type, pattern, category_id, note)
SELECT 'rule_whole_foods_order_label', 'merchantContains', 'whole foods order', 'cat_groceries',
       'The note Finances writes on Amazon charges that paid a Whole Foods order.'
WHERE EXISTS (SELECT 1 FROM categories WHERE id = 'cat_groceries')
ON CONFLICT DO NOTHING;
