#if canImport(SwiftUI)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct StateMachineTests {
        private enum Kind { case start, ordinary, end }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func callerOwnedKindsDetermineTheMeasuredStateViews() {
            let transitions = InlineGraph(edges: [(0, 1), (1, 2)])
            var kinds = DictionaryPropertyMap<Int, Kind>([0: .start, 2: .end], defaultValue: .ordinary)

            func measure(_ roles: DictionaryPropertyMap<Int, Kind>) -> CGSize {
                let diagram = GraphDiagram(transitions, layout: .layered(spacing: 20)) { state in
                    switch roles[state] {
                        case .start: Circle().frame(width: 12, height: 12)
                        case .ordinary: RoundedRectangle(cornerRadius: 8).frame(width: 80, height: 36)
                        case .end: Circle().strokeBorder(lineWidth: 2).frame(width: 20, height: 20)
                    }
                }
                .graphDiagramStyle(.plain)
                var result = CGSize.zero
                ImageRenderer(content: diagram).render { size, _ in result = size }
                return result
            }

            #expect(measure(kinds) == CGSize(width: 12 + 80 + 20 + 40, height: 36))
            // The same sink can represent an ordinary state in a partial diagram.
            kinds[2] = .ordinary
            #expect(measure(kinds) == CGSize(width: 12 + 80 + 80 + 40, height: 36))
        }
    }
#endif
