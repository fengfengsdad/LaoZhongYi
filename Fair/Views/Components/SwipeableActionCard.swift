import SwiftData
import SwiftUI

struct SwipeableActionCard: View {
    let card: ActionCard
    let isLast: Bool
    let isSwapping: Bool
    let isCurrentFocus: Bool
    let onToggleComplete: () -> Void
    let onSwap: () -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var isExpanded: Bool = false
    @State private var hasTriggeredThresholdHaptic = false

    private let triggerThreshold: CGFloat = 76
    private let maxSwipeOffset: CGFloat = 104

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            timelineRail
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    if isCurrentFocus && !card.isCompleted {
                        Circle()
                            .fill(AuraTheme.warmGinger)
                            .frame(width: 5, height: 5)
                    }

                    Text(card.timeSlot)
                        .font(.system(size: 12, weight: isCurrentFocus && !card.isCompleted ? .medium : .regular))
                        .foregroundStyle(isCurrentFocus && !card.isCompleted ? AuraTheme.primaryText : AuraTheme.secondaryText)

                    Spacer()

                    if isSwapping {
                        Text("正在换一换…")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                    } else if card.isCompleted {
                        Text("已完成")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(AuraTheme.sageGreen)
                    }
                }

                ZStack {
                    swipeBackdrop
                    cardContent
                        .offset(x: dragOffset)
                        .gesture(swipeGesture)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private var timelineRail: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(card.isCompleted ? AuraTheme.sageGreen : Color.white.opacity(0.70))
                    .frame(width: 14, height: 14)
                    .overlay(
                        Circle()
                            .stroke(card.isCompleted ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.28), lineWidth: 1.5)
                    )

                if card.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                }
            }

            if !isLast {
                Rectangle()
                    .fill(AuraTheme.primaryText.opacity(0.10))
                    .frame(width: 0.5)
                    .frame(maxHeight: .infinity)
                    .padding(.vertical, 4)
            }
        }
        .frame(width: 16)
    }

    private var swipeBackdrop: some View {
        ZStack {
            if dragOffset > 6 {
                HStack {
                    Label("换一换", systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.leading, 20)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AuraTheme.warmGinger.opacity(0.88))
            } else if dragOffset < -6 {
                HStack {
                    Spacer()
                    Label(
                        card.isCompleted ? "撤销完成" : "记为完成",
                        systemImage: card.isCompleted ? "arrow.uturn.backward" : "checkmark"
                    )
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.trailing, 20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AuraTheme.sageGreen.opacity(0.88))
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Text(card.title)
                    .font(.system(size: 16, weight: .medium, design: .serif))
                    .foregroundStyle(card.isCompleted ? AuraTheme.secondaryText : AuraTheme.primaryText)
                    .strikethrough(card.isCompleted, color: AuraTheme.secondaryText.opacity(0.5))

                Spacer(minLength: 6)

                Button {
                    HapticFeedback.impact(.light)
                    onSwap()
                } label: {
                    Group {
                        if isSwapping {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(AuraTheme.secondaryText)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 12, weight: .light))
                                .foregroundStyle(AuraTheme.secondaryText.opacity(0.75))
                        }
                    }
                    .frame(width: 26, height: 26)
                }
                .disabled(isSwapping)
                .buttonStyle(.plain)
                .accessibilityLabel("换一换此项安排")

                Button {
                    HapticFeedback.impact(.medium)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        onToggleComplete()
                    }
                } label: {
                    Image(systemName: card.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(card.isCompleted ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.32))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(card.isCompleted ? "取消完成" : "标记完成")
            }

            Text(card.actionDetail)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.78))
                .lineSpacing(3)
                .lineLimit(isExpanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)

            Text("— \(card.reasoning)")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Rectangle()
                        .fill(AuraTheme.primaryText.opacity(0.06))
                        .frame(height: 0.5)

                    Text("原则 · \(resolvedCorePrinciple)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("弹性 · \(resolvedFlexibleSwapHint)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 2)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .auraEditorialNote(cornerRadius: 20)
        .opacity(card.isCompleted ? 0.72 : (isSwapping ? 0.85 : 1.0))
        .contentShape(Rectangle())
        .onTapGesture {
            HapticFeedback.impact(.light)
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }
    }

    private var resolvedCorePrinciple: String {
        if !card.corePrinciple.isEmpty { return card.corePrinciple }
        switch card.category {
        case .diet:
            return "温热 + 优质蛋白 + 少油少甜，吃七八分饱即算达标"
        case .fitness:
            return "护膝低冲击、微汗通络不透支"
        case .lifestyle:
            return "顺应夜间阴血潜藏节奏，助次日精力恢复"
        }
    }

    private var resolvedFlexibleSwapHint: String {
        if !card.flexibleSwapHint.isEmpty { return card.flexibleSwapHint }
        switch card.category {
        case .diet:
            return "不必死守菜名，吃不惯可换同类清炖/白灼蛋白；真饿了从「调养」页「宜多吃」里顺手加一点。"
        case .fitness:
            return "太忙或天冷时，改成室内 15 分钟八段锦或靠墙静蹲同样有效。"
        case .lifestyle:
            return "太累时简化成热水泡脚 10 分钟后早睡即可。"
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onChanged { value in
                guard !isSwapping, abs(value.translation.width) > abs(value.translation.height) else {
                    return
                }
                let clamped = max(-maxSwipeOffset, min(maxSwipeOffset, value.translation.width))
                dragOffset = clamped

                if abs(clamped) >= triggerThreshold && !hasTriggeredThresholdHaptic {
                    HapticFeedback.impact(.soft)
                    hasTriggeredThresholdHaptic = true
                } else if abs(clamped) < triggerThreshold {
                    hasTriggeredThresholdHaptic = false
                }
            }
            .onEnded { value in
                guard !isSwapping else { return }
                let finalOffset = value.translation.width
                if finalOffset <= -triggerThreshold {
                    HapticFeedback.impact(.medium)
                    onToggleComplete()
                } else if finalOffset >= triggerThreshold {
                    HapticFeedback.impact(.light)
                    onSwap()
                }

                hasTriggeredThresholdHaptic = false
                withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                    dragOffset = 0
                }
            }
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let cards = (try? container.mainContext.fetch(FetchDescriptor<ActionCard>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []

    return ZStack {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        VStack(spacing: 16) {
            ForEach(Array(cards.prefix(2).enumerated()), id: \.element.id) { index, card in
                SwipeableActionCard(
                    card: card,
                    isLast: index == 1,
                    isSwapping: index == 1,
                    isCurrentFocus: index == 0,
                    onToggleComplete: { card.isCompleted.toggle() },
                    onSwap: {}
                )
            }
        }
        .padding()
    }
}
