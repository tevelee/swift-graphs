#  State machines in SwiftUI

In a [graph diagram](GraphDiagrams.md), a vertex represents a state and a directed edge represents a transition. The app supplies the state kinds, the views that draw them and the current state. The same graph can supply both the arrows in a diagram and the actions available to the user.

## Pause a recording

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.recordingSession.png" width="620" alt="Voice memo paused with Resume and Save highlighted on the diagram and offered as buttons">

Each phase has a stable key. The caller-owned property map marks the initial and final phases. Every other phase gets the default kind. Each transition carries its button title.

```swift
import Graphs
import GraphsSwiftUI
import SwiftUI

enum Phase { case ready, recording, paused, saved }
enum Kind { case start, ordinary, end }

struct VoiceMemo: View {
    @State private var current = Phase.ready
    let kinds = DictionaryPropertyMap<Phase, Kind>(
        [.ready: .start, .saved: .end], defaultValue: .ordinary
    )
    let transitions = KeyedGraph<Phase, NoValue, String> {
        (.ready, .recording, "Record")
        (.recording, .paused, "Pause")
        (.paused, .recording, "Resume")
        (.paused, .saved, "Save")
    }

    var body: some View {
        VStack(spacing: 24) {
            GraphDiagram(transitions, layout: .layered(spacing: 98)) { phase in
                StateSymbol(kind: kinds[phase], color: phase == current ? .pink : .secondary) {
                    let paused = phase == .paused
                    Label(paused ? "Paused" : "Recording", systemImage: paused ? "pause.fill" : "waveform")
                        .font(.headline)
                }
            } edge: { edge in
                Text(transitions[edge])
            }
            .vertexShape { kinds[$0].outline }
            .edgeTint { $0.source == current ? .pink : nil }
            .graphDiagramStyle(.plain)

            HStack {
                ForEach(transitions.outgoingEdges(of: current), id: \.self) { edge in
                    Button(transitions[edge]) { current = edge.destination }
                }
                if kinds[current] == .end {
                    Label("Saved", systemImage: "checkmark.circle.fill")
                }
            }
        }
    }
}
```

With `.graphDiagramStyle(.plain)`, the app draws the whole vertex. A filled circle marks the start and a ring around a dot marks the end. Use the same outline for drawing and for `.vertexShape` so arrows meet the visible boundary even on a diagonal.

```swift
extension Kind {
    var outline: AnyShape {
        switch self {
        case .start, .end: AnyShape(Circle())
        case .ordinary: AnyShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

struct StateSymbol<Content: View>: View {
    let kind: Kind
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        switch kind {
        case .start:
            Circle().fill(color).frame(width: 14, height: 14)
                .accessibilityLabel("Start")
        case .ordinary:
            content
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(color.opacity(0.1), in: kind.outline)
                .overlay { kind.outline.stroke(color, lineWidth: 1.5) }
        case .end:
            Circle().fill(color).padding(5)
                .overlay { Circle().strokeBorder(color, lineWidth: 2) }
                .frame(width: 24, height: 24)
                .accessibilityLabel("End")
        }
    }
}
```

Choose **Record**, then **Pause**. The outgoing edges of `.paused` now offer **Resume** and **Save**. Saving enters a final state with no outgoing edges. Keep `current` separate from the diagram’s optional `selection` binding so inspecting a vertex can never advance the recording.

## Read a typed property from the graph

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.passcode.png" width="438" alt="A PIN entry state with a retry loop and two separate final markers for unlocking and locking out">

The keypad stores the kind in an adjacency list. Make `Kind` a property key and use `vertexMap(of:)` to read it by descriptor. The entry state gets the default. Both possible outcomes get a final marker. The app tracks the number of failed attempts and decides when to take the lockout transition.

```swift
extension Kind: VertexProperty {
    static let defaultValue = Kind.ordinary
}

func makeKeypad() -> AdjacencyList {
    var graph = AdjacencyList()
    let start = graph.addVertex { $0[Kind.self] = .start }
    let entry = graph.addVertex()
    let open = graph.addVertex { $0[Kind.self] = .end }
    let locked = graph.addVertex { $0[Kind.self] = .end }
    graph.addEdge(from: start, to: entry)
    graph.addEdge(from: entry, to: entry)
    graph.addEdge(from: entry, to: open)
    graph.addEdge(from: entry, to: locked)
    return graph
}

struct Keypad: View {
    let keypad = makeKeypad()

    var body: some View {
        let kinds = keypad.vertexMap(of: Kind.self)
        GraphDiagram(keypad, layout: .layered(spacing: 122, siblingSpacing: 108)) { state in
            StateSymbol(kind: kinds[state], color: .indigo) {
                Text("Enter PIN").bold()
            }
        }
        .vertexShape { kinds[$0].outline }
        .graphDiagramStyle(.plain)
    }
}
```

A property map made from a value-type graph captures the graph at that point. Recreate the map after editing the properties. The [complete keypad example](../Tests/GraphDiagramSnapshotTests/StateMachineExamples.swift) also uses an edge property for each trigger.

## More transition patterns

### Reverse direction

An obstruction sends a closing train door back to Opening. The diagram places the four states around the reversal so its label has room in the center.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.trainDoor.png" width="503" alt="A door moving between Closed, Opening, Open and Closing with an obstruction arrow back to Opening">

### Distinguish events with the same outcome

Scanning a QR code and entering a pickup code both collect a parcel. A keyed graph gives the two parallel edges distinct descriptors so each keeps its own label.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.parcelLocker.png" width="551" alt="Two arrows to Collected for scanning and code entry, and a separate timeout arrow to Returned">

### Show live progress inside a state

The reading timer uses a circular progress ring for Reading and capsules for Paused and Complete. Each direction between Reading and Paused has its own trigger.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.readingTimer.png" width="371" alt="Reading timer showing eighteen minutes, with pause, resume and completion transitions">

### Return to the beginning

The espresso machine returns to Ready after flushing. A layered layout routes the return edge above the intermediate phases.

<img src="../Tests/GraphDiagramSnapshotTests/__Snapshots__/DiagramSnapshots/diagram.espressoCycle.png" width="509" alt="Ready, Preinfuse, Extract and Flush in a row with a return arrow to Ready">
