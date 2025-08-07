import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
    private let CHANNEL = "slack_auth"
    private var methodChannel: FlutterMethodChannel?
    
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
        
        methodChannel = FlutterMethodChannel(name: CHANNEL, binaryMessenger: controller.binaryMessenger)
        methodChannel?.setMethodCallHandler({ [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
            switch call.method {
            case "getPlatformVersion":
                result("iOS " + UIDevice.current.systemVersion)
            default:
                result(FlutterMethodNotImplemented)
            }
        })
        
        GeneratedPluginRegistrant.register(with: self)
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
    
    override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
        // Handle Slack OAuth callback
        if url.scheme == "krishnavoice" && url.host == "slack" {
            let callbackUrl = url.absoluteString
            methodChannel?.invokeMethod("onSlackCallback", arguments: ["url": callbackUrl])
            return true
        }
        
        return super.application(app, open: url, options: options)
    }
    
    // Handle universal links (iOS 9+)
    override func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
           let url = userActivity.webpageURL,
           url.scheme == "krishnavoice" && url.host == "slack" {
            let callbackUrl = url.absoluteString
            methodChannel?.invokeMethod("onSlackCallback", arguments: ["url": callbackUrl])
            return true
        }
        
        return super.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }
}
