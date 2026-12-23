import AppIntents
import Foundation

struct FindPhoneIntent: AppIntent {
    static var title: LocalizedStringResource = "寻机破静音响铃"
    static var description = IntentDescription("无视手机静音与专注模式，通过系统级 AlarmKit 立刻循环播放「我在这，快来找我」寻机语音。")

    // 允许在锁屏/息屏状态下由 Siri 免解锁直接执行
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    static var openAppWhenRun: Bool = false

    static var parameterSummary: some ParameterSummary {
        Summary("立刻触发破静音语音寻机")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            _ = try await FinderAlarmManager.shared.triggerFinderAlarm(delaySeconds: 1.5)
            return .result(dialog: "我在这，快来找我！")
        } catch {
            return .result(dialog: "还没打开闹钟权限，请先解锁打开吱一声完成授权。")
        }
    }
}

struct CancelFindPhoneIntent: AppIntent {
    static var title: LocalizedStringResource = "停止寻机响铃"
    static var description = IntentDescription("取消当前所有待触发或进行中的寻机警报。")
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await FinderAlarmManager.shared.cancelAllAlarms()
        return .result(dialog: "好的，已关闭寻机警报。")
    }
}

struct FinderShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: FindPhoneIntent(),
            phrases: [
                "\(.applicationName)你在哪",
                "用\(.applicationName)找手机",
                "\(.applicationName)快出来",
                "让\(.applicationName)响铃"
            ],
            shortTitle: "找手机",
            systemImageName: "bell.and.waves.left.and.right.fill"
        )
    }
}
