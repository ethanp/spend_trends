import { loadConnection } from './home_server.js';

const byId = (id) => document.getElementById(id);
const outcomeTexts = {
  read: 'Every order was read.',
  robotCheck: 'Amazon asks whether you are a robot. Open your orders on Amazon, complete its check, then press Read now. Until then the daily read is paused.',
  signedOut: 'Amazon asks you to sign in.',
  pageNotLoaded: 'The Amazon page did not load.',
  pageChanged: 'The Amazon page looks different and could not be read.',
  ordersMissing: 'Some orders could not be read.',
};

async function showLastRead() {
  const { isReading, lastReport, savingProblem } = await chrome.storage.local.get({
    isReading: false, lastReport: null, savingProblem: null,
  });
  const { serverAddress } = await loadConnection();
  byId('readNow').disabled = isReading;
  byId('copyReport').disabled = !lastReport || isReading;
  byId('savingStatus').textContent =
    savingProblem ?? (serverAddress ? '' : 'Enter the server address to start the daily read.');
  if (isReading) {
    byId('status').textContent = 'Reading your orders. This takes a minute or two.';
    return;
  }
  if (!lastReport) return;
  byId('status').textContent =
    `${new Date(lastReport.finished_at).toLocaleString()}: ${outcomeTexts[lastReport.outcome]} ` +
    `${lastReport.orders_read} of ${lastReport.orders_on_amazon ?? 'unknown'} orders, ` +
    `${lastReport.wholeFoodsOrders.length} from Whole Foods or possibly so.`;
  byId('report').textContent = JSON.stringify(lastReport, null, 2);
}

byId('connection').addEventListener('submit', async (event) => {
  event.preventDefault();
  const address = new URL(byId('serverAddress').value);
  // Chrome asks the person: the extension may reach only Amazon until then.
  const isAllowed = await chrome.permissions.request({ origins: [`${address.protocol}//${address.hostname}/*`] });
  if (!isAllowed) {
    byId('savingStatus').textContent = 'Chrome was not allowed to reach that address, so it was not saved.';
    return;
  }
  await chrome.storage.local.set({
    serverAddress: address.href.replace(/\/+$/, ''),
    accessKey: byId('accessKey').value.trim(),
  });
  await showLastRead();
});
byId('readNow').addEventListener('click', () => chrome.runtime.sendMessage('read now'));
byId('copyReport').addEventListener('click', async () => {
  await navigator.clipboard.writeText(byId('report').textContent);
  byId('copyReport').textContent = 'Copied';
});
chrome.storage.onChanged.addListener(showLastRead);

const { serverAddress, accessKey } = await loadConnection();
byId('serverAddress').value = serverAddress;
byId('accessKey').value = accessKey;
await showLastRead();
