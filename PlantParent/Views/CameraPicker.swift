import AVFoundation
import SwiftUI
import UIKit

/// A full-screen camera. When `referenceImage` is supplied (for example the previous
/// progress photo), it is layered semi-transparently over the live preview so the new
/// photo can be lined up with the old one.
struct CameraPicker: View {
    @Environment(\.dismiss) private var dismiss

    let referenceImage: UIImage?
    let onCapture: (UIImage, Date?) -> Void

    @StateObject private var camera = CameraController()
    @State private var showsReference = true
    @State private var referenceOpacity = 0.4

    init(referenceImage: UIImage? = nil, onCapture: @escaping (UIImage, Date?) -> Void) {
        self.referenceImage = referenceImage
        self.onCapture = onCapture
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                GeometryReader { proxy in
                    let isLandscape = proxy.size.width > proxy.size.height
                    ZStack {
                        previewArea
                            .aspectRatio(isLandscape ? 4.0 / 3.0 : 3.0 / 4.0, contentMode: .fit)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }

                controls
            }
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .statusBarHidden()
    }

    @ViewBuilder
    private var previewArea: some View {
        switch camera.state {
        case .denied:
            message("Camera access is turned off. Enable it in Settings to take progress photos.")
        case .failed:
            message("The camera could not be started.")
        default:
            ZStack {
                CameraPreview(controller: camera)

                if let referenceImage, showsReference {
                    Color.clear
                        .overlay {
                            Image(uiImage: referenceImage)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                        .opacity(referenceOpacity)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .clipped()
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var controls: some View {
        VStack(spacing: 16) {
            if referenceImage != nil {
                HStack(spacing: 12) {
                    Image(systemName: "square.on.square")
                        .foregroundStyle(.white.opacity(0.8))
                    Slider(value: $referenceOpacity, in: 0.1...0.8)
                        .disabled(!showsReference)
                        .tint(.white)
                        .accessibilityLabel("Previous photo opacity")
                }
                .padding(.horizontal, 24)
            }

            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Task { await takePhoto() }
                } label: {
                    ZStack {
                        Circle().stroke(.white, lineWidth: 4).frame(width: 74, height: 74)
                        Circle().fill(.white).frame(width: 60, height: 60)
                    }
                }
                .disabled(camera.state != .running || camera.isCapturing)
                .opacity(camera.state == .running ? 1 : 0.4)
                .accessibilityLabel("Take photo")

                Group {
                    if referenceImage != nil {
                        Button {
                            showsReference.toggle()
                        } label: {
                            Label(
                                showsReference ? "Hide Overlay" : "Show Overlay",
                                systemImage: showsReference ? "eye.slash" : "eye"
                            )
                            .labelStyle(.iconOnly)
                            .font(.title2)
                        }
                        .foregroundStyle(.white)
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 24)
        }
        .padding(.vertical, 16)
        .background(Color.black)
    }

    private func takePhoto() async {
        guard let result = await camera.capturePhoto() else { return }
        onCapture(result.image, result.date)
        dismiss()
    }
}

// MARK: - Preview

private struct CameraPreview: UIViewRepresentable {
    @ObservedObject var controller: CameraController

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = controller.session
        view.previewLayer.videoGravity = .resizeAspectFill
        controller.previewLayer = view.previewLayer
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.rotationCoordinator = controller.rotationCoordinator
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            // Keep the preview upright as the device rotates (matters on iPad).
            if let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelPreview,
               let connection = previewLayer.connection,
               connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
        }

        var rotationCoordinator: AVCaptureDevice.RotationCoordinator? {
            didSet { setNeedsLayout() }
        }
    }
}

// MARK: - Controller

@MainActor
final class CameraController: NSObject, ObservableObject {
    enum State {
        case idle, running, denied, failed
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var isCapturing = false

    let session = AVCaptureSession()
    weak var previewLayer: AVCaptureVideoPreviewLayer? {
        didSet { updateRotationCoordinator() }
    }

    private let photoOutput = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?
    @Published private(set) var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var isConfigured = false
    private var captureContinuation: CheckedContinuation<(image: UIImage, date: Date?)?, Never>?

    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                state = .denied
                return
            }
        default:
            state = .denied
            return
        }

        if !isConfigured {
            guard configure() else {
                state = .failed
                return
            }
        }

        let session = session
        await Task.detached { [session] in
            if !session.isRunning { session.startRunning() }
        }.value
        state = .running
    }

    func stop() {
        let session = session
        Task.detached { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    func capturePhoto() async -> (image: UIImage, date: Date?)? {
        guard state == .running, !isCapturing, captureContinuation == nil else { return nil }
        isCapturing = true

        let settings = AVCapturePhotoSettings()
        if let connection = photoOutput.connection(with: .video),
           let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
           connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }

        let result = await withCheckedContinuation { continuation in
            captureContinuation = continuation
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
        isCapturing = false
        return result
    }

    private func configure() -> Bool {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return false
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(photoOutput) else { return false }
        session.addInput(input)
        session.addOutput(photoOutput)

        self.device = device
        isConfigured = true
        updateRotationCoordinator()
        return true
    }

    private func updateRotationCoordinator() {
        guard let device, let previewLayer else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        rotationCoordinator = coordinator
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        let image = data.flatMap { UIImage(data: $0) }
        let date = data.flatMap { ImageMetadata.captureDate(from: $0) }

        Task { @MainActor in
            let continuation = captureContinuation
            captureContinuation = nil
            continuation?.resume(returning: image.map { (image: $0, date: date) })
        }
    }
}
