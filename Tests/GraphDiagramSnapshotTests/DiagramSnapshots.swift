#if os(macOS)
    import DiagramGallery
    import SnapshotTesting
    import SwiftUI
    import Testing

    @MainActor
    struct DiagramSnapshots {
        @Test(arguments: DiagramExample.allCases)
        func diagram(_ example: DiagramExample) throws {
            guard #available(macOS 13, *) else { return }
            let content =
                GalleryDiagram(example)
                .environment(\.locale, Locale(identifier: "en_US"))
                .environment(\.colorScheme, .light)
                .environment(\.displayScale, 2)
                .tint(Color.indigo)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.nsImage)
            // ImageRenderer can vary antialiased pixels by a color level between runs.
            // Compare every pixel, allowing a Delta E of 2.
            assertSnapshot(of: image, as: .image(perceptualPrecision: 0.98), named: example.rawValue, testName: "diagram")
        }
    }
#endif
