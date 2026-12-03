let port;

function connect() {
  if (port) return;
  port = browser.runtime.connectNative("application.id");
  port.onMessage.addListener(onAppMessage);
  port.onDisconnect.addListener(() => { port = null; });
}

async function getSession() {
  return (await browser.storage.local.get("session")).session;
}

function setSession(session) {
  return session ? browser.storage.local.set({ session }) : browser.storage.local.remove("session");
}

function watchUrl(session) {
  const url = new URL("https://www.youtube.com/watch");
  url.searchParams.set("v", session.id);
  if (session.list) url.searchParams.set("list", session.list);
  if (session.closed && session.t) url.searchParams.set("t", `${session.t}s`);
  return url.href;
}

async function onAppMessage(msg) {
  const session = await getSession();

  if (msg.name === "playlists" || msg.name === "save") {
    const tabId = session?.tabId ?? (await browser.tabs.query({ url: "*://www.youtube.com/*" }))[0]?.id;
    const result = tabId == null
      ? { error: "no-tab" }
      : await browser.tabs.sendMessage(tabId, { type: msg.name, ...msg.userInfo }, { frameId: 0 })
          .catch((e) => ({ error: String(e) }));
    return browser.runtime.sendNativeMessage("application.id", { result: { kind: msg.name, ...msg.userInfo, ...result } });
  }

  if (!session || !msg.userInfo?.id) return;
  session.id = msg.userInfo.id;

  if (msg.name === "video") {
    if (msg.userInfo.newQueue) session.list = null;
    await setSession(session);
    browser.tabs.update(session.tabId, { url: watchUrl(session) });
  } else if (msg.name === "closed") {
    session.closed = true;
    session.t = msg.userInfo.t || 0;
    await setSession(session);
    browser.tabs.update(session.tabId, { url: watchUrl(session) });
  }
}

browser.action.onClicked.addListener((tab) => {
  browser.tabs.sendMessage(tab.id, { type: "toggle-pip" });
});

browser.runtime.onMessage.addListener((msg, sender) => {
  connect();
  const tabId = sender.tab?.id;

  if (msg.type === "open-window") {
    const list = new URL(sender.tab.url).searchParams.get("list");
    const id = msg.payload.ids[msg.payload.index];
    const saved = setSession(msg.sync ? { tabId, id, list, closed: false } : null);
    return saved.then(() => browser.runtime.sendNativeMessage("application.id", msg.payload));
  }

  if (msg.type === "session") {
    return getSession().then(async (session) => {
      if (session?.tabId !== tabId) return null;
      if (session.closed) await setSession(null);
      return session;
    });
  }
});

connect();
