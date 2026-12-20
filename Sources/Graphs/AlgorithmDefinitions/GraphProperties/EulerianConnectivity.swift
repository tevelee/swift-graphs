// A custom connectivity algorithm can require the concrete graph. Only rebind
// built-in traversals whose policies can operate on the captured incidences.
private protocol EulerianConnectivity: ConnectedPropertyAlgorithm where Graph: BidirectionalGraph & VertexListGraph {
    func check(_ graph: Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool?
}

extension ObservedAlgorithm: EulerianConnectivity where Base: EulerianConnectivity {
    fileprivate func check(_ graph: Base.Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool? {
        base.check(graph, closed: closed, observation: combinedObservation(observation))
    }
}

private protocol EulerianTraversal: TraversalAlgorithm where Graph: BidirectionalGraph & VertexListGraph {
    func check(_ graph: Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool?
}

extension TraversalBasedConnectedPropertyAlgorithm: EulerianConnectivity where Graph: BidirectionalGraph, Traversal: EulerianTraversal {
    fileprivate func check(_ graph: Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool? {
        traversal.check(graph, closed: closed, observation: observation)
    }
}

extension EulerianPass {
    fileprivate func connected<Strategy: TraversalAlgorithm<Self>>(
        using strategy: Strategy,
        observation: AlgorithmObservation<Strategy.Event>?
    ) -> Bool {
        guard endpoints.incidentVertexCount > 1 else { return true }
        let reached = Set(traverse(from: endpoints.start, using: strategy, observation: observation).vertices)
        return !base.hasRunOut && reached.count == endpoints.incidentVertexCount
    }
}

extension BFSSearch: EulerianTraversal where Graph: BidirectionalGraph & VertexListGraph {
    fileprivate func check(_ graph: Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool? {
        guard policy == nil, !hasBudget else { return nil }
        guard let pass = EulerianPass(graph, closed: closed) else { return false }
        let (start, _, count, _) = pass.endpoints
        guard count > 1 else { return true }
        guard let downstream = observation else {
            let reached = pass.unweightedDistances(from: start)
            return !graph.hasRunOut && reached.count == count
        }

        let events = AlgorithmObservation<BreadthFirstSearch<EulerianPass<Graph>>.Event> { event in
            guard !graph.hasRunOut else { return }
            switch event {
                case .vertexDiscovered(let v): downstream.receive(.vertexDiscovered(v))
                case .vertexExamined(let v): downstream.receive(.vertexExamined(v))
                case .edgeExamined(let e): downstream.receive(.edgeExamined(e))
                case .treeEdgeTraversed(let e): downstream.receive(.treeEdgeTraversed(e))
                case .nonTreeEdgeTraversed(let e): downstream.receive(.nonTreeEdgeTraversed(e))
                case .grayTargetEdgeTraversed(let e): downstream.receive(.grayTargetEdgeTraversed(e))
                case .blackTargetEdgeTraversed(let e): downstream.receive(.blackTargetEdgeTraversed(e))
                case .vertexFinished(let v): downstream.receive(.vertexFinished(v))
            }
        }
        // Unrestricted BFS yields each vertex once. Forward events without
        // retaining examined edges or hashing a cancelled prefix.
        var visited = 0
        for _ in BFSSearch<EulerianPass<Graph>>().search(from: start, in: pass, observation: events) {
            visited += 1
        }
        return !graph.hasRunOut && visited == count
    }
}

extension DFSOrderedSearch: EulerianTraversal where Graph: BidirectionalGraph & VertexListGraph {
    fileprivate func check(_ graph: Graph, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool? {
        guard base.shouldTraverse == nil, base.budget.remaining == nil, base.reopeningDepth == nil,
            case .events(let makeObservation) = order.mode
        else { return nil }
        guard let pass = EulerianPass(graph, closed: closed) else { return false }
        let adapted = DFSOrder<EulerianPass<Graph>> { _, emit in
            let downstream = makeObservation(graph, emit).followed(by: observation)
            return .init { event in
                guard !graph.hasRunOut else { return }
                switch event {
                    case .vertexDiscovered(let v): downstream.receive(.vertexDiscovered(v))
                    case .vertexExamined(let v): downstream.receive(.vertexExamined(v))
                    case .edgeExamined(let e): downstream.receive(.edgeExamined(e))
                    case .treeEdgeTraversed(let e): downstream.receive(.treeEdgeTraversed(e))
                    case .backEdgeTraversed(let e): downstream.receive(.backEdgeTraversed(e))
                    case .forwardEdgeTraversed(let e): downstream.receive(.forwardEdgeTraversed(e))
                    case .crossEdgeTraversed(let e): downstream.receive(.crossEdgeTraversed(e))
                    case .vertexFinished(let v): downstream.receive(.vertexFinished(v))
                }
            }
        }
        return pass.connected(using: DFSOrderedSearch<EulerianPass<Graph>>(order: adapted), observation: nil)
    }
}

extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @usableFromInline
    func hasEulerianTrail(closed: Bool, using algorithm: some ConnectedPropertyAlgorithm<Self>) -> Bool {
        // Open the strategy without requiring constrained existential casts on older runtimes.
        func specialize<A: EulerianConnectivity>(_ strategy: A) -> ((Self) -> Bool?)? {
            let check: Any = { (graph: A.Graph) in strategy.check(graph, closed: closed, observation: nil) }
            return check as? (Self) -> Bool?
        }
        if !(Self.self is any StoredIncidences.Type), let strategy = algorithm as? any EulerianConnectivity,
            let check = specialize(strategy), let answer = check(self)
        {
            return answer
        }
        guard let pass = EulerianPass(self, closed: closed, retainingRows: false) else { return false }
        let connected = algorithm.areIncidentVerticesConnected(
            in: self,
            from: pass.endpoints.start,
            count: pass.endpoints.incidentVertexCount,
            observation: nil
        )
        return connected && !hasRunOut
    }
}
