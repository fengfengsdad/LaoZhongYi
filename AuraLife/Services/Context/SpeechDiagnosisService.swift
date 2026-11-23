import AVFoundation
import Foundation
import Observation
@preconcurrency import Speech

/// 音频渲染线程与主线程之间的电平采样桥。
private final class SpeechMeterBridge: @unchecked Sendable {
    private let lock = NSLock()
    private var latestRMS: Double = 0
    private var pendingSamples: [Double] = []

    func push(_ rms: Double) {
        lock.lock()
        latestRMS = rms
        if pendingSamples.count < 120 {
            pendingSamples.append(rms)
        }
        lock.unlock()
    }

    func snapshotAndDrain() -> (level: Double, samples: [Double]) {
        lock.lock()
        let level = latestRMS
        let samples = pendingSamples
        pendingSamples.removeAll(keepingCapacity: true)
        lock.unlock()
        return (level, samples)
    }

    func reset() {
        lock.lock()
        latestRMS = 0
        pendingSamples.removeAll(keepingCapacity: true)
        lock.unlock()
    }
}

/// 防止音频线程在 `endAudio` 之后继续 `append`（Speech 在此场景会 EXC_BREAKPOINT）。
private final class SpeechRequestGate: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var isAccepting = false

    func arm(_ request: SFSpeechAudioBufferRecognitionRequest) {
        lock.lock()
        self.request = request
        isAccepting = true
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let active = isAccepting
        let request = self.request
        lock.unlock()
        guard active, let request else { return }
        request.append(buffer)
    }

    func disarmAndEnd() {
        lock.lock()
        isAccepting = false
        let request = self.request
        self.request = nil
        lock.unlock()
        request?.endAudio()
    }
}

@MainActor
@Observable
final class SpeechDiagnosisService {
    static let shared = SpeechDiagnosisService()

    enum PermissionPhase: Equatable {
        case unknown
        case requesting
        case ready
        case denied(String)
    }

    private(set) var isRecording: Bool = false
    private(set) var isPreparingSession: Bool = false
    private(set) var permissionPhase: PermissionPhase = .unknown
    private(set) var transcript: String = ""
    private(set) var normalizedLevel: Double = 0.0
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var acousticSummary: String?
    private(set) var errorMessage: String?
    private(set) var statusHint: String?

    private let meterBridge = SpeechMeterBridge()
    private let requestGate = SpeechRequestGate()

    private var audioEngine: AVAudioEngine?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?
    private var timerTask: Task<Void, Never>?
    private var rmsSamples: [Double] = []
    private var recordingStartDate: Date?
    private var sessionGeneration: UInt64 = 0
    private var earliestRestartAt: Date = .distantPast
    /// 串行化 start/stop，避免真机上重叠 tearDown 造成死锁感卡死。
    private var exclusiveTail: Task<Void, Never>?
    private var lastTranscriptPushAt: Date = .distantPast
    private var hasInstalledTap = false
    private var isTearingDown = false

    private init() {
        refreshPermissionPhaseFromSystem()
    }

    var actionButtonTitle: String {
        if isRecording { return "停止口述" }
        if isPreparingSession || permissionPhase == .requesting { return "准备中…" }
        switch permissionPhase {
        case .ready:
            return transcript.isEmpty ? "开始语音口述" : "重新语音口述"
        case .denied:
            return "前往设置开启权限"
        case .unknown, .requesting:
            return "先开启麦克风与语音权限"
        }
    }

    var actionSystemImage: String {
        if isRecording { return "stop.circle.fill" }
        if permissionPhase == .ready { return "mic.fill" }
        return "mic.badge.plus"
    }

    var isActionBusy: Bool {
        isPreparingSession || permissionPhase == .requesting
    }

    func toggleRecording(onTranscriptUpdate: @escaping @MainActor (String) -> Void) async {
        await runExclusive {
            if self.isRecording {
                await self.tearDownCapture(reason: .userStop)
                return
            }

            self.errorMessage = nil
            self.statusHint = nil

            if case .denied(let message) = self.permissionPhase {
                self.errorMessage = message
                return
            }

            self.refreshPermissionPhaseFromSystem()
            if self.permissionPhase != .ready {
                let granted = await self.preparePermissions()
                if granted {
                    self.statusHint = "权限已就绪，请再点一次「开始语音口述」。"
                }
                return
            }

            await self.beginCapture(onTranscriptUpdate: onTranscriptUpdate)
        }
    }

    @discardableResult
    func preparePermissions() async -> Bool {
        guard permissionPhase != .requesting else { return false }
        permissionPhase = .requesting
        errorMessage = nil
        statusHint = nil

        let speechGranted = await requestSpeechPermission()
        guard speechGranted else {
            let message = "未获得语音识别权限，请在系统设置中开启语音识别。"
            permissionPhase = .denied(message)
            errorMessage = message
            return false
        }

        let micGranted = await requestMicrophonePermission()
        guard micGranted else {
            let message = "未获得麦克风权限，请在系统设置中允许访问麦克风。"
            permissionPhase = .denied(message)
            errorMessage = message
            return false
        }

        permissionPhase = .ready
        return true
    }

    func startRecording(onTranscriptUpdate: @escaping @MainActor (String) -> Void) async {
        await runExclusive {
            guard !self.isRecording else { return }
            self.errorMessage = nil
            self.statusHint = nil
            self.refreshPermissionPhaseFromSystem()
            if self.permissionPhase != .ready {
                let granted = await self.preparePermissions()
                if granted {
                    self.statusHint = "权限已就绪，请再点一次「开始语音口述」。"
                }
                return
            }
            await self.beginCapture(onTranscriptUpdate: onTranscriptUpdate)
        }
    }

    func stopRecording() {
        Task { await stopRecordingAndWait() }
    }

    func stopRecordingAndWait() async {
        await runExclusive {
            await self.tearDownCapture(reason: .userStop)
        }
    }

    // MARK: - Exclusive pipeline

    private func runExclusive(_ work: @escaping @MainActor () async -> Void) async {
        let previous = exclusiveTail
        let current = Task { @MainActor in
            await previous?.value
            await work()
        }
        exclusiveTail = current
        await current.value
    }

    // MARK: - Capture

    private enum TearDownReason {
        case userStop
        case recognitionFinished
        case recognitionFailed
        case startupFailed
    }

    private func beginCapture(onTranscriptUpdate: @escaping @MainActor (String) -> Void) async {
        await tearDownCapture(reason: .userStop)
        await waitForAudioHardwareCooldown()

        errorMessage = nil
        statusHint = nil
        transcript = ""
        acousticSummary = nil
        rmsSamples.removeAll(keepingCapacity: true)
        meterBridge.reset()
        lastTranscriptPushAt = .distantPast
        isPreparingSession = true

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
              recognizer.isAvailable else {
            isPreparingSession = false
            errorMessage = "当前设备语音识别服务暂不可用，请稍后重试或直接打字输入。"
            return
        }

        sessionGeneration &+= 1
        let generation = sessionGeneration
        speechRecognizer = recognizer

        do {
            try await configureAndActivateSession()

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.taskHint = .dictation
            request.requiresOnDeviceRecognition = false
            requestGate.arm(request)

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal ?? false
                let nsError = error as NSError?
                let ignoreError = Self.shouldIgnoreRecognitionError(nsError)

                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard self.sessionGeneration == generation else { return }

                    if let text, !text.isEmpty {
                        self.publishTranscript(text, generation: generation, onTranscriptUpdate: onTranscriptUpdate, force: isFinal)
                    }

                    // 注意：不可再套一层 runExclusive，否则会与外层启停任务互相等待形成死锁。
                    if isFinal {
                        await self.tearDownCapture(reason: .recognitionFinished)
                        return
                    }

                    if let nsError, !ignoreError {
                        if self.transcript.isEmpty {
                            self.errorMessage = "语音识别中断：\(nsError.localizedDescription)"
                        }
                        await self.tearDownCapture(reason: .recognitionFailed)
                    }
                }
            }

            let engine = try makeAndStartEngine()
            guard sessionGeneration == generation else {
                stopEngine(engine)
                requestGate.disarmAndEnd()
                isPreparingSession = false
                return
            }

            audioEngine = engine
            isRecording = true
            isPreparingSession = false
            recordingStartDate = .now
            elapsedSeconds = 0
            normalizedLevel = 0
            startMeterTimer(generation: generation)
            AILog.info("Speech", "已启动中文语音口述识别")
        } catch {
            AILog.error("Speech", "语音采集启动失败: \(error.localizedDescription)")
            errorMessage = "语音采集启动失败：\(error.localizedDescription)"
            await tearDownCapture(reason: .startupFailed)
        }
    }

    private func publishTranscript(
        _ text: String,
        generation: UInt64,
        onTranscriptUpdate: @escaping @MainActor (String) -> Void,
        force: Bool
    ) {
        guard sessionGeneration == generation else { return }
        if text == transcript, !force { return }
        let now = Date()
        // 真机 partial result 极频繁；约 300ms 节流，避免整页 SwiftUI 重绘卡死。
        if !force, now.timeIntervalSince(lastTranscriptPushAt) < 0.3 {
            return
        }
        lastTranscriptPushAt = now
        transcript = text
        onTranscriptUpdate(text)
    }

    private func waitForAudioHardwareCooldown() async {
        let remaining = earliestRestartAt.timeIntervalSinceNow
        guard remaining > 0 else { return }
        try? await Task.sleep(for: .seconds(min(remaining, 0.6)))
    }

    private func startMeterTimer(generation: UInt64) {
        timerTask?.cancel()
        timerTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                guard self.sessionGeneration == generation, self.isRecording else { break }
                if let start = self.recordingStartDate {
                    let nextElapsed = Date().timeIntervalSince(start)
                    if abs(nextElapsed - self.elapsedSeconds) >= 0.25 {
                        self.elapsedSeconds = nextElapsed
                    }
                }
                let snapshot = self.meterBridge.snapshotAndDrain()
                if !snapshot.samples.isEmpty {
                    self.rmsSamples.append(contentsOf: snapshot.samples)
                    if self.rmsSamples.count > 400 {
                        self.rmsSamples.removeFirst(self.rmsSamples.count - 400)
                    }
                }
                let nextLevel = min(1.0, max(0.0, snapshot.level * 14.0))
                if abs(nextLevel - self.normalizedLevel) >= 0.05 {
                    self.normalizedLevel = nextLevel
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    private func tearDownCapture(reason: TearDownReason) async {
        let hasWork = isRecording || audioEngine != nil || recognitionTask != nil || isPreparingSession
        if reason == .userStop && !hasWork { return }
        guard !isTearingDown else { return }
        isTearingDown = true
        defer { isTearingDown = false }

        sessionGeneration &+= 1
        timerTask?.cancel()
        timerTask = nil

        // 1) 先关门，避免 endAudio 后仍 append
        requestGate.disarmAndEnd()

        // 2) 停引擎（主线程，与 Apple Speech 示例一致）
        if let engine = audioEngine {
            audioEngine = nil
            stopEngine(engine)
        }
        hasInstalledTap = false

        // 3) 取消识别
        let task = recognitionTask
        recognitionTask = nil
        task?.cancel()
        speechRecognizer = nil

        isRecording = false
        isPreparingSession = false
        normalizedLevel = 0
        meterBridge.reset()

        if reason != .startupFailed {
            evaluateAcousticSummary()
        }

        if reason == .startupFailed {
            await deactivateSessionAsync()
            earliestRestartAt = Date().addingTimeInterval(0.35)
        } else {
            // 正常停录保持 session 温热，减少真机反复 activate 阻塞
            earliestRestartAt = Date().addingTimeInterval(0.2)
        }
    }

    // MARK: - Session / Engine

    private func configureAndActivateSession() async throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .measurement,
            options: [.duckOthers, .allowBluetoothHFP, .defaultToSpeaker]
        )

        if #available(iOS 27.0, *) {
            try await activateSessionAsync(session)
        } else {
            try await activateSessionOffMain(session)
        }
    }

    @available(iOS 27.0, *)
    private func activateSessionAsync(_ session: AVAudioSession) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            session.activate(options: []) { activated, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if activated {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: NSError(
                        domain: "AuraLife.Speech",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "音频会话未能激活"]
                    ))
                }
            }
        }
    }

    private func activateSessionOffMain(_ session: AVAudioSession) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try session.setActive(true, options: .notifyOthersOnDeactivation)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func deactivateSessionAsync() async {
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 27.0, *) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.deactivate(options: .notifyOthersOnDeactivation) { _, _ in
                    continuation.resume()
                }
            }
        } else {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                DispatchQueue.global(qos: .utility).async {
                    try? session.setActive(false, options: .notifyOthersOnDeactivation)
                    continuation.resume()
                }
            }
        }
    }

    private func makeAndStartEngine() throws -> AVAudioEngine {
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw NSError(
                domain: "AuraLife.Speech",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "未检测到可用的音频输入通道"]
            )
        }

        let bridge = meterBridge
        let gate = requestGate
        inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            gate.append(buffer)
            bridge.push(Self.computeRMS(from: buffer))
        }
        hasInstalledTap = true
        engine.prepare()
        try engine.start()
        return engine
    }

    private func stopEngine(_ engine: AVAudioEngine) {
        if engine.isRunning {
            engine.stop()
        }
        if hasInstalledTap {
            engine.inputNode.removeTap(onBus: 0)
            hasInstalledTap = false
        }
        engine.reset()
    }

    // MARK: - Permissions / helpers

    private func evaluateAcousticSummary() {
        guard !rmsSamples.isEmpty else { return }
        let avg = rmsSamples.reduce(0, +) / Double(rmsSamples.count)
        let quietRatio = Double(rmsSamples.filter { $0 < 0.012 }.count) / Double(rmsSamples.count)
        let charCount = transcript.trimmingCharacters(in: .whitespacesAndNewlines).count

        if avg < 0.018 || quietRatio > 0.72 {
            acousticSummary = "闻诊声息参考：声音偏轻细/停顿较多（若非故意压低音量，可作为气虚偏弱辅助参考）"
        } else if charCount > 0 && elapsedSeconds > 3.0 && Double(charCount) / elapsedSeconds > 4.2 {
            acousticSummary = "闻诊声息参考：语速偏快、吐字连贯"
        } else {
            acousticSummary = "闻诊声息参考：语音音量平稳、气机尚充"
        }
    }

    private func refreshPermissionPhaseFromSystem() {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVAudioApplication.shared.recordPermission

        if speech == .denied || speech == .restricted || mic == .denied {
            permissionPhase = .denied("麦克风或语音识别权限未开启，请到系统设置中允许后重试。")
            return
        }
        if speech == .authorized && mic == .granted {
            permissionPhase = .ready
            return
        }
        if permissionPhase != .requesting {
            permissionPhase = .unknown
        }
    }

    private func requestSpeechPermission() async -> Bool {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized:
            return true
        case .denied, .restricted:
            return false
        default:
            break
        }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private func requestMicrophonePermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            break
        @unknown default:
            break
        }
        return await AVAudioApplication.requestRecordPermission()
    }

    private nonisolated static func shouldIgnoreRecognitionError(_ error: NSError?) -> Bool {
        guard let error else { return true }
        if error.domain == "kAFAssistantErrorDomain" {
            return [1110, 1101, 1107, 216].contains(error.code)
        }
        if error.domain == "com.apple.speech.recognition" || error.domain.lowercased().contains("speech") {
            return error.code == 1 || error.code == 203 || error.code == 209 || error.code == 216
        }
        if error.domain == NSURLErrorDomain {
            return error.code == NSURLErrorCancelled
        }
        return error.code == 1 || error.localizedDescription.lowercased().contains("cancel")
    }

    private nonisolated static func computeRMS(from buffer: AVAudioPCMBuffer) -> Double {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }
        let samples = channelData[0]
        var sum: Float = 0
        let step = max(1, frameCount / 128)
        var count = 0
        var index = 0
        while index < frameCount {
            let sample = samples[index]
            sum += sample * sample
            count += 1
            index += step
        }
        guard count > 0 else { return 0 }
        return sqrt(Double(sum) / Double(count))
    }
}
