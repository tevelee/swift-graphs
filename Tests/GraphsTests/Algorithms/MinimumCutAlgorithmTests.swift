#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MinimumCutAlgorithmTests {

        // MARK: - Two Vertices

        @Test func cutLookupAcceptsEitherIncidence() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let view = graph.undirected()
            let result = try #require(view.minimumCut(using: .stoerWagner(weight: .uniform(1))))
            #expect(result.cutEdges.count == 1)
            for vertex in [a, b] {
                for edge in view.outgoingEdges(of: vertex) {
                    #expect(result.isCutEdge(edge))
                }
            }
        }

        @Test func twoVerticesSingleEdge() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }

            graph.addEdge(from: a, to: b) { $0.weight = 3.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 3.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)
            #expect(result!.cutWeight == 6.0)
            #expect(result!.partitionA.count == 1)
            #expect(result!.partitionB.count == 1)
            #expect(result!.cutEdges.count == 2)
        }

        // MARK: - Triangle

        /// Each phase started from an arbitrary set member and broke connectivity ties in dictionary order,
        /// so among equally light cuts the one returned changed from call to call. On the separate edges
        /// 0–1 and 2–3, partitionA was {0, 1} on some calls and {2, 3} on others.
        @Test func repeatedCallsReturnTheSameCut() {
            var graph = AdjacencyList()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            graph.addEdge(from: v[0], to: v[1]) { $0.weight = 1 }
            graph.addEdge(from: v[2], to: v[3]) { $0.weight = 1 }
            let undirected = graph.undirected()
            let weight = undirected.costFromBase(CostDefinition<AdjacencyList, Double>.property(\.weight))
            var partitions = Set<Set<AdjacencyList.VertexDescriptor>>()
            for size in 1 ... 20 {
                _ = [Int](repeating: size, count: size * 7)
                if let cut = undirected.minimumCut(using: .stoerWagner(weight: weight)) { partitions.insert(cut.partitionA) }
                if let cut = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight))) { partitions.insert(cut.partitionA) }
            }

            #expect(partitions.count == 1)
        }

        @Test func triangleWithDifferentWeights() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            // A --1-- B --2-- C --10-- A
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }
            graph.addEdge(from: c, to: b) { $0.weight = 2.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 10.0 }
            graph.addEdge(from: c, to: a) { $0.weight = 10.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)
            // Minimum cut isolates B: edges A-B (1+1) + B-C (2+2) = 6
            // vs isolating A: edges A-B (1+1) + A-C (10+10) = 22
            // vs isolating C: edges B-C (2+2) + A-C (10+10) = 24
            #expect(result!.cutWeight == 6.0)
        }

        // MARK: - Two Cliques Connected by Weak Edge

        @Test func twoCliquesConnectedByWeakEdge() {
            var graph = AdjacencyList()

            // Clique 1: A, B, C (all connected with weight 10)
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            // Clique 2: D, E, F (all connected with weight 10)
            let d = graph.addVertex { $0.label = "D" }
            let e = graph.addVertex { $0.label = "E" }
            let f = graph.addVertex { $0.label = "F" }

            // Clique 1 edges (bidirectional)
            for (u, v) in [(a, b), (b, c), (a, c)] {
                graph.addEdge(from: u, to: v) { $0.weight = 10.0 }
                graph.addEdge(from: v, to: u) { $0.weight = 10.0 }
            }

            // Clique 2 edges (bidirectional)
            for (u, v) in [(d, e), (e, f), (d, f)] {
                graph.addEdge(from: u, to: v) { $0.weight = 10.0 }
                graph.addEdge(from: v, to: u) { $0.weight = 10.0 }
            }

            // Weak bridge: C -- D with weight 1
            graph.addEdge(from: c, to: d) { $0.weight = 1.0 }
            graph.addEdge(from: d, to: c) { $0.weight = 1.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)
            // The minimum cut should be the weak bridge (weight 1 + 1 = 2)
            #expect(result!.cutWeight == 2.0)
            #expect(result!.cutEdges.count == 2)

            // One partition should be {A, B, C} and the other {D, E, F}
            let clique1: Set = [a, b, c]
            let clique2: Set = [d, e, f]
            #expect(
                (result!.partitionA == clique1 && result!.partitionB == clique2)
                    || (result!.partitionA == clique2 && result!.partitionB == clique1)
            )
        }

        // MARK: - Single Vertex

        @Test func singleVertex() {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result == nil)
        }

        // MARK: - Partition Correctness

        @Test func partitionCorrectness() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            // A --1-- B --1-- C --1-- D, A--10--D
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: d) { $0.weight = 1.0 }
            graph.addEdge(from: d, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: d) { $0.weight = 10.0 }
            graph.addEdge(from: d, to: a) { $0.weight = 10.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)

            // Verify A ∪ B = all vertices
            let allVertices: Set = [a, b, c, d]
            #expect(result!.partitionA.union(result!.partitionB) == allVertices)

            // Verify A ∩ B = ∅
            #expect(result!.partitionA.isDisjoint(with: result!.partitionB))

            // Verify both partitions are non-empty
            #expect(!result!.partitionA.isEmpty)
            #expect(!result!.partitionB.isEmpty)

            // Verify cut edges cross between partitions
            for edge in result!.cutEdges {
                let source = graph.source(of: edge)!
                let destination = graph.destination(of: edge)!
                let crossesPartition =
                    (result!.partitionA.contains(source) && result!.partitionB.contains(destination))
                    || (result!.partitionB.contains(source) && result!.partitionA.contains(destination))
                #expect(crossesPartition)
            }
        }

        // MARK: - Convenience API

        @Test func convenienceAPI() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }

            graph.addEdge(from: a, to: b) { $0.weight = 5.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 5.0 }

            // Test the convenience method that defaults to Stoer-Wagner
            let result = graph.minimumCut(weight: .property(\.weight))

            #expect(result != nil)
            #expect(result!.cutWeight == 10.0)
        }

        // MARK: - isCutEdge

        @Test func isCutEdge() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 100.0 }
            graph.addEdge(from: c, to: a) { $0.weight = 100.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)

            // The minimum cut isolates B (weight 4) rather than cutting the heavy edges
            #expect(result!.cutWeight == 4.0)

            // All cut edges should be reported as cut edges via isCutEdge
            for edge in result!.cutEdges {
                #expect(result!.isCutEdge(edge))
            }

            // Edges not in cutEdges should not be cut edges
            let allEdges = Array(graph.edges())
            let nonCutEdges = allEdges.filter { !result!.isCutEdge($0) }
            for edge in nonCutEdges {
                #expect(!result!.cutEdges.contains(edge))
            }
        }

        // MARK: - Path Graph

        @Test func pathGraph() {
            var graph = AdjacencyList()

            // A --3-- B --1-- C --5-- D
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            let d = graph.addVertex { $0.label = "D" }

            graph.addEdge(from: a, to: b) { $0.weight = 3.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 3.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: c, to: d) { $0.weight = 5.0 }
            graph.addEdge(from: d, to: c) { $0.weight = 5.0 }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result != nil)
            // The weakest link is B--C with weight 2 (1+1 bidirectional)
            #expect(result!.cutWeight == 2.0)
        }

        // MARK: - Observation Support

        /// Exercises all five Stoer-Wagner events through an ordered observation chain.
        ///
        /// Graph: undirected triangle A−B−C with weights 1−1, 2−2, 10−10 (bidirectional).
        /// The minimum cut isolates B, so the algorithm goes through phases, merges vertices,
        /// and finds a new minimum cut.
        /// - `phaseStarted` fires at the beginning of each phase (V−1 phases for V vertices).
        /// - `vertexAdded` fires for each vertex added to the ordering within a phase.
        /// - `phaseCompleted` fires at the end of each phase.
        /// - `verticesMerged` fires when two vertices are merged after a phase.
        /// - `minimumCutImproved` fires when a new best minimum cut is recorded.
        @Test func composedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: a) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 2.0 }
            graph.addEdge(from: c, to: b) { $0.weight = 2.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 10.0 }
            graph.addEdge(from: c, to: a) { $0.weight = 10.0 }

            var startPhase1 = 0
            var startPhase2 = 0
            var addVtx1 = 0
            var addVtx2 = 0
            var phaseEnd1 = 0
            var phaseEnd2 = 0
            var merge1 = 0
            var merge2 = 0
            var newCut1 = 0
            var newCut2 = 0

            typealias Cases = StoerWagner<AdjacencyList, Double>.EventCases
            let algorithm = StoerWagner<AdjacencyList, Double>(edgeWeight: .property(\.weight))
                .observing(Cases.phaseStarted) { _ in startPhase1 += 1 }
                .observing(Cases.vertexAdded) { _ in addVtx1 += 1 }
                .observing(Cases.phaseCompleted) { _ in phaseEnd1 += 1 }
                .observing(Cases.verticesMerged) { _ in merge1 += 1 }
                .observing(Cases.minimumCutImproved) { _ in newCut1 += 1 }
                .observing(Cases.phaseStarted) { _ in startPhase2 += 1 }
                .observing(Cases.vertexAdded) { _ in addVtx2 += 1 }
                .observing(Cases.phaseCompleted) { _ in phaseEnd2 += 1 }
                .observing(Cases.verticesMerged) { _ in merge2 += 1 }
                .observing(Cases.minimumCutImproved) { _ in newCut2 += 1 }

            _ = graph.minimumCut(using: algorithm)

            // V−1 = 2 phases for a 3-vertex graph
            #expect(startPhase1 == 2, "phaseStarted fires once per phase (V−1 = 2 phases)")
            #expect(startPhase2 == 2)
            #expect(addVtx1 >= 2, "vertexAdded fires for each vertex ordered in each phase")
            #expect(addVtx2 >= 2)
            #expect(phaseEnd1 == 2, "phaseCompleted fires once per completed phase")
            #expect(phaseEnd2 == 2)
            #expect(merge1 >= 1, "verticesMerged fires once per phase (V−1 merges for 3-vertex graph)")
            #expect(merge2 >= 1)
            #expect(newCut1 >= 1, "minimumCutImproved fires when a better cut is found")
            #expect(newCut2 >= 1)
            // Both ordered observation groups must see identical event counts.
            #expect(startPhase1 == startPhase2)
            #expect(addVtx1 == addVtx2)
            #expect(phaseEnd1 == phaseEnd2)
            #expect(merge1 == merge2)
            #expect(newCut1 == newCut2)
        }
    }
#endif
