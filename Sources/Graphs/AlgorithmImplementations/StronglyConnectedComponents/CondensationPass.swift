#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    // Record rows during Kosaraju's first pass. The quotient visits them in vertex-list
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

    // Built-in strategies can retain incidences during component discovery. A client algorithm
    // may require the concrete graph and its additional capabilities.
    private protocol Condensing: StronglyConnectedComponentsAlgorithm where Graph: VertexListGraph {
        func collapse(_ graph: Graph, observation: AlgorithmObservation<Event>?) -> KeyedGraph<Int, [Graph.VertexDescriptor], [Graph.EdgeDescriptor]>
    }

    extension TarjanRun {
        @inlinable
        func condensation(observation: AlgorithmObservation<Event>?) -> KeyedGraph<Int, [Vertex], [Edge]> {
            var order: [Vertex] = []
            var candidates: [(Vertex, Edge)] = []
            var groups: [[Vertex]] = []
            guard var traversal = Components(graph: graph, observation: observation) else { return .init() }
            while let group = traversal.next(onRoot: { order.append($0) }, onCandidate: { candidates.append(($0, $1)) }) {
                groups.append(group)
            }
            guard !traversal.cancellation.hasRunOut else { return .init() }
            if groups.count <= 1 {
                var result = KeyedGraph<Int, [Vertex], [Edge]>()
                if let group = groups.first { result[0] = group }
                return result
            }
            var rows: [Vertex: [Edge]] = [:]
            for (vertex, edge) in candidates {
                guard !traversal.cancellation.hasRunOut else { return .init() }
                rows[vertex, default: []].append(edge)
            }
            return graph.quotient(
                by: VertexPartition(groups: groups, cancellation: traversal.cancellation),
                over: order,
                outgoing: { rows[$0] ?? [] },
                initialEdgeValue: { [] },
                accumulate: { $0.append($1) }
            )
        }
    }

    extension TarjanStronglyConnectedComponentsAlgorithm: Condensing {
        fileprivate func collapse(
            _ graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> KeyedGraph<Int, [Graph.VertexDescriptor], [Graph.EdgeDescriptor]> {
            TarjanRun(on: graph).condensation(observation: observation)
        }
    }

    extension KosarajuStronglyConnectedComponentsAlgorithm: Condensing {
        fileprivate func collapse(
            _ graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> KeyedGraph<Int, [Graph.VertexDescriptor], [Graph.EdgeDescriptor]> {
            let pass = CondensationPass(graph)
            let result = KosarajuRun(on: pass).stronglyConnectedComponents(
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
            return pass.collapse(result)
        }
    }

    extension ObservedAlgorithm: Condensing where Base: Condensing {
        fileprivate func collapse(
            _ graph: Base.Graph,
            observation: AlgorithmObservation<Event>?
        ) -> KeyedGraph<Int, [Base.Graph.VertexDescriptor], [Base.Graph.EdgeDescriptor]> {
            base.collapse(graph, observation: combinedObservation(observation))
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
            let run: Any = { (graph: A.Graph) in strategy.collapse(graph, observation: nil) }
            return run as? (G) -> Output
        }
        if let strategy = algorithm as? any Condensing, let run = specialized(strategy) {
            return run(graph)
        }
        return algorithm.stronglyConnectedComponents(in: graph).condensation(in: graph)
    }
#endif
