import FirebaseCore
import Flutter
import Photos
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Firebase Analytics, iPhone only, only so Google Ads can count installs (first_open; owner's
    // decision, Dec 2026). FirebaseAnalyticsCore: no advertising ID, no tracking prompt; automatic
    // screen reporting and ad personalisation signals are off in Info.plist. Starts only when
    // GoogleService-Info.plist is in the app.
    if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
      FirebaseApp.configure()
    }
    // "Your trip is ready" notifications (background_downloader): taps reach the app.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NestiyInstagram") {
      InstagramShare.register(messenger: registrar.messenger())
    }
  }
}

/// "Share my globe" on Instagram: Instagram takes no text or links from other apps, so the
/// picture is saved to Photos and Instagram opens its new-post screen with it already chosen.
enum InstagramShare {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nestiy/instagram", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "shareToFeed",
            let args = call.arguments as? [String: Any],
            let png = args["png"] as? FlutterStandardTypedData else {
        result(FlutterMethodNotImplemented)
        return
      }
      share(png.data, result: result)
    }
  }

  private static func share(_ data: Data, result: @escaping FlutterResult) {
    guard let app = URL(string: "instagram://app"), UIApplication.shared.canOpenURL(app) else {
      result("not_installed")
      return
    }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async { result("no_permission") }
        return
      }
      var identifier: String?
      PHPhotoLibrary.shared().performChanges({
        let request = PHAssetCreationRequest.forAsset()
        request.addResource(with: .photo, data: data, options: nil)
        identifier = request.placeholderForCreatedAsset?.localIdentifier
      }) { saved, _ in
        DispatchQueue.main.async {
          guard saved, let id = identifier,
                let encoded = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                let post = URL(string: "instagram://library?LocalIdentifier=\(encoded)") else {
            result("failed")
            return
          }
          UIApplication.shared.open(post, options: [:]) { opened in result(opened ? "opened" : "failed") }
        }
      }
    }
  }
}
