#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // Record rows as DFS consumes them. The quotient visits them in vertex-list
    // order, which can differ from discovery order. No edge equality is needed.
    private final class CondensationPass<Base: IncidenceGraph & VertexListGraph>: IncidenceGraph, VertexListGraph
    where Base.VertexDescriptor: Hashable {
        typealias VertexDescriptor = Base.VertexDescriptor
        typealias EdgeDescriptor = Base.EdgeDescriptor
        let base: Base
        private var order: [VertexDescriptor] = []
        private var rows: [VertexDescriptor: [EdgeDescriptor]] = [:]

        init(_ base: Base) { self.base = base }

        func vertices() -> some Sequence<VertexDescriptor> {
            base.vertices().lazy.map { vertex in
                self.order.append(vertex)
                return vertex
            }
        }
        var vertexCount: Int { base.vertexCount }

        func outgoingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
            base.outgoingEdges(of: vertex).lazy.map { edge in
                self.rows[vertex, default: []].append(edge)
                return edge
            }
        }
        func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
        func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
        func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }

        func collapse(_ result: StronglyConnectedComponentsResult<VertexDescriptor>) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
            base.quotient(by: result.partition, over: order, outgoing: { self.rows[$0] ?? [] }, initialEdgeValue: { [] }, accumulate: { $0.append($1) })
        }
    }

    extension CondensationPass: BidirectionalGraph where Base: BidirectionalGraph {
        func incomingEdges(of vertex: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
        func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
    }

    extension CondensationPass: TaskCancellableGraph where Base: TaskCancellableGraph {
        static var checksTaskCancellation: Bool { GraphCancellation(Base.self).enabled }
    }

    // Built-in strategies can run on a recording view. A client algorithm
    // may require the concrete graph and its additional capabilities.
    private protocol Condensing: StronglyConnectedComponentsAlgorithm where Graph: VertexListGraph {
        func components(
            in pass: CondensationPass<Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor>
    }

    extension TarjanStronglyConnectedComponentsAlgorithm: Condensing {
        fileprivate func components(
            in pass: CondensationPass<Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            Tarjan(on: pass).stronglyConnectedComponents(
                observation: observation.map { downstream in
                    .init { event in
                        switch event {
                            case .vertexDiscovered(let v): downstream.receive(.vertexDiscovered(v))
                            case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                            case .vertexFinished(let v): downstream.receive(.vertexFinished(v))
                            case .componentStarted(let v): downstream.receive(.componentStarted(v))
                            case .componentFinished(let group): downstream.receive(.componentFinished(group))
                            case .backEdgeEncountered(let edge): downstream.receive(.backEdgeEncountered(edge))
                            case .crossEdgeEncountered(let edge): downstream.receive(.crossEdgeEncountered(edge))
                        }
                    }
                }
            )
        }
    }

    extension KosarajuStronglyConnectedComponentsAlgorithm: Condensing {
        fileprivate func components(
            in pass: CondensationPass<Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            Kosaraju(on: pass).stronglyConnectedComponents(
                observation: observation.map { downstream in
                    .init { event in
                        switch event {
                            case .vertexDiscovered(let v): downstream.receive(.vertexDiscovered(v))
                            case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                            case .vertexFinished(let v): downstream.receive(.vertexFinished(v))
                            case .componentStarted(let v): downstream.receive(.componentStarted(v))
                            case .componentFinished(let group): downstream.receive(.componentFinished(group))
                        }
                    }
                }
            )
        }
    }

    extension ObservedAlgorithm: Condensing where Base: Condensing {
        fileprivate func components(
            in pass: CondensationPass<Base.Graph>,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Base.Graph.VertexDescriptor> {
            base.components(in: pass, observation: combinedObservation(observation))
        }
    }

    extension Condensing {
        fileprivate func collapse(_ graph: Graph) -> KeyedGraph<Int, [Graph.VertexDescriptor], [Graph.EdgeDescriptor]> {
            let pass = CondensationPass(graph)
            return pass.collapse(components(in: pass, observation: nil))
        }
    }

    @usableFromInline
    func condense<G: IncidenceGraph & VertexListGraph>(
        _ graph: G,
        using algorithm: some StronglyConnectedComponentsAlgorithm<G>
    ) -> KeyedGraph<Int, [G.VertexDescriptor], [G.EdgeDescriptor]> where G.VertexDescriptor: Hashable {
        // A constrained existential cast requires newer deployment targets.
        // Recover the operation for this graph once, outside the traversal.
        typealias Output = KeyedGraph<Int, [G.VertexDescriptor], [G.EdgeDescriptor]>
        func specialized<A: Condensing>(_ strategy: A) -> ((G) -> Output)? {
            let run: Any = strategy.collapse
            return run as? (G) -> Output
        }
        if let strategy = algorithm as? any Condensing, let run = specialized(strategy) {
            return run(graph)
        }
        return algorithm.stronglyConnectedComponents(in: graph).condensation(in: graph)
    }
#endif
