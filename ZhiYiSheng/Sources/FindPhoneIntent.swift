import AppIntents
import Foundation

struct FindPhoneIntent: AppIntent {
    static var title: LocalizedStringResource = "寻机破静音响铃"
    static var description = IntentDescription("无视手机静音与专注模式，通过系统级 AlarmKit 立刻发出高音量寻机警报。")

    // 允许在锁屏/息屏状态下由 Siri 免解锁直接执行
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            _ = try await FinderAlarmManager.shared.triggerFinderAlarm(delaySeconds: 2.0)
            return .result(dialog: "我在这儿呢，马上响铃！")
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
        return .result(dialog: "好的，已取消寻机警报。")
    }
}

struct FinderShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: FindPhoneIntent(),
            phrases: [
                "用 \(.applicationName) 找手机",
                "\(.applicationName) 快出来",
                "\(.applicationName) 你在哪",
                "喊 \(.applicationName) 响铃"
            ],
            shortTitle: "找手机",
            systemImageName: "bell.and.waves.left.and.right.fill"
        )

        AppShortcut(
            intent: CancelFindPhoneIntent(),
            phrases: [
                "用 \(.applicationName) 停止响铃",
                "关闭 \(.applicationName) 警报"
            ],
            shortTitle: "停止响铃",
            systemImageName: "bell.slash.fill"
        )
    }
}
