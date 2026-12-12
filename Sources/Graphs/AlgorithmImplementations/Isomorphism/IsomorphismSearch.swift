#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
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

        init(_ graph: G, vertices: [Vertex]) {
            self.vertices = vertices
            incoming = Array(repeating: [:], count: vertices.count)
            outgoing = incoming
            degrees = Array(repeating: Degree(), count: vertices.count)
            let positions = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            for (source, vertex) in vertices.enumerated() {
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let end = graph.destination(of: edge), let target = positions[end] else { continue }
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
        static func sameSize(_ first: G, _ second: G) -> Bool {
            first.vertexCount == second.vertexCount && first.edgeCount == second.edgeCount
        }

        @inlinable
        static func find(
            _ first: G,
            _ second: G,
            iterations: Int = 0,
            includeIncoming: Bool = false,
            observation: AlgorithmObservation<VF2Isomorphism<G>.Event>? = nil,
            refinementObservation: AlgorithmObservation<WeisfeilerLehmanIsomorphism<G>.Event>? = nil
        ) -> [G.VertexDescriptor: G.VertexDescriptor]? {
            let leftVertices = Array(first.vertices())
            let rightVertices = Array(second.vertices())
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

            if degreeDifferences.isEmpty, observation == nil, refinementObservation == nil {
                // Check the frequent case of a witness in vertex-list order before building either index.
                let mapping = Dictionary(uniqueKeysWithValues: zip(leftVertices, rightVertices))
                if preservesEdges(first, second, leftVertices, rightVertices, mapping) { return mapping }
            }
            return search(
                first,
                second,
                leftVertices: leftVertices,
                rightVertices: rightVertices,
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
            leftVertices: [Vertex],
            rightVertices: [Vertex],
            iterations: Int,
            includeIncoming: Bool,
            observation: AlgorithmObservation<VF2Isomorphism<G>.Event>?,
            refinementObservation: AlgorithmObservation<WeisfeilerLehmanIsomorphism<G>.Event>?
        ) -> [Vertex: Vertex]? {
            let left = IndexedIncidence(first, vertices: leftVertices)
            let right = IndexedIncidence(second, vertices: rightVertices)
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
                    first,
                    left,
                    colors: leftColors,
                    classes: &classes,
                    includeIncoming: includeIncoming,
                    round: round,
                    observation: refinementObservation
                )
                let leftClassCount = classes.count
                rightColors = refine(
                    second,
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
                leftColors: leftColors,
                rightColors: rightColors,
                classCount: classCount,
                observation: observation
            )
        }

        private static func refine(
            _ graph: G,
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
                    for edge in graph.outgoingEdges(of: vertex) { observation.receive(.edgeExamined(edge)) }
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
                guard preservesMappedNeighbors(left.outgoing[source], right.outgoing[target], forward, reverse),
                    preservesMappedNeighbors(left.incoming[source], right.incoming[target], forward, reverse)
                else { continue }

                forward[source] = target
                reverse[target] = source
                source += 1
                if source < forward.count { observation?.receive(.vertexExamined(left.vertices[source])) }
            }
            let mapping = Dictionary(uniqueKeysWithValues: zip(left.vertices, forward.map { right.vertices[$0] }))
            observation?.receive(.mappingFound(mapping))
            return mapping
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
