#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    @usableFromInline
    struct IsomorphismRules<G: IncidenceGraph> {
        @usableFromInline var vertex: ((G.VertexDescriptor, G.VertexDescriptor) -> Bool)?
        @usableFromInline var edge: ((G.EdgeDescriptor, G.EdgeDescriptor) -> Bool)?
        @usableFromInline init() {}
    }

    /// Directed incidence multiplicities, indexed by positions in the vertex list.
    /// Reading outgoing incidences also honors the two orientations supplied by an undirected view.
    private struct IndexedIncidence<G: IncidenceGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
        typealias Vertex = G.VertexDescriptor

        struct Degree: Hashable {
            var incoming = 0
            var outgoing = 0
            var loops = 0
        }

        let vertices: [Vertex]
        var incoming: [[Int: Int]]
        var outgoing: [[Int: Int]]
        var degrees: [Degree]

        // Retain descriptors only for queries with an edge predicate.
        var bundles: [[Int: [G.EdgeDescriptor]]] = []

        // Refinement reports edges in incidence order, including interleaved parallel edges.
        var observedRows: [[G.EdgeDescriptor]] = []

        init(_ graph: G, vertices: [Vertex], keepingEdges: Bool, observingRows: Bool) {
            if observingRows { observedRows = Array(repeating: [], count: vertices.count) }
            if keepingEdges { bundles = Array(repeating: [:], count: vertices.count) }
            self.vertices = vertices
            incoming = Array(repeating: [:], count: vertices.count)
            outgoing = incoming
            degrees = Array(repeating: Degree(), count: vertices.count)
            let positions = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            for (source, vertex) in vertices.enumerated() {
                for edge in graph.outgoingEdges(of: vertex) {
                    if observingRows { observedRows[source].append(edge) }
                    guard let end = graph.destination(of: edge), let target = positions[end] else { continue }
                    if keepingEdges { bundles[source][target, default: []].append(edge) }
                    outgoing[source][target, default: 0] += 1
                    incoming[target][source, default: 0] += 1
                    degrees[source].outgoing += 1
                    degrees[target].incoming += 1
                    if source == target { degrees[source].loops += 1 }
                }
            }
        }
    }

    private struct NeighborhoodColors: Hashable {
        let own: Int
        let outgoing: [Int]
        let incoming: [Int]

        init<G>(_ index: IndexedIncidence<G>, vertex: Int, colors: [Int], includeIncoming: Bool) {
            func neighborColors(_ neighbors: [Int: Int]) -> [Int] {
                var result: [Int] = []
                for (neighbor, multiplicity) in neighbors {
                    result.append(contentsOf: repeatElement(colors[neighbor], count: multiplicity))
                }
                result.sort()
                return result
            }
            own = colors[vertex]
            outgoing = neighborColors(index.outgoing[vertex])
            incoming = includeIncoming ? neighborColors(index.incoming[vertex]) : []
        }
    }

    @usableFromInline
    enum IsomorphismSearch<G: IncidenceGraph & VertexListGraph & EdgeListGraph> where G.VertexDescriptor: Hashable {
        @usableFromInline
        typealias Vertex = G.VertexDescriptor

        @inlinable
        static func find(
            _ first: G,
            _ second: G,
            rules: IsomorphismRules<G>,
            iterations: Int = 0,
            includeIncoming: Bool = false,
            observation: AlgorithmObservation<VF2Isomorphism<G>.Event>? = nil,
            refinementObservation: AlgorithmObservation<WeisfeilerLehmanIsomorphism<G>.Event>? = nil
        ) -> [G.VertexDescriptor: G.VertexDescriptor]? {
            // The default counts can consume the only listing or incidence row.
            // Only try a separate witness pass when both are backed by repeatable storage.
            let stored = G.self is any StoredGraphInput.Type
            if stored && (first.vertexCount != second.vertexCount || first.edgeCount != second.edgeCount) { return nil }
            let leftVertices = Array(first.vertices())
            let rightVertices = Array(second.vertices())
            guard leftVertices.count == rightVertices.count else { return nil }
            if stored {
                var degreeDifferences: [Int: Int] = [:]
                for (source, target) in zip(leftVertices, rightVertices) {
                    let leftDegree = first.outDegree(of: source)
                    let rightDegree = second.outDegree(of: target)
                    if leftDegree != rightDegree {
                        degreeDifferences[leftDegree, default: 0] += 1
                        degreeDifferences[rightDegree, default: 0] -= 1
                    }
                }
                guard degreeDifferences.values.allSatisfy({ $0 == 0 }) else { return nil }

                if degreeDifferences.isEmpty, rules.vertex == nil, rules.edge == nil, observation == nil, refinementObservation == nil {
                    // Check the frequent case of a witness in vertex-list order before building either index.
                    let mapping = Dictionary(uniqueKeysWithValues: zip(leftVertices, rightVertices))
                    if preservesEdges(first, second, leftVertices, rightVertices, mapping) { return mapping }
                }
            }
            return search(
                first,
                second,
                rules: rules,
                vertices: (leftVertices, rightVertices),
                iterations: iterations,
                includeIncoming: includeIncoming,
                observation: observation,
                refinementObservation: refinementObservation
            )
        }

        @usableFromInline
        static func search(
            _ first: G,
            _ second: G,
            rules: IsomorphismRules<G>,
            vertices: ([Vertex], [Vertex]),
            iterations: Int,
            includeIncoming: Bool,
            observation: AlgorithmObservation<VF2Isomorphism<G>.Event>?,
            refinementObservation: AlgorithmObservation<WeisfeilerLehmanIsomorphism<G>.Event>?
        ) -> [Vertex: Vertex]? {
            let (leftVertices, rightVertices) = vertices
            let observingRows = refinementObservation != nil && iterations > 0
            let left = IndexedIncidence(first, vertices: leftVertices, keepingEdges: rules.edge != nil, observingRows: observingRows)
            let right = IndexedIncidence(second, vertices: rightVertices, keepingEdges: rules.edge != nil, observingRows: observingRows)
            if rules.vertex == nil, rules.edge == nil, observation == nil, refinementObservation == nil, left.outgoing == right.outgoing {
                return Dictionary(uniqueKeysWithValues: zip(leftVertices, rightVertices))
            }
            var degreeClasses: [IndexedIncidence<G>.Degree: Int] = [:]
            var leftColors = left.degrees.map { color(for: $0, in: &degreeClasses) }
            var rightColors = right.degrees.compactMap { degreeClasses[$0] }
            guard leftColors.count == rightColors.count else { return nil }

            if let observer = refinementObservation {
                for (vertex, color) in zip(leftVertices, leftColors) { observer.receive(.vertexLabeled(.init(vertex: vertex, label: color))) }
                for (vertex, color) in zip(rightVertices, rightColors) { observer.receive(.vertexLabeled(.init(vertex: vertex, label: color))) }
            }
            var classCount = degreeClasses.count
            for round in 0 ..< max(0, iterations) {
                if first.hasRunOut { return nil }
                // Both graphs must intern the same structural signature to the same color in this round.
                var classes: [NeighborhoodColors: Int] = [:]
                leftColors = refine(
                    left,
                    colors: leftColors,
                    classes: &classes,
                    includeIncoming: includeIncoming,
                    round: round,
                    observation: refinementObservation
                )
                let leftClassCount = classes.count
                rightColors = refine(
                    right,
                    colors: rightColors,
                    classes: &classes,
                    includeIncoming: includeIncoming,
                    round: round,
                    observation: refinementObservation
                )
                guard leftClassCount == classes.count else { return nil }
                // Signatures contain the old color; an unchanged number of classes means no class split.
                if classes.count == classCount {
                    refinementObservation?.receive(.labelsStabilized(Dictionary(uniqueKeysWithValues: zip(leftVertices, leftColors))))
                    refinementObservation?.receive(.labelsStabilized(Dictionary(uniqueKeysWithValues: zip(rightVertices, rightColors))))
                    break
                }
                classCount = classes.count
            }

            return findMapping(
                left,
                right,
                in: first,
                rules: rules,
                leftColors: leftColors,
                rightColors: rightColors,
                classCount: classCount,
                observation: observation
            )
        }

        private static func refine(
            _ index: IndexedIncidence<G>,
            colors: [Int],
            classes: inout [NeighborhoodColors: Int],
            includeIncoming: Bool,
            round: Int,
            observation: AlgorithmObservation<WeisfeilerLehmanIsomorphism<G>.Event>?
        ) -> [Int] {
            var next: [Int] = []
            next.reserveCapacity(colors.count)
            for (i, vertex) in index.vertices.enumerated() {
                if let observation {
                    observation.receive(.vertexExamined(vertex))
                    for edge in index.observedRows[i] { observation.receive(.edgeExamined(edge)) }
                }
                let signature = NeighborhoodColors(index, vertex: i, colors: colors, includeIncoming: includeIncoming)
                let label = color(for: signature, in: &classes)
                next.append(label)
                observation?.receive(.vertexLabeled(.init(vertex: vertex, label: label)))
            }
            observation?.receive(.iterationCompleted(.init(number: round + 1, labels: Dictionary(uniqueKeysWithValues: zip(index.vertices, next)))))
            return next
        }

        private static func findMapping(
            _ left: IndexedIncidence<G>,
            _ right: IndexedIncidence<G>,
            in graph: G,
            rules: IsomorphismRules<G>,
            leftColors: [Int],
            rightColors: [Int],
            classCount: Int,
            observation: AlgorithmObservation<VF2Isomorphism<G>.Event>?
        ) -> [Vertex: Vertex]? {
            var candidates = Array(repeating: [Int](), count: classCount)
            var sizes = Array(repeating: 0, count: classCount)
            for i in rightColors.indices {
                candidates[rightColors[i]].append(i)
                sizes[leftColors[i]] += 1
            }
            guard sizes.indices.allSatisfy({ sizes[$0] == candidates[$0].count }) else { return nil }

            var forward = Array(repeating: -1, count: left.vertices.count)
            var reverse = forward

            // The vertices before `source` are mapped. `nextCandidate` is where each of them continues after a dead end.
            var nextCandidate = Array(repeating: 0, count: forward.count)
            var source = 0
            if let vertex = left.vertices.first { observation?.receive(.vertexExamined(vertex)) }
            while source < forward.count {
                if graph.hasRunOut { return nil }
                let vertex = left.vertices[source]
                let choices = candidates[leftColors[source]]
                guard nextCandidate[source] < choices.count else {
                    // Every candidate failed, so the vertex before this one tries its next candidate.
                    nextCandidate[source] = 0
                    guard source > 0 else { return nil }
                    source -= 1
                    let target = forward[source]
                    forward[source] = -1
                    reverse[target] = -1
                    observation?.receive(.mappingBacktracked(.init(first: left.vertices[source], second: right.vertices[target])))
                    continue
                }
                let target = choices[nextCandidate[source]]
                nextCandidate[source] += 1
                guard reverse[target] < 0 else { continue }
                observation?.receive(.mappingTried(.init(first: vertex, second: right.vertices[target])))
                guard rules.vertex?(vertex, right.vertices[target]) != false,
                    preservesMappedNeighbors(left.outgoing[source], right.outgoing[target], forward, reverse),
                    preservesMappedNeighbors(left.incoming[source], right.incoming[target], forward, reverse)
                else { continue }

                if let matches = rules.edge {
                    guard compatibleEdges(left, right, source, target, forward, matches) else { continue }
                }
                forward[source] = target
                reverse[target] = source
                source += 1
                if source < forward.count { observation?.receive(.vertexExamined(left.vertices[source])) }
            }
            let mapping = Dictionary(uniqueKeysWithValues: zip(left.vertices, forward.map { right.vertices[$0] }))
            observation?.receive(.mappingFound(mapping))
            return mapping
        }

        // Check a bundle exactly when its second endpoint is assigned. Loops close immediately.
        private static func compatibleEdges(
            _ left: IndexedIncidence<G>,
            _ right: IndexedIncidence<G>,
            _ source: Int,
            _ target: Int,
            _ forward: [Int],
            _ matches: (G.EdgeDescriptor, G.EdgeDescriptor) -> Bool
        ) -> Bool {
            for (end, edges) in left.bundles[source] where end <= source {
                let other = end == source ? target : forward[end]
                guard let candidates = right.bundles[target][other], pair(edges, candidates, matches) else { return false }
            }
            for start in left.incoming[source].keys where start < source {
                guard let edges = left.bundles[start][source], let candidates = right.bundles[forward[start]][target],
                    pair(edges, candidates, matches)
                else { return false }
            }
            return true
        }

        // Augment a bipartite matching without recursion. Greedy pairing can strand a later edge.
        private static func pair(
            _ left: [G.EdgeDescriptor],
            _ right: [G.EdgeDescriptor],
            _ matches: (G.EdgeDescriptor, G.EdgeDescriptor) -> Bool
        ) -> Bool {
            guard left.count == right.count else { return false }
            if left.count == 1 { return matches(left[0], right[0]) }
            var owner = Array(repeating: -1, count: left.count)
            var assigned = owner
            for root in left.indices {
                var parent = Array(repeating: -1, count: right.count)
                var pending = [root]
                var free = -1
                while free < 0, let index = pending.popLast() {
                    for j in right.indices where parent[j] < 0 && matches(left[index], right[j]) {
                        parent[j] = index
                        if owner[j] < 0 {
                            free = j
                            break
                        }
                        pending.append(owner[j])
                    }
                }
                guard free >= 0 else { return false }
                while free >= 0 {
                    let i = parent[free]
                    owner[free] = i
                    swap(&assigned[i], &free)
                }
            }
            return true
        }

        private static func color<Key>(for key: Key, in classes: inout [Key: Int]) -> Int {
            if let existing = classes[key] { return existing }
            let next = classes.count
            classes[key] = next
            return next
        }

        /// Certify the proposed bijection row by row. Compare aligned incidences directly and count
        /// the remaining neighbors only when the two graphs enumerate a row in a different order.
        @inlinable
        static func preservesEdges(_ first: G, _ second: G, _ left: [Vertex], _ right: [Vertex], _ mapping: [Vertex: Vertex]) -> Bool {
            for (source, target) in zip(left, right) {
                var leftEdges = first.outgoingEdges(of: source).makeIterator()
                var rightEdges = second.outgoingEdges(of: target).makeIterator()
                while let edge = leftEdges.next() {
                    guard let next = rightEdges.next(), let end = first.destination(of: edge),
                        let mappedEnd = mapping[end], let actualEnd = second.destination(of: next)
                    else { return false }
                    if mappedEnd == actualEnd { continue }
                    var remaining = [mappedEnd: 1]
                    remaining[actualEnd, default: 0] -= 1
                    while let edge = leftEdges.next() {
                        guard let end = first.destination(of: edge), let mapped = mapping[end] else { return false }
                        remaining[mapped, default: 0] += 1
                    }
                    while let edge = rightEdges.next() {
                        guard let end = second.destination(of: edge) else { return false }
                        remaining[end, default: 0] -= 1
                    }
                    if !remaining.values.allSatisfy({ $0 == 0 }) { return false }
                    break
                }
                if rightEdges.next() != nil { return false }
            }
            return true
        }

        /// One test per direction when extending a partial bijection. The degree class already checked self-loops.
        private static func preservesMappedNeighbors(_ left: [Int: Int], _ right: [Int: Int], _ forward: [Int], _ reverse: [Int]) -> Bool {
            var matched = 0
            for (neighbor, count) in left where forward[neighbor] >= 0 {
                guard right[forward[neighbor]] == count else { return false }
                matched += 1
            }
            for neighbor in right.keys where reverse[neighbor] >= 0 { matched -= 1 }
            return matched == 0
        }
    }
#endif
