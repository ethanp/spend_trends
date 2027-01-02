import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readOrderList } from '../order_list_reading.js';
import { wholeFoodsOrdersAmong, wholeFoodsStoreId } from '../whole_foods_orders.js';

const order = (index, details = {}) => ({
  number: `111-0000000-${String(index).padStart(7, '0')}`,
  date: 'December 9, 2026', total: '10.00', storeIds: [], wholeFoodsLine: null, ...details,
});
const orders = (count) => Array.from({ length: count }, (_, index) => order(index));

/** An Amazon whose pages are made by [pageAt], and that takes no time. */
function madeUpAmazon(pageAt) {
  let url;
  const opened = [];
  return {
    opened,
    openPage: async (nextUrl) => opened.push((url = nextUrl)),
    readPage: async () => pageAt(Number(new URL(url).searchParams.get('startIndex')), opened.length),
    pause: async () => {},
  };
}
const listPage = (all, startIndex, details = {}) => ({
  path: '/your-orders/orders', textLength: 500, orderCountOnAmazon: all.length,
  orders: [...all.slice(startIndex, startIndex + 10), { number: '147-0000000-0000000', date: null }], ...details,
});

test('reads every order and stops at the count Amazon prints', async () => {
  for (const count of [0, 1, 10, 20, 61]) {
    const amazon = madeUpAmazon((startIndex) => listPage(orders(count), startIndex));
    const list = await readOrderList(amazon);
    assert.equal(list.outcome, 'read', `${count} orders`);
    assert.equal(list.orders.length, count);
    assert.equal(amazon.opened.length, Math.max(1, Math.ceil(count / 10)));
  }
});

test('later pages that print no count are read too', async () => {
  const list = await readOrderList(madeUpAmazon((startIndex) =>
    listPage(orders(25), startIndex, startIndex > 0 ? { orderCountOnAmazon: null } : {})));
  assert.equal(list.outcome, 'read');
  assert.equal(list.orders.length, 25);
});

test('a page that loads only the second time is read', async () => {
  const list = await readOrderList(madeUpAmazon((startIndex, opened) =>
    opened === 2 ? null : listPage(orders(15), startIndex)));
  assert.equal(list.outcome, 'read');
});

test('signed out, on any page, is a failed read', async () => {
  const list = await readOrderList(madeUpAmazon((startIndex) =>
    startIndex === 0 ? listPage(orders(15), 0) : { path: '/ap/signin', textLength: 50, orderCountOnAmazon: null, orders: [] }));
  assert.equal(list.outcome, 'signedOut');
  assert.equal(list.orders.length, 10);
});

test('a robot check, on any page, ends the read without loading another', async () => {
  const robotCheck = { path: '/your-orders/orders', textLength: 90, isRobotCheck: true, orderCountOnAmazon: null, orders: [] };
  for (const checkedStart of [0, 10]) {
    const amazon = madeUpAmazon((startIndex) => (startIndex === checkedStart ? robotCheck : listPage(orders(35), startIndex)));
    assert.equal((await readOrderList(amazon)).outcome, 'robotCheck');
    assert.equal(amazon.opened.length, checkedStart / 10 + 1);
  }
});

test('a page that shows no order count is not loaded again', async () => {
  const amazon = madeUpAmazon(() => listPage([], 0, { orderCountOnAmazon: null }));
  assert.equal((await readOrderList(amazon)).outcome, 'pageChanged');
  assert.equal(amazon.opened.length, 1);
});

test('what cannot be read is never an empty list', async () => {
  const outcomes = {
    pageNotLoaded: () => null,
    pageChanged: () => listPage([], 0, { orderCountOnAmazon: null }),
    ordersMissing: (startIndex) => listPage(orders(15), startIndex, { orderCountOnAmazon: 16 }),
  };
  for (const [outcome, pageAt] of Object.entries(outcomes)) {
    assert.equal((await readOrderList(madeUpAmazon(pageAt))).outcome, outcome);
  }
  const withoutDates = orders(5).map((each) => ({ ...each, date: null }));
  assert.equal((await readOrderList(madeUpAmazon((start) => listPage(withoutDates, start)))).outcome, 'ordersMissing');
  const withoutTotals = orders(5).map((each) => ({ ...each, total: null }));
  assert.equal((await readOrderList(madeUpAmazon((start) => listPage(withoutTotals, start)))).outcome, 'pageChanged');
});

test('keeps only Whole Foods and possible Whole Foods orders since the start', () => {
  const kept = wholeFoodsOrdersAmong([
    order(1, { storeIds: [wholeFoodsStoreId], total: '1,184.42', wholeFoodsLine: 'Whole Foods Market' }),
    order(2, { wholeFoodsLine: '365 by Whole Foods Market, Oats', date: 'November 23, 2026' }),
    order(3),
    order(4, { storeIds: [wholeFoodsStoreId], date: 'November 22, 2026' }),
    order(5, { storeIds: [wholeFoodsStoreId], total: null }),
  ]);
  assert.deepEqual(kept.map(({ id, ...saved }) => saved), [
    { ordered_on: '2026-12-09', total_cents: 118442, recognized_by: 'storeId', whole_foods_line: 'Whole Foods Market' },
    { ordered_on: '2026-11-23', total_cents: 1000, recognized_by: 'productText', whole_foods_line: '365 by Whole Foods Market, Oats' },
    { ordered_on: '2026-12-09', total_cents: null, recognized_by: 'storeId', whole_foods_line: null },
  ]);
});
