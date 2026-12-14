# Platform setup (after `flutter create`)

`flutter create --platforms=android,ios --org dz.omarquran --project-name omar_quran_school .` generates the
`android/` and `ios/` folders. Then apply the changes below.

## Android

**`android/app/build.gradle(.kts)`**: `minSdk = 23` (secure storage).

**`android/app/src/main/AndroidManifest.xml`**: on `<application>` set
```xml
android:allowBackup="false"
android:fullBackupContent="false"
```
so the encrypted database is never copied to cloud backups without its key (the key stays in the Keystore).

**Screenshot / screen-recording protection** (Settings > "منع لقطات الشاشة"): replace
`android/app/src/main/kotlin/.../MainActivity.kt` with
```kotlin
package dz.omarquran.omar_quran_school

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dz.omarquran.school/screen_security")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    runOnUiThread {
                        if (enabled) window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else result.notImplemented()
            }
    }
}
```
(Use your real package name in the first line.) `FLAG_SECURE` also hides the app in the recent-apps preview.

## iOS

Deployment target 13+. iOS cannot block screenshots, but the app preview in the app switcher can be hidden.
In `ios/Runner/AppDelegate.swift` add (inside the existing `AppDelegate` class):
```swift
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
```
Sharing on iPad needs a share origin; the app targets phones. If you enable iPad, pass `sharePositionOrigin` in `export_service.dart`.

## Fonts and logo

Fonts (Tajawal for the UI, Amiri for headings and PDFs) are already in `assets/fonts` with their OFL licences.
Replace `assets/images/logo.png` with the school logo (square PNG, transparent, at least 512 px).
For launcher icons, add `flutter_launcher_icons` pointing at that file (see docs/DEPLOYMENT.md).
