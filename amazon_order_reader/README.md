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
2. On the page that opens, enter the address of the Finances PostgREST (port
   3006 on the home server), press **Save** and allow it.
3. Press **Read now**.

After a change here, press the reload arrow on its card in `chrome://extensions`.

## What a read saves

| Table | Row |
|---|---|
| `amazon_whole_foods_orders` | Order number, day, total, and whether Amazon links it to its Whole Foods store (`storeId`) or only a product's name says Whole Foods (`productText`) |
| `amazon_order_reads` | When a read ended and its outcome |

A read counts only when it found as many orders as Amazon prints ("61 orders
placed in"). Anything else is saved as a failure: `signedOut`, `pageNotLoaded`,
`pageChanged` or `ordersMissing`. The next try is three hours later, and the
toolbar icon shows "!" until a read works. What the server did not take is kept
and sent again.

The address, and later a key, are kept in Chrome's storage for the extension.
Finances accepts requests without a key today. A key for it must only be able to
write these two tables, never be the full `POWERSYNC_JWT_SECRET`.

## Tests

```bash
../workbench/scripts/timed_test amazon_order_reader/test/*.test.mjs   # from finances/
```

`read_in_chrome.test.mjs` runs the whole extension in Chrome for Testing on
made-up pages. The settings page's **Copy report** says what a real read found.
