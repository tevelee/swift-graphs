import Graphs
import Testing

struct SinglePassNeighborhoodTests {
    private final class Roads<Vertex>: BidirectionalGraph, VertexListGraph {
        let stops: [Vertex]
        let index: (Vertex) -> Int
        let arcs: [(Int, Int)]
        var outgoing: [Int] = []
        var incoming: [Int] = []
        var listings = 0

        init(_ stops: [Vertex], index: @escaping (Vertex) -> Int, arcs: [(Int, Int)] = [(0, 1)]) {
            self.stops = stops
            self.index = index
            self.arcs = arcs
        }

        func vertices() -> [Vertex] {
            listings += 1
            return stops
        }

        func outgoingEdges(of vertex: Vertex) -> [Int] {
            let slot = index(vertex)
            defer { outgoing.append(slot) }
            return outgoing.contains(slot) ? [] : arcs.indices.filter { arcs[$0].0 == slot }
        }

        func incomingEdges(of vertex: Vertex) -> [Int] {
            let slot = index(vertex)
            defer { incoming.append(slot) }
            return incoming.contains(slot) ? [] : arcs.indices.filter { arcs[$0].1 == slot }
        }

        func source(of edge: Int) -> Vertex? { stops[arcs[edge].0] }
        func destination(of edge: Int) -> Vertex? { stops[arcs[edge].1] }
    }

    private struct Stop { let slot: Int }

    @Test func incomingOnlyNeighborPreventsIsolation() {
        let stops = [Stop(slot: 0), Stop(slot: 1)]
        let roads = Roads(stops, index: \.slot)
        let view = roads.undirected().filterEdges { $0.flipped }
        #expect(!view.isIsolated(vertex: stops[0]))
        #expect(roads.listings == 0)
        #expect(roads.outgoing == [0] && roads.incoming.isEmpty)
    }

    @Test func sortedSuccessorsPrecedePreviouslyUnseenPredecessors() {
        let roads = Roads([0, 1, 2, 3], index: { $0 }, arcs: [(0, 1), (0, 2), (0, 1), (3, 0), (0, 0)])
        let view = roads.undirected().filterEdges { !$0.flipped }.orderingOutgoingEdges { $0.base > $1.base }
        #expect(Array(view.weakNeighbors(of: 0)) == [0, 1, 2, 3])
        #expect(roads.listings == 0)
        #expect(roads.outgoing == [0] && roads.incoming == [0])
    }

    @Test func reversedSelectionUsesTheSameInputsForBothDirections() {
        let roads = Roads([0, 1], index: { $0 })
        let view = roads.undirected().filterEdges { !$0.flipped }.reversed()
        #expect(Array(view.weakNeighbors(of: 0)) == [1])
        #expect(roads.outgoing == [0] && roads.incoming == [0])
    }

    @Test func allSelectionsOfParallelEdgesALoopAndAnIncomingEdge() {
        let arcs = [(0, 1), (0, 1), (0, 0), (2, 0)]
        for mask in 0 ..< 256 {
            func keep(_ edge: Int, _ flipped: Bool) -> Bool {
                mask & (1 << (edge * 2 + (flipped ? 1 : 0))) != 0
            }
            // Enumerate the unfiltered row from the original road list.
            var expected: [Int] = []
            for incoming in [false, true] {
                for reverse in [false, true] {
                    for (edge, arc) in arcs.enumerated() where (reverse ? arc.1 : arc.0) == 0 {
                        let other = reverse ? arc.0 : arc.1
                        if keep(edge, incoming != reverse), !expected.contains(other) { expected.append(other) }
                    }
                }
            }
            let roads = Roads([0, 1, 2], index: { $0 }, arcs: arcs)
            let view = roads.undirected().filterEdges { keep($0.base, $0.flipped) }
            #expect(Array(view.weakNeighbors(of: 0)) == expected, "mask \(mask)")
            #expect(roads.outgoing == [0] && roads.incoming == [0])
            let fresh = Roads([0, 1, 2], index: { $0 }, arcs: arcs)
            let isolated = fresh.undirected().filterEdges { keep($0.base, $0.flipped) }.isIsolated(vertex: 0)
            #expect(isolated == expected.isEmpty, "mask \(mask)")
        }
    }

    @Test func cancellationDuringSelectionStopsBeforeTheOppositeDirection() async {
        await Task {
            let roads = Roads([0, 1], index: { $0 })
            var checks: [Bool] = []
            let completed = try? roads.undirected().withTaskCancellation { graph in
                let selected = graph.filterEdges { edge in
                    checks.append(edge.flipped)
                    withUnsafeCurrentTask { $0?.cancel() }
                    return false
                }
                #expect(selected.weakNeighbors(of: 0).isEmpty)
                return true
            }
            #expect(completed == nil)
            #expect(checks == [false])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func oneVisibleOrientationStillForbidsSharingAColor() {
            func check<Vertex>(_ stops: [Vertex], index: @escaping (Vertex) -> Int) {
                let roads = Roads(stops, index: index)
                let view = roads.undirected().filterEdges { $0.flipped }
                var colors = IndexedPropertyMap(count: 2, repeating: Int?.none, index: index)
                let summary = view.coloring(storingIn: &colors)
                #expect(summary.isProper && summary.colorCount == 2)
                #expect(colors[stops[0]] == 0 && colors[stops[1]] == 1)
                #expect(roads.outgoing == [0, 1] && roads.incoming == [0, 1])
            }
            check([0, 1], index: { $0 })
            check([Stop(slot: 0), Stop(slot: 1)], index: \.slot)
        }
    #endif
}
