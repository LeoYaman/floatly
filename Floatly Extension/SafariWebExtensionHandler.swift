//
//  SafariWebExtensionHandler.swift
//  Floatly Extension
//
//  Created by Leo Yaman Tekesin on 12/3/26.
//

import AppKit
import SafariServices
import os.log

class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {

    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem

        let profile: UUID?
        if #available(iOS 17.0, macOS 14.0, *) {
            profile = request?.userInfo?[SFExtensionProfileKey] as? UUID
        } else {
            profile = request?.userInfo?["profile"] as? UUID
        }

        let message: Any?
        if #available(iOS 15.0, macOS 11.0, *) {
            message = request?.userInfo?[SFExtensionMessageKey]
        } else {
            message = request?.userInfo?["message"]
        }

        os_log(.default, "Received message from browser.runtime.sendNativeMessage: %@ (profile: %@)", String(describing: message), profile?.uuidString ?? "none")

        var opened = false
        if let body = message as? [String: Any], let result = body["result"] as? [String: Any] {
            if let data = try? JSONSerialization.data(withJSONObject: result) {
                var components = URLComponents()
                components.scheme = "floatly"
                components.host = "result"
                components.queryItems = [URLQueryItem(name: "d", value: data.base64EncodedString())]
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.activates = false
                if let url = components.url {
                    NSWorkspace.shared.open(url, configuration: configuration)
                    opened = true
                }
            }
        } else if let body = message as? [String: Any], let ids = body["ids"] as? [String] {
            var components = URLComponents()
            components.scheme = "floatly"
            components.host = "play"
            components.queryItems = [
                URLQueryItem(name: "ids", value: ids.joined(separator: ",")),
                URLQueryItem(name: "index", value: String(body["index"] as? Int ?? 0)),
                URLQueryItem(name: "t", value: String(body["t"] as? Int ?? 0)),
            ]
            if let url = components.url { opened = NSWorkspace.shared.open(url) }
        }

        let response = NSExtensionItem()
        if #available(iOS 15.0, macOS 11.0, *) {
            response.userInfo = [ SFExtensionMessageKey: [ "opened": opened ] ]
        } else {
            response.userInfo = [ "message": [ "opened": opened ] ]
        }

        context.completeRequest(returningItems: [ response ], completionHandler: nil)
    }

}
