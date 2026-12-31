#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct ColorMapTests {
        struct Exam {
            var slot: Int? = 40
        }

        @Test func colorsOutgoingOnlyGraphsWithACustomColorType() {
            let graph = InlineGraph(edges: [(0, 1), (2, 1)])
            var colors = IndexedPropertyMap(count: 4, repeating: NamedColor?.none)
            let plan = graph.coloring(storingIn: &colors)
            #expect(plan.isProper && plan.colorCount == 2)
            #expect(colors[0] != colors[1] && colors[1] != colors[2])
            #expect(colors[3] == nil)
        }

        @Test func strategyInitializersInferThePaletteFromTheMapOrResult() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            var colors = IndexedPropertyMap(count: 3, repeating: NamedColor?.none)
            let summary = graph.coloring(storingIn: &colors, using: DSatur())
            #expect(summary.isProper && summary.colorCount == 3)
            #expect(Set((0 ..< 3).compactMap { colors[$0] }).count == 3)

            let greedy: GraphColoring<Int, NamedColor> = graph.coloring(using: GreedyColoring())
            let welsh: GraphColoring<Int, NamedColor> = graph.coloring(using: WelshPowell())
            let sequential: GraphColoring<Int, NamedColor> = graph.coloring(using: SequentialColoring(using: .sorted(by: <)))
            for plan in [greedy, welsh, sequential] {
                #expect(plan.isProper && plan.colorCount == 3)
            }
        }

        /// A clique of five needs five colors, one more than the palette has.
        @Test func aPaletteThatRunsOutLeavesTheRestUncolored() {
            func check<G: IncidenceGraph & VertexListGraph>(
                _ graph: G,
                _ algorithm: some ColoringAlgorithm<G, NamedColor>
            ) where G.VertexDescriptor: Hashable {
                let coloring = graph.coloring(using: algorithm)
                #expect(!coloring.isProper)
                #expect(coloring.colorCount == 4)
                #expect(coloring.vertexColors.count == 4)
                #expect(coloring.orderedVertices.count == 5)
                let groups = coloring.orderedVertices.grouped(by: coloring)
                #expect(groups[nil]?.count == 1)
                #expect(Set(coloring.vertexColors.values) == Set(NamedColor.allCases))

                var colors = DictionaryPropertyMap<G.VertexDescriptor, NamedColor?>(defaultValue: .red)
                let summary = graph.coloring(storingIn: &colors, using: algorithm)
                #expect(!summary.isProper && summary.colorCount == 4)
                #expect(graph.vertices().filter { colors[$0] == nil }.count == 1)
            }
            let clique = InlineGraph(edges: (0 ..< 5).flatMap { a in (0 ..< a).map { b in (a, b) } })
            check(clique, GreedyColoring())
            check(clique, DSatur())
            check(clique, WelshPowell())

            var stored = AdjacencyList()
            let vertices = (0 ..< 5).map { _ in stored.addVertex() }
            for (index, vertex) in vertices.enumerated() {
                for earlier in vertices[..<index] { stored.addEdge(from: vertex, to: earlier) }
            }
            check(stored, SequentialColoring(using: SmallestLastVertexOrdering()))

            var colors = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, NamedColor?>(defaultValue: nil)
            #expect(!stored.coloring(storingIn: &colors).isProper)
        }

        /// The palette covers a later vertex even though an earlier one found no color.
        @Test func aVertexWithoutAColorDoesNotStopTheOthers() {
            let graph = InlineGraph(edges: (0 ..< 5).flatMap { a in (0 ..< a).map { b in (a, b) } } + [(4, 5)])
            let coloring = graph.coloring(using: GreedyColoring<InlineGraph<Int, SimpleEdge<Int>>, NamedColor>())
            #expect(!coloring.isProper)
            #expect(coloring.vertexColors.count == 5)
        }

        @Test func coloringStrategiesReplaceStaleColorsAndReportSelfLoops() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: b)

            func check(_ algorithm: some ColoringAlgorithm<AdjacencyList, Int>) {
                var colors = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: 9)
                let summary = graph.coloring(storingIn: &colors, using: algorithm)
                #expect(!summary.isProper)
                #expect(summary.colorCount == 2)
                #expect(Set([colors[a], colors[b]]) == [0, 1])
                #expect(colors[c] == 0)
            }
            check(.greedy())
            check(.sequential(orderUsing: .smallestLastVertex()))
            check(.dsatur())
            check(.welshPowell())
        }

        @Test func dsaturListsEachColorInAssignmentOrder() {
            // The edge takes priority over vertex 0 even though the isolate is listed first.
            let graph = WeightedGraph<Int, UInt>(vertices: [0, 1, 2], edges: [(1, 2, 1)])
            var assigned: [Int] = []
            let observed = graph.coloring(
                using: .dsatur().observing { event in
                    if case .colorAssigned(let vertex, 0) = event { assigned.append(vertex) }
                }
            )
            #expect(assigned == [1, 0])
            #expect(observed.orderedVertices == [1, 2, 0])
            #expect(observed.vertices(with: 0) == assigned)
            #expect(graph.coloring(using: .dsatur()).vertices(with: 0) == assigned)
        }

        @Test func dsaturWritesCallerStorageBeforeReportingEachAssignment() {
            final class Slots: MutablePropertyMap {
                var values = [Int?](repeating: nil, count: 4)
                var reads = 0
                var writes: [Int] = []
                subscript(key: Int) -> Int? {
                    get {
                        reads += 1
                        return values[key]
                    }
                    set {
                        writes.append(key)
                        values[key] = newValue
                    }
                }
            }

            let graph = InlineGraph(edges: [(0, 1), (2, 1)])
            var slots = Slots()
            let observed = slots
            let summary = graph.coloring(
                storingIn: &slots,
                using: .dsatur().observing { event in
                    if case .colorAssigned(let vertex, let color) = event {
                        #expect(observed.values[vertex] == color)
                    }
                }
            )
            #expect(summary.colorCount == 2)
            #expect(slots.values == [1, 0, 1, nil])
            #expect(slots.writes == [1, 0, 2])
            #expect(slots.reads == 0)

            // The triangle leaves stale priorities ahead of the loop. Reuse
            // the same output map to ensure prior assignments are replaced.
            let triangle = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (3, 3)])
            let next = triangle.coloring(storingIn: &slots, using: .dsatur())
            #expect(!next.isProper && next.colorCount == 3)
            #expect(slots.values == [0, 1, 2, 0])
            #expect(slots.reads == 0)
        }

        @Test func writesConflictFreeSlotsToRecords() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let isolate = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: a, to: c)
            var exams = [a: Exam()]
            let makeExam: (AdjacencyList.VertexDescriptor) -> Exam = { _ in Exam() }
            let plan = exams.withPropertyMap(for: \.slot, default: makeExam) { slots in
                graph.coloring(storingIn: &slots)
            }
            #expect(plan.isProper && plan.colorCount == 3)
            #expect(Set([a, b, c].compactMap { exams[$0]?.slot }) == [0, 1, 2])
            #expect(exams[isolate]?.slot == 0)
            let full = graph.coloring()
            #expect(full.isProper && graph.vertices().allSatisfy { exams[$0]?.slot == full.color(for: $0) })

            graph.addEdge(from: b, to: b)
            var colors = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: 30)
            let loop = graph.coloring(storingIn: &colors, using: .greedy())
            #expect(!loop.isProper)
            #expect(colors[b] != nil)
        }
    }
#endif
