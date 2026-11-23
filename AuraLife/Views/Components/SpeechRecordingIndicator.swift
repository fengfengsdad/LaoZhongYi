import SwiftUI

/// 将高频语音电平/计时观察隔离在子视图，避免父页面（尤其 Canvas Preview）被 10fps 重绘拖垮。
struct SpeechRecordingIndicator: View {
    private var speechService = SpeechDiagnosisService.shared
    var showsStopButton: Bool = false
    var onStop: (() -> Void)? = nil

    var body: some View {
        if speechService.isRecording {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)

                Text(String(format: "正在聆听口述 %.1fs…", speechService.elapsedSeconds))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AuraTheme.primaryText)

                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(AuraTheme.sageGreen.opacity(0.25))
                        .overlay(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(AuraTheme.sageGreen)
                                .frame(width: max(6, geo.size.width * speechService.normalizedLevel))
                        }
                }
                .frame(height: 8)

                if showsStopButton {
                    Button("完成") {
                        speechService.stopRecording()
                        onStop?()
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AuraTheme.sageGreen)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

#Preview {
    SpeechRecordingIndicator(showsStopButton: true)
        .padding()
        .background(AuraTheme.canvasBackground)
}
