#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct TarjanInterruptionTests {
        enum Stop: CaseIterable {
            case before, root, discovery, edge, examination, destination, finish, startGroup, endGroup, secondGroup
        }

        final class Input: IncidenceGraph, VertexListGraph {
            let stop: Stop
            var late: [String] = []
            var finished = 0

            init(_ stop: Stop) { self.stop = stop }

            func check(_ name: String, at point: Stop? = nil) {
                if Task.isCancelled { late.append(name) }
                if point == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func vertices() -> AnyIterator<Int> {
                check("vertices")
                var roots = (0 ..< 3).makeIterator()
                return AnyIterator {
                    self.check("root", at: .root)
                    return roots.next()
                }
            }

            var vertexCount: Int { 3 }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                check("row")
                var edges = (vertex == 0 ? [0] : []).makeIterator()
                return AnyIterator {
                    self.check("edge", at: .edge)
                    return edges.next()
                }
            }
            func outDegree(of vertex: Int) -> Int { vertex == 0 ? 1 : 0 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                check("destination", at: .destination)
                return 1
            }

            func observe(_ event: TarjanStronglyConnectedComponents<CancellableGraphView<Input>>.Event) {
                switch event {
                    case .vertexDiscovered: check("discovered", at: .discovery)
                    case .edgeExamined: check("examined", at: .examination)
                    case .vertexFinished: check("finished", at: .finish)
                    case .componentStarted: check("group started", at: finished == 1 ? .secondGroup : .startGroup)
                    case .componentFinished:
                        check("group finished", at: .endGroup)
                        finished += 1
                    default: check("classified")
                }
            }
        }

        enum Query: CaseIterable { case eager, streamed, condensation }

        private final class Vertex: Hashable {
            var cancelOnHash = false
            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                if cancelOnHash { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        enum HashStop: CaseIterable { case discovery, classification, assignment }

        @Test(arguments: Query.allCases, HashStop.allCases)
        func hashingCanCancelBeforeTheNextEvent(query: Query, stop: HashStop) async {
            await Task {
                let root = Vertex()
                typealias Graph = InlineGraph<Vertex, SimpleEdge<Vertex>>
                let input = Graph(vertices: [root]) { _ in [root] }
                root.cancelOnHash = stop == .discovery
                var late = false
                func observe(_ event: TarjanStronglyConnectedComponents<CancellableGraphView<Graph>>.Event) {
                    if Task.isCancelled { late = true }
                    switch event {
                        case .edgeExamined: root.cancelOnHash = stop == .classification
                        case .vertexFinished: root.cancelOnHash = stop == .assignment
                        default: break
                    }
                }

                let completed = try? input.withTaskCancellation { graph in
                    switch query {
                        case .eager:
                            let groups = graph.stronglyConnectedComponents(using: .tarjan().observing(observe))
                            #expect(groups.components.isEmpty)
                        case .streamed:
                            let iterator = graph.stronglyConnectedComponentSequence().observing(observe).makeIterator()
                            #expect(iterator.next() == nil)
                            #expect(iterator.next() == nil)
                        case .condensation:
                            let quotient = graph.condensation(using: .tarjan().observing(observe))
                            #expect(quotient.vertexCount == 0)
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(!late)
            }.value
        }

        @Test(arguments: Query.allCases, Stop.allCases)
        func stopAtTheCancellingReadOrEvent(query: Query, stop: Stop) async {
            await Task {
                let input = Input(stop)
                let completed = try? input.withTaskCancellation { graph in
                    input.check("begin", at: .before)
                    switch query {
                        case .eager:
                            let groups = graph.stronglyConnectedComponents(using: .tarjan().observing(input.observe))
                            #expect(groups.components.isEmpty)
                        case .streamed:
                            let iterator = graph.stronglyConnectedComponentSequence().observing(input.observe).makeIterator()
                            if stop == .secondGroup { #expect(iterator.next() == [1]) }
                            #expect(iterator.next() == nil)
                            #expect(iterator.next() == nil)
                        case .condensation:
                            let quotient = graph.condensation(using: .tarjan().observing(input.observe))
                            #expect(quotient.vertexCount == 0)
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(input.late.isEmpty)
                #expect(input.finished == (stop == .endGroup || stop == .secondGroup ? 1 : 0))
                let ordinary = InlineGraph(vertices: 0 ..< 3) { $0 == 0 ? [1] : [] }
                #expect(ordinary.stronglyConnectedComponents(using: .tarjan()).componentCount == 3)
            }.value
        }
    }
#endif
