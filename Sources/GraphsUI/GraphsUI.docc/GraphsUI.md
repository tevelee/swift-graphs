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

You can change every part of the picture:

| To change | Use |
| --- | --- |
| What a vertex or an edge says | The `vertex` and `edge` closures of the diagram |
| Where vertices go | ``GraphArrangement`` |
| What surrounds a label | ``GraphVertexStyle`` |
| How edges look | ``GraphEdgeStyle``, ``GraphLineRouting`` and ``GraphArrowhead`` |
| The whole look, under one name | ``GraphDiagramStyle`` |
| What is behind or in front of the diagram | `graphBackground` and `graphOverlay` with a ``GraphProxy`` |

Styles work like the styles of a button. Set one on a diagram or on any view around it, and write your own with `makeBody(configuration:)`. To
make the look depend on your data, pass a closure instead:

```swift
GraphDiagram(modules)
    .graphVertexStyle { module in .filled(module == selection ? Color.orange : .gray.opacity(0.2)) }
```

## Topics

### Drawing a graph

- ``GraphDiagram``
- ``GraphArrangement``
- ``GraphPlacement``

### Styling vertices

- ``GraphVertexStyle``
- ``GraphVertexStyleConfiguration``
- ``GraphVertexOutline``
- ``BorderedGraphVertexStyle``
- ``FilledGraphVertexStyle``
- ``CircleGraphVertexStyle``
- ``PlainGraphVertexStyle``

### Styling edges

- ``GraphEdgeStyle``
- ``GraphEdgeStyleConfiguration``
- ``LineGraphEdgeStyle``
- ``GraphLine``
- ``GraphLineRouting``
- ``GraphArrowhead``

### Styling a whole diagram

- ``GraphDiagramStyle``
- ``GraphDiagramStyleConfiguration``
- ``GraphProxy``
