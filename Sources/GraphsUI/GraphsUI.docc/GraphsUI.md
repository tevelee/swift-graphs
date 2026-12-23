# ``GraphsUI``

Draw a graph in SwiftUI.

## Overview

``GraphDiagram`` takes a graph from the Graphs library and puts it on the screen:

```swift
import Graphs
import GraphsUI
import SwiftUI

struct ModuleDiagram: View {
    let modules = InlineGraph(edges: [("App", "Feed"), ("App", "Profile"), ("Feed", "Core"), ("Profile", "Core")])

    var body: some View {
        GraphDiagram(modules)
    }
}
```

A diagram consists of three kinds of styles, which work like the style of a button. Each one gets a configuration and returns a view:

| Style | Gets | Built in |
| --- | --- | --- |
| ``GraphVertexStyle`` | The label and action of a vertex | `.bordered`, `.filled`, `.circle`, `.plain` |
| ``GraphEdgeStyle`` | The line, label and action of an edge | `.line` |
| ``GraphDiagramStyle`` | All vertices and edges as views | `.layered`, `.circular`, `.fixed` |

Set a style on a diagram or on any view around it. To make the look depend on your data, pass a closure instead:

```swift
GraphDiagram(modules)
    .graphVertexStyle { module in .filled(module == selection ? Color.orange : .gray.opacity(0.2)) }
```

### Put a diagram together

A diagram style puts vertices into any container. Edges go behind or in front of them, and find their vertices by themselves:

```swift
struct ColumnStyle: GraphDiagramStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 40) { configuration.vertices }
            .graphBackground { _ in configuration.edges }
    }
}
```

The built-in styles have the same structure. They only replace the stack with a ``GraphLayout``, which computes positions from the edges:

```swift
configuration.vertices.arranged(by: .layered(toward: .trailing))
    .graphBackground { _ in configuration.edges }
```

Each of the smaller parts can be your own, too:

| To change | Use |
| --- | --- |
| Where vertices go, and which way lines take around them | ``GraphLayout`` |
| The way of a line from one point to the next | ``GraphLineRouting`` |
| The mark at the end of a line | ``GraphArrowhead`` |
| The shape at which lines end | `graphOutline` with any `Shape` |
| What is behind or in front of a diagram | `graphBackground` and `graphOverlay` with a ``GraphProxy`` |

## Topics

### Drawing a graph

- ``GraphDiagram``

### Putting a diagram together

- ``GraphDiagramStyle``
- ``GraphDiagramStyleConfiguration``
- ``ArrangedGraphDiagramStyle``
- ``GraphProxy``

### Computing positions

- ``GraphLayout``
- ``GraphPlacement``
- ``GraphRoute``
- ``LayeredGraphLayout``
- ``CircularGraphLayout``
- ``FixedGraphLayout``

### Styling vertices

- ``GraphVertexStyle``
- ``GraphVertexStyleConfiguration``
- ``BorderedGraphVertexStyle``
- ``FilledGraphVertexStyle``
- ``CircleGraphVertexStyle``
- ``PlainGraphVertexStyle``

### Styling edges

- ``GraphEdgeStyle``
- ``GraphEdgeStyleConfiguration``
- ``LineGraphEdgeStyle``
- ``GraphLine``
- ``GraphArrowhead``

### Leading lines from point to point

- ``GraphLineRouting``
- ``GraphLineRoutingConfiguration``
- ``CurvedGraphLineRouting``
- ``StraightGraphLineRouting``
- ``SteppedGraphLineRouting``
- ``ArcGraphLineRouting``
