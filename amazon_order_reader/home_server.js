// Saves what was read to Finances on the home server.

/** Kept in Chrome only: the address is private and a key would be too. */
export const loadConnection = () =>
  chrome.storage.local.get({ serverAddress: '', accessKey: '' });

/**
 * Keeps what was read until the server has taken it, then sends everything kept.
 * Sending the same order or read twice changes nothing: both are saved under
 * their own ids. The read goes last, so a saved one means its
 * orders are there.
 */
export async function saveRead({ orders, read }) {
  const { unsentOrders, unsentReads } =
    await chrome.storage.local.get({ unsentOrders: {}, unsentReads: [] });
  for (const order of orders) unsentOrders[order.id] = order;
  unsentReads.push(read);
  await chrome.storage.local.set({ unsentOrders, unsentReads: unsentReads.slice(-50) });
  await sendUnsentReads();
}

export async function sendUnsentReads() {
  const { unsentOrders, unsentReads } =
    await chrome.storage.local.get({ unsentOrders: {}, unsentReads: [] });
  if (unsentReads.length === 0) return;
  await upsert('amazon_whole_foods_orders', Object.values(unsentOrders));
  await upsert('amazon_order_reads', unsentReads);
  await chrome.storage.local.remove(['unsentOrders', 'unsentReads']);
}

async function upsert(table, rows) {
  if (rows.length === 0) return;
  const { serverAddress, accessKey } = await loadConnection();
  const response = await fetch(`${serverAddress}/${table}?on_conflict=id`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Prefer: 'resolution=merge-duplicates,return=minimal',
      ...(accessKey && { Authorization: `Bearer ${accessKey}` }),
    },
    body: JSON.stringify(rows),
    signal: AbortSignal.timeout(30_000),
  });
  if (!response.ok) throw new Error(`Finances answered ${response.status}: ${(await response.text()).slice(0, 300)}`);
}
