import PhotosUI
import SwiftUI
import UIKit

struct QuickBalanceSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var inputText: String
    @Binding var selectedPhotoItem: PhotosPickerItem?
    @Binding var photoIntent: PhotoCheckInIntent
    let attachedImage: UIImage?
    let recognizedPhotoText: String?
    let onOpenTongueCamera: () -> Void
    let onClearAttachment: () -> Void
    let onSubmit: (String) -> Void

    @State private var showPhotoPicker: Bool = false

    private struct QuickChip: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let prompt: String
    }

    private let chips: [QuickChip] = [
        QuickChip(icon: "cup.and.saucer.fill", title: "想喝奶茶", prompt: "想喝奶茶"),
        QuickChip(icon: "flame.fill", title: "火锅 / 烧烤", prompt: "想吃火锅烧烤"),
        QuickChip(icon: "bag.fill", title: "中午点外卖", prompt: "中午点外卖"),
        QuickChip(icon: "snowflake", title: "想喝冰咖啡", prompt: "想喝冰咖啡"),
        QuickChip(icon: "moon.zzz.fill", title: "昨晚没睡好", prompt: "昨晚没睡好"),
        QuickChip(icon: "cloud.fill", title: "吃撑 / 发沉", prompt: "刚吃撑了有点发沉")
    ]

    private var canSubmitCustom: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachedImage != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("想消耗一点，还是记个状态？")
                            .font(.headline)
                            .foregroundStyle(AuraTheme.primaryText)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(chips) { chip in
                                Button {
                                    HapticFeedback.impact(.light)
                                    dismiss()
                                    onSubmit(chip.prompt)
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: chip.icon)
                                            .font(.subheadline)
                                            .foregroundStyle(AuraTheme.sageGreen)
                                        Text(chip.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(AuraTheme.primaryText)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 12)
                                    .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(AuraTheme.hairline, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("或者直接说一句 / 拍一张")
                            .font(.headline)
                            .foregroundStyle(AuraTheme.primaryText)

                        if let attachedImage {
                            HStack(spacing: 10) {
                                Image(uiImage: attachedImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 44, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("已附照片 · \(photoIntent.rawValue)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AuraTheme.primaryText)
                                    if let recognizedPhotoText, !recognizedPhotoText.isEmpty {
                                        Text(recognizedPhotoText.replacingOccurrences(of: "\n", with: " "))
                                            .font(.caption2)
                                            .foregroundStyle(AuraTheme.sageGreen)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Button(action: onClearAttachment) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(AuraTheme.secondaryText)
                                }
                            }
                            .padding(10)
                            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        HStack(spacing: 10) {
                            Menu {
                                Button {
                                    dismiss()
                                    onOpenTongueCamera()
                                } label: {
                                    Label("自然光拍舌象（带质检）", systemImage: "camera.viewfinder")
                                }

                                Button {
                                    photoIntent = .meal
                                    showPhotoPicker = true
                                } label: {
                                    Label("拍餐食或从相册选图", systemImage: "photo.on.rectangle")
                                }
                            } label: {
                                Image(systemName: "camera")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(AuraTheme.secondaryText)
                                    .frame(width: 36, height: 36)
                                    .background(AuraTheme.subtleSurface, in: Circle())
                            }

                            TextField("比如：想吃麻辣香锅配冰可乐", text: $inputText, axis: .vertical)
                                .font(.subheadline)
                                .foregroundStyle(AuraTheme.primaryText)
                                .lineLimit(1...3)
                                .submitLabel(.send)
                                .onSubmit {
                                    guard canSubmitCustom else { return }
                                    let text = inputText
                                    dismiss()
                                    onSubmit(text)
                                }

                            Button {
                                HapticFeedback.impact(.medium)
                                let text = inputText
                                dismiss()
                                onSubmit(text)
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(
                                        canSubmitCustom ? AuraTheme.sageGreen : AuraTheme.secondaryText.opacity(0.35),
                                        in: Circle()
                                    )
                            }
                            .disabled(!canSubmitCustom)
                        }
                        .padding(10)
                        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AuraTheme.hairline, lineWidth: 1)
                        )
                    }
                }
                .padding(16)
            }
            .background(AuraTheme.canvasBackground.ignoresSafeArea())
            .navigationTitle("和气韵聊聊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    QuickBalanceSheet(
        inputText: .constant(""),
        selectedPhotoItem: .constant(nil),
        photoIntent: .constant(.meal),
        attachedImage: nil,
        recognizedPhotoText: nil,
        onOpenTongueCamera: {},
        onClearAttachment: {},
        onSubmit: { _ in }
    )
}
