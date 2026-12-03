const isYouTube = /(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname);

function findVideo() {
  const videos = [...document.querySelectorAll("video")].filter((v) => v.readyState > 0);
  if (!videos.length) return null;
  return videos.find((v) => !v.paused) ||
    videos.sort((a, b) => b.clientWidth * b.clientHeight - a.clientWidth * a.clientHeight)[0];
}

function togglePip(video = findVideo()) {
  if (!video) return;
  if (video.webkitSupportsPresentationMode?.("picture-in-picture")) {
    const mode = video.webkitPresentationMode === "picture-in-picture" ? "inline" : "picture-in-picture";
    video.webkitSetPresentationMode(mode);
  } else if (document.pictureInPictureElement) {
    document.exitPictureInPicture();
  } else {
    video.disablePictureInPicture = false;
    video.requestPictureInPicture();
  }
}

function videoIdFrom(href) {
  try {
    const url = new URL(href, location.href);
    const id = url.searchParams.get("v") || url.pathname.match(/^\/(?:shorts|embed|live)\/([\w-]{11})/)?.[1];
    return /^[\w-]{11}$/.test(id || "") ? id : null;
  } catch {
    return null;
  }
}

function linkIds(selector) {
  const ids = [...document.querySelectorAll(selector)].map((a) => videoIdFrom(a.href)).filter(Boolean);
  return [...new Set(ids)];
}

function youTubeQueue() {
  const current = videoIdFrom(location.href);
  if (!current) return null;

  const playlist = linkIds("ytd-playlist-panel-renderer #items a[href*='watch?v=']");
  const index = playlist.indexOf(current);
  if (index >= 0) return { ids: playlist, index };

  const related = linkIds("#secondary a[href*='watch?v='], #related a[href*='watch?v=']").filter((id) => id !== current);
  return { ids: [current, ...related.slice(0, 50)], index: 0 };
}

let holdPaused = false;
let holdTimer;
let keepAlive;

function hold() {
  holdPaused = true;
  clearInterval(holdTimer);
  holdTimer = setInterval(() => {
    if (!holdPaused) return clearInterval(holdTimer);
    document.querySelectorAll("video").forEach((v) => v.paused || v.pause());
  }, 200);
}

function startSession() {
  hold();
  clearInterval(keepAlive);
  keepAlive = setInterval(() => browser.runtime.sendMessage({ type: "ping" }), 20000);
}

function openWindow(video) {
  const queue = youTubeQueue();
  if (!queue) return false;
  video?.pause();
  const sync = window === window.top;
  if (sync) startSession();
  browser.runtime.sendMessage({
    type: "open-window",
    sync,
    payload: { ...queue, t: Math.floor(video?.currentTime || 0) },
  });
  return true;
}

document.addEventListener("play", (e) => {
  if (holdPaused && e.target instanceof HTMLVideoElement) e.target.pause();
}, true);

document.addEventListener("pointerdown", (e) => {
  if (e.isTrusted) holdPaused = false;
}, true);

if (isYouTube && window === window.top) {
  browser.runtime.sendMessage({ type: "session" }).then((session) => {
    if (!session) return;
    if (session.closed) hold();
    else startSession();
  });
}

function activate(video) {
  if (!(isYouTube && openWindow(video || findVideo()))) togglePip(video);
}

browser.runtime.onMessage.addListener((msg) => {
  if (msg.type === "toggle-pip") activate();
});

document.addEventListener("keydown", (e) => {
  if (e.altKey && e.code === "KeyP" && !e.metaKey && !e.ctrlKey) {
    e.preventDefault();
    activate();
  }
}, true);

function addYouTubeButton() {
  const controls = document.querySelector(".ytp-right-controls");
  if (!controls || controls.querySelector(".popup-pip-button")) return;

  const theater = controls.querySelector(".ytp-size-button");
  if (!theater?.querySelector("svg")) return;

  const button = theater.cloneNode(true);
  for (const attr of [...button.attributes]) {
    if (attr.name !== "class" && attr.name !== "style") button.removeAttribute(attr.name);
  }
  button.className = "ytp-button popup-pip-button";
  button.title = "Pop-up oynatıcıda aç (⌥P)";
  button.setAttribute("aria-label", "Pop-up oynatıcıda aç");

  const svg = button.querySelector("svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
  path.setAttribute("fill", "#fff");
  path.setAttribute("d", "M19 11h-8v6h8v-6zm4 8V4.98C23 3.88 22.1 3 21 3H3c-1.1 0-2 .88-2 1.98V19c0 1.1.9 2 2 2h18c1.1 0 2-.9 2-2zm-2 .02H3V4.97h18v14.05z");
  svg.replaceChildren(path);

  button.addEventListener("click", (e) => {
    e.stopPropagation();
    activate(controls.closest(".html5-video-player")?.querySelector("video"));
  });

  theater.before(button);
}

if (isYouTube) {
  new MutationObserver(addYouTubeButton).observe(document.documentElement, { childList: true, subtree: true });
  addYouTubeButton();
}

function ytConfig() {
  const config = {};
  for (const script of document.scripts) {
    for (const match of script.textContent.matchAll(/ytcfg\.set\((\{.*?\})\);/gs)) {
      try { Object.assign(config, JSON.parse(match[1])); } catch {}
    }
  }
  return config;
}

function cookie(name) {
  return document.cookie.split("; ").find((c) => c.startsWith(`${name}=`))?.slice(name.length + 1);
}

async function sha1(text) {
  const digest = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function innertube(endpoint, body) {
  const config = ytConfig();
  const sapisid = cookie("SAPISID") || cookie("__Secure-3PAPISID");
  if (!sapisid) throw new Error("not-signed-in");
  const ts = Math.floor(Date.now() / 1000);
  const origin = "https://www.youtube.com";
  const headers = {
    "Content-Type": "application/json",
    "Authorization": `SAPISIDHASH ${ts}_${await sha1(`${ts} ${sapisid} ${origin}`)}`,
    "X-Origin": origin,
    "X-Goog-AuthUser": String(config.SESSION_INDEX ?? 0),
  };
  if (config.DELEGATED_SESSION_ID) headers["X-Goog-PageId"] = config.DELEGATED_SESSION_ID;
  const context = config.INNERTUBE_CONTEXT ||
    { client: { clientName: "WEB", clientVersion: config.INNERTUBE_CLIENT_VERSION || "2.20251201.00.00" } };
  const response = await fetch(`/youtubei/v1/${endpoint}?prettyPrint=false`, {
    method: "POST",
    credentials: "include",
    headers,
    body: JSON.stringify({ context, ...body }),
  });
  if (!response.ok) throw new Error(`http-${response.status}`);
  return response.json();
}

function collect(node, key, out = []) {
  if (!node || typeof node !== "object") return out;
  if (node[key]) out.push(node[key]);
  for (const k in node) collect(node[k], key, out);
  return out;
}

const text = (t) => t?.simpleText ?? t?.runs?.map((r) => r.text).join("") ?? t?.content ?? "";

async function getPlaylists(id) {
  const data = await innertube("playlist/get_add_to_playlist", { videoIds: [id], excludeWatchLater: false });
  const playlists = collect(data, "playlistAddToOptionRenderer").map((p) => ({
    id: p.playlistId,
    title: text(p.title),
    saved: p.containsSelectedVideos === "ALL",
  }));
  return { playlists };
}

async function editPlaylist(id, playlistId, add) {
  const action = add
    ? { action: "ACTION_ADD_VIDEO", addedVideoId: id }
    : { action: "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", removedVideoId: id };
  const data = await innertube("browse/edit_playlist", { playlistId, actions: [action] });
  return { ok: data.status === "STATUS_SUCCEEDED" };
}

if (isYouTube && window === window.top) {
  browser.runtime.onMessage.addListener((msg) => {
    const run = msg.type === "playlists" ? () => getPlaylists(msg.id)
      : msg.type === "save" ? () => editPlaylist(msg.id, msg.playlistId, msg.add)
      : null;
    if (!run) return;
    return run().catch((e) => ({ error: e.message }));
  });
}
