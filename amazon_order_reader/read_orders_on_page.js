// Runs inside the Amazon tab. Reads the page only: no clicks, no requests.
// Finds orders by their number, not by class names, which Amazon changes.
globalThis.readOrdersOnPage = () => {
  // No word boundaries: textContent joins neighboring elements without a space.
  const orderNumber = /(?:\d{3}|D\d{2})-\d{7}-\d{7}/g;
  const numbersIn = (text) => new Set(text.match(orderNumber) ?? []);
  const orders = new Map();
  const textNodes = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (textNodes.nextNode()) {
    const element = textNodes.currentNode.parentElement;
    if (!element || element.closest('script, style, noscript')) continue;
    for (const number of numbersIn(textNodes.currentNode.data)) {
      if (orders.has(number)) continue;
      // The order is the largest ancestor that still holds only this number.
      // With a single order on the page that reaches the whole page, menu
      // included, so stop before an ancestor that holds the page's menu.
      let order = element;
      while (
        order.parentElement &&
        order.parentElement !== document.body &&
        !order.parentElement.querySelector('#navbar, #nav-belt, header') &&
        numbersIn(order.parentElement.textContent).size === 1
      ) order = order.parentElement;
      const lines = order.innerText.split('\n').map((line) => line.trim()).filter(Boolean);
      const text = lines.join('\n');
      orders.set(number, {
        number,
        date: text.match(/\b(?:January|February|March|April|May|June|July|August|September|October|November|December) \d{1,2}, \d{4}\b/)?.[0] ?? null,
        total: text.match(/total\s*\$([\d,]+\.\d{2})/i)?.[1] ?? null,
        storeIds: [...new Set([...order.querySelectorAll('a[href]')].flatMap((link) =>
          [...link.href.matchAll(/almBrandId=([^&#]+)/g)].map((match) => decodeURIComponent(match[1]))))],
        wholeFoodsLine: lines.find((line) => /whole\s*foods/i.test(line))?.slice(0, 160) ?? null,
      });
    }
  }
  const visibleText = document.body.innerText;
  const countText = visibleText.match(/([\d,]+)\s+orders?\s+placed\s+in/i)?.[1];
  const orderCountOnAmazon = countText ? Number(countText.replaceAll(',', '')) : null;
  const showsOrderList = orderCountOnAmazon !== null || [...orders.values()].some((order) => order.date);
  return {
    path: location.pathname,
    // Amazon has several such pages, so any one sign is enough, but never on a
    // page that lists orders.
    isRobotCheck: !showsOrderList && (
      /captcha|^\/ap\/cvf/i.test(location.pathname) ||
      document.querySelector('form[action*="captcha" i], iframe[src*="captcha" i], #captcha-container') !== null ||
      /not a robot|you(?:['’]re| are) (?:a )?human|characters you see|solve this puzzle|automated access|unusual (?:activity|traffic)|button below to continue shopping/i.test(visibleText)),
    textLength: visibleText.length,
    // "61 orders placed in past 3 months": what the whole list should hold.
    orderCountOnAmazon,
    orders: [...orders.values()],
  };
};
