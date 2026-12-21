#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Testing
    @testable import Graphs

    struct IsomorphismAlgorithmTests {

        // MARK: - Test Graphs

        private func createSimpleGraph() -> AdjacencyList {
            createCycleGraph(vertices: ["A", "B", "C"])
        }

        private func createIsomorphicGraph() -> AdjacencyList {
            createCycleGraph(vertices: ["X", "Y", "Z"])
        }

        private func createNonIsomorphicGraph() -> AdjacencyList {
            createPathGraph(vertices: ["P", "Q", "R"])
        }

        func createPathGraph(vertices: [String]) -> AdjacencyList {
            var graph = AdjacencyList()
            let vertexDescriptors = vertices.map { label in graph.addVertex { $0.label = label } }

            for i in 0 ..< (vertexDescriptors.count - 1) {
                graph.addEdge(from: vertexDescriptors[i], to: vertexDescriptors[i + 1])
            }

            return graph
        }

        func createCycleGraph(vertices: [String]) -> AdjacencyList {
            var graph = AdjacencyList()
            let vertexDescriptors = vertices.map { label in graph.addVertex { $0.label = label } }

            for i in 0 ..< vertexDescriptors.count {
                let next = (i + 1) % vertexDescriptors.count
                graph.addEdge(from: vertexDescriptors[i], to: vertexDescriptors[next])
            }

            return graph
        }

        /// Enumerate the six bijections independently of the search and check its actual witness.
        @Test func directedThreeVertexGraphsAgreeWithPermutationOracle() {
            let arcs = [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]
            let permutations = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
            func relabeled(_ mask: Int, by permutation: [Int]) -> Int {
                var result = 0
                for (i, arc) in arcs.enumerated() where mask & (1 << i) != 0 {
                    let mappedArc = (permutation[arc.0], permutation[arc.1])
                    let bit = arcs.firstIndex { $0 == mappedArc }!
                    result |= 1 << bit
                }
                return result
            }

            let graphs = (0 ..< 64).map { mask in
                var graph = AdjacencyList()
                let vertices = (0 ..< 3).map { _ in graph.addVertex() }
                for (i, arc) in arcs.enumerated() where mask & (1 << i) != 0 {
                    graph.addEdge(from: vertices[arc.0], to: vertices[arc.1])
                }
                return (graph, vertices)
            }
            for (i, (left, vertices)) in graphs.enumerated() {
                let orbit = Set(permutations.map { relabeled(i, by: $0) })
                for (j, (right, targets)) in graphs.enumerated() {
                    let witnesses = [
                        left.findIsomorphism(to: right),
                        left.findIsomorphism(to: right, using: .weisfeilerLehman()),
                        left.findIsomorphism(to: right, using: .enhancedWeisfeilerLehman()),
                    ]
                    for mapping in witnesses {
                        #expect((mapping != nil) == orbit.contains(j))
                        guard let mapping else { continue }
                        let permutation = vertices.compactMap { mapping[$0] }.compactMap { targets.firstIndex(of: $0) }
                        #expect(permutations.contains(permutation))
                        if permutations.contains(permutation) {
                            #expect(relabeled(i, by: permutation) == j)
                        }
                    }
                }
            }
        }

        @Test func directedLoopsAndParallelEdgesPreserveMultiplicity() {
            func make(_ arcs: [(Int, Int)]) -> AdjacencyList {
                var graph = AdjacencyList()
                let vertices = (0 ..< 4).map { _ in graph.addVertex() }
                for (from, to) in arcs { graph.addEdge(from: vertices[from], to: vertices[to]) }
                return graph
            }

            // The vertices have identical in- and out-degrees and one loop each in both graphs.
            let loops = (0 ..< 4).map { ($0, $0) }
            let forward = (0 ..< 4).map { ($0, ($0 + 1) % 4) }
            let backward = (0 ..< 4).map { ($0, ($0 + 3) % 4) }
            let doubledCycle = loops + forward.flatMap { [$0, $0] }
            let bidirectedCycle = loops + zip(forward, backward).flatMap { [$0, $1] }
            let graph = make(doubledCycle)
            let permutation = [3, 0, 2, 1]
            let copy = make(doubledCycle.reversed().map { (permutation[$0.0], permutation[$0.1]) })
            let other = make(bidirectedCycle)
            for (candidate, expected) in [(copy, true), (other, false)] {
                #expect(graph.isIsomorphic(to: candidate) == expected)
                #expect(graph.isIsomorphic(to: candidate, using: .weisfeilerLehman()) == expected)
                #expect(graph.isIsomorphic(to: candidate, using: .enhancedWeisfeilerLehman()) == expected)
            }
            // Loops and a directed four-cycle have identical degree sequences.
            #expect(!make(loops).isIsomorphic(to: make(forward)))
            let fan = make([(0, 1), (0, 2)])
            let inward = make([(1, 0), (2, 0)])
            #expect(!fan.isIsomorphic(to: inward))
            #expect(fan.undirected().isIsomorphic(to: inward.undirected()))
        }

        enum Strategy: CaseIterable {
            case vf2, weisfeilerLehman, enhancedWeisfeilerLehman
        }

        enum Example: CaseIterable {
            case relabeled, missingEdge, sameGraph, differentSizes, path, cycle
            case empty, singleton, disconnected, differentComponents, parallel
        }

        private func pair(_ example: Example) -> (AdjacencyList, AdjacencyList, Bool) {
            func make(_ labels: [String], _ arcs: [(Int, Int)]) -> AdjacencyList {
                var graph = AdjacencyList()
                let vertices = labels.map { label in graph.addVertex { $0.label = label } }
                for (from, to) in arcs { graph.addEdge(from: vertices[from], to: vertices[to]) }
                return graph
            }

            switch example {
                case .relabeled:
                    return (createSimpleGraph(), createIsomorphicGraph(), true)
                case .missingEdge:
                    return (createSimpleGraph(), createNonIsomorphicGraph(), false)
                case .sameGraph:
                    let graph = createSimpleGraph()
                    return (graph, graph, true)
                case .differentSizes:
                    return (createSimpleGraph(), createPathGraph(vertices: ["A", "B"]), false)
                case .path:
                    return (createPathGraph(vertices: ["A", "B", "C", "D"]), createPathGraph(vertices: ["W", "X", "Y", "Z"]), true)
                case .cycle:
                    return (createCycleGraph(vertices: ["A", "B", "C", "D"]), createCycleGraph(vertices: ["W", "X", "Y", "Z"]), true)
                case .empty:
                    return (AdjacencyList(), AdjacencyList(), true)
                case .singleton:
                    return (make(["A"], []), make(["B"], []), true)
                case .disconnected:
                    let arcs = [(0, 1), (2, 3)]
                    return (make(["A1", "B1", "C1", "D1"], arcs), make(["A2", "B2", "C2", "D2"], arcs), true)
                case .differentComponents:
                    // Identical degrees, but a directed four-cycle cannot map onto two disjoint two-cycles.
                    let labels = ["A", "B", "C", "D"]
                    return (createCycleGraph(vertices: labels), make(labels, [(0, 1), (1, 0), (2, 3), (3, 2)]), false)
                case .parallel:
                    let left = make(["A", "B"], [(0, 0), (0, 1), (0, 1)])
                    let right = make(["X", "Y"], [(1, 0), (1, 0), (1, 1)])
                    return (left, right, true)
            }
        }

        @Test(arguments: Strategy.allCases, Example.allCases)
        func decisionsAndMappingsAgree(strategy: Strategy, example: Example) throws {
            let (left, right, expected) = pair(example)
            func check(_ algorithm: some IsomorphismAlgorithm<AdjacencyList>) throws {
                #expect(algorithm.areIsomorphic(left, right) == expected)
                let result = algorithm.findIsomorphism(left, right)
                guard expected else {
                    #expect(result == nil)
                    return
                }
                let mapping = try #require(result)
                #expect(Set(mapping.keys) == Set(left.vertices()))
                #expect(Set(mapping.values) == Set(right.vertices()))

                // A bijection must preserve the direction and multiplicity of every edge, including loops.
                for source in left.vertices() {
                    let mappedSource = try #require(mapping[source])
                    for target in left.vertices() {
                        let mappedTarget = try #require(mapping[target])
                        let count = left.edges().filter { left.source(of: $0) == source && left.destination(of: $0) == target }.count
                        let mappedCount = right.edges().filter { right.source(of: $0) == mappedSource && right.destination(of: $0) == mappedTarget }.count
                        #expect(count == mappedCount)
                    }
                }
            }

            switch strategy {
                case .vf2: try check(VF2Isomorphism<AdjacencyList>())
                case .weisfeilerLehman: try check(WeisfeilerLehmanIsomorphism<AdjacencyList>())
                case .enhancedWeisfeilerLehman: try check(EnhancedWeisfeilerLehmanIsomorphism<AdjacencyList>())
            }
        }

        // MARK: - API Convenience

        @Test func graphIsIsomorphicExtension() {
            let graph1 = createSimpleGraph()
            let graph2 = createIsomorphicGraph()
            let graph3 = createNonIsomorphicGraph()

            let vf2 = VF2Isomorphism<AdjacencyList>()

            #expect(graph1.isIsomorphic(to: graph2, using: vf2))
            #expect(!graph1.isIsomorphic(to: graph3, using: vf2))
        }

        @Test func graphFindIsomorphismExtension() {
            let graph1 = createSimpleGraph()
            let graph2 = createIsomorphicGraph()
            let graph3 = createNonIsomorphicGraph()

            let vf2 = VF2Isomorphism<AdjacencyList>()

            let mapping1 = graph1.findIsomorphism(to: graph2, using: vf2)
            #expect(mapping1 != nil)
            #expect(mapping1?.count == 3)

            let mapping2 = graph1.findIsomorphism(to: graph3, using: vf2)
            #expect(mapping2 == nil)
        }

        // MARK: - Algorithm Selection

        @Test func algorithmSelection() {
            let graph1 = createSimpleGraph()
            let graph2 = createIsomorphicGraph()

            let vf2 = VF2Isomorphism<AdjacencyList>.vf2()
            let wl = WeisfeilerLehmanIsomorphism<AdjacencyList>.weisfeilerLehman()

            #expect(graph1.isIsomorphic(to: graph2, using: vf2))
            #expect(graph1.isIsomorphic(to: graph2, using: wl))
        }

        // MARK: - Observation Support

        @Test func vf2WithObservation() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examinedVertices: [AdjacencyList.VertexDescriptor] = []
            var examinedEdges: [AdjacencyList.EdgeDescriptor] = []
            var tryMappings: [(AdjacencyList.VertexDescriptor, AdjacencyList.VertexDescriptor)] = []
            var mappingFound: [AdjacencyList.VertexDescriptor: AdjacencyList.VertexDescriptor]?
            var backtracks: [(AdjacencyList.VertexDescriptor, AdjacencyList.VertexDescriptor)] = []

            let observation = AlgorithmObservation<VF2Isomorphism<AdjacencyList>.Event> { event in
                switch event {
                    case .vertexExamined(let vertex):
                        examinedVertices.append(vertex)
                    case .edgeExamined(let edge):
                        examinedEdges.append(edge)
                    case .mappingTried(let pair):
                        tryMappings.append((pair.first, pair.second))
                    case .mappingFound(let mapping):
                        mappingFound = mapping
                    case .mappingBacktracked(let pair):
                        backtracks.append((pair.first, pair.second))
                }
            }

            let algorithm = VF2Isomorphism<AdjacencyList>()
            let result = algorithm.areIsomorphic(graph1, graph2, observation: observation)

            #expect(result)
            #expect(!examinedVertices.isEmpty)
            //        #expect(!examinedEdges.isEmpty)
            #expect(!tryMappings.isEmpty)
            #expect(mappingFound != nil)
        }

        @Test func weisfeilerLehmanWithObservation() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examinedVertices: [AdjacencyList.VertexDescriptor] = []
            var examinedEdges: [AdjacencyList.EdgeDescriptor] = []
            var labeledVertices: [(AdjacencyList.VertexDescriptor, Int)] = []
            var iterations: [(Int, [AdjacencyList.VertexDescriptor: Int])] = []
            var stabilized: [AdjacencyList.VertexDescriptor: Int]?

            let observation = AlgorithmObservation<WeisfeilerLehmanIsomorphism<AdjacencyList>.Event> { event in
                switch event {
                    case .vertexExamined(let vertex):
                        examinedVertices.append(vertex)
                    case .edgeExamined(let edge):
                        examinedEdges.append(edge)
                    case .vertexLabeled(let labeled):
                        labeledVertices.append((labeled.vertex, labeled.label))
                    case .iterationCompleted(let iteration):
                        iterations.append((iteration.number, iteration.labels))
                    case .labelsStabilized(let labels):
                        stabilized = labels
                }
            }

            let algorithm = WeisfeilerLehmanIsomorphism<AdjacencyList>()
            let result = algorithm.areIsomorphic(graph1, graph2, observation: observation)

            #expect(result)
            #expect(!examinedVertices.isEmpty)
            #expect(!examinedEdges.isEmpty)
            #expect(!labeledVertices.isEmpty)
            #expect(!iterations.isEmpty)
            #expect(stabilized != nil)
        }

        @Test func enhancedWeisfeilerLehmanWithObservation() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examinedVertices: [AdjacencyList.VertexDescriptor] = []
            var examinedEdges: [AdjacencyList.EdgeDescriptor] = []
            var labeledVertices: [(AdjacencyList.VertexDescriptor, Int)] = []
            var iterations: [(Int, [AdjacencyList.VertexDescriptor: Int])] = []
            var stabilized: [AdjacencyList.VertexDescriptor: Int]?

            let observation = AlgorithmObservation<EnhancedWeisfeilerLehmanIsomorphism<AdjacencyList>.Event> { event in
                switch event {
                    case .vertexExamined(let vertex):
                        examinedVertices.append(vertex)
                    case .edgeExamined(let edge):
                        examinedEdges.append(edge)
                    case .vertexLabeled(let labeled):
                        labeledVertices.append((labeled.vertex, labeled.label))
                    case .iterationCompleted(let iteration):
                        iterations.append((iteration.number, iteration.labels))
                    case .labelsStabilized(let labels):
                        stabilized = labels
                }
            }

            let algorithm = EnhancedWeisfeilerLehmanIsomorphism<AdjacencyList>()
            let result = algorithm.areIsomorphic(graph1, graph2, observation: observation)

            #expect(result)
            #expect(!examinedVertices.isEmpty)
            #expect(!examinedEdges.isEmpty)
            #expect(!labeledVertices.isEmpty)
            #expect(!iterations.isEmpty)
            #expect(stabilized != nil)
        }

        // MARK: - Composition

        /// Exercises all five VF2Isomorphism events through a composed observation pair.
        ///
        /// Two identical triangle graphs (isomorphic). VF2 will discover a mapping, triggering
        /// `mappingFound`; it tries vertex mappings (`tryMapping`) and examines vertices and edges.
        /// Since both graphs are isomorphic, backtracking may occur as the algorithm explores the
        /// search space before finding the full mapping.
        @Test func vf2ComposedObservationsReceiveAllEventsInOrder() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examVtx1 = 0
            var examVtx2 = 0
            var tryMap1 = 0
            var tryMap2 = 0
            var mapFound1 = 0
            var mapFound2 = 0
            var observationOrder: [Int] = []

            let algorithm = VF2Isomorphism<AdjacencyList>()
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examVtx1 += 1
                        case .mappingTried: tryMap1 += 1
                        case .mappingFound: mapFound1 += 1
                        default: break
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examVtx2 += 1
                        case .mappingTried: tryMap2 += 1
                        case .mappingFound: mapFound2 += 1
                        default: break
                    }
                }
            let result = graph1.isIsomorphic(to: graph2, using: algorithm)

            #expect(result, "two identical graphs must be isomorphic")
            #expect(examVtx1 >= 1, "examineVertex fires during the search")
            #expect(examVtx2 >= 1)
            #expect(tryMap1 >= 1, "tryMapping fires for each candidate vertex pair")
            #expect(tryMap2 >= 1)
            #expect(mapFound1 >= 1, "mappingFound fires when the full isomorphism is found")
            #expect(mapFound2 >= 1)
            // Both composed observations must see identical event counts and attachment order.
            #expect(examVtx1 == examVtx2)
            #expect(tryMap1 == tryMap2)
            #expect(mapFound1 == mapFound2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }

        /// Exercises all five Weisfeiler-Lehman events through a composed observation pair.
        ///
        /// Two identical triangle graphs (isomorphic). WeisfeilerLehman relabels vertices
        /// iteratively until labels stabilize, firing label and iteration events.
        @Test func weisfeilerLehmanComposedObservationsReceiveAllEventsInOrder() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examVtx1 = 0
            var examVtx2 = 0
            var label1 = 0
            var label2 = 0
            var iter1 = 0
            var iter2 = 0
            var stable1 = 0
            var stable2 = 0

            var examEdge1 = 0
            var examEdge2 = 0
            var observationOrder: [Int] = []

            let algorithm = WeisfeilerLehmanIsomorphism<AdjacencyList>()
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examVtx1 += 1
                        case .edgeExamined: examEdge1 += 1
                        case .vertexLabeled: label1 += 1
                        case .iterationCompleted: iter1 += 1
                        case .labelsStabilized: stable1 += 1
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examVtx2 += 1
                        case .edgeExamined: examEdge2 += 1
                        case .vertexLabeled: label2 += 1
                        case .iterationCompleted: iter2 += 1
                        case .labelsStabilized: stable2 += 1
                    }
                }
            let result = graph1.isIsomorphic(to: graph2, using: algorithm)

            #expect(result, "two identical graphs must be isomorphic")
            #expect(examVtx1 >= 1, "examineVertex fires during label propagation")
            #expect(examVtx2 >= 1)
            #expect(examEdge1 >= 1, "examineEdge fires for each edge examined in the iteration")
            #expect(examEdge2 >= 1)
            #expect(label1 >= 1, "labelVertex fires for each vertex-label assignment")
            #expect(label2 >= 1)
            #expect(iter1 >= 1, "iterationComplete fires after each WL iteration")
            #expect(iter2 >= 1)
            #expect(stable1 >= 1, "labelsStabilized fires when WL converges (once per graph)")
            #expect(stable2 >= 1)
            // Both composed observations must see identical event counts and attachment order.
            #expect(examVtx1 == examVtx2)
            #expect(examEdge1 == examEdge2)
            #expect(label1 == label2)
            #expect(iter1 == iter2)
            #expect(stable1 == stable2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }

        /// Exercises all five enhanced Weisfeiler-Lehman events through a composed
        /// observation pair. Uses two identical triangle graphs (isomorphic).
        @Test func enhancedWeisfeilerLehmanComposedObservationsReceiveAllEventsInOrder() {
            let graph1 = createSimpleGraph()
            let graph2 = createSimpleGraph()

            var examVtx1 = 0
            var examVtx2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var label1 = 0
            var label2 = 0
            var iter1 = 0
            var iter2 = 0
            var stable1 = 0
            var stable2 = 0
            var observationOrder: [Int] = []

            let algorithm = EnhancedWeisfeilerLehmanIsomorphism<AdjacencyList>()
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examVtx1 += 1
                        case .edgeExamined: examEdge1 += 1
                        case .vertexLabeled: label1 += 1
                        case .iterationCompleted: iter1 += 1
                        case .labelsStabilized: stable1 += 1
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examVtx2 += 1
                        case .edgeExamined: examEdge2 += 1
                        case .vertexLabeled: label2 += 1
                        case .iterationCompleted: iter2 += 1
                        case .labelsStabilized: stable2 += 1
                    }
                }
            let result = graph1.isIsomorphic(to: graph2, using: algorithm)

            #expect(result, "two identical triangle graphs must be isomorphic")
            #expect(examVtx1 >= 1, "examineVertex fires for each vertex examined")
            #expect(examVtx2 >= 1)
            #expect(examEdge1 >= 1, "examineEdge fires for each edge in the label propagation")
            #expect(examEdge2 >= 1)
            #expect(label1 >= 1, "labelVertex fires for each vertex-label assignment")
            #expect(label2 >= 1)
            #expect(iter1 >= 1, "iterationComplete fires after each enhanced WL iteration")
            #expect(iter2 >= 1)
            #expect(stable1 >= 1, "labelsStabilized fires when labels converge")
            #expect(stable2 >= 1)
            #expect(examVtx1 == examVtx2)
            #expect(examEdge1 == examEdge2)
            #expect(label1 == label2)
            #expect(iter1 == iter2)
            #expect(stable1 == stable2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }
    }
#endif
