import ActivityKit
import AlarmKit
import AVFoundation
import Foundation
import SwiftUI

struct FinderAlarmMetadata: AlarmMetadata {}

enum FinderSoundOption: String, CaseIterable, Identifiable {
    case systemDefault
    case customPing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .systemDefault:
            return "系统闹钟铃声（最稳）"
        case .customPing:
            return "内置高穿透寻机音"
        }
    }

    var subtitle: String {
        switch self {
        case .systemDefault:
            return "直接调用 iOS 原生闹钟音，破静音最可靠"
        case .customPing:
            return "打包在 App 内的三连高频雷达提示音"
        }
    }

    var alarmSound: AlertConfiguration.AlertSound {
        switch self {
        case .systemDefault:
            return .default
        case .customPing:
            return .named("finder_ping.wav")
        }
    }
}

enum FinderPreferences {
    private static let soundKey = "finder.selectedSound"
    private static let alertTitleKey = "finder.alertTitle"

    static var selectedSound: FinderSoundOption {
        get {
            guard let raw = UserDefaults.standard.string(forKey: soundKey),
                  let option = FinderSoundOption(rawValue: raw) else {
                return .systemDefault
            }
            return option
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: soundKey)
        }
    }

    static var alertTitle: String {
        get {
            let value = UserDefaults.standard.string(forKey: alertTitleKey) ?? "我在这儿呢！"
            return value.isEmpty ? "我在这儿呢！" : value
        }
        set {
            UserDefaults.standard.set(newValue, forKey: alertTitleKey)
        }
    }
}

enum FinderAlarmError: LocalizedError {
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "未获得系统闹钟（AlarmKit）权限，请先打开 App 授权，或前往系统设置开启。"
        }
    }
}

@MainActor
final class FinderAlarmManager: ObservableObject {
    static let shared = FinderAlarmManager()

    @Published var authorizationState: AlarmManager.AuthorizationState = .notDetermined
    @Published var activeAlarmCount: Int = 0
    @Published var lastStatusMessage: String = "尚未触发寻机警报"
    @Published var selectedSound: FinderSoundOption = FinderPreferences.selectedSound {
        didSet {
            FinderPreferences.selectedSound = selectedSound
        }
    }
    @Published var alertTitle: String = FinderPreferences.alertTitle {
        didSet {
            FinderPreferences.alertTitle = alertTitle
        }
    }

    private var previewPlayer: AVAudioPlayer?

    private init() {
        refreshState()
    }

    func refreshState() {
        let manager = AlarmManager.shared
        authorizationState = manager.authorizationState
        activeAlarmCount = (try? manager.alarms.count) ?? 0
    }

    func requestAuthorization() async {
        do {
            let state = try await AlarmManager.shared.requestAuthorization()
            authorizationState = state
            switch state {
            case .authorized:
                lastStatusMessage = "已获得系统闹钟权限，可以无视静音响铃。"
            case .denied:
                lastStatusMessage = "权限被拒绝，请前往系统设置 -> 吱一声 中重新允许。"
            case .notDetermined:
                lastStatusMessage = "尚未完成权限确认。"
            @unknown default:
                lastStatusMessage = "权限状态已更新。"
            }
        } catch {
            lastStatusMessage = "请求权限失败：\(error.localizedDescription)"
        }
    }

    @discardableResult
    func triggerFinderAlarm(delaySeconds: TimeInterval = 2.0) async throws -> UUID {
        let manager = AlarmManager.shared

        if manager.authorizationState == .notDetermined {
            _ = try await manager.requestAuthorization()
        }

        authorizationState = manager.authorizationState
        guard manager.authorizationState == .authorized else {
            lastStatusMessage = FinderAlarmError.permissionDenied.localizedDescription
            throw FinderAlarmError.permissionDenied
        }

        // 清理之前遗留的寻机警报，避免重复叠响
        cancelAllAlarmsQuietly()

        let effectiveDelay = max(1.5, delaySeconds)
        let fireDate = Date().addingTimeInterval(effectiveDelay)

        let titleText = FinderPreferences.alertTitle
        let soundOption = FinderPreferences.selectedSound

        let alertPresentation = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: titleText),
            stopButton: AlarmButton(
                text: LocalizedStringResource(stringLiteral: "找到了"),
                textColor: .white,
                systemImageName: "checkmark.circle.fill"
            )
        )

        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alertPresentation),
            metadata: FinderAlarmMetadata(),
            tintColor: .orange
        )

        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(fireDate),
            attributes: attributes,
            sound: soundOption.alarmSound
        )

        let alarmID = UUID()
        _ = try await manager.schedule(id: alarmID, configuration: configuration)
        refreshState()
        lastStatusMessage = "已设定 \(Int(effectiveDelay.rounded())) 秒后破静音响铃（\(soundOption.title)）。"
        return alarmID
    }

    func cancelAllAlarms() {
        cancelAllAlarmsQuietly()
        refreshState()
        lastStatusMessage = "已取消所有待响的寻机警报。"
    }

    func previewCustomSound() {
        guard let url = Bundle.main.url(forResource: "finder_ping", withExtension: "wav") else {
            lastStatusMessage = "未找到内置音频 finder_ping.wav"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            previewPlayer?.stop()
            previewPlayer = try AVAudioPlayer(contentsOf: url)
            previewPlayer?.play()
            lastStatusMessage = "正在试听内置寻机音（已无视静音拨片）。"
        } catch {
            lastStatusMessage = "试听失败：\(error.localizedDescription)"
        }
    }

    private func cancelAllAlarmsQuietly() {
        let manager = AlarmManager.shared
        guard let existingAlarms = try? manager.alarms else { return }
        for alarm in existingAlarms {
            try? manager.cancel(id: alarm.id)
        }
    }
}
