#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    @usableFromInline
    struct IsomorphismRules<G: IncidenceGraph> {
        @usableFromInline var vertex: ((G.VertexDescriptor, G.VertexDescriptor) -> Bool)?
        @usableFromInline var edge: ((G.EdgeDescriptor, G.EdgeDescriptor) -> Bool)?
        @usableFromInline init() {}

        /// A predicate can cancel even when it accepts the proposed pair.
        @inlinable
        func combining<Value>(
            _ previous: ((Value, Value) -> Bool)?,
            with match: @escaping (Value, Value) -> Bool
        ) -> (Value, Value) -> Bool {
            guard let previous else { return match }
            let cancellation = GraphCancellation(G.self)
            return { a, b in previous(a, b) && !cancellation.hasRunOut && match(a, b) }
        }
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

        let cancellation = GraphCancellation(G.self)
        let vertices: [Vertex]
        var incoming: [[Int: Int]]
        var outgoing: [[Int: Int]]
        var degrees: [Degree]

        // Retain descriptors only for queries with an edge predicate.
        var bundles: [[Int: [G.EdgeDescriptor]]] = []

        // Refinement reports edges in incidence order, including interleaved parallel edges.
        var observedRows: [[G.EdgeDescriptor]] = []

        static func positions(of vertices: [Vertex], cancellation: GraphCancellation) -> [Vertex: Int]? {
            var positions: [Vertex: Int] = Dictionary(minimumCapacity: vertices.count)
            for (offset, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut, positions.updateValue(offset, forKey: vertex) == nil else { return nil }
            }
            return cancellation.hasRunOut ? nil : positions
        }

        init(_ graph: G, vertices: [Vertex], positions: [Vertex: Int], keepingEdges: Bool, observingRows: Bool) {
            if observingRows { observedRows = Array(repeating: [], count: vertices.count) }
            if keepingEdges { bundles = Array(repeating: [:], count: vertices.count) }
            self.vertices = vertices
            incoming = Array(repeating: [:], count: vertices.count)
            outgoing = incoming
            degrees = Array(repeating: Degree(), count: vertices.count)
            for (source, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return }
                cancellation.forEach(graph.outgoingEdges(of: vertex)) { edge in
                    if observingRows { observedRows[source].append(edge) }
                    guard let end = graph.destination(of: edge), !cancellation.hasRunOut, let target = positions[end] else { return }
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
    enum IsomorphismSearch<G: IncidenceGraph & VertexListGraph> where G.VertexDescriptor: Hashable {
        @usableFromInline
        typealias Vertex = G.VertexDescriptor

        @inlinable
        static func find(
            _ first: G,
            _ second: G,
            rules: IsomorphismRules<G>,
            iterations: Int = 0,
            includeIncoming: Bool = false,
            observation: AlgorithmObservation<VF2<G>.Event>? = nil,
            refinementObservation: AlgorithmObservation<WeisfeilerLehman<G>.Event>? = nil
        ) -> [G.VertexDescriptor: G.VertexDescriptor]? {
            // The default counts can consume the only listing or incidence row.
            // Only try a separate witness pass when both are backed by repeatable storage.
            let stored = G.self is any StoredGraphInput.Type
            if stored {
                guard first.vertexCount == second.vertexCount else { return nil }
                if let left = first as? any EdgeListGraph, let right = second as? any EdgeListGraph,
                    left.edgeCount != right.edgeCount
                {
                    return nil
                }
            }
            guard !first.hasRunOut else { return nil }
            let leftVertices = Array(first.vertices())
            guard !first.hasRunOut else { return nil }
            let rightVertices = Array(second.vertices())
            guard !first.hasRunOut, leftVertices.count == rightVertices.count else { return nil }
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
            observation: AlgorithmObservation<VF2<G>.Event>?,
            refinementObservation: AlgorithmObservation<WeisfeilerLehman<G>.Event>?
        ) -> [Vertex: Vertex]? {
            let (leftVertices, rightVertices) = vertices
            // Validate both sides of the bijection before consuming either graph's rows.
            let cancellation = GraphCancellation(G.self)
            guard let sources = IndexedIncidence<G>.positions(of: leftVertices, cancellation: cancellation),
                let targets = IndexedIncidence<G>.positions(of: rightVertices, cancellation: cancellation)
            else { return nil }
            let observingRows = refinementObservation != nil && iterations > 0
            let left = IndexedIncidence(first, vertices: leftVertices, positions: sources, keepingEdges: rules.edge != nil, observingRows: observingRows)
            guard !cancellation.hasRunOut else { return nil }
            let right = IndexedIncidence(second, vertices: rightVertices, positions: targets, keepingEdges: rules.edge != nil, observingRows: observingRows)
            guard !cancellation.hasRunOut else { return nil }
            if rules.vertex == nil, rules.edge == nil, observation == nil, refinementObservation == nil, left.outgoing == right.outgoing {
                return table(for: leftVertices, cancellation: cancellation) { rightVertices[$0] }
            }
            var degreeClasses: [IndexedIncidence<G>.Degree: Int] = [:]
            var leftColors = left.degrees.map { color(for: $0, in: &degreeClasses) }
            var rightColors = right.degrees.compactMap { degreeClasses[$0] }
            guard leftColors.count == rightColors.count else { return nil }

            if let observer = refinementObservation {
                for (vertices, colors) in [(leftVertices, leftColors), (rightVertices, rightColors)] {
                    for (vertex, color) in zip(vertices, colors) {
                        guard !cancellation.hasRunOut else { return nil }
                        observer.receive(.vertexLabeled(.init(vertex: vertex, label: color)))
                    }
                }
            }
            var classCount = degreeClasses.count
            for round in 0 ..< max(0, iterations) {
                if cancellation.hasRunOut { return nil }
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
                guard !cancellation.hasRunOut else { return nil }
                let leftClassCount = classes.count
                rightColors = refine(
                    right,
                    colors: rightColors,
                    classes: &classes,
                    includeIncoming: includeIncoming,
                    round: round,
                    observation: refinementObservation
                )
                guard !cancellation.hasRunOut, leftClassCount == classes.count else { return nil }
                // Signatures contain the old color; an unchanged number of classes means no class split.
                if classes.count == classCount {
                    if let refinementObservation {
                        guard let first = table(for: leftVertices, cancellation: cancellation, value: { leftColors[$0] }) else { return nil }
                        refinementObservation.receive(.labelsStabilized(first))
                        guard let second = table(for: rightVertices, cancellation: cancellation, value: { rightColors[$0] }) else { return nil }
                        refinementObservation.receive(.labelsStabilized(second))
                    }
                    break
                }
                classCount = classes.count
            }

            guard !cancellation.hasRunOut else { return nil }
            return findMapping(
                left,
                right,
                rules: rules,
                leftColors: leftColors,
                rightColors: rightColors,
                classCount: classCount,
                observation: observation
            )
        }

        // Positions already established uniqueness. Hashing a key can cancel even on the last insertion.
        private static func table<Value>(
            for vertices: [Vertex],
            cancellation: GraphCancellation,
            value: (Int) -> Value
        ) -> [Vertex: Value]? {
            guard !cancellation.hasRunOut else { return nil }
            var result: [Vertex: Value] = Dictionary(minimumCapacity: vertices.count)
            for (index, vertex) in vertices.enumerated() {
                result[vertex] = value(index)
                guard !cancellation.hasRunOut else { return nil }
            }
            return result
        }

        private static func refine(
            _ index: IndexedIncidence<G>,
            colors: [Int],
            classes: inout [NeighborhoodColors: Int],
            includeIncoming: Bool,
            round: Int,
            observation: AlgorithmObservation<WeisfeilerLehman<G>.Event>?
        ) -> [Int] {
            let cancellation = index.cancellation
            var next: [Int] = []
            next.reserveCapacity(colors.count)
            for (i, vertex) in index.vertices.enumerated() {
                guard !cancellation.hasRunOut else { return [] }
                if let observation {
                    observation.receive(.vertexExamined(vertex))
                    cancellation.forEach(index.observedRows[i]) { observation.receive(.edgeExamined($0)) }
                    guard !cancellation.hasRunOut else { return [] }
                }
                let signature = NeighborhoodColors(index, vertex: i, colors: colors, includeIncoming: includeIncoming)
                let label = color(for: signature, in: &classes)
                next.append(label)
                observation?.receive(.vertexLabeled(.init(vertex: vertex, label: label)))
            }
            guard !cancellation.hasRunOut else { return [] }
            if let observation {
                guard let labels = table(for: index.vertices, cancellation: cancellation, value: { next[$0] }) else { return [] }
                observation.receive(.iterationCompleted(.init(number: round + 1, labels: labels)))
            }
            return next
        }

        private static func findMapping(
            _ left: IndexedIncidence<G>,
            _ right: IndexedIncidence<G>,
            rules: IsomorphismRules<G>,
            leftColors: [Int],
            rightColors: [Int],
            classCount: Int,
            observation: AlgorithmObservation<VF2<G>.Event>?
        ) -> [Vertex: Vertex]? {
            let cancellation = left.cancellation
            var candidates = Array(repeating: [Int](), count: classCount)
            // Count each left class, then reuse the same storage for its occupied prefix.
            var occupiedPrefix = Array(repeating: 0, count: classCount)
            for i in rightColors.indices {
                candidates[rightColors[i]].append(i)
                occupiedPrefix[leftColors[i]] += 1
            }
            for color in occupiedPrefix.indices {
                guard occupiedPrefix[color] == candidates[color].count else { return nil }
                occupiedPrefix[color] = 0
            }

            // Only skip a prefix known to be occupied. A target rejected by one source may match the next.
            var forward = Array(repeating: -1, count: left.vertices.count)
            var reverse = forward

            // The vertices before `source` are mapped. `nextCandidate` is where each of them continues after a dead end.
            var nextCandidate = Array(repeating: 0, count: forward.count)
            var source = 0
            // An observer expects every pair this search tries, so only an unobserved one may switch.
            var remainingSteps = observation == nil ? 16 * forward.count : .max
            if let vertex = left.vertices.first { observation?.receive(.vertexExamined(vertex)) }
            while source < forward.count {
                guard !cancellation.hasRunOut else { return nil }
                guard remainingSteps > 0 else { return findMappingByClass(left, right, rules: rules) }
                remainingSteps -= 1
                let vertex = left.vertices[source]
                let color = leftColors[source]
                let choices = candidates[color]
                let offset = max(nextCandidate[source], occupiedPrefix[color])
                guard offset < choices.count else {
                    // Every candidate failed, so the vertex before this one tries its next candidate.
                    nextCandidate[source] = 0
                    guard source > 0 else { return nil }
                    source -= 1
                    let target = forward[source]
                    forward[source] = -1
                    reverse[target] = -1
                    let restoredColor = leftColors[source]
                    occupiedPrefix[restoredColor] = min(occupiedPrefix[restoredColor], nextCandidate[source] - 1)
                    observation?.receive(.mappingBacktracked(.init(first: left.vertices[source], second: right.vertices[target])))
                    continue
                }
                let target = choices[offset]
                nextCandidate[source] = offset + 1
                guard reverse[target] < 0 else {
                    if offset == occupiedPrefix[color] { occupiedPrefix[color] += 1 }
                    continue
                }
                observation?.receive(.mappingTried(.init(first: vertex, second: right.vertices[target])))
                guard !cancellation.hasRunOut, rules.vertex?(vertex, right.vertices[target]) != false, !cancellation.hasRunOut,
                    preservesMappedNeighbors(left.outgoing[source], right.outgoing[target], forward, reverse),
                    preservesMappedNeighbors(left.incoming[source], right.incoming[target], forward, reverse)
                else { continue }

                if let matches = rules.edge {
                    guard compatibleEdges(left, right, source, target, forward, matches) else { continue }
                }
                guard !cancellation.hasRunOut else { return nil }
                forward[source] = target
                reverse[target] = source
                if offset == occupiedPrefix[color] { occupiedPrefix[color] += 1 }
                source += 1
                if source < forward.count { observation?.receive(.vertexExamined(left.vertices[source])) }
            }
            guard let mapping = table(for: left.vertices, cancellation: cancellation, value: { right.vertices[forward[$0]] }) else { return nil }
            observation?.receive(.mappingFound(mapping))
            return cancellation.hasRunOut ? nil : mapping
        }

        /// Finds the same mapping as ``findMapping(_:_:rules:leftColors:rightColors:classCount:observation:)`` without its long dead ends.
        ///
        /// Both searches try candidates in the same order. This one refines the classes after every match, which rules out
        /// a wrong candidate at once instead of when the search reaches a neighbor.
        private static func findMappingByClass(
            _ left: IndexedIncidence<G>,
            _ right: IndexedIncidence<G>,
            rules: IsomorphismRules<G>
        ) -> [Vertex: Vertex]? {
            let cancellation = left.cancellation
            let count = left.vertices.count
            func rows(_ first: [[Int: Int]], _ second: [[Int: Int]]) -> [IsomorphismPartition.Row] {
                first.map { $0.map { (vertex: $0.key, count: $0.value) } } + second.map { $0.map { (vertex: $0.key + count, count: $0.value) } }
            }
            var partition = IsomorphismPartition(outgoing: rows(left.outgoing, right.outgoing), incoming: rows(left.incoming, right.incoming))
            guard partition.refine(cancellation) else { return nil }

            var forward = Array(repeating: -1, count: count)
            var classCounts = Array(repeating: 0, count: count)
            var source = 0
            while source < count {
                guard !cancellation.hasRunOut else { return nil }
                guard let target = partition.candidate(for: source, after: forward[source]) else {
                    forward[source] = -1
                    guard source > 0 else { return nil }
                    source -= 1
                    partition.restore(classCounts[source])
                    continue
                }
                forward[source] = target
                guard rules.vertex?(left.vertices[source], right.vertices[target]) != false, !cancellation.hasRunOut else { continue }
                if let matches = rules.edge {
                    guard compatibleEdges(left, right, source, target, forward, matches) else { continue }
                }
                classCounts[source] = partition.classCount
                if partition.match(source, with: target, cancellation: cancellation) {
                    source += 1
                } else {
                    partition.restore(classCounts[source])
                }
            }
            guard !cancellation.hasRunOut else { return nil }
            return table(for: left.vertices, cancellation: cancellation) { right.vertices[forward[$0]] }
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
                guard let candidates = right.bundles[target][other], pair(edges, candidates, left.cancellation, matches) else { return false }
            }
            for start in left.incoming[source].keys where start < source {
                guard let edges = left.bundles[start][source], let candidates = right.bundles[forward[start]][target],
                    pair(edges, candidates, left.cancellation, matches)
                else { return false }
            }
            return true
        }

        // Augment a bipartite matching without recursion. Greedy pairing can strand a later edge.
        private static func pair(
            _ left: [G.EdgeDescriptor],
            _ right: [G.EdgeDescriptor],
            _ cancellation: GraphCancellation,
            _ matches: (G.EdgeDescriptor, G.EdgeDescriptor) -> Bool
        ) -> Bool {
            guard left.count == right.count else { return false }
            guard !cancellation.hasRunOut else { return false }
            if left.count == 1 { return matches(left[0], right[0]) }
            // In matching incidence order, each compatible pair already has a distinct partner.
            // If a later pair fails, earlier matches must still be available for reassignment.
            var prefix = 0
            while prefix < left.count {
                guard !cancellation.hasRunOut else { return false }
                guard matches(left[prefix], right[prefix]) else { break }
                prefix += 1
            }
            guard !cancellation.hasRunOut else { return false }
            if prefix == left.count { return true }

            // The first mismatch is already known, even if a later search displaces that edge.
            func compatible(_ i: Int, _ j: Int) -> Bool {
                (i != prefix || j != prefix) && matches(left[i], right[j])
            }

            var owner = Array(repeating: -1, count: left.count)
            for i in 0 ..< prefix { owner[i] = i }
            // Before root, each entry is the chosen partner. The suffix holds the
            // unclaimed right edges. A direct match consumes one with a single swap.
            var assigned = Array(right.indices)
            func unclaimedPartner(for root: Int) -> Int? {
                for slot in root ..< assigned.count {
                    guard !cancellation.hasRunOut else { return nil }
                    if compatible(root, assigned[slot]) { return slot }
                }
                return nil
            }

            for root in prefix ..< left.count {
                if let slot = unclaimedPartner(for: root) {
                    assigned.swapAt(root, slot)
                    owner[assigned[root]] = root
                    continue
                }
                guard !cancellation.hasRunOut else { return false }
                // Only a displaced edge can use an unclaimed partner now.
                var parent = Array(repeating: -1, count: right.count)
                var pending = [root]
                var free = -1
                while free < 0, let index = pending.popLast() {
                    for j in right.indices where parent[j] < 0 {
                        if index == root && owner[j] < 0 { continue }
                        guard !cancellation.hasRunOut else { return false }
                        guard compatible(index, j) else { continue }
                        parent[j] = index
                        if owner[j] < 0 {
                            free = j
                            break
                        }
                        pending.append(owner[j])
                    }
                }
                guard free >= 0, let slot = assigned[root...].firstIndex(of: free) else { return false }
                // Move the consumed partner out of the suffix and end the chain at root.
                assigned[slot] = assigned[root]
                assigned[root] = -1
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
