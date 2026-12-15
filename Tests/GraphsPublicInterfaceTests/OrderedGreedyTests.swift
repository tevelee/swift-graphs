#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    @Test func greedyHonorsSelectedVertexOrder() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        var visited: [AdjacencyList.VertexDescriptor] = []
        let colors = graph.colorGraph(
            using: .greedy().ordered(using: .smallestLastVertex()).observing { event in
                if case .vertexExamined(let vertex) = event { visited.append(vertex) }
            }
        )
        #expect(visited == graph.orderVertices(using: .smallestLastVertex()).orderedVertices)
        #expect(colors.isProper && colors.colorCount == 2)
        let reversed = graph.colorGraph(using: .greedy().ordered(using: .reverseCuthillMcKee()))
        #expect(reversed.vertexColors == graph.colorGraph(using: .sequential(orderUsing: .reverseCuthillMcKee())).vertexColors)
    }

    @Test func greedyUsesCustomAndStableDegreeOrder() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        let order = graph.orderVertices(using: .largestDegreeFirst())
        #expect(order.orderedVertices == [b, a, c])
        let byDegree = graph.colorGraph(using: .greedy().ordered(using: .largestDegreeFirst()))
        #expect(byDegree.vertexColors[b] == 0)
        let custom = graph.colorGraph(using: .greedy().ordered { lhs, rhs in lhs == c && rhs != c })
        #expect(custom.vertexColors[c] == 0 && custom.vertexColors[b] == 1)
    }
#endif
