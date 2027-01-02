// Reads the last three months of Amazon orders, page by page, in one tab.

const ordersPerPage = 10;
const attemptsPerPage = 3;
/** One page once took 19 seconds and another over 20. */
const secondsPerAttempt = 60;
/** Backstop: 40 pages are 400 orders in three months. */
const pageLimit = 40;

/**
 * Resolves to `{ outcome, orders, orderCountOnAmazon, pages }`. Outcomes:
 * - `read`: as many orders as Amazon counts.
 * - `robotCheck`: Amazon asks whether a person is there. Only a person answers.
 * - `signedOut`: Amazon asks for sign-in.
 * - `pageNotLoaded`: the page showed no text in time.
 * - `pageChanged`: the count, dates or totals are not where they were.
 * - `ordersMissing`: fewer orders than Amazon counts.
 *
 * `openPage(url)` navigates the tab, `readPage()` reads what it shows now
 * (null between pages) and `pause(ms)` waits.
 */
export async function readOrderList({ openPage, readPage, pause }) {
  const orders = new Map();
  const pages = [];
  let orderCountOnAmazon = null;
  let firstOrderOnPreviousPage;
  const finishedWith = (outcome) => ({
    outcome,
    orders: [...orders.values()],
    orderCountOnAmazon,
    pages,
  });

  for (let pageIndex = 0; pageIndex < pageLimit; pageIndex++) {
    const countBefore = orders.size;
    for (let attempt = 1; attempt <= attemptsPerPage; attempt++) {
      await openPage(`https://www.amazon.com/your-orders/orders?timeFilter=months-3&startIndex=${pageIndex * ordersPerPage}`);
      const { page, seconds } = await readPageOnceComplete({
        readPage, pause, firstOrderOnPreviousPage, orderCountOnAmazon, startIndex: pageIndex * ordersPerPage,
      });
      pages.push({ pageIndex, attempt, seconds, path: page?.path ?? null, orders: page?.orders.length ?? 0 });
      if (page?.isRobotCheck) return finishedWith('robotCheck');
      if (page?.path.startsWith('/ap/')) return finishedWith('signedOut');
      if (!page || page.textLength === 0) {
        if (attempt === attemptsPerPage) return finishedWith('pageNotLoaded');
        continue;
      }
      orderCountOnAmazon = page.orderCountOnAmazon ?? orderCountOnAmazon;
      for (const order of page.orders) orders.set(order.number, order);
      // Later pages may show no count, but the first must.
      // Not loaded again: it may be a robot check that was not recognized.
      if (orderCountOnAmazon === null) return finishedWith('pageChanged');
      const isComplete = orders.size >= Math.min(orderCountOnAmazon, (pageIndex + 1) * ordersPerPage);
      if (isComplete) {
        firstOrderOnPreviousPage = page.orders[0]?.number;
        break;
      }
    }
    if (orders.size >= orderCountOnAmazon) break;
    if (orders.size === countBefore) return finishedWith('ordersMissing');
  }
  if (orders.size < orderCountOnAmazon) return finishedWith('ordersMissing');
  const withoutTotal = [...orders.values()].filter((order) => !order.total).length;
  // A canceled order has no total. Most orders without one means a new layout.
  if (withoutTotal > orders.size / 2) return finishedWith('pageChanged');
  return finishedWith('read');
}

/**
 * Orders appear after the page loads, so read until the page holds all it
 * should and two reads in a row agree, or the time is up. Orders are those with
 * a date: each page also holds one number that looks like an order's but is not.
 */
async function readPageOnceComplete({ readPage, pause, firstOrderOnPreviousPage, orderCountOnAmazon, startIndex }) {
  let page = null;
  let previousCount = -1;
  for (let seconds = 1; seconds <= secondsPerAttempt; seconds++) {
    await pause(1000);
    const latestRead = await readPage();
    if (!latestRead) continue;
    page = { ...latestRead, orders: latestRead.orders.filter((order) => order.date) };
    if (page.isRobotCheck || page.path.startsWith('/ap/')) return { page, seconds };
    const isPreviousPage =
      firstOrderOnPreviousPage !== undefined && page.orders[0]?.number === firstOrderOnPreviousPage;
    if (isPreviousPage) {
      page = null;
      continue;
    }
    const listedCount = page.orderCountOnAmazon ?? orderCountOnAmazon;
    if (listedCount === null) continue;
    const expectedCount = Math.min(ordersPerPage, listedCount - startIndex);
    if (page.orders.length >= expectedCount && page.orders.length === previousCount) return { page, seconds };
    previousCount = page.orders.length;
  }
  return { page, seconds: secondsPerAttempt };
}
