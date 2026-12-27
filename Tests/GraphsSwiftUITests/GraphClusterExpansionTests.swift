#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct GraphClusterExpansionTests {
        private final class Input: VertexListGraph, EdgeListGraph, BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 2), (1, 3), (2, 2), (2, 0)])
            var rows: [Int] = []
            var incomingRows: [Int] = []
            var destinationReads = 0

            func vertices() -> [Int] { [2, 0, 1, 2, 0, 3] }
            func edges() -> [EdgeDescriptor] { Array(graph.edges()) }
            func source(of edge: EdgeDescriptor) -> Int? { edge.source }
            func destination(of edge: EdgeDescriptor) -> Int? {
                destinationReads += 1
                return edge.destination
            }
            func incomingEdges(of vertex: Int) -> [EdgeDescriptor] {
                defer { incomingRows.append(vertex) }
                return incomingRows.contains(vertex) ? [] : graph.edges().filter { $0.destination == vertex }
            }

            func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
                defer { rows.append(vertex) }
                return rows.contains(vertex) ? [] : Array(graph.outgoingEdges(of: vertex))
            }
        }

        @Test func repeatedVerticesBelongToTheirGroupOnce() {
            let input = Input()
            var grouped: [Int] = []
            let view = GraphClusterProjection(
                input,
                groupedBy: { vertex in
                    grouped.append(vertex)
                    return vertex / 2
                },
                expanded: [1]
            )
            #expect(grouped == [2, 0, 1, 3])
            #expect(view.vertices() == [.member(2, group: 1), .summary(0), .member(3, group: 1)])
            #expect(view.members(of: 0) == [0, 1])
            #expect(view.members(of: 1) == [2, 3])
            #expect(view.outgoingEdges(of: .summary(0)).map(\.destination) == [2, 2, 3])
            #expect(input.rows == [0, 1])
        }

        @Test func hiddenVerticesLeaveTheVisibleRowsUnread() {
            let input = Input()
            let view = GraphClusterProjection(input, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.outgoingEdges(of: .member(0, group: 0)).isEmpty)
            #expect(view.outgoingEdges(of: .summary(1)).isEmpty)
            #expect(view.outgoingEdges(of: .member(2, group: 0)).isEmpty)
            #expect(view.outgoingEdges(of: .member(9, group: 1)).isEmpty)
            #expect(input.rows.isEmpty)
            #expect(view.outgoingEdges(of: .summary(0)).map(\.destination) == [2, 2, 3])
            #expect(view.outgoingEdges(of: .member(2, group: 1)).map(\.destination) == [2, 0])
            #expect(input.rows == [0, 1, 2])
        }

        @Test func adjacencyReadsEachVisibleRowOnce() {
            func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
                Array(graph.adjacentVertices(of: vertex))
            }

            let input = Input()
            let view = GraphClusterProjection(input, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(neighbors(view, of: .member(0, group: 0)).isEmpty)
            #expect(neighbors(view, of: .summary(1)).isEmpty)
            #expect(neighbors(view, of: .member(2, group: 0)).isEmpty)
            #expect(input.rows.isEmpty)
            #expect(neighbors(view, of: .summary(0)) == [.member(2, group: 1), .member(2, group: 1), .member(3, group: 1)])
            #expect(neighbors(view, of: .member(2, group: 1)) == [.member(2, group: 1), .summary(0)])
            #expect(input.rows == [0, 1, 2])
            #expect(input.destinationReads == 6)
        }

        @Test func reverseTraversalUsesOnlyVisibleIncomingRows() {
            let input = Input()
            let view = GraphClusterProjection(input, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.incomingEdges(of: .member(1, group: 0)).isEmpty)
            #expect(view.incomingEdges(of: .summary(1)).isEmpty)
            #expect(view.incomingEdges(of: .member(2, group: 0)).isEmpty)
            #expect(input.incomingRows.isEmpty)
            #expect(view.incomingEdges(of: .summary(0)).map(\.source) == [2])
            let back = view.reversed()
            #expect(Array(back.adjacentVertices(of: .member(2, group: 1))) == [.summary(0), .summary(0), .member(2, group: 1)])
            #expect(input.incomingRows == [0, 1, 2])
            #expect(input.rows.isEmpty)
        }

        @Test func arrivalsFollowMemberOrderAndRetainParallelEdges() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 2)
                (2, 1, 7)
                (2, 0, 3)
                (2, 0, 4)
            }
            let view = GraphClusterProjection(graph, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.members(of: 0) == [0, 1])
            let arrivals = view.incomingEdges(of: .summary(0))
            #expect(arrivals.map(view.costs(.value)) == [3, 4, 7])
            #expect(view.edge(from: .member(2, group: 1), to: .summary(0)) == graph.edge(from: 2, to: 1))
        }

        @Test func lookupStopsAtTheFirstVisibleMatch() {
            let input = Input()
            let view = GraphClusterProjection(input, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.edge(from: .summary(0), to: .member(2, group: 0)) == nil)
            #expect(view.edge(from: .summary(0), to: .summary(0)) == nil)
            #expect(view.edge(from: .member(1, group: 0), to: .member(3, group: 1)) == nil)
            #expect(input.rows.isEmpty)
            let edge = view.edge(from: .summary(0), to: .member(2, group: 1))
            #expect(edge == SimpleEdge(source: 0, destination: 2))
            #expect(input.rows == [0])
            #expect(input.destinationReads == 2)
            #expect(view.edge(from: .member(2, group: 1), to: .member(2, group: 1)) == SimpleEdge(source: 2, destination: 2))
        }

        @Test func customLayoutUsesVisibleVerticesWithoutSharingTheBaseGraph() {
            let view = GraphClusterProjection(Input(), groupedBy: { $0 / 2 }, expanded: [1])
            let data = DiagramData(view)
            let placement = data.placement(
                .custom { vertices, edges in
                    vertices.map { item in
                        let outgoing = edges.filter { $0.source == item.vertex }.count
                        return CGPoint(x: item.vertex.group, y: outgoing)
                    }
                }
            )
            let positions = placement.positions(Array(repeating: .zero, count: 3))
            #expect(positions == [CGPoint(x: 1, y: 2), CGPoint(x: 0, y: 3), CGPoint(x: 1, y: 0)])
        }

        @Test func collapsingOneGroupHidesOnlyItsInternalEdges() {
            let graph = InlineGraph(vertices: [0, 2, 1, 3, 4], edges: [(0, 1), (0, 0), (0, 2), (0, 2), (3, 1), (2, 3), (3, 3)])
            let view = GraphClusterProjection(graph, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.vertices() == [.summary(0), .member(2, group: 1), .member(3, group: 1), .summary(2)])
            #expect(view.members(of: 0) == [0, 1])
            #expect(view.members(of: 1) == [2, 3])
            #expect(view.outgoingEdges(of: .summary(2)).isEmpty)
            let crossing = SimpleEdge(source: 0, destination: 2)
            let incoming = SimpleEdge(source: 3, destination: 1)
            let hidden = SimpleEdge(source: 0, destination: 1)
            #expect(view.source(of: crossing) == .summary(0))
            #expect(view.destination(of: crossing) == .member(2, group: 1))
            #expect(view.destination(of: incoming) == .summary(0))
            #expect(view.outgoingEdges(of: .summary(0)) == [crossing, crossing])
            #expect(view.source(of: hidden) == nil && view.destination(of: hidden) == nil)
            #expect(view.edges() == graph.edges().filter { $0.source >= 2 || $0.destination >= 2 })
        }

        @Test func distinctEdgesKeepTheirOriginalValuesBetweenTwoSummaries() {
            let graph = KeyedGraph<String, NoValue, String> {
                ("A", "B", "flight")
                ("A", "B", "train")
                ("C", "B", "coach")
                ("B", "A", "return")
            }
            let view = GraphClusterProjection(graph, groupedBy: { $0 == "B" }, expanded: [])
            #expect(view.vertices() == [.summary(false), .summary(true)])
            #expect(view.edges() == graph.edges())
            #expect(view.outgoingEdges(of: .summary(false)).map { graph[$0] } == ["flight", "train", "coach"])
            #expect(view.outgoingEdges(of: .summary(true)).map { graph[$0] } == ["return"])
        }

        @Test func undirectedCrossingsRetainBothIncidencesAndOneIdentity() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)]).indexingIncomingEdges().undirected()
            let view = GraphClusterProjection(graph, groupedBy: { $0 / 2 }, expanded: [1])
            #expect(view.exposesBothIncidences)
            #expect(view.edgeCount == 1)
            #expect(view.adjacentVertices(of: .summary(0)) == [.member(2, group: 1)])
            #expect(view.adjacentVertices(of: .member(2, group: 1)) == [.summary(0)])
            let left = view.outgoingEdges(of: .summary(0))
            let right = view.outgoingEdges(of: .member(2, group: 1))
            #expect(left.count == 1 && right.count == 1)
            #expect(left.map(view.edgeIdentity) == right.map(view.edgeIdentity))
            #expect(right.compactMap(view.destination) == [.summary(0)])
        }

        @MainActor private final class Expansion {
            var groups: Set<Int> = []
        }

        @MainActor
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func tapsExpandAndCollapseGroupsIndependently() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
            let state = Expansion()
            let expanded = Binding(get: { state.groups }, set: { state.groups = $0 })
            let key: (Int) -> Int = { $0 / 2 }
            let closed = GraphDiagram(graph, groupedBy: key, expanded: expanded)
            closed.interaction.tapVertex(.summary(0))
            #expect(state.groups == [0])
            closed.interaction.tapVertex(.summary(1))
            #expect(state.groups == [0, 1])

            let open = GraphDiagram(graph, groupedBy: key, expanded: expanded) { vertex in
                Text("Station \(vertex)")
            } summary: { group, members in
                Text("Zone \(group) · \(members.count)")
            }
            open.interaction.tapVertex(.member(1, group: 0))
            #expect(state.groups == [1])
            open.interaction.tapVertex(.member(2, group: 1))
            #expect(state.groups.isEmpty)
        }
    }
#endif
