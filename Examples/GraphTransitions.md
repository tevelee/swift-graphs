# Animating a SwiftUI graph diagram

Use SwiftUI's `withAnimation` when you change the graph or its layout. Keep the same `GraphDiagram` in the view hierarchy. SwiftUI can move existing vertices to their new positions and apply separate transitions to inserted and removed vertices and edges.

## Add a review step

This workflow starts with a direct route to publication. Turn on review to replace that route with two connections through a new vertex. The existing vertices keep their identities. Change the layout to move the same vertices between a row and a circle.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

struct PublishingWorkflow: View {
    @State private var review = false
    @State private var circular = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let edges = review
            ? [("Draft", "Review"), ("Review", "Publish"), ("Publish", "Archive")]
            : [("Draft", "Publish"), ("Publish", "Archive")]
        let workflow = InlineGraph(edges: edges)
        let layout: GraphDiagramLayout<String> = circular
            ? .circular(spacing: 48)
            : .layered(spacing: 40)
        let animation: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.4)

        VStack(spacing: 24) {
            GraphDiagram(workflow, layout: layout)
                .graphVertexTransition(.scale.combined(with: .opacity))
                .graphEdgeTransition(.draw)
            HStack {
                Button(review ? "Skip review" : "Require review") {
                    withAnimation(animation) { review.toggle() }
                }
                Button(circular ? "Arrange in a row" : "Arrange in a circle") {
                    withAnimation(animation) { circular.toggle() }
                }
            }
        }
    }
}
```

Both modifiers accept a SwiftUI `AnyTransition`. The default is `.opacity`. Use `.identity` for immediate insertion and removal. Transitions take their timing from the enclosing animation. Changing layout alone preserves the elements and updates their geometry.

`.draw` traces a connection from its source to its destination. The label appears near the midpoint and the arrowhead appears near the end. Removing the edge reverses the effect. Built-in styles use the shared stroke helper. In a custom edge style, use `configuration.stroke(_:style:showsArrowhead:)` to participate in the draw transition. A style that paints its own path can use a general transition such as `.opacity`.

## Keep parallel connections distinct

The diagram identifies a vertex by its descriptor. An edge with a hashable descriptor keeps its view even when other edges move in the list. Repeated equal descriptors match in occurrence order, so two equal inline edges each have a view. For other edge types, the diagram matches ordered source and destination pairs in occurrence order.

Use distinct hashable descriptors for parallel services that can change order, such as local and express trains. A [keyed graph](../Sources/Graphs/GraphImplementations/KeyedGraph.swift) gives each service a distinct descriptor. Retain the graph as it changes so surviving services keep those descriptors.
