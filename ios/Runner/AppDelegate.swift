import Flutter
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
  }

  private var blurView: UIVisualEffectView?

  override func applicationWillResignActive(_ application: UIApplication) {
    if let window = self.window, blurView == nil {
      let v = UIVisualEffectView(effect: UIBlurEffect(style: .light))
      v.frame = window.bounds
      v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      window.addSubview(v)
      blurView = v
    }
    super.applicationWillResignActive(application)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    blurView?.removeFromSuperview()
    blurView = nil
    super.applicationDidBecomeActive(application)
  }
}
