#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Testing
    @testable import Graphs

    struct CommunityDetectionTests {

        /// Communities were listed in dictionary order, which follows storage addresses, so the same call
        /// numbered them differently from call to call, and `communityIndex(for:)` with them. They are listed
        /// by their first vertex in the graph's vertex list.
        @Test func communitiesAreListedByTheirFirstVertex() {
            var graph = AdjacencyList()
            let v = (0 ..< 13).map { _ in graph.addVertex() }
            for (a, b) in [(6, 7), (7, 8), (8, 6), (0, 1), (1, 2), (2, 0), (3, 4), (4, 5), (5, 3)] {
                graph.addEdge(from: v[a], to: v[b])
            }
            let undirected = graph.undirected()
            let expected = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [9], [10], [11], [12]].map { $0.map { v[$0] } }
            var ballast: [Set<Int>] = []
            for size in 1 ... 10 {
                ballast.append(Set(0 ..< size % 13 + 1))
                let result = undirected.detectCommunities()
                #expect(result.communities == expected)
                #expect(result.communityIndex(for: v[9]) == 3)
            }
            #expect(ballast.count == 10)
        }

        @Test func modularityParticipatesInEqualityAtFullPrecision() {
            let a = CommunityDetectionResult(communities: [[0]], modularity: 0)
            let b = CommunityDetectionResult(communities: [[0]], modularity: 0.75e-9)
            let c = CommunityDetectionResult(communities: [[0]], modularity: 1.5e-9)
            #expect(a != b)
            #expect(b != c)
            #expect(a != c)
        }

        @Test(arguments: [2, 3, 5])
        func largeResolutionKeepsRepresentableModularityFinite(_ count: Int) {
            var graph = AdjacencyList()
            for _ in 0 ..< count {
                let vertex = graph.addVertex()
                graph.addEdge(from: vertex, to: vertex)
            }
            // Each singleton has one internal arc and a 1/count share of each volume.
            let resolution = Double.greatestFiniteMagnitude
            let expected = 1 - resolution / Double(count)
            let directed = graph.detectCommunities(using: .louvain(resolution: resolution))
            let undirected = graph.undirected().detectCommunities(using: .louvain(resolution: resolution))
            for result in [directed, undirected] {
                #expect(result.communities.count == count)
                #expect(abs(result.modularity / expected - 1) < 1e-14)
            }
        }

        @Test func modularityOfSingleEdgePartition() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let result = graph.undirected().detectCommunities()
            #expect(result.areInSameCommunity(a, b))
            #expect(result.modularity == 0)

            let lowerResolution = graph.undirected().detectCommunities(using: .louvain(resolution: 0.5))
            #expect(lowerResolution.areInSameCommunity(a, b))
            #expect(lowerResolution.modularity == 0.5)
        }

        private typealias Arc = (Int, Int)
        private typealias Vertex = AdjacencyList.VertexDescriptor

        // Count internal arcs, then independently pair every source with every
        // destination. This avoids maintaining per-community degree totals.
        private func modularity(_ arcs: [Arc], membership: [Int], resolution: Double) -> Double {
            guard !arcs.isEmpty else { return 0 }
            var internalCount = 0
            var expectedPairs = 0
            for (u, v) in arcs {
                if membership[u] == membership[v] { internalCount += 1 }
                for (_, w) in arcs where membership[u] == membership[w] { expectedPairs += 1 }
            }
            let m = Double(arcs.count)
            return Double(internalCount) / m - resolution * Double(expectedPairs) / (m * m)
        }

        private func check(_ count: Int, links: [Arc], groups: [[Int]]) {
            var graph = AdjacencyList()
            let vertices = (0 ..< count).map { _ in graph.addVertex() }
            let arcs = links.flatMap { u, v in [(u, v), (v, u)] }
            for (u, v) in arcs { graph.addEdge(from: vertices[u], to: vertices[v]) }

            let result = graph.detectCommunities()
            let expected = groups.map { group in group.map { vertices[$0] } }
            #expect(result.communityCount == expected.count)
            #expect(result.communities == expected)
            var membership = Array(repeating: -1, count: count)
            for (index, group) in groups.enumerated() {
                for i in group {
                    membership[i] = index
                    #expect(result.communityIndex(for: vertices[i]) == index)
                    #expect(result.community(containing: vertices[i]) == expected[index])
                    for j in vertices.indices {
                        #expect(result.areInSameCommunity(vertices[i], vertices[j]) == group.contains(j))
                    }
                }
            }
            #expect(abs(result.modularity - modularity(arcs, membership: membership, resolution: 1)) < 1e-14)
        }

        @Test func partitionsAndMembershipQueries() {
            check(0, links: [], groups: [])
            check(1, links: [], groups: [[0]])
            check(2, links: [], groups: [[0], [1]])
            check(2, links: [(0, 1)], groups: [[0, 1]])
            check(3, links: [(0, 1)], groups: [[0, 1], [2]])
            check(3, links: [(0, 1), (1, 2)], groups: [[0, 1, 2]])
            check(4, links: [(0, 1), (2, 3)], groups: [[0, 1], [2, 3]])
            check(4, links: [(0, 1), (1, 2), (2, 0)], groups: [[0, 1, 2], [3]])

            var links: [Arc] = []
            for start in [0, 5] {
                for i in start ..< (start + 5) {
                    for j in (i + 1) ..< (start + 5) { links.append((i, j)) }
                }
            }
            links += [(2, 6), (4, 8)]
            check(10, links: links, groups: [[0, 1, 2, 3, 4], [5, 6, 7, 8, 9]])
        }

        @discardableResult
        private func checkPhases(_ count: Int, arcs: [Arc], resolution: Double) -> Double {
            var graph = AdjacencyList()
            let vertices = (0 ..< count).map { _ in graph.addVertex() }
            for (u, v) in arcs { graph.addEdge(from: vertices[u], to: vertices[v]) }

            // Move events use the initial singleton indices. Final group numbers
            // are compacted, so compare the groups themselves after replay.
            var membership = Array(vertices.indices)
            var started = 0
            var completed = 0
            var finalScore: Double?
            let strategy = LouvainCommunityDetectionAlgorithm<AdjacencyList>(resolution: resolution).observing { event in
                switch event {
                    case .phaseStarted(let phase):
                        #expect(phase == completed && started == completed)
                        started += 1
                    case .vertexMoved(let vertex, let community):
                        guard let i = vertices.firstIndex(of: vertex) else {
                            Issue.record("Move references an unknown vertex")
                            return
                        }
                        #expect(membership[i] != community)
                        membership[i] = community
                    case .iterationCompleted(let phase, let score):
                        #expect(phase == completed && started == completed + 1)
                        let expected = modularity(arcs, membership: membership, resolution: resolution)
                        #expect(abs(score - expected) < 1e-14)
                        finalScore = score
                        completed += 1
                    case .modularityImproved(let score): #expect(score == finalScore)
                }
            }
            let result = graph.detectCommunities(using: strategy)
            var groups: [[Vertex]] = []
            for i in vertices.indices where membership.firstIndex(of: membership[i]) == i {
                groups.append(vertices.indices.filter { membership[$0] == membership[i] }.map { vertices[$0] })
            }
            #expect(result.communities == groups)
            #expect(started == completed && completed > 0)
            #expect(result.modularity == finalScore)
            #expect(result == graph.detectCommunities(using: .louvain(resolution: resolution)))
            if resolution == 1 { #expect(result == graph.detectCommunities()) }
            return result.modularity
        }

        @Test(arguments: 0 ..< 512)
        func directedModularityAtEveryPhase(_ mask: Int) {
            var arcs: [Arc] = []
            for bit in 0 ..< 9 where mask & (1 << bit) != 0 { arcs.append((bit / 3, bit % 3)) }
            for resolution in [0.5, 1.0, 2.0] { checkPhases(3, arcs: arcs, resolution: resolution) }
        }

        @Test func pathResolutionsAndDefaultStrategy() {
            let path: [Arc] = [(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2)]
            for resolution in [0.5, 2.0] { checkPhases(4, arcs: path, resolution: resolution) }
            // Either central cut leaves six internal arcs and volumes three and five.
            let score = checkPhases(5, arcs: path + [(3, 4), (4, 3)], resolution: 1)
            #expect(score == 6.0 / 8 - 34.0 / 64)
        }

        @Test func composedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let v = (0 ..< 6).map { _ in graph.addVertex() }
            let links: [Arc] = [(0, 1), (1, 2), (2, 0), (3, 4), (4, 5), (5, 3), (2, 3)]
            for (a, b) in links {
                let weight = (a, b) == (2, 3) ? 0.1 : 1.0
                graph.addEdge(from: v[a], to: v[b]) { $0.weight = weight }
                graph.addEdge(from: v[b], to: v[a]) { $0.weight = weight }
            }

            enum Step: Equatable {
                case start(Int)
                case move(Vertex, Int)
                case improve(Double)
                case finish(Int, Double)
            }
            var first: [Step] = []
            var second: [Step] = []
            typealias Cases = LouvainCommunityDetectionAlgorithm<AdjacencyList>.EventCases
            let algorithm = LouvainCommunityDetectionAlgorithm<AdjacencyList>()
                .observing(Cases.phaseStarted) { first.append(.start($0)) }
                .observing(Cases.vertexMoved) { first.append(.move($0.vertex, $0.community)) }
                .observing(Cases.modularityImproved) { first.append(.improve($0)) }
                .observing(Cases.iterationCompleted) { first.append(.finish($0.phase, $0.modularity)) }
                .observing(Cases.phaseStarted) { second.append(.start($0)) }
                .observing(Cases.vertexMoved) { second.append(.move($0.vertex, $0.community)) }
                .observing(Cases.modularityImproved) { second.append(.improve($0)) }
                .observing(Cases.iterationCompleted) { second.append(.finish($0.phase, $0.modularity)) }
            let unit = algorithm.detectCommunities(in: graph, observation: nil)
            #expect(first == second)
            #expect(first.first == .start(0))
            #expect(
                first.contains {
                    if case .move = $0 { return true }
                    return false
                }
            )
            #expect(first.contains(.improve(unit.modularity)))
            #expect(
                first.contains {
                    if case .finish = $0 { return true }
                    return false
                }
            )

            // Both triangles have half the volume. The bridge contributes
            // two external arcs of weight one by default and 0.1 when weighted.
            let weighted = graph.detectCommunities(using: .louvain().weighted(by: .property(\.weight)))
            #expect(unit.communities == [[v[0], v[1], v[2]], [v[3], v[4], v[5]]])
            #expect(weighted.communities == unit.communities)
            #expect(abs(unit.modularity - (12.0 / 14 - 0.5)) < 1e-14)
            #expect(abs(weighted.modularity - (12.0 / 12.2 - 0.5)) < 1e-14)
        }
    }
#endif
