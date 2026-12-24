import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "brandshift/icons", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      let app = UIApplication.shared
      func current() -> String {
        guard let name = app.alternateIconName else { return "default" }
        return name.hasPrefix("AppIcon-") ? String(name.dropFirst(8)) : "unknown"
      }
      switch call.method {
      case "current":
        result(current())
      case "apply":
        guard app.supportsAlternateIcons, let id = call.arguments as? String else {
          result(FlutterError(code: "unsupported", message: "Alternate icons unavailable", details: nil))
          return
        }
        let name = id == "default" ? nil : "AppIcon-" + id
        if name == app.alternateIconName { result(current()); return }
        app.setAlternateIconName(name) { error in
          DispatchQueue.main.async {
            if let error = error {
              result(FlutterError(code: "icon_error", message: error.localizedDescription, details: nil))
            } else {
              result(current())
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

class SceneDelegate: FlutterSceneDelegate {}
