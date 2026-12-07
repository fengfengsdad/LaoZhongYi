import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct TodayTimelineView: View {
    var isHoldingForLaunchSplash: Bool = false
    var onNavigateToCareTab: (() -> Void)? = nil

    @AppStorage("auralife.feature.phaseFollowUpEnabled") private var isPhaseFollowUpEnabled: Bool = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @Query private var profiles: [UserConstitutionProfile]
    @Query(sort: \RegimenPhase.startDate, order: .reverse) private var phases: [RegimenPhase]
    @Query(sort: \DailyContextSnapshot.date, order: .forward) private var snapshots: [DailyContextSnapshot]

    @State private var selectedDayIndex: Int = 0
    @State private var checkInText: String = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var attachedImage: UIImage?
    @State private var photoIntent: PhotoCheckInIntent = .auto
    @State private var recognizedPhotoText: String?

    @State private var currentMicroActionID: String?
    @State private var completedMicroActionIDs: Set<String> = []
    private enum HomeExpandedPanel: Equatable {
        case attribution
        case microAction
    }

    @State private var motionActivity: MotionActivityContextSnapshot = .unavailable
    @State private var auraFieldState = AuraFieldState()
    @State private var stageHeaderRevealed: Bool = false
    @State private var stageCardsRevealed: Bool = false
    @State private var hasSettledInitialData: Bool = false
    @State private var expandedPanel: HomeExpandedPanel? = nil

    @State private var isProcessingCheckIn: Bool = false
    @State private var isGeneratingMultiDay: Bool = false
    @State private var streamingStatus: String?
    @State private var swappingCardIDs: Set<UUID> = []
    @State private var hasSyncedInitialEnvironment: Bool = false
    @State private var morningShiftNotice: String?

    @State private var isShowingQuickBalance: Bool = false
    @State private var pendingBalanceGuide: BalanceGuideResult?
    @State private var pendingProposal: AdjustmentProposal?
    @State private var pendingTriageSession: SymptomTriageSession?
    @State private var pendingRedFlag: RedFlagAssessment?
    @State private var isSubmittingTriage: Bool = false
    @State private var isShowingDayOverview: Bool = false
    @State private var isShowingTongueCamera: Bool = false
    @State private var isShowingAILogs: Bool = false
    @State private var isShowingWeatherContext: Bool = false
    @State private var isShowingPhaseFollowUp: Bool = false
    @State private var errorAlertMessage: String?
    @State private var toastMessage: String?

    private var activeProfile: UserConstitutionProfile? {
        profiles.first
    }

    private var activeRegimenPhase: RegimenPhase? {
        phases.first(where: { $0.status == .active }) ?? phases.first
    }

    private var orderedSnapshots: [DailyContextSnapshot] {
        let startOfToday = Calendar.current.startOfDay(for: .now)
        let upcoming = snapshots.filter { Calendar.current.startOfDay(for: $0.date) >= startOfToday }
        return upcoming.isEmpty ? snapshots : upcoming
    }

    private var activeSnapshot: DailyContextSnapshot? {
        let list = orderedSnapshots
        guard !list.isEmpty else { return nil }
        let safeIndex = min(max(0, selectedDayIndex), list.count - 1)
        return list[safeIndex]
    }

    private var todaySnapshot: DailyContextSnapshot? {
        orderedSnapshots.first
    }

    var body: some View {
        ZStack(alignment: .top) {
            AuraFieldPalette.daylightBackground.ignoresSafeArea()

            if let snapshot = todaySnapshot {
                let vibe = AuraBalanceEngine.computeVibeSnapshot(
                    profile: activeProfile,
                    snapshot: snapshot,
                    allSnapshots: snapshots,
                    motion: motionActivity
                )
                let microAction = resolvedMicroAction(for: vibe, snapshot: snapshot)

                // 固定的全屏晴空漫散气韵场：无边界柔光气核 + 宽幅流动柔雾（不随内容滚动）
                AuraDiffusedMistView(
                    thermal: vibe.thermal,
                    clarity: vibe.clarity,
                    vitality: vibe.vitality,
                    state: auraFieldState
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        minimalTopHeader(snapshot: snapshot, vibe: vibe)
                            .opacity(stageHeaderRevealed ? 1 : 0)
                            .offset(y: stageHeaderRevealed ? 0 : 6)

                        AuraOrbStageView(
                            vibe: vibe,
                            fieldState: auraFieldState,
                            contentVisible: stageHeaderRevealed,
                            isExpanded: Binding(
                                get: { expandedPanel == .attribution },
                                set: { isOpen in
                                    if isOpen {
                                        expandedPanel = .attribution
                                    } else if expandedPanel == .attribution {
                                        expandedPanel = nil
                                    }
                                }
                            )
                        )

                        Group {
                            if let notice = morningShiftNotice {
                                morningShiftBanner(notice)
                            }

                            if isPhaseFollowUpEnabled,
                               let currentPhase = snapshot.regimenPhase ?? activeRegimenPhase,
                               currentPhase.shouldSuggestFollowUp(on: snapshot.date) {
                                PhaseFollowUpBannerCard(
                                    phase: currentPhase,
                                    referenceDate: snapshot.date,
                                    onStartFollowUp: {
                                        isShowingPhaseFollowUp = true
                                    },
                                    onDismissToday: {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            currentPhase.lastFollowUpDate = .now
                                            try? modelContext.save()
                                        }
                                        showToast("今日先按当前节奏继续")
                                    }
                                )
                            }

                            NowFocusCardView(
                                action: microAction,
                                auraTint: AuraFieldPalette.daylightAccentColor(thermal: vibe.thermal),
                                isDone: completedMicroActionIDs.contains(microAction.id),
                                isExpanded: Binding(
                                    get: { expandedPanel == .microAction },
                                    set: { isOpen in
                                        if isOpen {
                                            expandedPanel = .microAction
                                        } else if expandedPanel == .microAction {
                                            expandedPanel = nil
                                        }
                                    }
                                ),
                                onMarkDone: {
                                    handleMicroActionDone(microAction, in: snapshot)
                                },
                                onSwap: {
                                    let next = AuraBalanceEngine.pickMicroBalanceAction(
                                        for: vibe,
                                        profile: activeProfile,
                                        snapshot: snapshot,
                                        excludingID: microAction.id
                                    )
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                        currentMicroActionID = next.id
                                    }
                                }
                            )
                        }
                        .opacity(stageCardsRevealed ? 1 : 0)
                        .offset(y: stageCardsRevealed ? 0 : 12)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 88)
                }
                .blur(radius: isShowingQuickBalance ? 5 : 0)
                .animation(.easeOut(duration: 0.28), value: isShowingQuickBalance)
                .overlay(alignment: .bottomTrailing) {
                    floatingBalanceOrb
                        .opacity(stageCardsRevealed && !isShowingQuickBalance ? 1 : 0)
                        .scaleEffect(isShowingQuickBalance ? 0.65 : (stageCardsRevealed ? 1.0 : 0.88))
                        .allowsHitTesting(!isShowingQuickBalance)
                }
            } else {
                ProgressView("正在唤醒今日气韵…")
                    .tint(AuraTheme.primaryText.opacity(0.65))
            }

            if isShowingQuickBalance {
                ZStack(alignment: .bottom) {
                    Color(red: 0.96, green: 0.95, blue: 0.92)
                        .opacity(0.28)
                        .ignoresSafeArea(.container)
                        .onTapGesture {
                            dismissQuickBalancePopup()
                        }
                        .transition(.opacity)

                    QuickBalanceSheet(
                        inputText: $checkInText,
                        selectedPhotoItem: $selectedPhotoItem,
                        photoIntent: $photoIntent,
                        attachedImage: attachedImage,
                        recognizedPhotoText: recognizedPhotoText,
                        onDismiss: {
                            dismissQuickBalancePopup()
                        },
                        onOpenTongueCamera: {
                            dismissQuickBalancePopup()
                            Task {
                                try? await Task.sleep(for: .milliseconds(240))
                                await MainActor.run { isShowingTongueCamera = true }
                            }
                        },
                        onClearAttachment: {
                            attachedImage = nil
                            selectedPhotoItem = nil
                            recognizedPhotoText = nil
                            photoIntent = .auto
                        },
                        onSubmit: { submittedText in
                            checkInText = submittedText
                            dismissQuickBalancePopup()
                            Task {
                                await submitCheckIn(overrideInput: submittedText)
                            }
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .transition(
                        .scale(scale: 0.22, anchor: .bottomTrailing)
                        .combined(with: .opacity)
                    )
                }
                .zIndex(20)
            }

            if let toastMessage {
                Text(toastMessage)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AuraTheme.primaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task {
            let shouldFetchWeather = !hasSyncedInitialEnvironment
            hasSyncedInitialEnvironment = true
            let startedAt = ContinuousClock.now

            let syncTask = Task { @MainActor in
                await performDailyRolloverAndSync(fetchWeather: shouldFetchWeather)
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await syncTask.value }
                group.addTask { try? await Task.sleep(for: .milliseconds(1000)) }
                await group.next()
                group.cancelAll()
            }

            let elapsed = startedAt.duration(to: .now)
            let minBreathingBeat = Duration.milliseconds(isHoldingForLaunchSplash ? 0 : 280)
            if elapsed < minBreathingBeat {
                try? await Task.sleep(for: minBreathingBeat - elapsed)
            }

            hasSettledInitialData = true
            await revealHomeIfReady()
        }
        .onChange(of: isHoldingForLaunchSplash) { _, isHolding in
            guard !isHolding else { return }
            Task {
                await revealHomeIfReady()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task {
                await performDailyRolloverAndSync(fetchWeather: true)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .auraLifeCompleteCardFromNotification)) { notification in
            guard let cardID = notification.userInfo?["cardID"] as? UUID else { return }
            markCardCompletedFromNotification(cardID)
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await handleAttachedPhotoSelection(newItem)
            }
        }
        .sheet(item: $pendingBalanceGuide) { guide in
            BalanceGuideSheet(
                guide: guide,
                onCommitIndulge: {
                    if let snapshot = todaySnapshot {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                            AuraBalanceEngine.applyBalanceChoice(
                                guide: guide,
                                chooseAlternative: false,
                                snapshot: snapshot,
                                profile: activeProfile,
                                in: modelContext
                            )
                            currentMicroActionID = nil
                        }
                        checkInText = ""
                        showToast("已记下，气韵会在未来 24 小时帮你找回平衡")
                        Task {
                            _ = await syncGentleNotifications()
                        }
                    }
                },
                onChooseAlternative: {
                    if let snapshot = todaySnapshot {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                            AuraBalanceEngine.applyBalanceChoice(
                                guide: guide,
                                chooseAlternative: true,
                                snapshot: snapshot,
                                profile: activeProfile,
                                in: modelContext
                            )
                            currentMicroActionID = nil
                        }
                        checkInText = ""
                        showToast("已为你换成低负担解馋方案")
                        Task {
                            _ = await syncGentleNotifications()
                        }
                    }
                }
            )
        }
        .sheet(item: $pendingRedFlag) { assessment in
            RedFlagWarningSheet(
                assessment: assessment,
                onPauseAndLog: {
                    let log = ChatAdjustmentLog(
                        userInput: assessment.userInput,
                        aiSummary: "[安全红线熔断] \(assessment.category.rawValue)：\(assessment.suggestedDepartment)",
                        affectedCardTitles: [],
                        wasApplied: true
                    )
                    modelContext.insert(log)
                    try? modelContext.save()
                    checkInText = ""
                    showToast("已触发安全熔断并暂缓推荐，请优先线下就医")
                },
                onOverrideFalsePositive: {
                    Task {
                        await submitCheckIn(overrideInput: assessment.userInput, bypassRedFlag: true)
                    }
                }
            )
        }
        .sheet(item: $pendingTriageSession) { session in
            SymptomTriageSheet(
                session: session,
                isSubmitting: isSubmittingTriage,
                onSubmitAnswers: { answers, extraNote in
                    Task {
                        await submitTriageClarification(
                            originalInput: session.userInput,
                            answers: answers,
                            extraNote: extraNote
                        )
                    }
                },
                onCancel: {
                    pendingTriageSession = nil
                }
            )
        }
        .sheet(item: $pendingProposal) { proposal in
            AdjustmentDiffSheet(
                proposal: proposal,
                onApply: {
                    applyProposal(proposal)
                },
                onCancel: {
                    let log = ChatAdjustmentLog(
                        userInput: proposal.userInput,
                        aiSummary: proposal.summary,
                        affectedCardTitles: proposal.diffs.map(\.updatedTitle),
                        wasApplied: false
                    )
                    modelContext.insert(log)
                    try? modelContext.save()
                    pendingProposal = nil
                }
            )
        }
        .sheet(isPresented: $isShowingDayOverview) {
            DayOverviewSheet(
                snapshots: orderedSnapshots,
                selectedDayIndex: $selectedDayIndex,
                isGeneratingMultiDay: isGeneratingMultiDay,
                swappingCardIDs: swappingCardIDs,
                onToggleComplete: { card in
                    card.isCompleted.toggle()
                    try? modelContext.save()
                    Task {
                        _ = await syncGentleNotifications()
                    }
                },
                onSwapCard: { card, snapshot in
                    Task {
                        await swapSingleCard(card, in: snapshot)
                    }
                },
                onGenerateMultiDay: { baseSnapshot in
                    Task {
                        await generateMultiDayPlan(baseSnapshot: baseSnapshot)
                    }
                }
            )
        }
        .sheet(isPresented: $isShowingTongueCamera) {
            TongueCaptureSheet(mode: .tongue) { image, quality in
                attachedImage = image
                photoIntent = .tongue
                recognizedPhotoText = nil
                showToast(quality.isWarning ? "已附舌象照（建议光线更亮些）" : "已附自然光舌象照，正在评估")
                Task {
                    await submitCheckIn(overrideInput: "请结合刚拍的自然光舌象评估当下状态")
                }
            }
        }
        .sheet(isPresented: $isShowingAILogs) {
            AILogSheet()
        }
        .sheet(isPresented: $isShowingWeatherContext) {
            if let snapshot = activeSnapshot {
                ContextEnvironmentSheet(
                    snapshot: snapshot,
                    profile: activeProfile,
                    onRefreshWeather: {
                        await refreshWeatherAndAdaptQuietly(for: snapshot)
                    }
                )
            }
        }
        .sheet(isPresented: $isShowingPhaseFollowUp) {
            if let snapshot = todaySnapshot,
               let currentPhase = snapshot.regimenPhase ?? activeRegimenPhase {
                PhaseFollowUpSheet(
                    currentPhase: currentPhase,
                    snapshot: snapshot,
                    profile: activeProfile,
                    onApplyTransition: { outcome, note, response, source in
                        applyPhaseTransition(
                            currentPhase: currentPhase,
                            snapshot: snapshot,
                            outcome: outcome,
                            userNote: note,
                            response: response,
                            source: source
                        )
                    }
                )
            }
        }
        .alert("AI 请求未成功", isPresented: Binding(
            get: { errorAlertMessage != nil },
            set: { if !$0 { errorAlertMessage = nil } }
        )) {
            Button("查看诊断日志") {
                isShowingAILogs = true
            }
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorAlertMessage ?? "")
        }
        // 首页采用明亮中立的晴空昼光基调（docs/01-aura-orb.md §3.1）
        .environment(\.colorScheme, .light)
        .toolbarColorScheme(.light, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(AuraFieldPalette.daylightBackground.opacity(0.88), for: .tabBar)
    }

    // MARK: - Minimal Top Header, Micro-Action & Bottom Balance Entry

    private func minimalTopHeader(snapshot: DailyContextSnapshot, vibe: AuraVibeSnapshot) -> some View {
        HStack(spacing: 10) {
            Button {
                isShowingWeatherContext = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: weatherSymbol(for: snapshot.weatherCondition))
                        .font(.system(size: 12, weight: .medium))
                    Text(vibe.ambientHint)
                        .font(.system(size: 12, weight: .regular))
                }
                .foregroundStyle(AuraTheme.primaryText.opacity(0.58))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                HapticFeedback.impact(.light)
                isShowingDayOverview = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "book.pages")
                        .font(.system(size: 12, weight: .regular))
                    Text("饮食参考")
                        .font(.system(size: 12, weight: .regular))
                }
                .foregroundStyle(AuraTheme.primaryText.opacity(0.65))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("查看全天饮食与起居参考")
        }
    }

    private var floatingBalanceOrb: some View {
        HStack(spacing: 10) {
            if isProcessingCheckIn, let streamingStatus {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(AuraTheme.primaryText.opacity(0.75))
                    Text(streamingStatus)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(Color.white.opacity(0.58)))
                        .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 4)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .trailing)))
            }

            Button {
                HapticFeedback.impact(.light)
                auraFieldState.registerTap()
                withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                    isShowingQuickBalance = true
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(Circle().fill(Color.white.opacity(0.56)))
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.75), Color.white.opacity(0.10)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.8
                                )
                        )
                        .shadow(color: Color.black.opacity(0.07), radius: 16, x: 0, y: 6)

                    Image(systemName: "sparkle")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                }
                .frame(width: 52, height: 52)
            }
            .buttonStyle(CloudOrbButtonStyle())
            .disabled(isProcessingCheckIn || isGeneratingMultiDay)
            .accessibilityLabel("记一下此刻状态或想吃的东西")
        }
        .padding(.trailing, 20)
        .padding(.bottom, 16)
    }

    private func revealHomeIfReady() async {
        guard hasSettledInitialData, !isHoldingForLaunchSplash, !stageHeaderRevealed else { return }
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.62)) {
            stageHeaderRevealed = true
        }
        try? await Task.sleep(for: .milliseconds(160))
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.62)) {
            stageCardsRevealed = true
        }
    }

    private func dismissQuickBalancePopup() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            isShowingQuickBalance = false
        }
    }

    private func resolvedMicroAction(for vibe: AuraVibeSnapshot, snapshot: DailyContextSnapshot) -> MicroBalanceAction {
        let defaultAction = AuraBalanceEngine.pickMicroBalanceAction(
            for: vibe,
            profile: activeProfile,
            snapshot: snapshot
        )
        guard let currentID = currentMicroActionID else {
            return defaultAction
        }
        var probe = defaultAction
        if probe.id == currentID { return probe }
        for _ in 0..<4 {
            probe = AuraBalanceEngine.pickMicroBalanceAction(
                for: vibe,
                profile: activeProfile,
                snapshot: snapshot,
                excludingID: probe.id
            )
            if probe.id == currentID { return probe }
        }
        return defaultAction
    }

    private func handleMicroActionDone(_ action: MicroBalanceAction, in snapshot: DailyContextSnapshot) {
        if completedMicroActionIDs.contains(action.id) {
            completedMicroActionIDs.remove(action.id)
        } else {
            completedMicroActionIDs.insert(action.id)
            snapshot.appendVibeEvent(action.rebalanceEvent)
            try? modelContext.save()
            showToast("已找回一点，气韵正在温和回稳")
        }
    }

    private func weatherSymbol(for cond: String) -> String {
        if cond.contains("雨") { return "cloud.rain.fill" }
        if cond.contains("风") { return "wind" }
        if cond.contains("雪") { return "cloud.snow.fill" }
        if cond.contains("阴") || cond.contains("多云") { return "cloud.sun.fill" }
        return "sun.max.fill"
    }

    // MARK: - Daily Rollover & Ecological Context

    private func performDailyRolloverAndSync(fetchWeather: Bool) async {
        MockDataSeeder.seedIfNeeded(in: modelContext)

        let currentProfiles = (try? modelContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? profiles
        let currentPhases = (try? modelContext.fetch(FetchDescriptor<RegimenPhase>(sortBy: [SortDescriptor(\.startDate, order: .reverse)]))) ?? phases
        let currentSnapshots = (try? modelContext.fetch(FetchDescriptor<DailyContextSnapshot>(sortBy: [SortDescriptor(\.date)]))) ?? snapshots

        let currentProfile = currentProfiles.first
        let currentPhase = currentPhases.first(where: { $0.status == .active }) ?? currentPhases.first

        let rollover = RegimenCoordinator.ensureTodaySnapshot(
            in: modelContext,
            profile: currentProfile,
            activePhase: currentPhase,
            existingSnapshots: currentSnapshots
        )

        if rollover.wasCreatedForNewDay {
            selectedDayIndex = 0
            currentMicroActionID = nil
            completedMicroActionIDs.removeAll()
        }

        let needsFreshWeather = fetchWeather && (
            rollover.todaySnapshot.weatherSource == "默认" ||
            abs(rollover.todaySnapshot.date.timeIntervalSinceNow) >= 60
        )

        if needsFreshWeather {
            async let weatherTask: String? = refreshWeatherContext()
            async let motionTask = MotionActivityContextService.shared.refreshActivitySnapshot()
            _ = await weatherTask
            motionActivity = await motionTask
        } else {
            motionActivity = await MotionActivityContextService.shared.refreshActivitySnapshot()
        }

        if rollover.wasCreatedForNewDay {
            if let shiftNotice = RegimenCoordinator.evaluateMorningWeatherShift(
                todaySnapshot: rollover.todaySnapshot,
                previousTempC: rollover.previousTempC,
                previousCondition: rollover.previousCondition,
                profile: currentProfile,
                in: modelContext
            ) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    morningShiftNotice = shiftNotice
                }
            } else {
                showToast("已为你更新今日气韵")
            }
        }

        _ = await syncGentleNotifications()
    }

    private func morningShiftBanner(_ notice: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sun.haze")
                .font(.system(size: 14, weight: .light))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.58))
                .padding(.top, 2)

            Text(notice)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    morningShiftNotice = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭晨间天气提示")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .auraEditorialNote(cornerRadius: 18)
    }

    private func refreshWeatherContext() async -> String? {
        guard let weather = await WeatherContextService.shared.fetchCurrentWeather(),
              let snapshot = todaySnapshot else {
            return nil
        }

        let startOfToday = Calendar.current.startOfDay(for: .now)
        let yesterdayTemp = snapshots
            .filter { Calendar.current.startOfDay(for: $0.date) < startOfToday }
            .sorted { $0.date > $1.date }
            .first?.weatherTempC
        let resolvedDelta24h = weather.tempDelta24hC != 0
            ? weather.tempDelta24hC
            : (yesterdayTemp.map { weather.tempC - $0 } ?? 0.0)

        for snap in orderedSnapshots {
            snap.city = weather.city
            snap.weatherTempC = weather.tempC
            snap.weatherApparentTempC = weather.apparentTempC
            snap.weatherCondition = weather.condition
            snap.weatherHumidity = weather.humidityPercent
            snap.weatherDewPointC = weather.dewPointC
            snap.weatherPressureHpa = weather.pressureHpa
            snap.weatherTempDelta24hC = resolvedDelta24h
            snap.weatherWindSpeedKmh = weather.windSpeedKmh
            snap.weatherSource = weather.source
            snap.solarTermName = SolarTermCalculator.term(for: snap.date).name
        }
        try? modelContext.save()

        return "已更新气象（\(weather.source)）：\(snapshot.city) \(Int(weather.tempC.rounded()))°C \(weather.condition) · 气压 \(Int(weather.pressureHpa.rounded()))hPa"
    }

    private func handleAttachedPhotoSelection(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            return
        }
        attachedImage = image
        recognizedPhotoText = nil

        if let text = try? await ConstitutionReportParser.recognizeText(from: image),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            recognizedPhotoText = text
            let parsed = ConstitutionReportParser.parse(text: text)
            if !parsed.constitutionTags.isEmpty || parsed.weightKG != nil || parsed.heightCM != nil {
                photoIntent = .report
                if let profile = activeProfile {
                    if let h = parsed.heightCM { profile.heightCM = h }
                    if let w = parsed.weightKG { profile.weightKG = w }
                    if let tw = parsed.targetWeightKG { profile.targetWeightKG = tw }
                    if !parsed.constitutionTags.isEmpty {
                        profile.constitutionTags = parsed.constitutionTags
                    }
                    profile.rawReportSummary = parsed.extractedText
                    profile.updatedAt = .now
                    try? modelContext.save()
                    showToast("已从报告图片提取 \(parsed.constitutionTags.count) 项体质特征并同步")
                }
            }
        }
    }

    private func refreshWeatherAndAdaptQuietly(for snapshot: DailyContextSnapshot) async -> String? {
        let previousCity = snapshot.city
        let previousTempC = snapshot.weatherTempC
        let previousCondition = snapshot.weatherCondition

        guard await refreshWeatherContext() != nil else {
            return nil
        }

        let shiftNotice = RegimenCoordinator.evaluateMorningWeatherShift(
            todaySnapshot: snapshot,
            previousTempC: previousTempC,
            previousCondition: previousCondition,
            profile: activeProfile,
            in: modelContext
        )

        let tempText = "\(Int(snapshot.weatherTempC.rounded()))°C"
        if shiftNotice != nil {
            _ = await syncGentleNotifications()
            return "已同步 \(snapshot.city) \(tempText) \(snapshot.weatherCondition)，并顺手微调今日参考"
        }
        if previousCity != snapshot.city {
            return "已切换至 \(snapshot.city) \(tempText) \(snapshot.weatherCondition)"
        }
        return "已同步 \(snapshot.city) \(tempText) \(snapshot.weatherCondition)"
    }

    // MARK: - Smart Submission Routing

    private func submitCheckIn(overrideInput: String? = nil, bypassRedFlag: Bool = false) async {
        let snapshotsList = orderedSnapshots
        guard let snapshot = snapshotsList.first else { return }

        let trimmed = (overrideInput ?? checkInText).trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveInput = trimmed.isEmpty && attachedImage != nil ? photoIntent.defaultPromptHint : trimmed

        if !bypassRedFlag, let redFlag = RedFlagDetector.evaluate(input: effectiveInput) {
            HapticFeedback.notify(.warning)
            pendingRedFlag = redFlag
            return
        }

        isProcessingCheckIn = true
        streamingStatus = "正在看一眼你此刻的状态…"

        defer {
            isProcessingCheckIn = false
            streamingStatus = nil
        }

        let profileContext = activeProfile.map(AIProfileContext.init(profile:))
        let snapshotContexts = snapshotsList.map(AISnapshotContext.init(snapshot:))

        if attachedImage == nil && AuraBalanceEngine.isBalanceGuideEligible(effectiveInput) {
            let vibe = AuraBalanceEngine.computeVibeSnapshot(
                profile: activeProfile,
                snapshot: snapshot,
                allSnapshots: snapshots,
                motion: motionActivity
            )
            do {
                let result = try await AIService.shared.generateBalanceGuide(
                    userInput: effectiveInput,
                    vibeHeadline: vibe.headline,
                    allowanceLabel: vibe.allowance.badgeText,
                    profile: profileContext,
                    snapshot: snapshotContexts[0],
                    onStreamProgress: { progress in
                        Task { @MainActor in
                            streamingStatus = progress
                        }
                    }
                )
                pendingBalanceGuide = AuraBalanceEngine.makeResult(
                    from: result.payload,
                    userInput: effectiveInput,
                    source: result.source
                )
            } catch {
                AILog.error("UI", "配平小笺生成失败: \(error.localizedDescription)")
                errorAlertMessage = error.localizedDescription
            }
            return
        }

        let attachedSnapshot = attachedImage
        let intentSnapshot = photoIntent
        let ocrSnapshot = recognizedPhotoText

        do {
            let result = try await AIService.shared.proposeContextualAdjustment(
                userInput: effectiveInput,
                bypassRedFlag: bypassRedFlag,
                attachedImage: attachedSnapshot,
                photoIntent: intentSnapshot,
                recognizedPhotoText: ocrSnapshot,
                profile: profileContext,
                snapshots: snapshotContexts,
                onStreamProgress: { progress in
                    Task { @MainActor in
                        streamingStatus = progress
                    }
                }
            )

            var byOffset: [Int: DailyContextSnapshot] = [:]
            for (idx, snap) in snapshotsList.enumerated() {
                byOffset[idx] = snap
            }

            let outcome = LocalContextPlanner.makeEvaluationOutcome(
                from: result.payload,
                userInput: effectiveInput,
                source: result.source,
                snapshotsByOffset: byOffset
            )

            switch outcome {
            case let .redFlag(assessment):
                HapticFeedback.notify(.warning)
                pendingRedFlag = assessment
            case let .needsClarification(session):
                pendingTriageSession = session
            case let .ready(proposal):
                pendingProposal = proposal
            }
        } catch {
            AILog.error("UI", "状态微调失败: \(error.localizedDescription)")
            errorAlertMessage = error.localizedDescription
        }
    }

    private func submitTriageClarification(
        originalInput: String,
        answers: [AITriageAnswer],
        extraNote: String
    ) async {
        let snapshotsList = orderedSnapshots
        guard !snapshotsList.isEmpty else { return }

        if let redFlag = RedFlagDetector.evaluate(input: "\(originalInput) \(extraNote)") {
            pendingTriageSession = nil
            HapticFeedback.notify(.warning)
            pendingRedFlag = redFlag
            return
        }

        isSubmittingTriage = true
        streamingStatus = "正在结合反馈生成稳妥安排…"
        defer {
            isSubmittingTriage = false
            streamingStatus = nil
        }

        let profileContext = activeProfile.map(AIProfileContext.init(profile:))
        let snapshotContexts = snapshotsList.map(AISnapshotContext.init(snapshot:))
        let attachedSnapshot = attachedImage
        let intentSnapshot = photoIntent
        let ocrSnapshot = recognizedPhotoText

        do {
            let result = try await AIService.shared.proposeContextualAdjustment(
                userInput: originalInput,
                triageAnswers: answers,
                extraTriageNote: extraNote,
                attachedImage: attachedSnapshot,
                photoIntent: intentSnapshot,
                recognizedPhotoText: ocrSnapshot,
                profile: profileContext,
                snapshots: snapshotContexts,
                onStreamProgress: { progress in
                    Task { @MainActor in
                        streamingStatus = progress
                    }
                }
            )

            var byOffset: [Int: DailyContextSnapshot] = [:]
            for (idx, snap) in snapshotsList.enumerated() {
                byOffset[idx] = snap
            }

            let outcome = LocalContextPlanner.makeEvaluationOutcome(
                from: result.payload,
                userInput: originalInput,
                triageAnswers: answers,
                source: result.source,
                snapshotsByOffset: byOffset
            )

            pendingTriageSession = nil
            switch outcome {
            case let .redFlag(assessment):
                HapticFeedback.notify(.warning)
                pendingRedFlag = assessment
            case let .ready(proposal):
                pendingProposal = proposal
            case let .needsClarification(nextSession):
                pendingTriageSession = nextSession
            }
        } catch {
            AILog.error("UI", "轻问诊二次辨证失败: \(error.localizedDescription)")
            pendingTriageSession = nil
            errorAlertMessage = error.localizedDescription
        }
    }

    private func generateMultiDayPlan(baseSnapshot: DailyContextSnapshot) async {
        isGeneratingMultiDay = true
        streamingStatus = "正在编排未来 3 日参考…"

        defer {
            isGeneratingMultiDay = false
            streamingStatus = nil
        }

        let profileContext = activeProfile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: baseSnapshot)

        do {
            let result = try await AIService.shared.generateMultiDayPlan(
                daysCount: 3,
                profile: profileContext,
                snapshot: snapshotContext,
                onStreamProgress: { progress in
                    Task { @MainActor in
                        streamingStatus = progress
                    }
                }
            )

            let calendar = Calendar.current
            let baseDay = calendar.startOfDay(for: baseSnapshot.date)

            withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                let updatedPhase = upsertActivePhase(
                    from: result.payload.phaseSpec,
                    startDate: baseDay,
                    triggerSummary: "生成未来 \(result.payload.days.count) 日动态规划"
                )

                for dayPlan in result.payload.days {
                    let targetDate = calendar.date(byAdding: .day, value: dayPlan.dayOffset, to: baseDay) ?? baseDay
                    let targetSnapshot = findOrCreateSnapshot(
                        for: targetDate,
                        template: baseSnapshot,
                        in: calendar
                    )

                    targetSnapshot.regimenPhase = updatedPhase
                    targetSnapshot.therapeuticPrinciple = updatedPhase.therapeuticPrinciple
                    targetSnapshot.recoveryPhase = updatedPhase.badgeText(for: targetDate)
                    if !dayPlan.detectedSymptoms.isEmpty {
                        targetSnapshot.userReportedSymptoms = dayPlan.detectedSymptoms
                    }

                    for existingCard in targetSnapshot.actionCards {
                        modelContext.delete(existingCard)
                    }
                    targetSnapshot.actionCards.removeAll()

                    var newCards: [ActionCard] = []
                    for (index, rawPayload) in dayPlan.cards.enumerated() {
                        let cardPayload = DietaryAdaptationHelper.adaptPayload(
                            rawPayload,
                            diningEnvironment: activeProfile?.diningEnvironment ?? "居家做饭",
                            dietaryPreferences: activeProfile?.dietaryPreferences ?? [],
                            healthSafetyFlags: activeProfile?.healthSafetyFlags ?? []
                        )
                        let card = ActionCard(
                            category: cardPayload.resolvedCategory,
                            timeSlot: cardPayload.timeSlot,
                            title: cardPayload.title,
                            actionDetail: cardPayload.actionDetail,
                            reasoning: cardPayload.clampedReasoning,
                            corePrinciple: cardPayload.corePrinciple,
                            flexibleSwapHint: cardPayload.flexibleSwapHint,
                            isCompleted: false,
                            sortOrder: index,
                            snapshot: targetSnapshot
                        )
                        modelContext.insert(card)
                        newCards.append(card)
                    }
                    targetSnapshot.actionCards = newCards
                }

                let log = ChatAdjustmentLog(
                    userInput: "生成未来 3 日动态生活规划",
                    aiSummary: "[\(result.source.rawValue)] \(result.payload.summary)",
                    affectedCardTitles: result.payload.days.flatMap { $0.cards.map(\.title) },
                    wasApplied: true
                )
                modelContext.insert(log)
                try? modelContext.save()
            }

            selectedDayIndex = 0
            HapticFeedback.notify(.success)
            showToast("已生成未来 \(result.payload.days.count) 日参考")
            _ = await syncGentleNotifications()
        } catch {
            AILog.error("UI", "生成3日计划失败: \(error.localizedDescription)")
            errorAlertMessage = error.localizedDescription
        }
    }

    private func applyProposal(_ proposal: AdjustmentProposal) {
        let snapshotsList = orderedSnapshots
        guard let todaySnapshot = snapshotsList.first else { return }

        let calendar = Calendar.current
        let baseDay = calendar.startOfDay(for: todaySnapshot.date)

        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            let updatedPhase = upsertActivePhase(
                from: proposal.phaseSpec,
                startDate: baseDay,
                triggerSummary: proposal.userInput
            )

            todaySnapshot.regimenPhase = updatedPhase
            todaySnapshot.therapeuticPrinciple = updatedPhase.therapeuticPrinciple
            todaySnapshot.recoveryPhase = updatedPhase.badgeText(for: todaySnapshot.date)
            todaySnapshot.userReportedSymptoms = proposal.detectedSymptoms

            for diff in proposal.diffs {
                let targetDate = calendar.date(byAdding: .day, value: diff.dayOffset, to: baseDay) ?? baseDay
                let targetSnapshot: DailyContextSnapshot
                if diff.dayOffset < snapshotsList.count {
                    targetSnapshot = snapshotsList[diff.dayOffset]
                } else {
                    targetSnapshot = findOrCreateSnapshot(
                        for: targetDate,
                        template: todaySnapshot,
                        in: calendar
                    )
                }

                targetSnapshot.regimenPhase = updatedPhase
                targetSnapshot.therapeuticPrinciple = updatedPhase.therapeuticPrinciple
                targetSnapshot.recoveryPhase = updatedPhase.badgeText(for: targetDate)
                targetSnapshot.userReportedSymptoms = proposal.detectedSymptoms

                if let targetID = diff.targetCardID,
                   let card = targetSnapshot.actionCards.first(where: { $0.id == targetID }) {
                    card.category = diff.category
                    card.timeSlot = diff.timeSlot
                    card.title = diff.updatedTitle
                    card.actionDetail = diff.updatedDetail
                    card.reasoning = diff.updatedReasoning
                    if !diff.corePrinciple.isEmpty {
                        card.corePrinciple = diff.corePrinciple
                    }
                    if !diff.flexibleSwapHint.isEmpty {
                        card.flexibleSwapHint = diff.flexibleSwapHint
                    }
                    card.isCompleted = false
                } else {
                    let newCard = ActionCard(
                        category: diff.category,
                        timeSlot: diff.timeSlot,
                        title: diff.updatedTitle,
                        actionDetail: diff.updatedDetail,
                        reasoning: diff.updatedReasoning,
                        corePrinciple: diff.corePrinciple,
                        flexibleSwapHint: diff.flexibleSwapHint,
                        isCompleted: false,
                        sortOrder: diff.sortOrder,
                        snapshot: targetSnapshot
                    )
                    modelContext.insert(newCard)
                    targetSnapshot.actionCards.append(newCard)
                }
            }

            let triageDetail = proposal.triageSummary.map { " [辨证：\($0)]" } ?? ""
            let log = ChatAdjustmentLog(
                userInput: "\(proposal.userInput)\(triageDetail)",
                aiSummary: "[\(proposal.source.rawValue)] \(proposal.summary)",
                affectedCardTitles: proposal.diffs.map(\.updatedTitle),
                wasApplied: true
            )
            modelContext.insert(log)
            try? modelContext.save()
        }

        checkInText = ""
        attachedImage = nil
        selectedPhotoItem = nil
        recognizedPhotoText = nil
        photoIntent = .auto
        pendingProposal = nil
        showToast("已顺手更新你的今日安排")
        Task {
            _ = await syncGentleNotifications()
        }
    }

    private func swapSingleCard(_ card: ActionCard, in snapshot: DailyContextSnapshot) async {
        guard !swappingCardIDs.contains(card.id) else { return }
        swappingCardIDs.insert(card.id)
        defer { swappingCardIDs.remove(card.id) }

        let previousTitle = card.title
        let cardContext = AIActionCardContext(card: card)
        let profileContext = activeProfile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: snapshot)

        do {
            let result = try await AIService.shared.swapSingleCard(
                card: cardContext,
                profile: profileContext,
                snapshot: snapshotContext,
                onStreamProgress: { _ in }
            )

            let adaptedSwap = DietaryAdaptationHelper.adaptPayload(
                AIPlannedCardPayload(
                    category: card.category.rawValue,
                    timeSlot: card.timeSlot,
                    title: result.payload.title,
                    actionDetail: result.payload.actionDetail,
                    reasoning: result.payload.clampedReasoning,
                    corePrinciple: result.payload.corePrinciple,
                    flexibleSwapHint: result.payload.flexibleSwapHint
                ),
                diningEnvironment: activeProfile?.diningEnvironment ?? "居家做饭",
                dietaryPreferences: activeProfile?.dietaryPreferences ?? [],
                healthSafetyFlags: activeProfile?.healthSafetyFlags ?? []
            )

            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                card.title = adaptedSwap.title
                card.actionDetail = adaptedSwap.actionDetail
                card.reasoning = adaptedSwap.clampedReasoning
                if !adaptedSwap.corePrinciple.isEmpty {
                    card.corePrinciple = adaptedSwap.corePrinciple
                }
                if !adaptedSwap.flexibleSwapHint.isEmpty {
                    card.flexibleSwapHint = adaptedSwap.flexibleSwapHint
                }
                card.isCompleted = false
            }

            let log = ChatAdjustmentLog(
                userInput: "卡片换一换：\(previousTitle)",
                aiSummary: "[\(result.source.rawValue)] 局部替换为「\(adaptedSwap.title)」",
                affectedCardTitles: [adaptedSwap.title],
                wasApplied: true
            )
            modelContext.insert(log)
            try? modelContext.save()

            HapticFeedback.impact(.light)
            showToast("已为你换了一个新建议")
            _ = await syncGentleNotifications()
        } catch {
            AILog.error("UI", "单卡换一换失败: \(error.localizedDescription)")
            errorAlertMessage = error.localizedDescription
        }
    }

    private func findOrCreateSnapshot(
        for date: Date,
        template: DailyContextSnapshot,
        in calendar: Calendar
    ) -> DailyContextSnapshot {
        if let existing = snapshots.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            return existing
        }
        let created = DailyContextSnapshot(
            date: date,
            weatherTempC: template.weatherTempC,
            weatherCondition: template.weatherCondition,
            city: template.city,
            weatherHumidity: template.weatherHumidity,
            weatherWindSpeedKmh: template.weatherWindSpeedKmh,
            weatherSource: template.weatherSource,
            solarTermName: SolarTermCalculator.term(for: date).name,
            userReportedSymptoms: template.userReportedSymptoms,
            recoveryPhase: template.recoveryPhase,
            therapeuticPrinciple: template.therapeuticPrinciple,
            regimenPhase: template.regimenPhase
        )
        modelContext.insert(created)
        return created
    }

    private func applyPhaseTransition(
        currentPhase: RegimenPhase,
        snapshot: DailyContextSnapshot,
        outcome: FollowUpOutcome,
        userNote: String,
        response: AIPhaseTransitionResponse,
        source: AIServiceSource
    ) {
        RegimenCoordinator.applyPhaseTransition(
            currentPhase: currentPhase,
            snapshot: snapshot,
            profile: activeProfile,
            outcome: outcome,
            userNote: userNote,
            response: response,
            source: source,
            in: modelContext
        )

        showToast("已根据你的反馈更新阶段安排")
        Task {
            _ = await syncGentleNotifications()
        }
    }

    private func upsertActivePhase(
        from spec: AIRegimenPhasePayload,
        startDate: Date,
        triggerSummary: String
    ) -> RegimenPhase {
        let resolvedStage = spec.resolvedStageKind
        let boundary = spec.dietaryBoundary
        if let existing = activeRegimenPhase,
           existing.stageKind == resolvedStage && existing.phaseName == spec.phaseName {
            existing.therapeuticPrinciple = spec.therapeuticPrinciple
            existing.exitCriteria = spec.exitCriteria
            existing.nextStageHint = spec.nextStageHint
            existing.plannedDays = spec.normalizedPlannedDays
            existing.greenLightFoods = boundary.greenLightFoods
            existing.yellowLightFoods = boundary.yellowLightLimit
            existing.redLightFoods = boundary.redLightAvoid
            existing.dietaryFlexibilityNote = boundary.flexibilityNote
            existing.updatedAt = .now
            return existing
        }

        for item in phases where item.status != .completed {
            item.status = .completed
            item.updatedAt = .now
        }

        let created = RegimenPhase(
            stageKind: resolvedStage,
            phaseName: spec.phaseName,
            therapeuticPrinciple: spec.therapeuticPrinciple,
            exitCriteria: spec.exitCriteria,
            nextStageHint: spec.nextStageHint,
            startDate: startDate,
            plannedDays: spec.normalizedPlannedDays,
            status: .active,
            triggerSummary: triggerSummary,
            greenLightFoods: boundary.greenLightFoods,
            yellowLightFoods: boundary.yellowLightLimit,
            redLightFoods: boundary.redLightAvoid,
            dietaryFlexibilityNote: boundary.flexibilityNote
        )
        modelContext.insert(created)
        return created
    }

    private func syncGentleNotifications() async -> Int {
        await GentleNotificationService.shared.syncNotifications(for: orderedSnapshots)
    }

    private func markCardCompletedFromNotification(_ cardID: UUID) {
        for snap in snapshots {
            if let card = snap.actionCards.first(where: { $0.id == cardID }) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    card.isCompleted = true
                }
                try? modelContext.save()
                showToast("已顺手记下「\(card.title)」")
                Task {
                    _ = await syncGentleNotifications()
                }
                return
            }
        }
    }

    private func showToast(_ message: String) {
        withAnimation(.easeInOut(duration: 0.22)) {
            toastMessage = message
        }
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.22)) {
                    if toastMessage == message {
                        toastMessage = nil
                    }
                }
            }
        }
    }
}

private struct CloudOrbButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

#Preview("首页 · 晴空昼光") {
    TodayTimelineView()
        .modelContainer(PreviewSupport.makeContainer())
}
