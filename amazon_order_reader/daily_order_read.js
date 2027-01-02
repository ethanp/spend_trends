// Once a day while Chrome is open: read Amazon orders, save the Whole Foods
// ones to Finances on the home server. "Read now" in the settings does the same.
import { withAmazonTab } from './amazon_tab.js';
import { loadConnection, saveRead, sendUnsentReads } from './home_server.js';
import { readOrderList } from './order_list_reading.js';
import { wholeFoodsOrdersAmong } from './whole_foods_orders.js';

const alarmName = 'check whether orders are due';
const minutesBetweenChecks = 30;
/** After a failed read, such as signed out. */
const hoursBeforeRetry = 3;
/** A page that looks different stays so for a while, and may be a robot check
 * that was not recognized. */
const hoursBeforeRetryOfChangedPage = 24;

/** One read at a time: the tab it uses is shared. */
let readInProgress = null;
// Left true if Chrome stopped the extension in the middle of a read.
chrome.storage.local.set({ isReading: false });

const ensureAlarm = async () => {
  if (await chrome.alarms.get(alarmName)) return;
  await chrome.alarms.create(alarmName, { delayInMinutes: 1, periodInMinutes: minutesBetweenChecks });
};
chrome.runtime.onInstalled.addListener(({ reason }) => {
  ensureAlarm();
  if (reason === 'install') chrome.runtime.openOptionsPage();
});
// Chrome may drop alarms when it restarts.
chrome.runtime.onStartup.addListener(ensureAlarm);
chrome.action.onClicked.addListener(() => chrome.runtime.openOptionsPage());

chrome.alarms.onAlarm.addListener(async () => {
  // Without an address the daily read has nowhere to go.
  if (!(await loadConnection()).serverAddress) return;
  if (await isReadDue()) await readOrders();
  else await sendUnsentReads().then(() => noteSaving(null), noteSaving);
});

chrome.runtime.onMessage.addListener((message) => {
  if (message === 'read now') readOrders();
});

async function isReadDue() {
  const { lastGoodReadAt, lastAttemptAt, lastReport } =
    await chrome.storage.local.get({ lastGoodReadAt: 0, lastAttemptAt: 0, lastReport: null });
  // Amazon wants a person, so nothing opens it until one presses "Read now".
  if (lastReport?.outcome === 'robotCheck') return false;
  const hoursToWait = lastReport?.outcome === 'pageChanged' ? hoursBeforeRetryOfChangedPage : hoursBeforeRetry;
  const readToday = new Date(lastGoodReadAt).toDateString() === new Date().toDateString();
  return !readToday && Date.now() - lastAttemptAt >= hoursToWait * 3_600_000;
}

function readOrders() {
  readInProgress ??= readAndSave().finally(() => {
    readInProgress = null;
  });
  return readInProgress;
}

async function readAndSave() {
  const startedAt = Date.now();
  await chrome.storage.local.set({ isReading: true });
  try {
    // Closing the tab in the middle of the read, for one, ends it with an error.
    const list = await withAmazonTab(readOrderList).catch(() => (
      { outcome: 'pageNotLoaded', orders: [], orderCountOnAmazon: null, pages: [] }
    ));
    if (list === null) return;

    const orders = wholeFoodsOrdersAmong(list.orders);
    const read = {
      id: crypto.randomUUID(),
      started_at: startedAt,
      finished_at: Date.now(),
      outcome: list.outcome,
      orders_on_amazon: list.orderCountOnAmazon,
      orders_read: list.orders.length,
    };
    await chrome.storage.local.set({
      lastAttemptAt: startedAt,
      ...(list.outcome === 'read' && { lastGoodReadAt: startedAt }),
      lastReport: { ...read, pages: list.pages, wholeFoodsOrders: orders },
    });
    await chrome.action.setBadgeText({ text: list.outcome === 'read' ? '' : '!' });
    if (!(await loadConnection()).serverAddress) return;
    await saveRead({ orders, read }).then(() => noteSaving(null), noteSaving);
  } finally {
    await chrome.storage.local.set({ isReading: false });
  }
}

/** What the settings page says about the last save. The read is kept and sent
 * again with the next check. */
const noteSaving = (error) =>
  chrome.storage.local.set({ savingProblem: error ? `Not saved to Finances yet: ${error.message}` : null });
