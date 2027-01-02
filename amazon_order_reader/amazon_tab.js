// One unfocused tab that the reading happens in, closed afterwards.

const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/**
 * Runs [read] with a tab it may navigate and read from. Returns null, without
 * a tab, while Chrome has no window to put one in.
 */
export async function withAmazonTab(read) {
  await closeLeftoverTab();
  const [browserWindow] = await chrome.windows.getAll({ windowTypes: ['normal'] });
  if (!browserWindow) return null;
  const tab = await chrome.tabs.create({ windowId: browserWindow.id, url: 'about:blank', active: false });
  await chrome.storage.session.set({ amazonTabId: tab.id });
  const readPage = async () => {
    // Reading fails while the tab is between pages; the caller reads again.
    try {
      await chrome.scripting.executeScript({ target: { tabId: tab.id }, files: ['read_orders_on_page.js'], injectImmediately: true });
      const [injection] = await chrome.scripting.executeScript({
        target: { tabId: tab.id },
        injectImmediately: true,
        func: () => globalThis.readOrdersOnPage(),
      });
      return injection.result;
    } catch {
      return null;
    }
  };
  try {
    return await read({
      openPage: (url) => chrome.tabs.update(tab.id, { url }),
      readPage,
      pause,
    });
  } finally {
    await closeLeftoverTab();
  }
}

/** Chrome may stop the extension in the middle of a read. */
async function closeLeftoverTab() {
  const { amazonTabId } = await chrome.storage.session.get('amazonTabId');
  if (amazonTabId === undefined) return;
  await chrome.tabs.remove(amazonTabId).catch(() => {});
  await chrome.storage.session.remove('amazonTabId');
}
