import Foundation
import Combine
import UserNotifications

final class ParkingMeterViewModel: ObservableObject {
    @Published var remainingTime: TimeInterval = 0
    @Published var hasActiveTimer = false
    
    private var timer: Timer?
    private var endDate: Date?
    private var preEndAlertDate: Date?
    private var preEndAlertSent = false
    
    var onPreEndAlert: (() -> Void)?
    var onFinalAlert: (() -> Void)?
    
    private let notificationCenter = UNUserNotificationCenter.current()
    private let defaults = UserDefaults.standard
    private let endDateKey = "parkingMeterEndDate"
    private let preEndAlertDateKey = "parkingMeterPreEndAlertDate"
    
    var activePreEndAlertMinutes: Int? {
        guard hasActiveTimer, let endDate, let preEndAlertDate else { return nil }
        return Int((endDate.timeIntervalSince(preEndAlertDate) / 60).rounded())
    }
    
    init() {
        restoreState()
    }
    
    func requestNotificationPermission() {
        notificationCenter.requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error = error {
                print("Error al pedir permiso notificaciones: \(error.localizedDescription)")
            }
        }
    }
    
    func start(minutes: Int, preEndAlert: Int) {
        cancel()
        
        let now = Date()
        endDate = now.addingTimeInterval(TimeInterval(minutes * 60))
        preEndAlertDate = endDate?.addingTimeInterval(TimeInterval(-preEndAlert * 60))
        
        guard let endDate = endDate, let preEndAlertDate = preEndAlertDate else { return }
        
        remainingTime = endDate.timeIntervalSince(now)
        preEndAlertSent = false
        hasActiveTimer = true
        
        saveState(endDate: endDate, preEndAlertDate: preEndAlertDate)
        scheduleNotifications(endDate: endDate, preEndAlertDate: preEndAlertDate)
        startTimer()
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }
    
    private func saveState(endDate: Date, preEndAlertDate: Date) {
        defaults.set(endDate, forKey: endDateKey)
        defaults.set(preEndAlertDate, forKey: preEndAlertDateKey)
    }
    
    private func clearSavedState() {
        defaults.removeObject(forKey: endDateKey)
        defaults.removeObject(forKey: preEndAlertDateKey)
    }
    
    private func restoreState() {
        let now = Date()
        guard let savedEndDate = defaults.object(forKey: endDateKey) as? Date,
              let savedPreEndAlertDate = defaults.object(forKey: preEndAlertDateKey) as? Date,
              savedEndDate > now else {
            clearSavedState()
            return
        }
        
        endDate = savedEndDate
        preEndAlertDate = savedPreEndAlertDate
        remainingTime = savedEndDate.timeIntervalSince(now)
        preEndAlertSent = now >= savedPreEndAlertDate
        hasActiveTimer = true
        startTimer()
    }
    
    private func tick() {
        guard let endDate = endDate else { return }
        
        let now = Date()
        remainingTime = endDate.timeIntervalSince(now)
        
        if remainingTime <= 0 {
            timer?.invalidate()
            timer = nil
            hasActiveTimer = false
            clearSavedState()
            onFinalAlert?()
            return
        }
        
        if let preEndAlertDate = preEndAlertDate,
           !preEndAlertSent,
           now >= preEndAlertDate {
            preEndAlertSent = true
            onPreEndAlert?()
        }
    }
    
    func cancel() {
        timer?.invalidate()
        timer = nil
        hasActiveTimer = false
        remainingTime = 0
        preEndAlertSent = false
        endDate = nil
        preEndAlertDate = nil
        clearSavedState()
        
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["preEndAlert", "finalAlert"])
    }
    
    func timeString(from interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval))
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", minutes, secs)
    }
    
    private func scheduleNotifications(endDate: Date, preEndAlertDate: Date) {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["preEndAlert", "finalAlert"])
        
        // Pre-end alert notification
        if preEndAlertDate > Date() {
            let preEndContent = UNMutableNotificationContent()
            preEndContent.title = "⏰ Tiempo casi terminado"
            preEndContent.body = "Tu parquímetro termina pronto. ¡Ve a tu coche!"
            preEndContent.sound = .default
            
            let preEndTrigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: preEndAlertDate), repeats: false)
            
            let preEndRequest = UNNotificationRequest(identifier: "preEndAlert", content: preEndContent, trigger: preEndTrigger)
            
            notificationCenter.add(preEndRequest) { error in
                if let error = error {
                    print("Error al programar pre-end alert: \(error.localizedDescription)")
                }
            }
        }
        
        // Final alert notification
        if endDate > Date() {
            let finalContent = UNMutableNotificationContent()
            finalContent.title = "⏰ Tiempo terminado"
            finalContent.body = "El tiempo de tu parquímetro ha terminado. ¡Ve a tu coche!"
            finalContent.sound = .default
            
            let finalTrigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: endDate), repeats: false)
            
            let finalRequest = UNNotificationRequest(identifier: "finalAlert", content: finalContent, trigger: finalTrigger)
            
            notificationCenter.add(finalRequest) { error in
                if let error = error {
                    print("Error al programar final alert: \(error.localizedDescription)")
                }
            }
        }
    }
}
