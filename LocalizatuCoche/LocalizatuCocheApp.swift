//
//  LocalizatuCocheApp.swift
//  Ubicar
//
//  Created by Manuel Cazalla Colmenero on 22/6/25.
//

import SwiftUI
import FirebaseCore
import FirebaseCrashlytics
import UserNotifications
import FirebaseAnalytics
import RevenueCat

// MARK: - AppDelegate para Firebase y RevenueCat

class AppDelegate: NSObject, UIApplicationDelegate {
    
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        
        FirebaseApp.configure()
        Analytics.setAnalyticsCollectionEnabled(true)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        
        // RevenueCat
        #if DEBUG
        Purchases.logLevel = .debug
        #else
        Purchases.logLevel = .warn
        #endif
        Purchases.configure(withAPIKey: Secret.revenueCatAPIKey)
        
        return true
    }
}

// MARK: - Main App
@main
struct LocalizatuCocheApp: App {
    
    // Registro el AppDelegate para Firebase
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    
    let appState = AppState()
    
    init() {
        UIView.appearance().overrideUserInterfaceStyle = .unspecified
        NotificationDelegate.shared.appState = appState
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }
    
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
        }
    }
}

// MARK: - Delegate de Notificaciones
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    weak var appState: AppState?
    
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if ["preEndAlert", "finalAlert"].contains(response.notification.request.identifier) {
            DispatchQueue.main.async {
                self.appState?.openParkingFromNotification = true
            }
        }
        completionHandler()
    }
}
