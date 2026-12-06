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
            let plan = graph.colorGraph(storingIn: &colors)
            #expect(plan.isProper && plan.colorCount == 2)
            #expect(colors[0] != colors[1] && colors[1] != colors[2])
            #expect(colors[3] == nil)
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
                graph.colorGraph(storingIn: &slots)
            }
            #expect(plan.isProper && plan.colorCount == 3)
            #expect(Set([a, b, c].compactMap { exams[$0]?.slot }) == [0, 1, 2])
            #expect(exams[isolate]?.slot == 0)
            let full = graph.colorGraph()
            #expect(full.isProper && graph.vertices().allSatisfy { exams[$0]?.slot == full.color(for: $0) })

            graph.addEdge(from: b, to: b)
            var colors = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: 30)
            let loop = graph.colorGraph(storingIn: &colors, using: .greedy())
            #expect(!loop.isProper)
            #expect(colors[b] != nil)
        }
    }
#endif
