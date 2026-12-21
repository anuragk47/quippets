import Flutter
import UIKit
import UniformTypeIdentifiers
import WidgetKit

/// The "quippets/widget" channel on iOS (see lib/core/widget_bridge.dart),
/// like Android's MainActivity: shared widget data in the App Group, links
/// from widgets, and the system save and open screens for backups.
///
/// Registered as a plugin so it also hears scene events (links that open
/// the app, coming back to the app).
final class QuippetsChannel: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate, UIDocumentPickerDelegate {
    static let shared = QuippetsChannel()

    private var channel: FlutterMethodChannel?
    private weak var registrar: FlutterPluginRegistrar?
    /// A link that opened the app before Dart asked for it.
    private var initialLink: String?
    private var dartAskedForLink = false

    private var pendingSave: FlutterResult?
    private var pendingOpen: FlutterResult?

    static func register(with registrar: FlutterPluginRegistrar) {
        let me = QuippetsChannel.shared
        let ch = FlutterMethodChannel(name: "quippets/widget", binaryMessenger: registrar.messenger())
        me.channel = ch
        me.registrar = registrar
        registrar.addMethodCallDelegate(me, channel: ch)
        registrar.addSceneDelegate(me)
    }

    // MARK: Links

    private func receive(_ url: URL) {
        guard url.scheme == "quippets" else { return }
        if dartAskedForLink, let ch = channel {
            ch.invokeMethod("link", arguments: url.absoluteString)
        } else {
            initialLink = url.absoluteString
        }
    }

    @objc(scene:willConnectToSession:options:)
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
        if let url = connectionOptions?.urlContexts.first?.url { receive(url) }
        return false
    }

    @objc(scene:openURLContexts:)
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
        guard let url = URLContexts.first(where: { $0.url.scheme == "quippets" })?.url else { return false }
        receive(url)
        return true
    }

    @objc(sceneDidBecomeActive:)
    func sceneDidBecomeActive(_ scene: UIScene) {
        // Widgets may have been added, removed or edited while we were away.
        channel?.invokeMethod("widgetsChanged", arguments: nil)
        WidgetGallery.showIfAsked(over: presenter())
    }

    // MARK: Calls from Dart

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let d = WidgetStore.defaults
        switch call.method {
        case "initialLink":
            dartAskedForLink = true
            result(initialLink)
            initialLink = nil
        case "put":
            // An empty string removes the key (old line queues).
            for (k, v) in call.arguments as? [String: String] ?? [:] {
                if v.isEmpty { d.removeObject(forKey: k) } else { d.set(v, forKey: k) }
            }
            result(nil)
        case "get":
            result((call.arguments as? String).flatMap { d.string(forKey: $0) })
        case "refresh":
            WidgetCenter.shared.reloadAllTimelines()
            result(nil)
        case "pinSupported", "requestPin":
            // iOS doesn't let apps add widgets; the app shows how instead.
            result(false)
        case "widgets":
            widgets(result)
        case "takeBoops":
            result(WidgetStore.takeBoops())
        case "takeSeen":
            result(WidgetStore.takeSeen())
        case "artDir":
            result(WidgetStore.artDir?.path)
        case "phoneQuiet":
            // The silent switch mutes the app's sounds (ambient audio session).
            result(["sound": true, "haptics": true])
        case "saveFile":
            let a = call.arguments as? [String: Any] ?? [:]
            saveFile(name: a["name"] as? String ?? "quippets-backup.json", text: a["text"] as? String ?? "", result: result)
        case "openFile":
            openFile(result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// The widgets on the home screen and the pet each one shows. iOS has no
    /// widget ids, so they're numbered in order.
    private func widgets(_ result: @escaping FlutterResult) {
        WidgetCenter.shared.getCurrentConfigurations { res in
            let st = WidgetStore.state()
            var out: [[String: Any]] = []
            if case .success(let infos) = res {
                for (i, info) in infos.enumerated() where info.kind == WidgetStore.widgetKind {
                    let cfg = info.widgetConfigurationIntent(of: QuippetsWidgetConfig.self)
                    var w: [String: Any] = ["id": i]
                    if let pet = WidgetStore.petFor(configured: cfg?.pet?.id, st) { w["pet"] = pet }
                    out.append(w)
                }
            }
            DispatchQueue.main.async { result(out) }
        }
    }

    // MARK: Backups

    private func presenter() -> UIViewController? {
        var vc = registrar?.viewController ?? UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }

    private func saveFile(name: String, text: String, result: @escaping FlutterResult) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            result(FlutterError(code: "save", message: error.localizedDescription, details: nil))
            return
        }
        guard let vc = presenter() else {
            result(false)
            return
        }
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = self
        pendingSave = result
        vc.present(picker, animated: true)
    }

    private func openFile(_ result: @escaping FlutterResult) {
        guard let vc = presenter() else {
            result(nil)
            return
        }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json, .plainText, .data], asCopy: true)
        picker.delegate = self
        pendingOpen = result
        vc.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let r = pendingSave {
            pendingSave = nil
            r(true)
        }
        if let r = pendingOpen {
            pendingOpen = nil
            guard let url = urls.first else {
                r(nil)
                return
            }
            do {
                r(try String(contentsOf: url, encoding: .utf8))
            } catch {
                r(FlutterError(code: "open", message: error.localizedDescription, details: nil))
            }
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        pendingSave?(false)
        pendingSave = nil
        pendingOpen?(nil)
        pendingOpen = nil
    }
}
