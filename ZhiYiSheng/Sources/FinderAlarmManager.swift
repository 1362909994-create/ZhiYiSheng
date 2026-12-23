import ActivityKit
import AlarmKit
import AVFoundation
import Foundation
import SwiftUI

struct FinderAlarmMetadata: AlarmMetadata {}

enum FinderSoundOption: String, CaseIterable, Identifiable {
    case ttsImHere50
    case ttsImHere100
    case customPing
    case systemDefault

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ttsImHere50:
            return "人声：我在这，快来找我（50% 音量 · 默认）"
        case .ttsImHere100:
            return "人声：我在这，快来找我（100% 洪亮版）"
        case .customPing:
            return "高穿透三连寻机警报音"
        case .systemDefault:
            return "系统默认闹钟音"
        }
    }

    var subtitle: String {
        switch self {
        case .ttsImHere50:
            return "Gemini 3.8 TTS 循环人声，固定半幅舒适响度，关闭后保持静音与原音量"
        case .ttsImHere100:
            return "Gemini 3.8 TTS 循环人声满幅增强版，适合掉进沙发缝或被窝时使用"
        case .customPing:
            return "内置高频三连雷达提示音，强穿透力"
        case .systemDefault:
            return "直接调用 iOS 原生闹钟铃声"
        }
    }

    var bundledResourceName: String? {
        switch self {
        case .ttsImHere50:
            return "im_here_50"
        case .ttsImHere100:
            return "im_here_100"
        case .customPing:
            return "finder_ping"
        case .systemDefault:
            return nil
        }
    }

    var alarmSound: AlertConfiguration.AlertSound {
        switch self {
        case .ttsImHere50:
            return .named("im_here_50.wav")
        case .ttsImHere100:
            return .named("im_here_100.wav")
        case .customPing:
            return .named("finder_ping.wav")
        case .systemDefault:
            return .default
        }
    }
}

enum FinderPreferences {
    private static let soundKey = "finder.selectedSound.v2"
    private static let alertTitleKey = "finder.alertTitle.v2"

    static var selectedSound: FinderSoundOption {
        get {
            guard let raw = UserDefaults.standard.string(forKey: soundKey),
                  let option = FinderSoundOption(rawValue: raw) else {
                return .ttsImHere50
            }
            return option
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: soundKey)
        }
    }

    static var alertTitle: String {
        get {
            let value = UserDefaults.standard.string(forKey: alertTitleKey) ?? "我在这，快来找我！"
            return value.isEmpty ? "我在这，快来找我！" : value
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
    @Published var lastStatusMessage: String = "已默认开启「我在这，快来找我（50% 音量）」"
    @Published var isPreviewing: Bool = false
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
                lastStatusMessage = "已获得系统闹钟权限，可以无视静音循环播报人声。"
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
    func triggerFinderAlarm(delaySeconds: TimeInterval = 1.5) async throws -> UUID {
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
                text: LocalizedStringResource(stringLiteral: "找到了 · 关闭"),
                textColor: .white,
                systemImageName: "stop.circle.fill"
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
        lastStatusMessage = "已设定 \(Int(effectiveDelay.rounded())) 秒后破静音循环播放（\(soundOption.title)）。"
        return alarmID
    }

    func cancelAllAlarms() {
        cancelAllAlarmsQuietly()
        refreshState()
        lastStatusMessage = "已关闭寻机警报，手机继续保持原静音状态与音量。"
    }

    func togglePreviewSelectedSound() {
        if isPreviewing {
            stopPreview()
            return
        }

        guard let resourceName = selectedSound.bundledResourceName else {
            lastStatusMessage = "「系统默认闹钟音」请直接点击上方测试响铃体验。"
            return
        }

        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "wav") else {
            lastStatusMessage = "未找到内置音频 \(resourceName).wav"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            previewPlayer?.stop()
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.play()
            previewPlayer = player
            isPreviewing = true
            lastStatusMessage = "正在循环试听：\(selectedSound.title)（再次点击可停止）。"
        } catch {
            isPreviewing = false
            lastStatusMessage = "试听失败：\(error.localizedDescription)"
        }
    }

    func stopPreview() {
        previewPlayer?.stop()
        previewPlayer = nil
        isPreviewing = false
        lastStatusMessage = "已停止试听。"
    }

    private func cancelAllAlarmsQuietly() {
        let manager = AlarmManager.shared
        guard let existingAlarms = try? manager.alarms else { return }
        for alarm in existingAlarms {
            try? manager.cancel(id: alarm.id)
        }
    }
}
