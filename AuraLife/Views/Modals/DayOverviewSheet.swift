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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if snapshots.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(snapshots.enumerated()), id: \.element.id) { index, snap in
                                    let isSelected = index == min(selectedDayIndex, snapshots.count - 1)
                                    Button {
                                        HapticFeedback.impact(.light)
                                        selectedDayIndex = index
                                    } label: {
                                        Text(dayChipLabel(for: index, date: snap.date))
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(isSelected ? .white : AuraTheme.primaryText)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(isSelected ? AuraTheme.sageGreen : AuraTheme.cardSurface, in: Capsule())
                                            .overlay(Capsule().stroke(isSelected ? Color.clear : AuraTheme.hairline, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if let snapshot = activeSnapshot {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(snapshot.resolvedSolarTerm.name) · \(snapshot.city) \(Int(snapshot.weatherTempC.rounded()))°C")
                                    .font(.caption)
                                    .foregroundStyle(AuraTheme.secondaryText)
                                Text("今天顺时 5 段参考（仅作示范，不必全勾）")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AuraTheme.primaryText)
                            }
                            Spacer()
                            Button {
                                onGenerateMultiDay(snapshot)
                            } label: {
                                HStack(spacing: 4) {
                                    if isGeneratingMultiDay {
                                        ProgressView().controlSize(.mini).tint(AuraTheme.sageGreen)
                                    } else {
                                        Image(systemName: "calendar.badge.plus")
                                            .font(.caption2)
                                    }
                                    Text(isGeneratingMultiDay ? "编排中" : "生成3日")
                                        .font(.caption2.weight(.semibold))
                                }
                                .foregroundStyle(AuraTheme.sageGreen)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(AuraTheme.sageGreen.opacity(0.12), in: Capsule())
                            }
                            .disabled(isGeneratingMultiDay)
                        }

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
                .padding(16)
            }
            .background(AuraTheme.canvasBackground.ignoresSafeArea())
            .navigationTitle("全天 5 段参考")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(AuraTheme.sageGreen)
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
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
