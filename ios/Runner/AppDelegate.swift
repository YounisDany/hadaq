import Flutter
import MessageUI
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HadaqNative") {
      HadaqNative.register(with: registrar)
    }
  }
}

/// iOS side of the `hadaq/native` channel (Android: MainActivity.kt).
///
/// Only what iOS allows an app to do. Everything else (listing/opening apps,
/// WhatsApp, location) is handled in Dart (lib/services/device.dart) with URL
/// schemes. Methods iOS can't offer answer `notImplemented`, and the Dart side
/// already treats any error as «not available» and falls back.
final class HadaqNative: NSObject, FlutterPlugin, MFMessageComposeViewControllerDelegate {
  private var pendingSms: FlutterResult?
  private var smsCount = 0

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "hadaq/native", binaryMessenger: registrar.messenger())
    let instance = HadaqNative()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "sendSms":
      sendSms(
        numbers: args["numbers"] as? [String] ?? [],
        text: args["text"] as? String ?? "",
        result: result)
    case "call":
      // iOS always shows its own «Call …?» confirmation for tel: links.
      let digits = (args["number"] as? String ?? "").filter { "0123456789+".contains($0) }
      guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else {
        result(false)
        return
      }
      UIApplication.shared.open(url) { ok in result(ok) }
    case "openSettings":
      guard let url = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      UIApplication.shared.open(url) { ok in result(ok) }
    case "a11yEnabled":
      result(false)  // no accessibility service on iOS
    case "voiceOverOn":
      result(UIAccessibility.isVoiceOverRunning)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: SMS — the system sheet, filled in; the user presses send.

  private func sendSms(numbers: [String], text: String, result: @escaping FlutterResult) {
    guard MFMessageComposeViewController.canSendText(), pendingSms == nil,
      let host = Self.topController()
    else {
      result(-1)
      return
    }
    let sheet = MFMessageComposeViewController()
    sheet.recipients = numbers
    sheet.body = text
    sheet.messageComposeDelegate = self
    pendingSms = result
    smsCount = numbers.count
    host.present(sheet, animated: true)
  }

  func messageComposeViewController(
    _ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult
  ) {
    let done = pendingSms
    pendingSms = nil
    let count = smsCount
    controller.dismiss(animated: true) {
      switch result {
      case .sent: done?(count)
      case .cancelled: done?(0)
      default: done?(-1)
      }
    }
  }

  private static func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}
