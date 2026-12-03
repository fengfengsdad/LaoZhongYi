import SwiftData
import SwiftUI

struct AuraOrbStageView: View {
    let vibe: AuraVibeSnapshot

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                breathingOrb
                    .frame(width: 210, height: 210)

                VStack(spacing: 8) {
                    Text(vibe.allowance.badgeText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(vibe.allowance.badgeColor)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(AuraTheme.cardSurface.opacity(0.86), in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(vibe.allowance.badgeColor.opacity(0.25), lineWidth: 1)
                        )

                    Text(vibe.headline)
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .foregroundStyle(AuraTheme.primaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 14)
            }
            .padding(.top, 6)

            Text(vibe.subtitle)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)

            if let ripple = vibe.activeRippleLabel {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vibe.tone.primaryGradientColor)
                        .frame(width: 5, height: 5)
                    Text(ripple)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(AuraTheme.subtleSurface.opacity(0.85), in: Capsule())
                .transition(.opacity)
            }

            threeAxisMeters
                .padding(.top, 4)
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(AuraTheme.hairline, lineWidth: 1)
        )
    }

    private var breathingOrb: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let period = vibe.tone.breathDuration
            let phase = (sin(t * .pi * 2.0 / period) + 1.0) * 0.5
            let driftX = cos(t * 0.50) * 9.0
            let driftY = sin(t * 0.38) * 9.0
            let ripplePhase = t.truncatingRemainder(dividingBy: 3.6) / 3.6

            ZStack {
                if vibe.hasRecentRipple {
                    Circle()
                        .stroke(
                            vibe.tone.primaryGradientColor.opacity(0.28 * (1.0 - ripplePhase)),
                            lineWidth: 1.4
                        )
                        .scaleEffect(0.82 + ripplePhase * 0.36)
                }

                // 外层漫反射晕染
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                vibe.tone.primaryGradientColor.opacity(0.26 + phase * 0.10),
                                vibe.tone.secondaryGlowColor.opacity(0.14),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 20,
                            endRadius: 105
                        )
                    )
                    .scaleEffect(0.93 + phase * 0.08)

                // 玉石/水墨主核
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [
                                vibe.tone.primaryGradientColor.opacity(0.45),
                                vibe.tone.secondaryGlowColor.opacity(0.32),
                                vibe.tone.primaryGradientColor.opacity(0.22),
                                vibe.tone.primaryGradientColor.opacity(0.45)
                            ],
                            center: .center,
                            angle: .degrees(t * 12.0)
                        )
                    )
                    .frame(width: 142, height: 142)
                    .blur(radius: 16)
                    .offset(x: driftX * 0.45, y: driftY * 0.45)
                    .scaleEffect(0.96 + phase * 0.06)

                // 内核温润高光
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.48),
                                vibe.tone.primaryGradientColor.opacity(0.16),
                                Color.clear
                            ],
                            center: UnitPoint(x: 0.36, y: 0.32),
                            startRadius: 4,
                            endRadius: 68
                        )
                    )
                    .frame(width: 128, height: 128)
                    .scaleEffect(0.97 + phase * 0.04)
            }
        }
    }

    private var threeAxisMeters: some View {
        HStack(spacing: 14) {
            axisMeter(
                leftLabel: "偏凉",
                rightLabel: "偏热",
                value: vibe.thermalAxis,
                tint: vibe.thermalAxis > 0.6 ? AuraTheme.warmGinger : AuraTheme.inkSlate
            )
            axisMeter(
                leftLabel: "干爽",
                rightLabel: "发沉",
                value: vibe.dampnessAxis,
                tint: vibe.dampnessAxis > 0.58 ? AuraTheme.warmGinger : AuraTheme.sageGreen
            )
            axisMeter(
                leftLabel: "省电",
                rightLabel: "满电",
                value: vibe.energyAxis,
                tint: vibe.energyAxis < 0.45 ? AuraTheme.inkSlate : AuraTheme.sageGreen
            )
        }
        .padding(.horizontal, 6)
    }

    private func axisMeter(
        leftLabel: String,
        rightLabel: String,
        value: Double,
        tint: Color
    ) -> some View {
        let clamped = min(1.0, max(0.0, value))
        return VStack(spacing: 5) {
            HStack {
                Text(leftLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                Spacer()
                Text(rightLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            GeometryReader { geo in
                let width = max(20, geo.size.width)
                let dotX = (width - 9) * clamped
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AuraTheme.subtleSurface)
                        .frame(height: 4)

                    Circle()
                        .fill(tint)
                        .frame(width: 9, height: 9)
                        .shadow(color: tint.opacity(0.35), radius: 3, x: 0, y: 1)
                        .offset(x: dotX)
                        .animation(.spring(response: 0.45, dampingFraction: 0.78), value: clamped)
                }
            }
            .frame(height: 9)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let vibe = AuraBalanceEngine.computeVibeSnapshot(profile: profiles.first, snapshot: snapshots.first!)

    return ZStack {
        AuraTheme.canvasBackground.ignoresSafeArea()
        AuraOrbStageView(vibe: vibe)
            .padding()
    }
}
