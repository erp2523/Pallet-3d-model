import SwiftUI
import RealityKit

struct WarehouseHomeView: View {
    @State private var model = PalletCaptureModel()

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Scan Pallet")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .idle:
            StartScanView { model.start() }

        case .capturing:
            if let session = model.session {
                PalletCaptureView(session: session, onCancel: model.cancel)
                    .toolbar(.hidden, for: .tabBar)
            } else {
                ProgressView()
            }

        case .reconstructing(let progress):
            VStack(spacing: 16) {
                ProgressView(value: progress) { Text("Building 3D model on device…") }
                Text("\(Int(progress * 100))%").monospacedDigit().foregroundStyle(.secondary)
                Text("Keep the app open. This usually takes a few minutes.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(32)

        case .review(let result):
            ScanReviewView(result: result, error: model.uploadError, details: $model.details,
                           onUpload: { Task { await model.upload(result) } },
                           onDiscard: model.cancel)

        case .uploading:
            ProgressView("Uploading scan…")

        case .uploaded(let scan):
            ContentUnavailableView {
                Label("Scan uploaded", systemImage: "checkmark.circle.fill")
            } description: {
                Text("\(scan.title) is now visible to customers searching SKU \(scan.sku).")
            } actions: {
                Button("Scan another pallet") { model.start() }.buttonStyle(.borderedProminent)
            }

        case .failed(let message):
            ContentUnavailableView {
                Label("Something went wrong", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try again") { model.start() }.buttonStyle(.borderedProminent)
            }
        }
    }
}

private struct StartScanView: View {
    let start: () -> Void

    var body: some View {
        if DeviceCapabilities.canCapturePallets {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "cube.transparent").font(.system(size: 56)).foregroundStyle(.tint)
                Text("Scan a pallet in 3D").font(.title.bold())
                VStack(alignment: .leading, spacing: 10) {
                    tip("1.circle", "Put the pallet where you can walk all the way around it, in even light.")
                    tip("2.circle", "Aim at the pallet and adjust the box so it fits the whole load.")
                    tip("3.circle", "Walk slowly around it. Do a second lap higher up to capture the top.")
                    tip("4.circle", "The model is built on this iPhone, measured with LiDAR, then uploaded.")
                }
                Spacer()
                Button(action: start) {
                    Text("Start scan").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(24)
        } else {
            ContentUnavailableView("LiDAR required",
                                   systemImage: "sensor.tag.radiowaves.forward",
                                   description: Text("Scanning needs an iPhone Pro or iPad Pro with a LiDAR scanner (iOS 17+)."))
        }
    }

    private func tip(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon).font(.callout)
    }
}

/// Live capture UI over Apple's ObjectCaptureView, which uses the LiDAR
/// depth data to find the pallet, draw its bounding box and guide coverage.
struct PalletCaptureView: View {
    @ObservedObject var session: ObjectCaptureSession
    let onCancel: () -> Void
    @State private var passes = 1

    var body: some View {
        ZStack {
            ObjectCaptureView(session: session).ignoresSafeArea()

            VStack {
                HStack {
                    Button("Cancel", role: .cancel, action: onCancel)
                        .buttonStyle(.bordered)
                    Spacer()
                    if case .capturing = session.state {
                        Text("Lap \(passes) · \(session.numberOfShotsTaken) photos")
                            .font(.caption.monospacedDigit())
                            .padding(8)
                            .background(.thinMaterial, in: Capsule())
                    }
                }
                .padding()

                if let hint = feedbackText {
                    Text(hint)
                        .font(.callout.weight(.semibold))
                        .padding(10)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
                }
                Spacer()
                controls.padding(.bottom, 32)
            }
        }
        .sheet(isPresented: .constant(session.userCompletedScanPass)) {
            VStack(spacing: 16) {
                Text("Lap \(passes) complete").font(.title2.bold())
                Text(passes == 1
                     ? "Do another lap from higher up so the top of the load is captured, or finish now."
                     : "Add another lap from a different height, or finish to build the model.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Scan another lap") {
                    passes += 1
                    session.beginNewScanPass()
                }
                .buttonStyle(.bordered)
                Button("Finish and build model") { session.finish() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(24)
            .presentationDetents([.medium])
            .interactiveDismissDisabled()
        }
    }

    @ViewBuilder private var controls: some View {
        switch session.state {
        case .ready:
            big("Find pallet") { _ = session.startDetecting() }
        case .detecting:
            HStack {
                Button("Reset box") { session.resetDetection() }.buttonStyle(.bordered)
                big("Start scanning") { session.startCapturing() }
            }
        case .capturing:
            if session.numberOfShotsTaken >= 20 {
                Button("Finish early") { session.finish() }.buttonStyle(.bordered)
            }
        case .finishing:
            ProgressView("Saving photos…").padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
        default:
            EmptyView()
        }
    }

    private func big(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(.borderedProminent).controlSize(.large)
    }

    private var feedbackText: String? {
        let messages: [String] = session.feedback.compactMap { item in
            switch item {
            case .objectTooClose: return "Move back from the pallet"
            case .objectTooFar: return "Move closer to the pallet"
            case .movingTooFast: return "Slow down"
            case .environmentLowLight, .environmentTooDark: return "More light needed"
            case .outOfFieldOfView: return "Aim at the pallet"
            default: return nil
            }
        }
        return messages.first
    }
}
