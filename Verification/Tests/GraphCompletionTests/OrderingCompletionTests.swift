import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct OrderingCompletionTests {
    @Test func aSavedColoringOffersItsOrderAndEachColorClass() throws {
        let menu = try completions(in: "func read(_ result: GraphColoring<Int, Int>) { _ = result.1️⃣ }")
        let names = menu.filter { $0.baseName == "orderedVertices" || $0.baseName == "vertices" }.map(\.name)
        #expect(names.sorted() == ["orderedVertices", "vertices(with:)"])
    }

    #if FULL_COMPLETIONS
        @Test func communityQueriesNeedVerticesAndOutgoingRows() throws {
            let declaration = "func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
            func names(_ context: String) throws -> Set<String> {
                let menu = try completions(in: "\(context) { _ = graph.1️⃣ }")
                return Set(menu.filter { $0.baseName == "communities" }.map(\.name))
            }
            #expect(try names(declaration) == ["communities()", "communities(using:)"])
            #expect(try names("func use<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor: Hashable").isEmpty)
            #expect(try names("func use<G: IncidenceGraph & VertexListGraph>(_ graph: G)").isEmpty)
            let choices = try completions(in: "\(declaration) { _ = graph.communities(using: .1️⃣) }")
            #expect(Set(choices.filter(\.isStaticMethod).map(\.name)) == ["louvain()", "louvain(resolution:)"])

            func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.communities()
                _ = graph.communities(using: .louvain())
                _ = graph.communities(using: .louvain(resolution: 1.5))
            }
            use(InlineGraph(edges: [(0, 1), (1, 0)]))
        }

        @Test func coloringShorthandsExplainHowToChooseAnotherPalette() throws {
            for palette in ["Int", "NamedColor"] {
                let setup = """
                    func paint(_ graph: WeightedGraph<Int, UInt>) {
                        var colors = DictionaryPropertyMap<Int, \(palette)?>(defaultValue: nil)
                        _ = graph.coloring(storingIn: &colors, using:
                    """
                let choices = try completions(in: "\(setup) .1️⃣) }")
                for (factory, initializer) in [
                    ("greedy()", "GreedyColoring()"),
                    ("dsatur()", "DSatur()"),
                    ("welshPowell()", "WelshPowell()"),
                    ("sequential(orderUsing:)", "SequentialColoring(using:)"),
                ] {
                    let matches = choices.filter { $0.isStaticMethod && $0.name == factory }
                    #expect(matches.count == 1)
                    #expect(matches.first?.documentation?.contains(initializer) == true)
                }
                let orders = try completions(in: "\(setup) .sequential(orderUsing: .1️⃣)) }")
                let names = orders.filter(\.isStaticMethod).map(\.name).sorted()
                #expect(names == ["largestDegreeFirst()", "reverseCuthillMcKee()", "smallestLastVertex()", "sorted(by:)"])
            }
        }

        @Test func outgoingOrdering() throws {
            let declaration = "func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
            func choices(_ query: String) throws -> Set<String> {
                let source = "\(declaration) { _ = graph.\(query) }"
                return try Set(completions(in: source).filter(\.isStaticMethod).map(\.name))
            }
            let strategies = try choices("coloring(using: .1️⃣)")
            #expect(strategies.contains("sequential(orderUsing:)"))
            let orders = try choices("vertexOrder(using: .1️⃣)")
            #expect(orders == ["sorted(by:)", "smallestLastVertex()", "reverseCuthillMcKee()", "largestDegreeFirst()"])
            #expect(try choices("coloring(using: .greedy().ordered(using: .1️⃣))") == orders)
            #expect(try choices("coloring(using: .sequential(orderUsing: .1️⃣))") == orders)
            #expect(try choices("communities(using: .louvain().ordered(using: .1️⃣))") == orders)

            func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.vertexOrder()
                _ = graph.communities(using: .louvain().ordered(using: .largestDegreeFirst()))
                _ = graph.coloring(using: .greedy().ordered { _, _ in false })
                _ = graph.coloring(using: .greedy().ordered(using: .largestDegreeFirst()))
                _ = graph.coloring(using: .sequential(orderUsing: .smallestLastVertex()))
                _ = graph.vertexOrder(using: .reverseCuthillMcKee())
                _ = graph.vertexOrder(using: .sorted { _, _ in false })
            }
            use(InlineGraph(edges: [(0, 1), (1, 0)]))
        }
    #endif

    @Test func coloringStrategyMenusStayWithinTheirFamily() throws {
        for strategy in [".greedy()", ".dsatur()", ".welshPowell()", ".sequential(orderUsing: .sorted(by: <))"] {
            let menu = try completions(in: "func paint(_ graph: InlineGraph<Int, SimpleEdge<Int>>) { _ = graph.coloring(using: \(strategy).1️⃣) }")
            let names = Set(menu.filter { $0.module == "Graphs" }.map(\.baseName))
            #expect(names.contains("observing"))
            #expect(names.isSubset(of: ["observing", "coloring", "ordered", "breakingTies"]))
            if strategy != ".dsatur()" { #expect(!names.contains("breakingTies")) }
            if strategy != ".greedy()" { #expect(!names.contains("ordered")) }
        }
    }
}
