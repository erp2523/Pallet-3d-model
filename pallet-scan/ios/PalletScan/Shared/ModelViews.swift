import SwiftUI
import SceneKit
import QuickLook
import ARKit
import RealityKit

/// Spin-and-zoom 3D view of a USDZ file. Works on any iPhone.
struct Model3DPreview: View {
    let url: URL
    @State private var scene: SCNScene?
    @State private var failed = false

    var body: some View {
        Group {
            if let scene {
                SceneView(scene: scene, options: [.allowsCameraControl, .autoenablesDefaultLighting])
            } else if failed {
                ContentUnavailableView("Can't open model", systemImage: "cube.transparent")
            } else {
                ProgressView()
            }
        }
        .task(id: url) {
            do {
                let s = try SCNScene(url: url, options: [.checkConsistency: true])
                s.background.contents = UIColor.secondarySystemBackground
                scene = s
            } catch {
                failed = true
            }
        }
    }
}

/// Apple's AR Quick Look, locked to true size so customers see the real pallet
/// footprint. On LiDAR devices it places instantly and supports occlusion.
struct ARQuickLookView: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> UINavigationController {
        let preview = QLPreviewController()
        preview.dataSource = context.coordinator
        return UINavigationController(rootViewController: preview)
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            let item = ARQuickLookPreviewItem(fileAt: url)
            item.allowsContentScaling = false
            return item
        }
    }
}

/// Custom RealityKit AR view: puts the scanned pallet on your floor at 1:1 scale.
/// With LiDAR it rebuilds a mesh of the room so furniture and people hide the
/// model correctly and it sits on the real floor. Drag to move, twist to rotate.
struct ARPlacementView: UIViewRepresentable {
    let modelURL: URL

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        if DeviceCapabilities.hasLiDAR {
            config.sceneReconstruction = .mesh
            arView.environment.sceneUnderstanding.options.formUnion([.occlusion, .physics, .receivesLighting])
        }
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        }
        arView.session.run(config)

        let coaching = ARCoachingOverlayView()
        coaching.session = arView.session
        coaching.goal = .horizontalPlane
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.addSubview(coaching)

        do {
            let model = try Entity.loadModel(contentsOf: modelURL)
            // Rest the model's base on the floor, and give a collidable container
            // the model's footprint so gestures work.
            let bounds = model.visualBounds(relativeTo: nil)
            model.position = [-bounds.center.x, -bounds.min.y, -bounds.center.z]
            let container = ModelEntity()
            container.addChild(model)
            container.collision = CollisionComponent(shapes: [
                ShapeResource.generateBox(size: bounds.extents).offsetBy(translation: [0, bounds.extents.y / 2, 0]),
            ])
            let anchor = AnchorEntity(.plane(.horizontal, classification: .any, minimumBounds: [0.3, 0.3]))
            anchor.addChild(container)
            arView.scene.addAnchor(anchor)
            arView.installGestures([.translation, .rotation], for: container) // no scaling: stays true size
        } catch {
            print("Failed to load model: \(error)")
        }
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
