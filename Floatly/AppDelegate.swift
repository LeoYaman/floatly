//
//  AppDelegate.swift
//  Floatly
//
//  Created by Leo Yaman Tekesin on 12/3/26.
//

import Cocoa

@main
class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Override point for customization after application launch.
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return !(PlayerWindow.shared?.isVisible ?? false)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.last, url.host == "result",
           let encoded = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "d" })?.value,
           let data = Data(base64Encoded: encoded),
           (try? JSONSerialization.jsonObject(with: data)) is [String: Any] {
            PlayerWindow.shared?.deliver(String(decoding: data, as: UTF8.self))
            return
        }
        guard let url = urls.last, url.scheme == "floatly",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return }
        let value = { (name: String) in items.first { $0.name == name }?.value }
        let ids = (value("ids") ?? "").split(separator: ",").map(String.init)
            .filter { $0.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil }
        guard !ids.isEmpty else { return }
        let index = min(max(Int(value("index") ?? "") ?? 0, 0), ids.count - 1)

        PlayerWindow.show(ids: ids, index: index, start: Int(value("t") ?? "") ?? 0)
        NSApp.windows.filter { $0 !== PlayerWindow.shared }.forEach { $0.close() }
    }

}
