#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    struct LabelledIsomorphismTests {
        private typealias Network = WeightedGraph<Int, Int>

        @Test func aLoopMustMatchAtTheMappedVertex() {
            let left = Network(vertices: [0, 1]) { (0, 0, 1) }
            let right = Network(vertices: [0, 1]) { (1, 1, 1) }
            let mapping = left.findIsomorphism(to: right, using: .vf2().matchingEdges { left[$0] == right[$1] })
            #expect(mapping == [0: 1, 1: 0])
        }

        @Test func alignedParallelEdgesNeedOneComparisonPerEdge() {
            var graph = Network(vertices: [0, 1]) {}
            for value in 0 ..< 64 {
                graph.addEdge(from: 0, to: 1, value: value)
            }
            var comparisons = 0
            let found = graph.isIsomorphic(
                to: graph,
                using: .vf2().matchingEdges { left, right in
                    comparisons += 1
                    return graph[left] == graph[right]
                }
            )
            #expect(found)
            #expect(comparisons == 64)
        }

        @Test func aReorderedPairDoesNotRescanEarlierParallelEdges() {
            let count = 128
            var graph = Network(vertices: [0, 1]) {}
            for value in 0 ..< count {
                graph.addEdge(from: 0, to: 1, value: value)
            }

            // In the second case, edge 1 must displace edge 0 from its first choice.
            for ambiguous in [false, true] {
                var comparisons = 0
                let found = graph.isIsomorphic(
                    to: graph,
                    using: .vf2().matchingEdges { left, right in
                        comparisons += 1
                        let a = graph[left]
                        let b = graph[right]
                        if a == 0 { return b == 1 || (ambiguous && b == 0) }
                        return a == 1 ? b == 0 : a == b
                    }
                )
                #expect(found)
                #expect(comparisons <= 3 * count)
            }
        }

        @Test func parallelEdgesCanReassignEarlierMatches() {
            // An edge may accept more than one partner. Try every compatibility table,
            // including tables where the only perfect pairing displaces an earlier match.
            var graph = Network(vertices: [0]) {}
            for value in 0 ..< 3 {
                graph.addEdge(from: 0, to: 0, value: value)
            }
            let permutations = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
            for mask in 0 ..< 512 {
                func allowed(_ source: Int, _ target: Int) -> Bool {
                    mask & (1 << (3 * source + target)) != 0
                }
                let expected = permutations.contains { image in
                    image.indices.allSatisfy { allowed($0, image[$0]) }
                }
                let found = graph.isIsomorphic(to: graph, using: .vf2().matchingEdges { allowed(graph[$0], graph[$1]) })
                #expect(found == expected, "compatibility mask \(mask)")
            }
        }

        // Two possible labels on each directed pair, including loops. A pair
        // can carry neither, either or both. Each label has two independent bits.
        private struct Arc {
            let from: Int
            let to: Int
            let label: Int

            func code(under image: [Int]) -> Int {
                4 * (2 * image[from] + image[to]) + label
            }
        }

        private func network(_ arcs: [Arc]) -> Network {
            var graph = Network(vertices: [0, 1]) {}
            for arc in arcs {
                graph.addEdge(from: arc.from, to: arc.to, value: arc.label)
            }
            return graph
        }

        @Test func bothEdgePredicatesMustHoldForTheSamePairing() {
            let permutations = [[0, 1], [1, 0]]
            for mask in 0 ..< 256 {
                let arcs = (0 ..< 8).compactMap { bit -> Arc? in
                    guard mask & (1 << bit) != 0 else { return nil }
                    return Arc(from: bit / 4, to: bit / 2 % 2, label: bit % 2 * 3)
                }
                let left = network(arcs)
                // Swap vertex names and reverse insertion order. Then change
                // one bit of one label without changing the topology.
                for flip in [0, 1, 2] {
                    let other = arcs.reversed().enumerated().map { index, arc in
                        Arc(from: 1 - arc.from, to: 1 - arc.to, label: arc.label ^ (index == 0 ? flip : 0))
                    }
                    let right = network(other)
                    let target = other.map { $0.code(under: [0, 1]) }.sorted()
                    let valid = permutations.filter { image in arcs.map { $0.code(under: image) }.sorted() == target }

                    func check(_ strategy: some IsomorphismAlgorithm<Network>) {
                        let found = left.findIsomorphism(to: right, using: strategy)
                        let image = found.map { mapping in [mapping[0] ?? -1, mapping[1] ?? -1] }
                        #expect(image.map { valid.contains($0) } ?? valid.isEmpty, "mask \(mask), flip \(flip), \(type(of: strategy))")
                    }
                    func low(_ a: Network.EdgeDescriptor, _ b: Network.EdgeDescriptor) -> Bool { left[a] % 2 == right[b] % 2 }
                    func high(_ a: Network.EdgeDescriptor, _ b: Network.EdgeDescriptor) -> Bool { left[a] / 2 == right[b] / 2 }
                    check(.vf2().matchingEdges(low).matchingEdges(high))
                    check(.weisfeilerLehman().matchingEdges(low).matchingEdges(high))
                    check(.enhancedWeisfeilerLehman().matchingEdges(low).matchingEdges(high))
                }
            }
        }
    }
#endif
