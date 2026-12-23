// snippet.hide
#if canImport(AppKit) && canImport(SwiftUI)
    import AppKit
    // snippet.show
    import Graphs
    import GraphsUI
    import SwiftUI

    @available(macOS 13, iOS 16, *)
    struct ModuleDiagram: View {
        let modules = InlineGraph(edges: [
            ("App", "Profile"), ("App", "Feed"), ("App", "Settings"), ("Profile", "Images"), ("Profile", "Network"),
            ("Feed", "Player"), ("Feed", "Network"), ("Player", "Images"), ("Images", "Storage"), ("Settings", "Storage"),
            ("Network", "Core"), ("Storage", "Core"),
        ])
        var selection = "Player"

        var body: some View {
            // The selected module and everything it needs.
            let needed = Set(modules.reachableVertices(from: selection))
            GraphDiagram(modules)
                .graphVertexStyle { CardStyle(isHighlighted: needed.contains($0)) }
                .graphEdgeStyle { edge in .line(needed.contains(edge.source) ? Color.orange : .gray, arrowhead: .triangle()) }
                .graphDiagramStyle(.layered(toward: .trailing, spreadsLines: true))
        }
    }

    /// A card with the name of a module and the number of modules that import it.
    @available(macOS 13, iOS 16, *)
    struct CardStyle: GraphVertexStyle {
        var isHighlighted = false

        func makeBody(configuration: Configuration) -> some View {
            VStack(alignment: .leading) {
                configuration.label.bold()
                Text("Used by \(configuration.incomingCount)").font(.caption).opacity(0.7)
            }
            .padding(10)
            .background(isHighlighted ? Color.orange.opacity(0.25) : .gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
        }
    }
    // snippet.hide

    if #available(macOS 13, *) {
        let renderer = ImageRenderer(content: ModuleDiagram().padding().background(.white).environment(\.colorScheme, .light))
        renderer.scale = 2
        guard let image = renderer.cgImage else { fatalError("There is no picture") }
        precondition(image.width > image.height)
        if let path = CommandLine.arguments.dropFirst().first {
            try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        } else {
            print("Pass a file name to save the picture: swift run DrawInSwiftUI modules.png")
        }
    }
#else
    print("This example needs SwiftUI on a Mac")
#endif
