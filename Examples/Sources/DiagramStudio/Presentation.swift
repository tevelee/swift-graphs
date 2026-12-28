import GraphsSwiftUI
import SwiftUI

struct Presentation {
    enum Arrangement: String, CaseIterable {
        case automatic, horizontal, vertical, tree, radial, circular, concentric, grid
        case force = "Force directed"
        case bipartite, timeline, swimlane, clustered
    }

    enum VertexStyle: String, CaseIterable {
        case automatic, capsule, circle, flowchart, plain
    }

    enum Order: String, CaseIterable {
        case original, alphabetical
        case crossings = "Reduce crossings"
    }

    var arrangement = Arrangement.horizontal
    var spacing: CGFloat = 66
    var alignment = UnitPoint.center
    var order = Order.original
    var reverse = false
    var style = VertexStyle.automatic
    var dashed = false
    var routing = GraphEdgeRouting.curved
    var arrow = GraphArrowhead.filled
    var color = Color.indigo
    var labels = false
    var snap = false
    var guides = false
    var gridSpacing: CGFloat = 20

    func layout(for names: [String]) -> GraphDiagramLayout<String> {
        guard let root = names.first else { return .automatic }
        let indices = Dictionary(uniqueKeysWithValues: names.enumerated().map { ($1, $0) })
        let base: GraphDiagramLayout<String> =
            switch arrangement {
                case .automatic: .automatic
                case .horizontal: .layered()
                case .vertical: .layered(axis: .vertical)
                case .tree: .tree(root: root)
                case .radial: .radial(root: root)
                case .circular: .circular()
                case .concentric: .concentric()
                case .grid: .grid(columns: 3)
                case .force: .forceDirected()
                case .bipartite: .bipartite()
                case .timeline: .timeline { indices[$0, default: 0] / 2 }
                case .swimlane: .swimlane { indices[$0, default: 0] % 2 }
                case .clustered: .clustered(by: { indices[$0, default: 0] / 3 }, outer: .layered(spacing: spacing), layout: { _ in .grid(columns: 1) })
            }
        var layout = base.spacing(spacing).siblingSpacing(spacing).alignment(alignment)
        switch order {
            case .original: break
            case .alphabetical: layout = layout.ordered(by: <)
            case .crossings: layout = layout.minimizeCrossings()
        }
        return reverse ? layout.reversed() : layout
    }
}

extension GraphArrowhead {
    fileprivate static let bar = GraphArrowhead(shaftEnd: 0.5) { rect in
        Path(rect.insetBy(dx: rect.width * 0.4, dy: 0))
    }

    fileprivate var title: String {
        switch self {
            case .filled: "Filled triangle"
            case .hollowTriangle: "Hollow triangle"
            case .open: "Open"
            case .chevron: "Chevron"
            case .diamond: "Filled diamond"
            case .hollowDiamond: "Hollow diamond"
            case .circle: "Filled circle"
            case .hollowCircle: "Hollow circle"
            case .halfCircle: "Half circle"
            case .none: "None"
            case .bar: "Bar"
            default: "Custom"
        }
    }
}

struct AppearanceInspector: View {
    @Binding var settings: Presentation

    var body: some View {
        Form {
            Section("Layout") {
                Picker("Arrange", selection: $settings.arrangement) {
                    ForEach(Presentation.Arrangement.allCases, id: \.self) { item in
                        Text(item.rawValue.capitalized).tag(item)
                    }
                }
                if settings.arrangement != .force {
                    Slider(value: $settings.spacing, in: 14 ... 122, step: 2) { Text("Spacing") }
                        .help("\(Int(settings.spacing)) points")
                }
                if [.automatic, .horizontal, .vertical, .grid].contains(settings.arrangement) {
                    Picker("Align", selection: $settings.alignment) {
                        Text("Start").tag(UnitPoint.topLeading)
                        Text("Center").tag(UnitPoint.center)
                        Text("End").tag(UnitPoint.bottomTrailing)
                    }
                    Picker("Order", selection: $settings.order) {
                        ForEach(Presentation.Order.allCases, id: \.self) { item in
                            Text(item.rawValue.capitalized).tag(item)
                        }
                    }
                }
                Toggle("Reverse", isOn: $settings.reverse)
            }

            Section("Appearance") {
                Picker("Vertices", selection: $settings.style) {
                    ForEach(Presentation.VertexStyle.allCases, id: \.self) { style in
                        Text(style.rawValue.capitalized).tag(style)
                    }
                }
                Picker("Routing", selection: $settings.routing.animation(.easeInOut(duration: 0.45))) {
                    Text("Direct").tag(GraphEdgeRouting.direct)
                    Text("Curved").tag(GraphEdgeRouting.curved)
                    Text("Orthogonal").tag(GraphEdgeRouting.orthogonal)
                }
                Picker("Arrow", selection: $settings.arrow) {
                    ForEach(GraphArrowhead.allCases + [.bar], id: \.self) { arrow in
                        Text(arrow.title).tag(arrow)
                    }
                }
                ColorPicker("Tint", selection: $settings.color, supportsOpacity: false)
                Toggle("Dashed edges", isOn: $settings.dashed)
                Toggle("Number edges", isOn: $settings.labels)
            }

            Section("Dragging") {
                Toggle("Alignment guides", isOn: $settings.guides)
                Toggle("Snap to grid", isOn: $settings.snap)
                if settings.snap {
                    Stepper("Grid · \(Int(settings.gridSpacing)) pt", value: $settings.gridSpacing, in: 8 ... 48, step: 4)
                }
            }
            Button("Restore defaults") { settings = Presentation() }
        }
        .formStyle(.grouped)
        .frame(width: 266)
    }
}

extension View {
    @ViewBuilder
    func vertices(_ style: Presentation.VertexStyle) -> some View {
        switch style {
            case .automatic: self
            case .capsule: graphVertexStyle(.capsule)
            case .circle: graphVertexStyle(.circle)
            case .flowchart: graphVertexStyle(FlowchartGraphDiagramStyle())
            case .plain: graphVertexStyle(PlainGraphDiagramStyle())
        }
    }

    @ViewBuilder
    func edges(dashed: Bool) -> some View {
        if dashed { graphEdgeStyle(.dashed) } else { self }
    }
}
