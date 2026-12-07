import SwiftData
import SwiftUI

struct DayOverviewSheet: View {
    @Environment(\.dismiss) private var dismiss

    let snapshots: [DailyContextSnapshot]
    @Binding var selectedDayIndex: Int
    let isGeneratingMultiDay: Bool
    let swappingCardIDs: Set<UUID>
    let onToggleComplete: (ActionCard) -> Void
    let onSwapCard: (ActionCard, DailyContextSnapshot) -> Void
    let onGenerateMultiDay: (DailyContextSnapshot) -> Void

    private var activeSnapshot: DailyContextSnapshot? {
        guard !snapshots.isEmpty else { return nil }
        let safeIndex = min(max(0, selectedDayIndex), snapshots.count - 1)
        return snapshots[safeIndex]
    }

    private var cards: [ActionCard] {
        activeSnapshot?.sortedCards ?? []
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                topHeader

                if snapshots.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(snapshots.enumerated()), id: \.element.id) { index, snap in
                                let isSelected = index == min(selectedDayIndex, snapshots.count - 1)
                                Button {
                                    HapticFeedback.impact(.light)
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        selectedDayIndex = index
                                    }
                                } label: {
                                    Text(dayChipLabel(for: index, date: snap.date))
                                        .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                                        .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.86))
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(
                                            isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if let snapshot = activeSnapshot {
                    VStack(spacing: 14) {
                        ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                            SwipeableActionCard(
                                card: card,
                                isLast: index == cards.count - 1,
                                isSwapping: swappingCardIDs.contains(card.id),
                                isCurrentFocus: !card.isCompleted && TimeSlotParser.isCurrentOrNextWindow(timeSlot: card.timeSlot, on: snapshot.date),
                                onToggleComplete: {
                                    onToggleComplete(card)
                                },
                                onSwap: {
                                    onSwapCard(card, snapshot)
                                }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 28)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("顺时饮食与起居参考")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                if let snapshot = activeSnapshot {
                    Text("\(snapshot.resolvedSolarTerm.name) · \(snapshot.city) \(Int(snapshot.weatherTempC.rounded()))°C · 仅作示范，不必全勾")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }

            Spacer(minLength: 6)

            if let snapshot = activeSnapshot {
                Button {
                    HapticFeedback.impact(.light)
                    onGenerateMultiDay(snapshot)
                } label: {
                    HStack(spacing: 4) {
                        if isGeneratingMultiDay {
                            ProgressView().controlSize(.mini).tint(AuraTheme.primaryText)
                        } else {
                            Image(systemName: "calendar")
                                .font(.system(size: 11, weight: .light))
                        }
                        Text(isGeneratingMultiDay ? "编排中" : "生成3日")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.58), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isGeneratingMultiDay)
            }

            Button {
                HapticFeedback.impact(.light)
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(.top, 4)
    }

    private func dayChipLabel(for index: Int, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M/d"
        let dateStr = formatter.string(from: date)
        switch index {
        case 0: return "今日 · \(dateStr)"
        case 1: return "明日 · \(dateStr)"
        case 2: return "后日 · \(dateStr)"
        default: return "第\(index + 1)天 · \(dateStr)"
        }
    }
}
