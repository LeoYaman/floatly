import Cocoa
import SafariServices
import WebKit

final class PlayerWindow: NSPanel, WKScriptMessageHandler {
    static var shared: PlayerWindow?

    private let webView: WKWebView
    private var ids: [String] = []
    private var index = 0

    static func show(ids: [String], index: Int, start: Int) {
        let window = shared ?? PlayerWindow()
        shared = window
        window.ids = ids
        window.index = index
        window.play(start: start)
        window.orderFrontRegardless()
    }

    private init() {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        webView = WKWebView(frame: .zero, configuration: config)

        let size = NSSize(width: 480, height: 270)
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(x: visible.maxX - size.width - 24, y: visible.minY + 24)

        super.init(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        title = "Floatly"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentAspectRatio = size
        backgroundColor = .black
        contentView = webView
        config.userContentController.add(self, contentWorld: .defaultClient, name: "popup")
    }

    private var isSearching = false
    private var sidebarOpen = false
    private let sidebarWidth: CGFloat = 320
    private var sidebarShift: CGFloat = 0

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        guard event.type == .leftMouseDown, !isSearching, isDragArea(event.locationInWindow) else { return super.sendEvent(event) }
        let start = NSEvent.mouseLocation
        let origin = frame.origin
        var dragged = false
        while let next = nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp {
                if !dragged {
                    super.sendEvent(event)
                    super.sendEvent(next)
                }
                return
            }
            let now = NSEvent.mouseLocation
            if !dragged && hypot(now.x - start.x, now.y - start.y) < 3 { continue }
            dragged = true
            setFrameOrigin(NSPoint(x: origin.x + now.x - start.x, y: origin.y + now.y - start.y))
        }
    }

    private func isDragArea(_ point: NSPoint) -> Bool {
        let bounds = contentView?.bounds ?? .zero
        let controlBar = point.y < 72
        let trafficLights = point.y > bounds.height - 30 && point.x < 80
        let sidebar = sidebarOpen && point.x > bounds.width - sidebarWidth
        let resizeEdge = !bounds.insetBy(dx: 6, dy: 6).contains(point)
        return !(controlBar || trafficLights || resizeEdge || sidebar)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        if let open = body["sidebar"] as? Bool {
            setSidebar(open)
        } else if let searching = body["searching"] as? Bool {
            isSearching = searching
            if searching { makeKey() }
        } else if body["playlists"] != nil, ids.indices.contains(index) {
            Self.notifyExtension("playlists", ["id": ids[index]])
        } else if let playlistId = body["save"] as? String, let add = body["add"] as? Bool, ids.indices.contains(index) {
            Self.notifyExtension("save", ["id": ids[index], "playlistId": playlistId, "add": add])
        } else if let queue = body["queue"] as? [String], let start = body["index"] as? Int, queue.indices.contains(start) {
            ids = queue
            index = start
            play(start: 0)
            Self.notifyExtension("video", ["id": ids[index], "newQueue": true])
        } else if let delta = body["go"] as? Int, ids.indices.contains(index + delta) {
            index += delta
            play(start: 0)
            Self.notifyExtension("video", ["id": ids[index]])
        }
    }

    private func setSidebar(_ open: Bool) {
        guard open != sidebarOpen else { return }
        sidebarOpen = open
        var target = frame
        target.size.width += open ? sidebarWidth : -sidebarWidth
        if open {
            if let visible = screen?.visibleFrame, target.maxX > visible.maxX {
                target.origin.x = max(visible.minX, visible.maxX - target.width)
            }
            sidebarShift = frame.origin.x - target.origin.x
        } else {
            target.origin.x += sidebarShift
            sidebarShift = 0
        }
        contentAspectRatio = open ? contentRect(forFrameRect: target).size : NSSize(width: 16, height: 9)
        setFrame(target, display: true, animate: true)
        webView.evaluateJavaScript("window.dispatchEvent(new Event('resize'))", in: nil, in: .defaultClient)
    }

    func deliver(_ json: String) {
        webView.evaluateJavaScript("window.ppReceive && ppReceive(\(json))", in: nil, in: .defaultClient)
    }

    private func play(start: Int) {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        let config = "{ hasPrev: \(index > 0), hasNext: \(index < ids.count - 1), sidebar: \(sidebarOpen) }"
        controller.addUserScript(WKUserScript(
            source: Self.controls.replacingOccurrences(of: "__CONFIG__", with: config),
            injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))

        var components = URLComponents(string: "https://www.youtube.com/embed/\(ids[index])")!
        components.queryItems = [
            "autoplay": "1", "controls": "0", "playsinline": "1", "rel": "0", "fs": "0",
            "disablekb": "1", "iv_load_policy": "3", "cc_load_policy": "0", "start": String(start),
        ].map { URLQueryItem(name: $0.key, value: $0.value) }
        var request = URLRequest(url: components.url!)
        request.setValue("https://com.leoyaman.floatly/", forHTTPHeaderField: "Referer")
        webView.load(request)
    }

    private var isClosing = false

    override func close() {
        guard !isClosing else { return }
        isClosing = true
        ProcessInfo.processInfo.disableSuddenTermination()
        ProcessInfo.processInfo.disableAutomaticTermination("Sending close time to Safari")
        webView.evaluateJavaScript("Math.floor(document.querySelector('video')?.currentTime || 0)") { [self] result, _ in
            webView.loadHTMLString("", baseURL: nil)
            guard ids.indices.contains(index) else { return finishClose() }
            Self.notifyExtension("closed", ["id": ids[index], "t": result as? Int ?? 0]) { [self] in finishClose() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [self] in finishClose() }
        }
    }

    private func finishClose() {
        guard isClosing else { return }
        isClosing = false
        super.close()
        ProcessInfo.processInfo.enableSuddenTermination()
        ProcessInfo.processInfo.enableAutomaticTermination("Sending close time to Safari")
        if !NSApp.windows.contains(where: \.isVisible) { NSApp.terminate(nil) }
    }

    private static func notifyExtension(_ name: String, _ info: [String: Any], completion: @escaping () -> Void = {}) {
        SFSafariApplication.dispatchMessage(withName: name, toExtensionWithIdentifier: "com.leoyaman.floatly.Extension", userInfo: info) { _ in
            DispatchQueue.main.async(execute: completion)
        }
    }

    private static let controls = """
    (() => {
      const POPUP = __CONFIG__;
      const style = document.createElement("style");
      style.textContent = `
        body * { visibility: hidden !important; }
        video, .video-ads, .video-ads *, #pp-shield, #pp-bar, #pp-bar *, .pp-panel, .pp-panel *, #pp-side, #pp-side * { visibility: visible !important; }
        #pp-side { position: fixed; top: 0; right: 0; bottom: 0; width: 320px; z-index: 2147483647; display: none;
          flex-direction: column; padding: 10px 8px 8px; box-sizing: border-box; background: #0f0f0f;
          font: 12px -apple-system, sans-serif; color: #fff; }
        html.pp-sidebar #pp-side { display: flex; }
        html.pp-sidebar video { left: 0 !important; top: 0 !important; width: calc(100vw - 320px) !important;
          height: 100vh !important; object-fit: contain; }
        html.pp-sidebar #pp-shield, html.pp-sidebar #pp-bar { right: 320px; }
        #pp-side .pp-thumb { width: 120px; height: 68px; }
        .pp-panel { position: fixed; inset: 0; z-index: 2147483647; display: none; flex-direction: column;
          padding: 30px 10px 8px; box-sizing: border-box; background: rgba(15,15,15,.94);
          font: 12px -apple-system, sans-serif; color: #fff; }
        .pp-panel.pp-open { display: flex; }
        .pp-panel-title { flex: 1; font-size: 14px; font-weight: 600; line-height: 28px; }
        .pp-list { flex: 1; overflow-y: auto; margin-top: 8px; }
        .pp-playlist { display: flex; align-items: center; gap: 10px; padding: 6px 4px; border-radius: 6px; cursor: pointer; }
        .pp-playlist:hover { background: rgba(255,255,255,.1); }
        .pp-playlist input { width: 16px; height: 16px; margin: 0; accent-color: #3ea6ff; cursor: pointer; }
        .pp-search-row { display: flex; gap: 6px; }
        #pp-query { flex: 1; height: 28px; padding: 0 10px; border: 1px solid #444; border-radius: 14px;
          background: #222; color: #fff; font: 13px -apple-system, sans-serif; outline: none; }
        #pp-query:focus { border-color: #3ea6ff; }
        #pp-search-go { width: 44px; height: 28px; padding: 5px 12px; border: 0; border-radius: 14px;
          background: #333; cursor: pointer; }
        #pp-search-go:hover { background: #444; }
        .pp-close { width: 28px; height: 28px; padding: 5px; border: 0; background: none; cursor: pointer; }
        #pp-search-go svg, .pp-close svg { display: block; width: 100%; height: 100%; fill: #fff; }
        #pp-results { flex: 1; overflow-y: auto; margin-top: 8px; }
        .pp-result { display: flex; gap: 8px; padding: 4px; border-radius: 6px; cursor: pointer; }
        .pp-result:hover { background: rgba(255,255,255,.1); }
        .pp-thumb { position: relative; flex: none; width: 96px; height: 54px; border-radius: 4px;
          background: #333 center / cover no-repeat; }
        .pp-len { position: absolute; right: 3px; bottom: 3px; padding: 0 3px; border-radius: 3px;
          background: rgba(0,0,0,.8); font-size: 10px; }
        .pp-meta { min-width: 0; }
        .pp-title { display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
          font-weight: 600; line-height: 1.3; }
        .pp-channel { margin-top: 2px; color: #aaa; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
        .pp-status { padding: 12px 4px; color: #aaa; }
        #pp-shield { position: fixed; inset: 0; z-index: 2147483646; cursor: pointer; }
        #pp-bar { position: fixed; left: 0; right: 0; bottom: 0; z-index: 2147483647; padding: 24px 10px 6px;
          background: linear-gradient(transparent, rgba(0,0,0,.85)); opacity: 0; transition: opacity .2s;
          font: 12px -apple-system, sans-serif; color: #fff; }
        html:hover #pp-bar, html.pp-paused #pp-bar { opacity: 1; }
        #pp-seek { -webkit-appearance: none; display: block; width: 100%; height: 3px; margin: 0 0 6px;
          background: linear-gradient(#f00, #f00) 0 / var(--p, 0%) 100% no-repeat, rgba(255,255,255,.3);
          border-radius: 2px; cursor: pointer; transition: height .1s; }
        #pp-seek:hover { height: 5px; }
        #pp-seek::-webkit-slider-thumb { -webkit-appearance: none; width: 11px; height: 11px; border-radius: 50%; background: #f00; }
        .pp-row { display: flex; align-items: center; gap: 2px; }
        .pp-row button { width: 30px; height: 30px; padding: 4px; border: 0; background: none; cursor: pointer; }
        .pp-row button:disabled { opacity: .3; cursor: default; }
        .pp-row svg { display: block; width: 100%; height: 100%; fill: #fff; }
        .pp-row text { font: bold 7px -apple-system, sans-serif; fill: #fff; text-anchor: middle; }
        .pp-play, html.pp-paused .pp-pause { display: none !important; }
        html.pp-paused .pp-play { display: block !important; }
        #pp-time { margin: 0 8px 0 4px; font-variant-numeric: tabular-nums; }
      `;
      document.documentElement.append(style);

      const ns = "http://www.w3.org/2000/svg";
      const el = (tag, props = {}) => Object.assign(document.createElement(tag), props);
      const icon = (d, label, cls) => {
        const svg = document.createElementNS(ns, "svg");
        svg.setAttribute("viewBox", "0 0 24 24");
        if (cls) svg.setAttribute("class", cls);
        const path = document.createElementNS(ns, "path");
        path.setAttribute("d", d);
        svg.append(path);
        if (label) {
          const text = document.createElementNS(ns, "text");
          text.setAttribute("x", "12");
          text.setAttribute("y", "15.5");
          text.textContent = label;
          svg.append(text);
        }
        return svg;
      };
      const button = (title, ...icons) => {
        const b = el("button", { title });
        b.append(...icons);
        return b;
      };
      const fmt = (t) => {
        t = Math.max(0, Math.floor(t || 0));
        const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = String(t % 60).padStart(2, "0");
        return h ? `${h}:${String(m).padStart(2, "0")}:${s}` : `${m}:${s}`;
      };
      const send = (msg) => webkit.messageHandlers.popup.postMessage(msg);
      const video = () => document.querySelector("video");

      const panel = el("div", { id: "pp-search", className: "pp-panel" });
      const query = el("input", { id: "pp-query", type: "search", placeholder: "Search YouTube", autocomplete: "off" });
      const results = el("div", { id: "pp-results" });

      function buildSearch() {
        const close = closeButton(closeSearch);
        const go = el("button", { id: "pp-search-go", title: "Search" });
        go.append(icon("M15.5 14h-.79l-.28-.27A6.471 6.471 0 0 0 16 9.5 6.5 6.5 0 1 0 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14z"));
        go.onclick = () => runSearch(query.value.trim());
        const row = el("div", { className: "pp-search-row" });
        row.append(query, go, close);
        panel.append(row, results);
        query.addEventListener("keydown", (e) => {
          e.stopPropagation();
          if (e.key === "Enter") runSearch(query.value.trim());
          if (e.key === "Escape") closeSearch();
        });
        query.addEventListener("keyup", (e) => e.stopPropagation());
        query.addEventListener("keypress", (e) => e.stopPropagation());
        return panel;
      }

      function openSearch() {
        panel.classList.add("pp-open");
        send({ searching: true });
        query.focus();
        query.select();
      }

      function closeSearch() {
        panel.classList.remove("pp-open");
        send({ searching: false });
      }

      function closeButton(onclick) {
        const b = el("button", { className: "pp-close", title: "Close" });
        b.append(icon("M19 6.41L17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z"));
        b.onclick = onclick;
        return b;
      }

      const savePanel = el("div", { className: "pp-panel" });
      const lists = el("div", { className: "pp-list" });

      function buildSave() {
        const row = el("div", { className: "pp-search-row" });
        row.append(el("div", { className: "pp-panel-title", textContent: "Save to playlist" }), closeButton(closeSave));
        savePanel.append(row, lists);
        return savePanel;
      }

      function listStatus(text) {
        lists.replaceChildren(el("div", { className: "pp-status", textContent: text }));
      }

      function openSave() {
        savePanel.classList.add("pp-open");
        send({ searching: true });
        listStatus("Loading playlists…");
        send({ playlists: true });
      }

      function closeSave() {
        savePanel.classList.remove("pp-open");
        send({ searching: false });
      }

      const errors = {
        "not-signed-in": "You're not signed in to YouTube in Safari.",
        "no-tab": "No open YouTube tab found in Safari.",
      };

      window.ppReceive = (result) => {
        if (result.kind === "playlists") {
          if (result.error) return listStatus(errors[result.error] || "Couldn't load playlists.");
          if (!result.playlists?.length) return listStatus("No playlists found.");
          lists.replaceChildren(...result.playlists.map((p) => {
            const item = el("label", { className: "pp-playlist" });
            const box = el("input", { type: "checkbox", checked: p.saved });
            box.dataset.playlist = p.id;
            box.onchange = () => {
              box.disabled = true;
              send({ save: p.id, add: box.checked });
            };
            item.append(box, el("span", { textContent: p.title }));
            return item;
          }));
        } else if (result.kind === "save") {
          const box = [...lists.querySelectorAll("input")].find((b) => b.dataset.playlist === result.playlistId);
          if (!box) return;
          box.disabled = false;
          if (result.error || !result.ok) box.checked = !result.add;
        }
      };

      function status(text) {
        results.replaceChildren(el("div", { className: "pp-status", textContent: text }));
      }

      async function initialData(path) {
        const html = await (await fetch(path)).text();
        const json = html.match(/var ytInitialData = (\\{.*?\\});<\\/script>/s)?.[1];
        return json ? JSON.parse(json) : null;
      }

      function collect(node, key, out = []) {
        if (!node || typeof node !== "object") return out;
        if (node[key]) out.push(node[key]);
        for (const k in node) collect(node[k], key, out);
        return out;
      }

      function renderVideos(container, videos) {
        const ids = videos.map((v) => v.id);
        container.replaceChildren(...videos.map((v, i) => {
          const item = el("div", { className: "pp-result" });
          const thumb = el("div", { className: "pp-thumb" });
          thumb.style.backgroundImage = `url(https://i.ytimg.com/vi/${v.id}/mqdefault.jpg)`;
          if (v.length) thumb.append(el("span", { className: "pp-len", textContent: v.length }));
          const meta = el("div", { className: "pp-meta" });
          meta.append(el("div", { className: "pp-title", textContent: v.title }),
                      el("div", { className: "pp-channel", textContent: v.channel }));
          if (v.info) meta.append(el("div", { className: "pp-channel", textContent: v.info }));
          item.append(thumb, meta);
          item.onclick = () => {
            document.querySelectorAll(".pp-panel").forEach((p) => p.classList.remove("pp-open"));
            send({ searching: false });
            send({ queue: ids, index: i });
          };
          return item;
        }));
      }

      async function runSearch(text) {
        if (!text) return;
        status("Searching…");
        try {
          const videos = collect(await initialData(`/results?search_query=${encodeURIComponent(text)}`), "videoRenderer")
            .filter((v) => v.videoId)
            .map((v) => ({
              id: v.videoId,
              title: v.title?.runs?.map((r) => r.text).join("") || "",
              channel: v.ownerText?.runs?.[0]?.text || "",
              length: v.lengthText?.simpleText || "",
            }));
          videos.length ? renderVideos(results, videos) : status("No results.");
        } catch {
          status("Search failed.");
        }
      }

      const morePanel = el("div", { id: "pp-side" });
      const related = el("div", { className: "pp-list" });

      function buildMore() {
        const row = el("div", { className: "pp-search-row" });
        row.append(el("div", { className: "pp-panel-title", textContent: "Related videos" }), closeButton(closeMore));
        morePanel.append(row, related);
        return morePanel;
      }

      function relatedStatus(text) {
        related.replaceChildren(el("div", { className: "pp-status", textContent: text }));
      }

      function openMore() {
        document.documentElement.classList.add("pp-sidebar");
        send({ sidebar: true });
        loadRelated();
      }

      async function loadRelated() {
        relatedStatus("Loading related videos…");
        const id = location.pathname.split("/").pop();
        try {
          const data = await initialData(`/watch?v=${encodeURIComponent(id)}`);
          const secondary = data?.contents?.twoColumnWatchNextResults?.secondaryResults;
          const videos = collect(secondary, "lockupViewModel")
            .filter((l) => l.contentType === "LOCKUP_CONTENT_TYPE_VIDEO" && l.contentId)
            .map((l) => {
              const meta = l.metadata?.lockupMetadataViewModel;
              const rows = meta?.metadata?.contentMetadataViewModel?.metadataRows || [];
              const badge = collect(l.contentImage, "thumbnailBadgeViewModel")[0];
              return {
                id: l.contentId,
                title: meta?.title?.content || "",
                channel: rows[0]?.metadataParts?.map((p) => p.text?.content).filter(Boolean).join(" · ") || "",
                info: rows[1]?.metadataParts?.map((p) => p.text?.content).filter(Boolean).join(" · ") || "",
                length: badge?.text || "",
              };
            });
          videos.length ? renderVideos(related, videos) : relatedStatus("No related videos.");
        } catch {
          relatedStatus("Couldn't load related videos.");
        }
      }

      function closeMore() {
        document.documentElement.classList.remove("pp-sidebar");
        send({ sidebar: false });
      }

      function build() {
        const shield = el("div", { id: "pp-shield" });
        const bar = el("div", { id: "pp-bar" });
        const seek = el("input", { id: "pp-seek", type: "range", min: 0, max: 1000, value: 0 });
        const time = el("span", { id: "pp-time", textContent: "0:00 / 0:00" });
        const play = button("Play / Pause",
          icon("M8 5v14l11-7z", null, "pp-play"),
          icon("M6 19h4V5H6v14zm8-14v14h4V5h-4z", null, "pp-pause"));
        const prev = button("Previous video", icon("M6 6h2v12H6zm3.5 6l8.5 6V6z"));
        const back = button("Back 10 seconds", icon("M12 5V1L7 6l5 5V7c3.31 0 6 2.69 6 6s-2.69 6-6 6-6-2.69-6-6H4c0 4.42 3.58 8 8 8s8-3.58 8-8-3.58-8-8-8z", "10"));
        const fwd = button("Forward 10 seconds", icon("M12 5V1l5 5-5 5V7c-3.31 0-6 2.69-6 6s2.69 6 6 6 6-2.69 6-6h2c0 4.42-3.58 8-8 8s-8-3.58-8-8 3.58-8 8-8z", "10"));
        const next = button("Next video", icon("M6 18l8.5-6L6 6v12zM16 6v12h2V6h-2z"));
        const search = button("Search", icon("M15.5 14h-.79l-.28-.27A6.471 6.471 0 0 0 16 9.5 6.5 6.5 0 1 0 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14z"));
        const save = button("Save", icon("M17 3H7c-1.1 0-1.99.9-1.99 2L5 21l7-3 7 3V5c0-1.1-.9-2-2-2zm0 15l-5-2.18L7 18V5h10v13z"));
        const more = button("More", icon("M12 8c1.1 0 2-.9 2-2s-.9-2-2-2-2 .9-2 2 .9 2 2 2zm0 2c-1.1 0-2 .9-2 2s.9 2 2 2 2-.9 2-2-.9-2-2-2zm0 6c-1.1 0-2 .9-2 2s.9 2 2 2 2-.9 2-2-.9-2-2-2z"));
        search.style.marginLeft = "auto";
        search.onclick = openSearch;
        save.onclick = openSave;
        more.onclick = () => document.documentElement.classList.contains("pp-sidebar") ? closeMore() : openMore();
        prev.disabled = !POPUP.hasPrev;
        next.disabled = !POPUP.hasNext;

        const row = el("div", { className: "pp-row" });
        row.append(time, play, prev, back, fwd, next, search, save, more);
        bar.append(seek, row);
        document.body.append(shield, bar, buildSearch(), buildSave(), buildMore());
        if (POPUP.sidebar) {
          document.documentElement.classList.add("pp-sidebar");
          loadRelated();
        }

        const toggle = () => { const v = video(); if (v) v.paused ? v.play() : v.pause(); };
        const skip = (s) => { const v = video(); if (v) v.currentTime = Math.max(0, v.currentTime + s); };
        shield.onclick = play.onclick = toggle;
        back.onclick = () => skip(-10);
        fwd.onclick = () => skip(10);
        prev.onclick = () => send({ go: -1 });
        next.onclick = () => send({ go: 1 });

        let seeking = false;
        seek.oninput = () => {
          seeking = true;
          const v = video();
          if (v) time.textContent = `${fmt((seek.value / 1000) * v.duration)} / ${fmt(v.duration)}`;
        };
        seek.onchange = () => {
          const v = video();
          if (v && v.duration) v.currentTime = (seek.value / 1000) * v.duration;
          seeking = false;
        };

        let ended = false;
        setInterval(() => {
          const v = video();
          document.documentElement.classList.toggle("pp-paused", !v || v.paused);
          if (v && !seeking) {
            if (v.duration) seek.value = (v.currentTime / v.duration) * 1000;
            time.textContent = `${fmt(v.currentTime)} / ${fmt(v.duration)}`;
          }
          seek.style.setProperty("--p", `${seek.value / 10}%`);
          if (!ended && (v?.ended || document.querySelector(".ytp-error"))) {
            ended = true;
            send({ go: 1 });
          }
        }, 250);
      }

      document.readyState === "loading" ? document.addEventListener("DOMContentLoaded", build) : build();
    })();
    """
}
