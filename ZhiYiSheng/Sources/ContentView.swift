import AlarmKit
import AppIntents
import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var manager = FinderAlarmManager.shared
    @State private var testDelaySeconds: Int = 5
    @State private var isScheduling = false
    @FocusState private var isTitleFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                statusSection
                quickTestSection
                soundSection
                siriSetupSection
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("吱一声")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        dismissKeyboard()
                    }
                }
            }
            .background(
                TapOutsideToDismissKeyboard {
                    dismissKeyboard()
                }
            )
            .onAppear {
                manager.refreshState()
            }
            .onDisappear {
                manager.stopPreview()
            }
        }
    }

    private func dismissKeyboard() {
        isTitleFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var statusSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: statusIconName)
                    .font(.title2)
                    .foregroundStyle(statusColor)

                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle)
                        .font(.headline)
                    Text(manager.lastStatusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            if manager.authorizationState != .authorized {
                Button {
                    Task {
                        await manager.requestAuthorization()
                    }
                } label: {
                    Label("授权系统破静音闹钟（AlarmKit）", systemImage: "bell.badge.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }

            if manager.activeAlarmCount > 0 {
                Button(role: .destructive) {
                    manager.cancelAllAlarms()
                } label: {
                    Label("关闭当前寻机警报（\(manager.activeAlarmCount)）", systemImage: "stop.circle.fill")
                }
            }
        } header: {
            Text("权限与状态")
        }
    }

    private var quickTestSection: some View {
        Section {
            Picker("测试延迟", selection: $testDelaySeconds) {
                Text("2 秒（立刻）").tag(2)
                Text("5 秒（推荐：点完立刻锁屏+静音）").tag(5)
                Text("10 秒").tag(10)
            }

            Button {
                manager.stopPreview()
                Task {
                    isScheduling = true
                    defer { isScheduling = false }
                    _ = try? await manager.triggerFinderAlarm(delaySeconds: TimeInterval(testDelaySeconds))
                }
            } label: {
                HStack {
                    Spacer()
                    if isScheduling {
                        ProgressView()
                    } else {
                        Label("\(testDelaySeconds) 秒后破静音测试人声响铃", systemImage: "waveform.path.ecg")
                            .font(.headline)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .disabled(isScheduling)
        } header: {
            Text("真机破静音实测")
        } footer: {
            Text("把手机调成静音并锁屏：触发后会自动点亮锁屏并循环播报「我在这，快来找我！」，点击锁屏上的停止图标即可关闭，关闭后继续保持静音与原始音量。")
        }
    }

    private var soundSection: some View {
        Section {
            Picker("回复语音包", selection: $manager.selectedSound) {
                ForEach(FinderSoundOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .onChange(of: manager.selectedSound) {
                if manager.isPreviewing {
                    manager.stopPreview()
                }
            }

            Text(manager.selectedSound.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            if manager.selectedSound.bundledResourceName != nil {
                Button {
                    manager.togglePreviewSelectedSound()
                } label: {
                    Label(
                        manager.isPreviewing ? "停止试听" : "循环试听当前语音",
                        systemImage: manager.isPreviewing ? "stop.circle.fill" : "speaker.wave.3.fill"
                    )
                }
            }

            TextField("锁屏弹窗提示语", text: $manager.alertTitle)
                .focused($isTitleFocused)
                .submitLabel(.done)
                .onSubmit {
                    dismissKeyboard()
                }
        } header: {
            Text("TTS 语音与响度设置")
        } footer: {
            Text("说明：AlarmKit 不修改手机静音键与媒体音量，通过内置 50% 响度人声文件控制舒适音量；点击锁屏关闭图标后恢复完全静音。")
        }
    }

    private var siriSetupSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                guideStep(
                    number: "1",
                    title: "开启息屏/扣屏监听",
                    detail: "打开 iPhone「设置 → 辅助功能 → Siri」，开启「始终听取“Siri”」。这样手机屏幕朝下掉进沙发缝也能听见。"
                )
                guideStep(
                    number: "2",
                    title: "直接用内置口令（零配置）",
                    detail: "对着黑屏静音的手机喊：「Siri，吱一声你在哪」或「Siri，用吱一声找手机」（首次喊会弹一次隐私框，点「允许」后不再弹窗）。"
                )
                guideStep(
                    number: "3",
                    title: "绑定专属极简口令「嘿 Siri，你在哪」",
                    detail: "打开系统「快捷指令」App → 点右上角 + → 搜索「吱一声」添加「寻机破静音响铃」→ 把这条快捷指令重命名为「你在哪」即可！以后直接喊「嘿 Siri，你在哪」就会立刻循环播报「我在这，快来找我！」。"
                )
            }
            .padding(.vertical, 4)

            SiriTipView(intent: FindPhoneIntent())
        } header: {
            Text("息屏语音唤醒配置")
        } footer: {
            Text("由苹果原生 Siri 芯片级低功耗唤醒 + iOS 26 AlarmKit 驱动：平时 0 额外耗电、顶部无麦克风橙点。")
        }
    }

    private func guideStep(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.orange, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var statusTitle: String {
        switch manager.authorizationState {
        case .authorized:
            return "已就绪 · 支持无视静音循环人声"
        case .denied:
            return "闹钟权限被拒绝"
        case .notDetermined:
            return "待授权系统闹钟权限"
        @unknown default:
            return "未知权限状态"
        }
    }

    private var statusIconName: String {
        switch manager.authorizationState {
        case .authorized:
            return "checkmark.shield.fill"
        case .denied:
            return "exclamationmark.triangle.fill"
        case .notDetermined:
            return "bell.badge.circle.fill"
        @unknown default:
            return "questionmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch manager.authorizationState {
        case .authorized:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }
}

private struct TapOutsideToDismissKeyboard: UIViewRepresentable {
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            if let window = view.window {
                context.coordinator.attach(to: window)
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onDismiss = onDismiss
        DispatchQueue.main.async {
            if let window = uiView.window {
                context.coordinator.attach(to: window)
            }
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onDismiss: () -> Void
        private weak var attachedWindow: UIWindow?
        private var tapRecognizer: UITapGestureRecognizer?

        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }

        func attach(to window: UIWindow) {
            guard attachedWindow !== window else { return }
            detach()
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            window.addGestureRecognizer(recognizer)
            attachedWindow = window
            tapRecognizer = recognizer
        }

        func detach() {
            if let window = attachedWindow, let recognizer = tapRecognizer {
                window.removeGestureRecognizer(recognizer)
            }
            attachedWindow = nil
            tapRecognizer = nil
        }

        @objc private func handleTap() {
            onDismiss()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var current = touch.view
            while let view = current {
                if view is UITextField || view is UITextView {
                    return false
                }
                current = view.superview
            }
            return true
        }
    }
}
