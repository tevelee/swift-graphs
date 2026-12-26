#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    private enum StateKind: VertexProperty {
        case start, ordinary, end

        static let defaultValue = StateKind.ordinary

        @available(macOS 13, *)
        var outline: AnyShape {
            switch self {
                case .start, .end: AnyShape(Circle())
                case .ordinary: AnyShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private enum Trigger: EdgeProperty {
        static let defaultValue = ""
    }

    @available(macOS 13, *)
    private struct StateSymbol<Content: View>: View {
        let kind: StateKind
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

    @available(macOS 13, *)
    private struct Recorder: View {
        enum Phase: String { case ready, recording, paused, saved }

        @Binding var current: Phase
        let kinds = DictionaryPropertyMap<Phase, StateKind>([.ready: .start, .saved: .end], defaultValue: .ordinary)
        let transitions = KeyedGraph<Phase, NoValue, String> {
            (.ready, .recording, "Record")
            (.recording, .paused, "Pause")
            (.paused, .recording, "Resume")
            (.paused, .saved, "Save")
        }

        var body: some View {
            VStack(spacing: 28) {
                GraphDiagram(transitions, layout: .layered(spacing: 98)) { phase in
                    let active = phase == current
                    StateSymbol(kind: kinds[phase], color: active ? .pink : .secondary) {
                        Label(phase.rawValue.capitalized, systemImage: phase == .recording ? "waveform" : "pause.fill")
                            .font(.headline).foregroundStyle(active ? Color.pink : .primary)
                    }
                } edge: { edge in
                    Text(transitions[edge])
                }
                .vertexShape { kinds[$0].outline }
                .edgeTint { $0.source == current ? .pink : nil }
                .graphDiagramStyle(.plain)

                HStack(spacing: 12) {
                    ForEach(transitions.outgoingEdges(of: current), id: \.self) { edge in
                        Button {
                            current = edge.destination
                        } label: {
                            Text(transitions[edge]).font(.callout.bold())
                                .frame(width: 88, height: 30)
                                .background(Color.pink.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    if kinds[current] == .end {
                        Label("Saved", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
            }
        }
    }

    @available(macOS 13, *)
    extension GalleryDiagram {
        var recordingSession: some View {
            ExampleState(Recorder.Phase.paused) { current in
                Panel("Voice memo", subtitle: "Pause the recording to save or resume") {
                    Recorder(current: current)
                }
            }
        }

        var passcode: some View {
            Panel("Locker keypad", subtitle: "The third incorrect PIN locks the keypad") {
                let keypad = makeKeypad()
                let kinds = keypad.vertexMap(of: StateKind.self)
                let events = keypad.edgeMap(of: Trigger.self)
                GraphDiagram(keypad, layout: .layered(spacing: 122, siblingSpacing: 108)) { state in
                    StateSymbol(kind: kinds[state], color: .indigo) {
                        VStack(spacing: 6) {
                            Text("Enter PIN").bold()
                            HStack(spacing: 5) {
                                ForEach(0 ..< 4) { _ in
                                    Circle().fill(.indigo).frame(width: 6, height: 6)
                                }
                            }
                        }
                    }
                } edge: { transition in
                    Text(events[transition]).fontWeight(.medium)
                }
                .vertexShape { kinds[$0].outline }
                .graphDiagramStyle(.plain)
            }
        }

        private func makeKeypad() -> AdjacencyList {
            var graph = AdjacencyList()
            let start = graph.addVertex { $0[StateKind.self] = .start }
            let entry = graph.addVertex()
            let open = graph.addVertex { $0[StateKind.self] = .end }
            let locked = graph.addVertex { $0[StateKind.self] = .end }
            graph.addEdge(from: start, to: entry) { $0[Trigger.self] = "Wake" }
            graph.addEdge(from: entry, to: entry) { $0[Trigger.self] = "Retry" }
            graph.addEdge(from: entry, to: open) { $0[Trigger.self] = "Unlock" }
            graph.addEdge(from: entry, to: locked) { $0[Trigger.self] = "Lock out" }
            return graph
        }

        var trainDoor: some View {
            Panel("Carriage 4", subtitle: "Door B · An obstruction reverses the motor", dark: true) {
                let door = KeyedGraph<Int, NoValue, String> {
                    (0, 1, "Release")
                    (1, 2, "Fully open")
                    (2, 3, "Timeout")
                    (3, 0, "Latched")
                    (3, 1, "Obstruction")
                }
                let names = ["Closed", "Opening", "Open", "Closing"]
                let centers = [CGPoint(x: 0, y: 92), CGPoint(x: 184, y: 0), CGPoint(x: 368, y: 92), CGPoint(x: 184, y: 184)]
                GraphDiagram(door, layout: .positioned { centers[$0] }) { state in
                    HStack(spacing: 6) {
                        Circle().fill(state == 3 ? Color.orange : .cyan).frame(width: 7, height: 7)
                        Text(names[state].uppercased()).font(.callout.monospaced().bold())
                    }
                } edge: { edge in
                    Text(door[edge])
                }
                .vertexTint { $0 == 3 ? .orange : .cyan }
                .edgeTint { $0.source == 3 && $0.destination == 1 ? .orange : nil }
                .graphDiagramStyle(.compact)
            }
        }

        var parcelLocker: some View {
            Panel("Parcel pickup", subtitle: "Use the code or scan the QR before the deadline") {
                let locker = KeyedGraph<String, NoValue, String> {
                    ("Empty", "Reserved", "Deposit")
                    ("Reserved", "Collected", "QR scan")
                    ("Reserved", "Collected", "Code")
                    ("Reserved", "Returned", "72 hours")
                }
                GraphDiagram(locker, layout: .layered(spacing: 116, siblingSpacing: 68)) { state in
                    Text(state).font(.body.weight(.medium))
                } edge: { transition in
                    Text(locker[transition])
                }
                .vertexTint { $0 == "Collected" ? .green : $0 == "Returned" ? .orange : .indigo }
                .graphDiagramStyle(.flowchart)
                .graphEdgeRouting(.direct)
            }
        }

        var readingTimer: some View {
            Panel("Reading goal", subtitle: "18 of 25 minutes · Pauses do not count", dark: true) {
                let timer = KeyedGraph<String, NoValue, String> {
                    ("Reading", "Paused", "Pause")
                    ("Paused", "Reading", "Resume")
                    ("Reading", "Complete", "25 min")
                }
                GraphDiagram(timer, layout: .layered(axis: .vertical, spacing: 98, siblingSpacing: 104)) { state in
                    if state == "Reading" {
                        ZStack {
                            Circle().strokeBorder(Color.mint.opacity(0.16), lineWidth: 6)
                            Circle().inset(by: 3).trim(from: 0, to: 18.0 / 25)
                                .stroke(.mint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack(spacing: 2) {
                                Text("18:00").font(.title2.monospacedDigit().bold())
                                Text(state).font(.caption).foregroundStyle(.mint)
                            }
                        }
                        .frame(width: 104, height: 104)
                    } else {
                        Label(state, systemImage: state == "Paused" ? "pause.fill" : "checkmark")
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(.white.opacity(0.1), in: Capsule())
                    }
                } edge: { event in
                    Text(timer[event])
                }
                .vertexShape { _ in Capsule() }
                .edgeTint { $0.destination == "Complete" ? .mint : nil }
                .graphDiagramStyle(.plain)
            }
        }

        var espressoCycle: some View {
            Panel("Double espresso", subtitle: "A 36 g shot from 18 g of coffee") {
                let cycle = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 0)])
                let phases = ["Ready", "Preinfuse", "Extract", "Flush"]
                let readings = ["93 °C", "5 sec", "36 g", "2 sec"]
                GraphDiagram(cycle, layout: .layered(spacing: 42)) { phase in
                    VStack(spacing: 5) {
                        Text(phases[phase]).font(.system(size: 16, weight: .semibold, design: .serif))
                        Text(readings[phase]).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                .vertexTint { $0 == 2 ? .orange : .brown }
                .edgeTint { $0.source == 1 ? .orange : nil }
                .graphDiagramStyle(.network)
            }
        }
    }
#endif
