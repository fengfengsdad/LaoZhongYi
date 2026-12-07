import PhotosUI
import SwiftUI
import UIKit

/// 点击右下角云晶球原地绽放的朦胧悬浮 Pop-Up（高度紧贴内容，无多余留白与上拉空屏）。
struct QuickBalanceSheet: View {
    @Binding var inputText: String
    @Binding var selectedPhotoItem: PhotosPickerItem?
    @Binding var photoIntent: PhotoCheckInIntent
    let attachedImage: UIImage?
    let recognizedPhotoText: String?
    let onDismiss: () -> Void
    let onOpenTongueCamera: () -> Void
    let onClearAttachment: () -> Void
    let onSubmit: (String) -> Void

    @State private var showPhotoPicker: Bool = false
    @FocusState private var isInputFocused: Bool

    private struct QuickChip: Identifiable {
        let id: String
        let icon: String
        let title: String
        let prompt: String
    }

    /// 随当前时段自动贴合的高频饮食 / 解馋动念（每次只给当下最常想到的 3 项）。
    private var timeAwareCravingChips: [QuickChip] {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5...10:
            return [
                QuickChip(id: "morning_coffee", icon: "cup.and.saucer", title: "想喝冰美式", prompt: "早上想喝冰美式"),
                QuickChip(id: "breakfast", icon: "sun.horizon", title: "早饭怎么选", prompt: "早饭怎么选最舒服"),
                QuickChip(id: "morning_sweet", icon: "birthday.cake", title: "想吃点甜的", prompt: "早上想吃点甜的")
            ]
        case 11...13:
            return [
                QuickChip(id: "lunch_takeaway", icon: "bag", title: "午饭点外卖", prompt: "中午点外卖怎么选"),
                QuickChip(id: "lunch_milktea", icon: "cup.and.saucer", title: "想喝奶茶", prompt: "想喝奶茶"),
                QuickChip(id: "lunch_heavy", icon: "flame", title: "聚餐重口", prompt: "中午聚餐吃重口火锅烧烤")
            ]
        case 14...16:
            return [
                QuickChip(id: "afternoon_milktea", icon: "cup.and.saucer", title: "下午想喝奶茶", prompt: "下午想喝奶茶"),
                QuickChip(id: "afternoon_coffee", icon: "snowflake", title: "想喝冰咖啡", prompt: "下午想喝冰咖啡"),
                QuickChip(id: "afternoon_snack", icon: "sparkles", title: "馋点小零食", prompt: "下午嘴巴馋想吃点零食")
            ]
        case 17...20:
            return [
                QuickChip(id: "dinner_pick", icon: "bag", title: "晚饭怎么选", prompt: "晚饭怎么选最舒服"),
                QuickChip(id: "dinner_hotpot", icon: "flame", title: "火锅 / 烧烤", prompt: "晚上想吃火锅烧烤"),
                QuickChip(id: "dinner_drink", icon: "wineglass", title: "聚餐喝酒", prompt: "晚上聚餐喝酒怎么办")
            ]
        default:
            return [
                QuickChip(id: "late_supper", icon: "moon.stars", title: "想吃夜宵", prompt: "夜里想吃夜宵"),
                QuickChip(id: "late_full", icon: "cloud", title: "刚聚餐吃撑", prompt: "刚聚餐吃撑了有点发沉"),
                QuickChip(id: "late_cold", icon: "snowflake", title: "想喝口冰的", prompt: "夜里口渴想喝冰的")
            ]
        }
    }

    /// 设备测不到的高频身体校准与长期调养入口。
    private let bodyAndCareChips: [QuickChip] = [
        QuickChip(id: "poor_sleep", icon: "moon.zzz", title: "昨晚没睡好", prompt: "昨晚没睡好"),
        QuickChip(id: "bloated_heavy", icon: "cloud", title: "吃撑 / 发沉", prompt: "刚吃撑了有点发沉"),
        QuickChip(id: "chilled_unwell", icon: "wind", title: "受凉 / 不舒服", prompt: "感觉受凉了有点不舒服"),
        QuickChip(id: "care_chat", icon: "leaf", title: "聊聊近期调养", prompt: "聊聊我近期该怎么顺时调养")
    ]

    private var canSubmitCustom: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachedImage != nil
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            popupCardContent
            ScrollView(showsIndicators: false) {
                popupCardContent
            }
            .frame(maxHeight: 420)
        }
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
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .environment(\.colorScheme, .light)
    }

    // MARK: - Pop-Up Card Body

    private var popupCardContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 顶部极简开场 + 轻量收起钮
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

                Text("饮食、状态或调养，都帮你找回平衡")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }

            chipSection(title: "想吃点 / 喝点", chips: timeAwareCravingChips)

            chipSection(title: "身体变化与调养", chips: bodyAndCareChips)

            bottomInputComposer
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    // MARK: - Subviews

    private func chipSection(title: String, chips: [QuickChip]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.system(size: 12, weight: .regular))
                .tracking(0.8)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(chips) { chip in
                    Button {
                        HapticFeedback.impact(.light)
                        isInputFocused = false
                        onSubmit(chip.prompt)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: chip.icon)
                                .font(.system(size: 11.5, weight: .light))
                                .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                            Text(chip.title)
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
        }
    }

    private var bottomInputComposer: some View {
        VStack(spacing: 8) {
            if let attachedImage {
                HStack(spacing: 10) {
                    Image(uiImage: attachedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("已附照片 · \(photoIntent.rawValue)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AuraTheme.primaryText)
                        if let recognizedPhotoText, !recognizedPhotoText.isEmpty {
                            Text(recognizedPhotoText.replacingOccurrences(of: "\n", with: " "))
                                .font(.system(size: 11, weight: .regular))
                                .foregroundStyle(AuraTheme.secondaryText)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    Button(action: onClearAttachment) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AuraTheme.secondaryText)
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.55), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.62), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            HStack(spacing: 10) {
                Menu {
                    Button {
                        photoIntent = .meal
                        showPhotoPicker = true
                    } label: {
                        Label("拍餐食或从相册选图", systemImage: "photo.on.rectangle")
                    }

                    Button {
                        isInputFocused = false
                        onOpenTongueCamera()
                    } label: {
                        Label("自然光拍舌象（带质检）", systemImage: "camera.viewfinder")
                    }
                } label: {
                    Image(systemName: "camera")
                        .font(.system(size: 15, weight: .light))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.62))
                        .frame(width: 32, height: 32)
                        .background(AuraTheme.primaryText.opacity(0.05), in: Circle())
                }

                TextField("输入任何想问的，比如“今晚吃火锅”…", text: $inputText, axis: .vertical)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText)
                    .lineLimit(1...3)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        guard canSubmitCustom else { return }
                        let text = inputText
                        isInputFocused = false
                        onSubmit(text)
                    }

                Button {
                    HapticFeedback.impact(.medium)
                    let text = inputText
                    isInputFocused = false
                    onSubmit(text)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(
                            canSubmitCustom
                                ? AuraTheme.primaryText.opacity(0.86)
                                : AuraTheme.primaryText.opacity(0.18),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSubmitCustom)
            }
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.74), in: Capsule())
            .shadow(color: Color.black.opacity(0.045), radius: 12, x: 0, y: 4)
        }
        .padding(.top, 2)
    }
}

#Preview {
    ZStack(alignment: .bottom) {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        QuickBalanceSheet(
            inputText: .constant(""),
            selectedPhotoItem: .constant(nil),
            photoIntent: .constant(.meal),
            attachedImage: nil,
            recognizedPhotoText: nil,
            onDismiss: {},
            onOpenTongueCamera: {},
            onClearAttachment: {},
            onSubmit: { _ in }
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }
}
