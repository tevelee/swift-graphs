import Graphs
import Testing

struct InducedCutTests {
    private final class Roads: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        var opened: [Int] = []
        var cancelOnEndpoint = false
        var endpoints = 0 {
            didSet {
                if cancelOnEndpoint { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
            opened.append(vertex)
            return [SimpleEdge(source: vertex, destination: -1), SimpleEdge(source: vertex, destination: -2)]
        }

        func incomingEdges(of vertex: Int) -> [EdgeDescriptor] {
            opened.append(vertex)
            return [SimpleEdge(source: -1, destination: vertex), SimpleEdge(source: -2, destination: vertex)]
        }

        func source(of edge: EdgeDescriptor) -> Int? {
            endpoints += 1
            return edge.source
        }

        func destination(of edge: EdgeDescriptor) -> Int? {
            endpoints += 1
            return edge.destination
        }
    }

    @Test(arguments: [false, true])
    func cancellingBetweenCrossingsStopsTheBufferedRowAndLaterRows(entering: Bool) async {
        await Task {
            let roads = Roads()
            do {
                try roads.withTaskCancellation { graph in
                    let selected = graph.memoized().induced(by: [2, 0, 1])
                    func read(_ cut: some Sequence<SimpleEdge<Int>>) {
                        var iterator = cut.makeIterator()
                        #expect(roads.opened.isEmpty)
                        #expect(iterator.next() != nil)
                        #expect(roads.opened == [2])
                        withUnsafeCurrentTask { $0?.cancel() }
                        #expect(iterator.next() == nil)
                        #expect(roads.endpoints == 1)
                        #expect(roads.opened == [2])
                    }
                    if entering {
                        read(selected.edgesEntering())
                    } else {
                        read(selected.edgesLeaving())
                    }
                }
                Issue.record("Expected CancellationError")
            } catch {
                #expect(error is CancellationError)
            }
        }.value
    }

    @Test func cancellingDuringEndpointLookupDiscardsTheCrossing() async {
        await Task {
            let roads = Roads()
            roads.cancelOnEndpoint = true
            _ = try? roads.withTaskCancellation { graph in
                let selected = graph.induced(by: [2, 0, 1])
                #expect(Array(selected.edgesLeaving()).isEmpty)
                #expect(roads.endpoints == 1)
                #expect(roads.opened == [2])
            }
        }.value
    }

    @Test func cancelledCutSkipsUnopenedLazyRowsInBothDirections() async {
        await Task {
            let roads = Roads()
            _ = try? roads.withTaskCancellation { graph in
                let selected = graph.induced(by: [2, 0, 1])
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(Array(selected.edgesLeaving()).isEmpty)
                #expect(Array(selected.edgesEntering()).isEmpty)
                #expect(roads.opened.isEmpty)
            }
        }.value
    }

    @Test func ordinaryCutsRemainLazyAndRepeatableInACancelledTask() async {
        await Task {
            let roads = Roads()
            withUnsafeCurrentTask { $0?.cancel() }
            let selected = roads.induced(by: [2, 0, 1])
            let cut = selected.edgesLeaving()
            #expect(roads.opened.isEmpty)
            #expect(cut.prefix(1).map(\.destination) == [-1])
            #expect(roads.opened == [2])
            #expect(cut.map(\.source) == [2, 2, 0, 0, 1, 1])
            #expect(selected.edgesEntering().map(\.destination) == [2, 2, 0, 0, 1, 1])
        }.value
    }
}
