# Amazon order reader

A Chrome extension that finds the Whole Foods orders among Amazon orders, so
that Finances can put their charges in Groceries: the bank says only
"Amazon.com".

Once a day while Chrome is open it loads the last three months of orders in an
unfocused tab, reads them and closes the tab. It changes nothing on Amazon.
Orders with no mention of Whole Foods never leave Chrome.

## Install

1. Open `chrome://extensions`, turn on Developer mode, choose **Load unpacked**
   and pick this folder.
2. Copy its access key, from the Finances folder:
   `node scripts/sign_amazon_order_reader_key.mjs | pbcopy`
3. On the page that opens, enter the address of the Finances PostgREST (port
   3006 on the home server), paste the key, press **Save** and allow it.
4. Press **Read now**.

After a change here, press the reload arrow on its card in `chrome://extensions`.

## What a read saves

| Table | Row |
|---|---|
| `amazon_whole_foods_orders` | Order number, day, total, and whether Amazon links it to its Whole Foods store (`storeId`) or only a product's name says Whole Foods (`productText`) |
| `amazon_order_reads` | When a read ended and its outcome |

A read counts only when it found as many orders as Amazon prints ("61 orders
placed in"). Anything else is saved as a failure, and the toolbar icon shows "!"
until a read works:

| Outcome | Next try by itself |
|---|---|
| `robotCheck`: Amazon asks whether a person is there | None. Complete the check on Amazon, then press **Read now** |
| `pageChanged`: no order count, dates or totals, or a robot check that was not recognized | A day later |
| `signedOut`, `pageNotLoaded`, `ordersMissing` | Three hours later |

Never make it answer or avoid a robot check. What the server did not take is kept
and sent again.

The address and the key are kept in Chrome's storage for the extension. The key
can add and correct rows of these two tables and read back what it may write. It
can delete nothing and reach no other table ([its role](../db/postgrest-roles.sql)).
Finances still accepts requests without a key, but will stop: then a read fails to
save until the key is entered, and is kept and sent once it is.

## Tests

```bash
../workbench/scripts/timed_test amazon_order_reader/test/*.test.mjs   # from finances/
```

`read_in_chrome.test.mjs` runs the whole extension in Chrome for Testing on
made-up pages. The settings page's **Copy report** says what a real read found.
