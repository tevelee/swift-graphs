import Graphs
import Testing

struct PairedIsolationTests {
    private final class Roads<Stop>: BidirectionalGraph {
        typealias VertexDescriptor = Stop
        typealias EdgeDescriptor = Int

        let stops: [Stop]
        let index: (Stop) -> Int
        var reads: [Int] = []
        var incomingRows = 0

        init(_ stops: [Stop], index: @escaping (Stop) -> Int) {
            self.stops = stops
            self.index = index
        }

        func outgoingEdges(of vertex: Stop) -> AnyIterator<Int> {
            var edges = stops.indices.dropFirst(index(vertex) == 0 ? 1 : stops.count).makeIterator()
            return AnyIterator {
                guard let edge = edges.next() else { return nil }
                self.reads.append(edge)
                return edge
            }
        }

        func incomingEdges(of vertex: Stop) -> [Int] {
            incomingRows += 1
            return index(vertex) == 0 ? [] : [index(vertex)]
        }

        func outDegree(of vertex: Stop) -> Int { index(vertex) == 0 ? stops.count - 1 : 0 }
        func source(of edge: Int) -> Stop? { stops.first }
        func destination(of edge: Int) -> Stop? { stops[edge] }
    }

    @Test(arguments: [false, true])
    func eitherDirectionSettlesIsolationAtTheFirstVisibleRoad(flipped: Bool) throws {
        struct Stop { let id: Int }
        func check<Vertex>(_ stops: [Vertex], index: @escaping (Vertex) -> Int) throws {
            let roads = Roads(stops, index: index)
            let selected = roads.undirected()
                .filterEdges { $0.flipped == flipped }
                .filterVertices { index($0) != 1 }
            let isolated = try selected.withTaskCancellation { $0.isIsolated(vertex: stops[0]) }
            #expect(!isolated)
            #expect(roads.reads == [1, 2])
            #expect(roads.incomingRows == 0)
        }

        try check(Array(0 ... 32), index: { $0 })
        try check((0 ... 32).map(Stop.init), index: \.id)
    }

    @Test func aReversedFilterChecksBothDirectionsBeforeReadingAnotherRoad() {
        let roads = Roads([0, 1, 2, 3], index: { $0 })
        let selected = roads.undirected().filterEdges { $0.flipped }.reversed()
        #expect(!selected.isIsolated(vertex: 0))
        #expect(roads.reads == [1])
        #expect(roads.incomingRows == 0)
    }

    @Test func anEmptySelectionChecksBothEndsWithoutRestartingTheRow() {
        let roads = Roads([0, 1, 2, 3], index: { $0 })
        let selected = roads.undirected().filterEdges { $0.flipped }.filterEdges { !$0.flipped }
        #expect(selected.isIsolated(vertex: 0))
        #expect(roads.reads == [1, 2, 3])
        #expect(roads.incomingRows == 1)
    }

    @Test func interruptionInTheFirstDirectionStopsBeforeTheSecond() async {
        await Task {
            let roads = Roads([0, 1, 2], index: { $0 })
            var seen: [Bool] = []
            let selected = roads.undirected().filterEdges { edge in
                seen.append(edge.flipped)
                withUnsafeCurrentTask { $0?.cancel() }
                return false
            }
            let result = try? selected.withTaskCancellation { graph in
                #expect(!graph.isIsolated(vertex: 0))
                return true
            }
            #expect(result == nil)
            #expect(seen == [false])
            #expect(roads.reads == [1])
            #expect(roads.incomingRows == 0)
        }.value
    }
}
