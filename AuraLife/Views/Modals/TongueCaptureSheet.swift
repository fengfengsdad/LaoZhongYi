@preconcurrency import AVFoundation
import CoreImage
import PhotosUI
import SwiftUI
import UIKit

enum DiagnosticCaptureMode: String, Sendable {
    case tongue
    case face

    var navigationTitle: String {
        switch self {
        case .tongue: return "自然光拍舌象"
        case .face: return "自然光拍面色"
        }
    }

    var guidanceTitle: String {
        switch self {
        case .tongue: return "拍清舌苔的小贴士"
        case .face: return "还原真实气色的小贴士"
        }
    }

    var guidanceSteps: String {
        switch self {
        case .tongue:
            return "1. 面向窗户等自然白光，避开暖黄灯光或强背光。\n2. 不开美颜或滤镜，保留舌苔纹理与真实色泽。\n3. 自然伸舌 2 秒，对准框内轻按拍摄。"
        case .face:
            return "1. 素颜面向自然白光，避开有色灯光与美颜滤镜。\n2. 摘掉反光眼镜，面部放松平视镜头。\n3. 若当下带妆或不便拍摄，也可直接关闭。"
        }
    }

    var overlayPrompt: String {
        switch self {
        case .tongue: return "将舌面轻轻放入虚线框内"
        case .face: return "将面部轻轻放入虚线框内"
        }
    }

    var overlaySize: CGSize {
        switch self {
        case .tongue: return CGSize(width: 150, height: 195)
        case .face: return CGSize(width: 205, height: 255)
        }
    }

    var captureButtonTitle: String {
        switch self {
        case .tongue: return "拍下舌象"
        case .face: return "拍下面色"
        }
    }

    var pickerButtonTitle: String {
        switch self {
        case .tongue: return "从相册选一张舌象照"
        case .face: return "从相册选一张素颜照"
        }
    }

    var confirmButtonTitle: String {
        switch self {
        case .tongue: return "就用这张舌象"
        case .face: return "就用这张面色"
        }
    }
}

enum TonguePhotoQuality: Sendable {
    case good(brightness: Double)
    case tooDark(brightness: Double)
    case tooBright(brightness: Double)

    var statusText: String {
        switch self {
        case .good:
            return "自然光照度刚好，能看清舌质与舌苔细节"
        case .tooDark:
            return "画面稍微偏暗，建议移到窗边亮一点再拍，判断会更准"
        case .tooBright:
            return "画面有一点过曝，避开强直射光再拍一张会更清楚"
        }
    }

    var isWarning: Bool {
        if case .good = self { return false }
        return true
    }

    static func evaluate(_ image: UIImage) -> TonguePhotoQuality {
        guard let cgImage = image.cgImage else { return .good(brightness: 0.5) }
        let ciImage = CIImage(cgImage: cgImage)
        let extent = ciImage.extent
        let filter = CIFilter(name: "CIAreaAverage")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        filter?.setValue(CIVector(cgRect: extent), forKey: kCIInputExtentKey)

        guard let outputImage = filter?.outputImage else {
            return .good(brightness: 0.5)
        }

        var bitmap = [UInt8](repeating: 0, count: 4)
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        context.render(
            outputImage,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )

        let r = Double(bitmap[0]) / 255.0
        let g = Double(bitmap[1]) / 255.0
        let b = Double(bitmap[2]) / 255.0
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b

        if luminance < 0.20 {
            return .tooDark(brightness: luminance)
        } else if luminance > 0.88 {
            return .tooBright(brightness: luminance)
        }
        return .good(brightness: luminance)
    }
}

@MainActor
@Observable
final class TongueCameraController: NSObject {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private var currentPosition: AVCaptureDevice.Position = .front
    private var isConfigured = false
    private var photoContinuation: CheckedContinuation<UIImage?, Never>?

    var isCameraAvailable: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
            || AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
    }

    var permissionDenied: Bool = false

    func startIfAuthorized() async {
        guard isCameraAvailable else { return }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            configureAndStart()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                configureAndStart()
            } else {
                permissionDenied = true
            }
        case .denied, .restricted:
            permissionDenied = true
        @unknown default:
            permissionDenied = true
        }
    }

    func stop() {
        let captureSession = session
        if captureSession.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                captureSession.stopRunning()
            }
        }
    }

    func switchCamera() {
        currentPosition = (currentPosition == .front) ? .back : .front
        isConfigured = false
        configureAndStart()
    }

    func capturePhoto() async -> UIImage? {
        guard isConfigured else { return nil }
        return await withCheckedContinuation { continuation in
            self.photoContinuation = continuation
            let settings = AVCapturePhotoSettings()
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func configureAndStart() {
        let desiredPosition = currentPosition
        let captureSession = session
        let output = photoOutput

        if !isConfigured {
            captureSession.beginConfiguration()
            captureSession.sessionPreset = .photo

            for existing in captureSession.inputs {
                captureSession.removeInput(existing)
            }

            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: desiredPosition)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)

            if let device {
                try? device.lockForConfiguration()
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()

                if let input = try? AVCaptureDeviceInput(device: device),
                   captureSession.canAddInput(input) {
                    captureSession.addInput(input)
                }
            }

            if !captureSession.outputs.contains(output), captureSession.canAddOutput(output) {
                captureSession.addOutput(output)
            }
            captureSession.commitConfiguration()
            isConfigured = true
        }

        if !captureSession.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                captureSession.startRunning()
            }
        }
    }
}

extension TongueCameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        Task { @MainActor in
            if let data, let image = UIImage(data: data) {
                self.photoContinuation?.resume(returning: image)
            } else {
                self.photoContinuation?.resume(returning: nil)
            }
            self.photoContinuation = nil
        }
    }
}

private struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        uiView.previewLayer.session = session
    }

    final class PreviewContainerView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}

/// 自然光舌象 / 面色采集抽屉（透雾宣纸手札 + 无边框控件 + 墨炭主操作）。
struct TongueCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss

    let mode: DiagnosticCaptureMode
    let onConfirmImage: (UIImage, TonguePhotoQuality) -> Void

    init(
        mode: DiagnosticCaptureMode = .tongue,
        onConfirmImage: @escaping (UIImage, TonguePhotoQuality) -> Void
    ) {
        self.mode = mode
        self.onConfirmImage = onConfirmImage
    }

    @State private var camera = TongueCameraController()
    @State private var capturedImage: UIImage?
    @State private var quality: TonguePhotoQuality?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isCapturing: Bool = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                guidanceBanner

                if let capturedImage {
                    capturedPreviewCard(image: capturedImage)
                } else {
                    cameraStageCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
        .task {
            await camera.startIfAuthorized()
        }
        .onDisappear {
            camera.stop()
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    capturedImage = image
                    quality = TonguePhotoQuality.evaluate(image)
                }
            }
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(mode.navigationTitle)
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("面向自然白光，不加美颜滤镜")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer()

            Button {
                HapticFeedback.impact(.light)
                camera.stop()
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
    }

    // MARK: - Guidance Banner

    private var guidanceBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sun.max")
                    .font(.system(size: 13, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.58))

                Text(mode.guidanceTitle)
                    .font(.system(size: 14.5, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
            }

            Text(mode.guidanceSteps)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Camera Stage

    @ViewBuilder
    private var cameraStageCard: some View {
        if camera.isCameraAvailable && !camera.permissionDenied {
            VStack(spacing: 14) {
                ZStack {
                    CameraPreviewView(session: camera.session)
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    RoundedRectangle(cornerRadius: 80, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .frame(width: mode.overlaySize.width, height: mode.overlaySize.height)

                    VStack {
                        Spacer()
                        Text(mode.overlayPrompt)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.42), in: Capsule())
                            .padding(.bottom, 12)
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        camera.switchCamera()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 12, weight: .light))
                            Text("切镜头")
                                .font(.system(size: 12.5, weight: .regular))
                        }
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.68), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task {
                            isCapturing = true
                            defer { isCapturing = false }
                            if let image = await camera.capturePhoto() {
                                capturedImage = image
                                quality = TonguePhotoQuality.evaluate(image)
                                HapticFeedback.impact(.medium)
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "camera")
                                .font(.system(size: 13, weight: .medium))
                            Text(isCapturing ? "采集中…" : mode.captureButtonTitle)
                                .font(.system(size: 13.5, weight: .medium))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isCapturing)

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack(spacing: 4) {
                            Image(systemName: "photo")
                                .font(.system(size: 12, weight: .light))
                            Text("相册")
                                .font(.system(size: 12.5, weight: .regular))
                        }
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.68), in: Capsule())
                    }
                }
            }
        } else {
            VStack(spacing: 14) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.55))

                Text(camera.permissionDenied ? "未获得相机权限" : "当前设备未检测到可用摄像头")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("可直接从相册挑选一张自然光下的\(mode == .tongue ? "舌象" : "素颜面色")照，我会自动留意光线是否够清晰。")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 13, weight: .medium))
                        Text(mode.pickerButtonTitle)
                            .font(.system(size: 13.5, weight: .medium))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .auraEditorialNote(cornerRadius: 22)
        }
    }

    // MARK: - Captured Preview

    private func capturedPreviewCard(image: UIImage) -> some View {
        let resolvedQuality = quality ?? TonguePhotoQuality.evaluate(image)

        return VStack(alignment: .leading, spacing: 14) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 280)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: resolvedQuality.isWarning ? "sun.min" : "checkmark")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(resolvedQuality.isWarning ? AuraTheme.warmGinger : AuraTheme.sageGreen)
                    .padding(.top, 2)

                Text(resolvedQuality.statusText)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    capturedImage = nil
                    quality = nil
                    selectedPhotoItem = nil
                } label: {
                    Text("重拍 / 重选")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Color.white.opacity(0.68), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    HapticFeedback.notify(.success)
                    onConfirmImage(image, resolvedQuality)
                    camera.stop()
                    dismiss()
                } label: {
                    Text(mode.confirmButtonTitle)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 22)
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            TongueCaptureSheet { _, _ in }
        }
}
