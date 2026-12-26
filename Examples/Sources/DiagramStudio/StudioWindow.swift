import DiagramGallery
import SwiftUI

struct StudioWindow: View {
    private enum Page: Hashable {
        case editor
        case gallery(DiagramExample)
    }

    @State private var page: Page? = .editor
    @State private var search = ""
    @State private var workspace = Workspace()
    @State private var revision = 0

    private var examples: [DiagramExample] {
        DiagramExample.allCases.filter { example in
            search.isEmpty || [example.title, example.section, example.rawValue].contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }

    private static let orderedSections: [String] = DiagramExample.allCases.reduce(into: []) { sections, item in
        if !sections.contains(item.section) { sections.append(item.section) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                Label("Playground", systemImage: "point.3.connected.trianglepath.dotted")
                    .tag(Page.editor)
                let sections = Dictionary(grouping: examples, by: \.section)
                ForEach(Self.orderedSections.filter { sections[$0] != nil }, id: \.self) { section in
                    Section(section) {
                        ForEach(sections[section] ?? [], id: \.self) { example in
                            Text(example.title).tag(Page.gallery(example))
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .sidebar, prompt: "Search examples")
            .navigationSplitViewColumnWidth(min: 168, ideal: 212, max: 300)
        } detail: {
            if case .gallery(let example) = page {
                GeometryReader { geometry in
                    ScrollView([.horizontal, .vertical]) {
                        GalleryDiagram(example)
                            .fixedSize()
                            .environment(\.colorScheme, .light)
                            .tint(.indigo)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(36)
                            .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                    }
                }
                .id(example)
                .id(revision)
                .navigationTitle(example.title)
                .toolbar {
                    Button("Reset example", systemImage: "arrow.counterclockwise") { revision += 1 }
                    Button("Playground", systemImage: "slider.horizontal.3") { page = .editor }
                }
            } else {
                Playground(workspace: $workspace)
                    .navigationTitle("Playground")
            }
        }
    }
}

extension DiagramExample {
    fileprivate var title: String {
        switch self {
            case .recordingSession: "Voice memo"
            case .lightingGrid: "Portrait lighting"
            case .mixingDesk: "Live mix"
            case .deliveryHistory: "Courier route"
            case .apiRegions: "API request latency"
            case .passcode: "Locker keypad"
            case .freightHubs: "Freight transfer"
            case .baggageBelts: "Baggage reclaim"
            default:
                rawValue.reduce(into: "") { result, letter in
                    if letter.isUppercase { result.append(" ") }
                    result.append(result.isEmpty ? letter.uppercased() : letter.lowercased())
                }
        }
    }
}
