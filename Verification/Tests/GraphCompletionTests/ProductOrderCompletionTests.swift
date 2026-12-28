#if !CORE_COMPLETIONS
    import CompletionTesting
    import Testing

    @Suite(.completion(imports: ["Graphs"], record: .never))
    struct ProductOrderCompletionTests {
        @Test func bothFactorsNeedAnOrder() throws {
            let plain = "WeightedGraph<Int, UInt>"
            let ordered = "DAGView<\(plain)>"
            func choices(_ product: String, _ left: String, _ right: String) throws -> Set<String> {
                let source = "func run(_ graph: \(product)ProductGraph<\(left), \(right)>) { _ = graph.1️⃣ }"
                return Set(try completions(in: source).map(\.baseName)).intersection(["topologicalOrder", "pathCounts", "propagate"])
            }
            for product in ["Cartesian", "Tensor", "Strong", "Lexicographic"] {
                #expect(try choices(product, ordered, ordered) == ["topologicalOrder", "pathCounts", "propagate"])
                #expect(try choices(product, ordered, plain).isEmpty)
                #expect(try choices(product, plain, ordered).isEmpty)
            }
        }
    }
#endif
