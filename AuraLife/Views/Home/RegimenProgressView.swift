import SwiftData
import SwiftUI
import UIKit

/// 顺时调养页（规范见 docs/04-care-regimen.md）：
/// 将「此刻」的时间轴拉长到几天至两周——展示当下调养节奏、去焦虑的顺时饮食手札与近期气韵手记，
/// 并在右下角延续同一枚通透云晶球作为调养对话入口。
struct RegimenProgressView: View {
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [UserConstitutionProfile]
    @Query(sort: \RegimenPhase.startDate, order: .reverse) private var phases: [RegimenPhase]
    @Query(sort: \DailyContextSnapshot.date, order: .forward) private var snapshots: [DailyContextSnapshot]
    @Query(sort: \ConstitutionEvolutionRecord.date, order: .reverse) private var evolutionRecords: [ConstitutionEvolutionRecord]
    @Query(sort: \ChatAdjustmentLog.timestamp, order: .reverse) private var logs: [ChatAdjustmentLog]

    // 四阶段微进度展开（两拍原地晕开）
    @State private var showRoadmapSpace: Bool = false
    @State private var showRoadmapContent: Bool = false
    @State private var roadmapTask: Task<Void, Never>?

    // 右下角云晶球 Pop-Up 与关联弹窗
    @State private var isShowingCarePopup: Bool = false
    @State private var careInputText: String = ""
    @State private var isProcessingCareQuery: Bool = false
    @State private var streamingStatus: String?
    @State private var isShowingPhaseFollowUp: Bool = false
    @State private var isShowingTongueCamera: Bool = false
    @State private var pendingBalanceGuide: BalanceGuideResult?
    @State private var pendingRedFlag: RedFlagAssessment?
    @State private var toastMessage: String?

    private var activeProfile: UserConstitutionProfile? {
        profiles.first
    }

    private var activePhase: RegimenPhase? {
        phases.first(where: { $0.status == .active }) ?? phases.first
    }

    private var todaySnapshot: DailyContextSnapshot? {
        let startOfToday = Calendar.current.startOfDay(for: .now)
        return snapshots.first(where: { Calendar.current.startOfDay(for: $0.date) >= startOfToday }) ?? snapshots.first
    }

    private var currentSolarTerm: String {
        todaySnapshot?.resolvedSolarTerm.name ?? SolarTermCalculator.term(for: .now).name
    }

    private struct JournalEntry: Identifiable {
        let id: String
        let date: Date
        let title: String
        let detail: String
        let kind: Kind

        enum Kind {
            case positiveRipple
            case consumeRipple
            case milestone
        }
    }

    private var mergedJournalEntries: [JournalEntry] {
        var entries: [JournalEntry] = []

        for snapshot in snapshots {
            for event in snapshot.recentVibeEvents {
                entries.append(
                    JournalEntry(
                        id: "event-\(event.id.uuidString)",
                        date: event.timestamp,
                        title: event.label,
                        detail: event.isRestoring ? "顺手找回了一点平衡" : "记下此刻波动，气韵随之温和调和",
                        kind: event.isRestoring ? .positiveRipple : .consumeRipple
                    )
                )
            }
        }

        for record in evolutionRecords {
            let note = record.clinicalNote.trimmingCharacters(in: .whitespacesAndNewlines)
            let tol = record.toleranceNote.trimmingCharacters(in: .whitespacesAndNewlines)
            let detail = tol.isEmpty ? note : "\(note)（\(tol)）"
            entries.append(
                JournalEntry(
                    id: "evo-\(record.id.uuidString)",
                    date: record.date,
                    title: record.outcomeTitle.isEmpty ? record.phaseName : record.outcomeTitle,
                    detail: detail.isEmpty ? record.deltaSummary : detail,
                    kind: .milestone
                )
            )
        }

        for log in logs.prefix(6) {
            let summary = log.aiSummary.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !summary.isEmpty else { continue }
            entries.append(
                JournalEntry(
                    id: "log-\(log.id.uuidString)",
                    date: log.timestamp,
                    title: log.userInput,
                    detail: summary,
                    kind: .milestone
                )
            )
        }

        return entries
            .sorted { $0.date > $1.date }
            .prefix(10)
            .map { $0 }
    }

    var body: some View {
        ZStack(alignment: .top) {
            // 与「此刻」同源的静谧晴空昼光天幕
            LinearGradient(
                colors: [
                    Color(red: 0.878, green: 0.922, blue: 0.955),
                    Color(red: 0.952, green: 0.948, blue: 0.930),
                    AuraFieldPalette.daylightBackground
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    editorialHeader

                    if let phase = activePhase {
                        currentRhythmNote(phase)
                        dietaryGuideNote(phase)
                    } else {
                        emptyRhythmNote
                    }

                    recentJournalNote
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 96)
            }
            .blur(radius: isShowingCarePopup ? 5 : 0)
            .animation(.easeOut(duration: 0.28), value: isShowingCarePopup)
            .overlay(alignment: .bottomTrailing) {
                floatingCareOrb
                    .opacity(isShowingCarePopup ? 0 : 1)
                    .scaleEffect(isShowingCarePopup ? 0.65 : 1.0)
                    .allowsHitTesting(!isShowingCarePopup)
            }

            if isShowingCarePopup {
                ZStack(alignment: .bottom) {
                    Color(red: 0.96, green: 0.95, blue: 0.92)
                        .opacity(0.28)
                        .ignoresSafeArea(.container)
                        .onTapGesture {
                            dismissCarePopup()
                        }
                        .transition(.opacity)

                    CareConversationPopup(
                        inputText: $careInputText,
                        onDismiss: { dismissCarePopup() },
                        onOpenFollowUp: {
                            dismissCarePopup()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(220))
                                isShowingPhaseFollowUp = true
                            }
                        },
                        onOpenTongueCamera: {
                            dismissCarePopup()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(220))
                                isShowingTongueCamera = true
                            }
                        },
                        onSubmitPrompt: { prompt in
                            dismissCarePopup()
                            Task {
                                await submitCarePrompt(prompt)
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
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(30)
            }
        }
        .sheet(isPresented: $isShowingPhaseFollowUp) {
            if let phase = activePhase, let snapshot = todaySnapshot {
                PhaseFollowUpSheet(
                    currentPhase: phase,
                    snapshot: snapshot,
                    profile: activeProfile,
                    onApplyTransition: { outcome, note, response, source in
                        applyPhaseTransition(
                            currentPhase: phase,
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
        .sheet(isPresented: $isShowingTongueCamera) {
            TongueCaptureSheet(mode: .tongue) { _, quality in
                showToast(quality.isWarning ? "已记录自然光舌象（下次光线更亮会更准）" : "已记录自然光舌象，可结合近期节奏继续观察")
                Task {
                    await submitCarePrompt("刚拍了自然光舌象，请结合当下状态聊聊近期顺时调养重点")
                }
            }
        }
        .sheet(item: $pendingBalanceGuide) { guide in
            BalanceGuideSheet(
                guide: guide,
                onCommitIndulge: {
                    if let snapshot = todaySnapshot {
                        AuraBalanceEngine.applyBalanceChoice(
                            guide: guide,
                            chooseAlternative: false,
                            snapshot: snapshot,
                            profile: activeProfile,
                            in: modelContext
                        )
                        showToast("已记入近期节奏，会随日常温和找回")
                    }
                },
                onChooseAlternative: {
                    if let snapshot = todaySnapshot {
                        AuraBalanceEngine.applyBalanceChoice(
                            guide: guide,
                            chooseAlternative: true,
                            snapshot: snapshot,
                            profile: activeProfile,
                            in: modelContext
                        )
                        showToast("已选更轻缓的顺时方案")
                    }
                }
            )
        }
        .sheet(item: $pendingRedFlag) { assessment in
            RedFlagWarningSheet(
                assessment: assessment,
                onPauseAndLog: {
                    showToast("已暂缓日常调养建议，请优先线下就医")
                },
                onOverrideFalsePositive: {
                    Task {
                        await submitCarePrompt(assessment.userInput, bypassRedFlag: true)
                    }
                }
            )
        }
        .onDisappear {
            roadmapTask?.cancel()
        }
        .environment(\.colorScheme, .light)
        .toolbarColorScheme(.light, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(AuraFieldPalette.daylightBackground.opacity(0.88), for: .tabBar)
    }

    // MARK: - Editorial Header

    private var editorialHeader: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("顺时节律")
                    .font(.system(size: 11, weight: .regular))
                    .tracking(2.0)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.82))

                Text("这段时间的调养")
                    .font(.system(size: 23, weight: .semibold, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
            }

            Spacer()

            Text(currentSolarTerm)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }

    // MARK: - Note 1: 当前调养节奏

    private func currentRhythmNote(_ phase: RegimenPhase) -> some View {
        let refDate = todaySnapshot?.date ?? .now

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(AuraTheme.sageGreen.opacity(0.85))
                        .frame(width: 5.5, height: 5.5)
                    Text(plainStageTitle(for: phase.stageKind))
                        .font(.system(size: 12, weight: .regular))
                        .tracking(0.8)
                        .foregroundStyle(AuraTheme.secondaryText)
                }

                Spacer()

                Text(phase.progressText(for: refDate))
                    .font(.system(size: 12, weight: .regular).monospacedDigit())
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(phase.phaseName)
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text(phase.therapeuticPrinciple)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 极简 4 点水平节奏标（点击原地展开 4 阶段白话说明）
            Button {
                toggleRoadmap()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 0) {
                        ForEach(Array(RegimenStageKind.allCases.enumerated()), id: \.element) { idx, stage in
                            let isCurrent = stage == phase.stageKind
                            HStack(spacing: 0) {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(isCurrent ? AuraTheme.primaryText.opacity(0.82) : AuraTheme.primaryText.opacity(0.16))
                                        .frame(width: isCurrent ? 7 : 5, height: isCurrent ? 7 : 5)

                                    Text(shortStageLabel(for: stage))
                                        .font(.system(size: 11, weight: isCurrent ? .medium : .regular))
                                        .foregroundStyle(isCurrent ? AuraTheme.primaryText : AuraTheme.secondaryText.opacity(0.72))
                                }
                                .frame(minWidth: 44)

                                if idx < RegimenStageKind.allCases.count - 1 {
                                    Rectangle()
                                        .fill(AuraTheme.primaryText.opacity(0.10))
                                        .frame(height: 0.5)
                                        .padding(.bottom, 18)
                                }
                            }
                        }
                    }

                    HStack(spacing: 4) {
                        Spacer()
                        Text(showRoadmapSpace ? "收起阶段说明" : "轻点看四段节奏")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.70))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.55))
                            .rotationEffect(.degrees(showRoadmapSpace ? 180 : 0))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showRoadmapSpace {
                VStack(alignment: .leading, spacing: 10) {
                    Rectangle()
                        .fill(AuraTheme.primaryText.opacity(0.06))
                        .frame(height: 0.5)

                    ForEach(RegimenStageKind.allCases, id: \.self) { stage in
                        let isCurrent = stage == phase.stageKind
                        HStack(alignment: .top, spacing: 8) {
                            Text(shortStageLabel(for: stage))
                                .font(.system(size: 12, weight: isCurrent ? .semibold : .regular))
                                .foregroundStyle(isCurrent ? AuraTheme.primaryText : AuraTheme.secondaryText)
                                .frame(width: 44, alignment: .leading)

                            Text(plainStageDescription(for: stage))
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(isCurrent ? AuraTheme.primaryText.opacity(0.85) : AuraTheme.secondaryText)
                                .lineSpacing(2.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .opacity(showRoadmapContent ? 1 : 0)
                .scaleEffect(showRoadmapContent ? 1.0 : 0.98, anchor: .top)
                .transition(.identity)
            }

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            HStack(alignment: .center, spacing: 8) {
                Text("— \(phase.exitCriteria)")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineLimit(2)

                Spacer(minLength: 8)

                if todaySnapshot != nil {
                    Button {
                        HapticFeedback.impact(.light)
                        isShowingPhaseFollowUp = true
                    } label: {
                        HStack(spacing: 3) {
                            Text("调整节奏")
                                .font(.system(size: 13, weight: .medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    private var emptyRhythmNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("日常顺时平衡")
                .font(.system(size: 17, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)
            Text("顺着每天的天时与日常体感自然流动，想聊长期调养时轻点右下角云晶球即可。")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 22)
    }

    // MARK: - Note 2: 这阵子怎么吃最舒服（去红绿灯、去报警红）

    private func dietaryGuideNote(_ phase: RegimenPhase) -> some View {
        let boundary = phase.resolvedDietaryBoundary
        let avoids = mergedAvoidItems(phaseRed: boundary.red)

        return VStack(alignment: .leading, spacing: 14) {
            Text("这阵子怎么吃最舒服")
                .font(.system(size: 12, weight: .regular))
                .tracking(1.0)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

            VStack(alignment: .leading, spacing: 12) {
                dietaryEditorialRow(
                    dotColor: AuraTheme.sageGreen,
                    label: "宜多吃",
                    items: boundary.green,
                    textOpacity: 0.86
                )
                dietaryEditorialRow(
                    dotColor: AuraTheme.warmGinger.opacity(0.85),
                    label: "适量尝",
                    items: boundary.yellow,
                    textOpacity: 0.74
                )
                dietaryEditorialRow(
                    dotColor: AuraTheme.primaryText.opacity(0.28),
                    label: "先少碰",
                    items: avoids,
                    textOpacity: 0.62
                )
            }

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            Text("— 吃七八分饱就好；偶尔聚餐放纵不用自责，下一顿清淡拉回即可。")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.88))
                .lineSpacing(2.5)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 22)
    }

    private func dietaryEditorialRow(dotColor: Color, label: String, items: [String], textOpacity: Double) -> some View {
        HStack(alignment: .top, spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5, height: 5)
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
            }
            .frame(width: 56, alignment: .leading)
            .padding(.top, 1)

            Text(items.joined(separator: " · "))
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(textOpacity))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func mergedAvoidItems(phaseRed: [String]) -> [String] {
        var result = phaseRed
        if let profile = activeProfile {
            for pref in profile.dietaryPreferences where !result.contains(pref) {
                result.append(pref)
            }
        }
        return result.isEmpty ? ["空腹过量生冷冰饮"] : result
    }

    // MARK: - Note 3: 近期气韵手记（统一时间线，去除旧版分数图与医案分段）

    private var recentJournalNote: some View {
        let entries = mergedJournalEntries

        return VStack(alignment: .leading, spacing: 14) {
            Text("近期气韵手记")
                .font(.system(size: 12, weight: .regular))
                .tracking(1.0)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

            if entries.isEmpty {
                Text("你在「此刻」记下的每一次波动、找回与节奏变化，都会安静留在这里。")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        let isLast = index == entries.count - 1
                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(dotColor(for: entry.kind))
                                    .frame(width: 6, height: 6)
                                    .padding(.top, 5)

                                if !isLast {
                                    Rectangle()
                                        .fill(AuraTheme.primaryText.opacity(0.08))
                                        .frame(width: 0.5)
                                        .frame(maxHeight: .infinity)
                                        .padding(.top, 4)
                                }
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(entry.title)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                                        .lineLimit(1)

                                    Spacer(minLength: 8)

                                    Text(entry.date.formatted(.dateTime.month().day().hour().minute()))
                                        .font(.system(size: 11, weight: .regular).monospacedDigit())
                                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.75))
                                }

                                Text(entry.detail)
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(AuraTheme.secondaryText)
                                    .lineSpacing(2.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.bottom, isLast ? 0 : 14)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 22)
    }

    private func dotColor(for kind: JournalEntry.Kind) -> Color {
        switch kind {
        case .positiveRipple: return AuraTheme.sageGreen
        case .consumeRipple: return AuraTheme.warmGinger.opacity(0.85)
        case .milestone: return AuraTheme.primaryText.opacity(0.35)
        }
    }

    // MARK: - Floating Cloud-Crystal Orb (与「此刻」页保持同一对话入口)

    private var floatingCareOrb: some View {
        HStack(spacing: 10) {
            if isProcessingCareQuery, let streamingStatus {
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
                withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                    isShowingCarePopup = true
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
            .buttonStyle(CareOrbPressStyle())
            .disabled(isProcessingCareQuery)
            .accessibilityLabel("聊聊近期调养或复盘节奏")
        }
        .padding(.trailing, 20)
        .padding(.bottom, 16)
    }

    // MARK: - Helpers & Actions

    private func toggleRoadmap() {
        HapticFeedback.impact(.light)
        roadmapTask?.cancel()

        if !showRoadmapSpace {
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.36)) {
                showRoadmapSpace = true
            }
            roadmapTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(115))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.30)) {
                    showRoadmapContent = true
                }
            }
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                showRoadmapContent = false
            }
            roadmapTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.30)) {
                    showRoadmapSpace = false
                }
            }
        }
    }

    private func dismissCarePopup() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            isShowingCarePopup = false
        }
    }

    private func plainStageTitle(for stage: RegimenStageKind) -> String {
        switch stage {
        case .acuteRelief: return "先缓一缓 · 护胃安中"
        case .dampnessClearing: return "轻轻疏通 · 散沉解腻"
        case .tonifying: return "慢慢养底 · 温润蓄力"
        case .maintenance: return "日常顺时平衡"
        }
    }

    private func shortStageLabel(for stage: RegimenStageKind) -> String {
        switch stage {
        case .acuteRelief: return "先缓急"
        case .dampnessClearing: return "轻疏通"
        case .tonifying: return "慢养底"
        case .maintenance: return "顺时稳"
        }
    }

    private func plainStageDescription(for stage: RegimenStageKind) -> String {
        switch stage {
        case .acuteRelief:
            return "熬夜、受寒或吃坏肚子时，先停掉一切折腾，温软护胃把不舒服缓下来。"
        case .dampnessClearing:
            return "身体觉得发沉、黏腻时，多吃清顺温热、适当微动出微汗，帮气韵散开。"
        case .tonifying:
            return "底子稳住之后，靠规律饮食与温润蛋白把精气神一点点攒饱满。"
        case .maintenance:
            return "状态稳妥时不用刻意忌惮，跟着天气、节气和日常小波动自在调和就好。"
        }
    }

    private func submitCarePrompt(_ prompt: String, bypassRedFlag: Bool = false) async {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let snapshot = todaySnapshot else { return }

        if !bypassRedFlag, let redFlag = RedFlagDetector.evaluate(input: trimmed) {
            HapticFeedback.notify(.warning)
            pendingRedFlag = redFlag
            return
        }

        isProcessingCareQuery = true
        streamingStatus = "正在结合近期节奏思考…"
        defer {
            isProcessingCareQuery = false
            streamingStatus = nil
            careInputText = ""
        }

        let vibe = AuraBalanceEngine.computeVibeSnapshot(
            profile: activeProfile,
            snapshot: snapshot,
            allSnapshots: snapshots
        )
        let profileContext = activeProfile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: snapshot)

        do {
            let result = try await AIService.shared.generateBalanceGuide(
                userInput: trimmed,
                vibeHeadline: vibe.headline,
                allowanceLabel: vibe.allowance.badgeText,
                profile: profileContext,
                snapshot: snapshotContext,
                onStreamProgress: { status in
                    Task { @MainActor in
                        streamingStatus = status
                    }
                }
            )
            pendingBalanceGuide = AuraBalanceEngine.makeResult(
                from: result.payload,
                userInput: trimmed,
                source: result.source
            )
        } catch {
            showToast("暂时没连上网络，已保留当前节奏")
        }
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

        showToast("已切换至「\(response.newPhaseSpec.phaseName)」")
        Task {
            _ = await GentleNotificationService.shared.syncNotifications(for: snapshots)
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

// MARK: - Care Conversation Pop-Up（与「此刻」云晶球同源的朦胧浮层）

private struct CareConversationPopup: View {
    @Binding var inputText: String
    let onDismiss: () -> Void
    let onOpenFollowUp: () -> Void
    let onOpenTongueCamera: () -> Void
    let onSubmitPrompt: (String) -> Void

    @FocusState private var isInputFocused: Bool

    private var canSubmit: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 8) {
                    Text("随时问我任何事")
                        .font(.system(size: 18, weight: .medium, design: .serif))
                        .foregroundStyle(AuraTheme.primaryText)

                    Spacer(minLength: 4)

                    Button {
                        HapticFeedback.impact(.light)
                        isInputFocused = false
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AuraTheme.secondaryText)
                            .frame(width: 26, height: 26)
                            .background(Color.white.opacity(0.55), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("收起")
                }

                Text("复盘近期变化、拍舌象或聊调养，都帮你找回平衡")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("近期调养")
                    .font(.system(size: 12, weight: .regular))
                    .tracking(0.8)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                FlowLayout(spacing: 8, lineSpacing: 8) {
                    popupChip(icon: "arrow.triangle.2.circlepath", title: "复盘这阵子变化") {
                        isInputFocused = false
                        onOpenFollowUp()
                    }
                    popupChip(icon: "camera.viewfinder", title: "自然光拍舌象") {
                        isInputFocused = false
                        onOpenTongueCamera()
                    }
                    popupChip(icon: "leaf", title: "这阵子怎么吃更稳") {
                        isInputFocused = false
                        onSubmitPrompt("聊聊我近期该怎么顺时调养和安排饮食")
                    }
                    popupChip(icon: "moon.zzz", title: "最近睡不好 / 易累") {
                        isInputFocused = false
                        onSubmitPrompt("最近总睡不好容易累，怎么温和调一调")
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("输入想聊的身体变化或调养问题…", text: $inputText, axis: .vertical)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText)
                    .lineLimit(1...3)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        guard canSubmit else { return }
                        let text = inputText
                        isInputFocused = false
                        onSubmitPrompt(text)
                    }

                Button {
                    HapticFeedback.impact(.medium)
                    let text = inputText
                    isInputFocused = false
                    onSubmitPrompt(text)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(
                            canSubmit
                                ? AuraTheme.primaryText.opacity(0.86)
                                : AuraTheme.primaryText.opacity(0.18),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.74), in: Capsule())
            .shadow(color: Color.black.opacity(0.045), radius: 12, x: 0, y: 4)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
        .background {
            let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(Color.white.opacity(0.56)))
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.78), Color.white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                )
                .shadow(color: Color.black.opacity(0.10), radius: 28, x: 0, y: 12)
        }
        .environment(\.colorScheme, .light)
    }

    private func popupChip(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticFeedback.impact(.light)
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                Text(title)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.64), in: Capsule())
            .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

private struct CareOrbPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

#Preview {
    RegimenProgressView()
        .modelContainer(PreviewSupport.makeContainer())
}
