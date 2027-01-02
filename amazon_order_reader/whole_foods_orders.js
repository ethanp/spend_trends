// Which of the orders read from Amazon are, or may be, from Whole Foods.

/** base64 of "UFG Whole Foods": the store every Whole Foods pickup links to. */
export const wholeFoodsStoreId = 'VUZHIFdob2xlIEZvb2Rz';

/** Charges for earlier orders were labeled by hand in Finances. */
export const firstOrderDay = '2026-11-23';

const months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

/** "December 9, 2026" as 2026-12-09. */
export function isoDayFrom(amazonDate) {
  const [, month, day, year] = amazonDate.match(/^(\w+) (\d{1,2}), (\d{4})$/);
  return `${year}-${String(months.indexOf(month) + 1).padStart(2, '0')}-${day.padStart(2, '0')}`;
}

export function centsFrom(dollars) {
  return Math.round(Number(dollars.replaceAll(',', '')) * 100);
}

/** Rows for amazon_whole_foods_orders. Every other order is left out, so it
 * never leaves this browser. */
export function wholeFoodsOrdersAmong(orders) {
  return orders
    .filter((order) => order.date && (order.storeIds.includes(wholeFoodsStoreId) || order.wholeFoodsLine))
    .map((order) => ({
      id: order.number,
      ordered_on: isoDayFrom(order.date),
      total_cents: order.total ? centsFrom(order.total) : null,
      recognized_by: order.storeIds.includes(wholeFoodsStoreId) ? 'storeId' : 'productText',
      whole_foods_line: order.wholeFoodsLine,
    }))
    .filter((order) => order.ordered_on >= firstOrderDay);
}
