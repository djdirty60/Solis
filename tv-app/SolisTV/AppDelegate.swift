import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Het dashboard herkent de tv aan "AppleTV" in de user agent (dan krijgt het de tv-bediening)
        UserDefaults.standard.register(defaults: ["UserAgent": "Mozilla/5.0 (AppleTV; CPU OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) tvOS SolisTV/2.0"])
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = DashboardViewController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}
