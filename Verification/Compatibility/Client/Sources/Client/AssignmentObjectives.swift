#if FULL
    import Graphs

    /// The same two workers favor opposite assignments depending on what the numbers mean.
    func assignmentObjectives() {
        let offers = WeightedGraph<String, UInt> {
            ("Ada", "AM", 1)
            ("Ada", "PM", 8)
            ("Ben", "AM", 4)
            ("Ben", "PM", 2)
        }
        guard let shifts = offers.bipartiteView() else { preconditionFailure("Expected two partitions") }
        let amount = shifts.costFromBase(.value { $0 })
        let cheapest = shifts.maximumMatching(using: .hungarian(minimizing: amount))
        var examined = 0
        let preferred = shifts.maximumMatching(
            using: .hungarian(maximizing: amount).observing(.vertexExamined) { _ in examined += 1 }
        )
        precondition(cheapest.partner(of: "Ada") == "AM" && cheapest.partner(of: "Ben") == "PM")
        precondition(preferred.partner(of: "Ada") == "PM" && preferred.partner(of: "Ben") == "AM")
        precondition(examined > 0)

        func pair<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
            typealias Partners = DictionaryPropertyMap<G.VertexDescriptor, G.VertexDescriptor?>
            let solve: () -> GeneralMatchingResult<G.VertexDescriptor, G.EdgeDescriptor> = graph.maximumMatching
            let write: (inout Partners) -> Int = graph.maximumMatching(storingPartnersIn:)
            var partners = Partners(defaultValue: nil)
            precondition(solve().matchingSize == 2 && write(&partners) == 2)
            precondition(graph.maximumMatching(using: .blossom()).matchingSize == 2)
            precondition(graph.maximumMatching(storingPartnersIn: &partners, using: .blossom()) == 2)
        }
        pair(offers)

        func assign<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(_ graph: G) {
            var partners = DictionaryPropertyMap<G.VertexDescriptor, G.VertexDescriptor?>(defaultValue: nil)
            let count = graph.maximumMatching(storingPartnersIn: &partners)
            let matching = graph.maximumMatching()
            precondition(count == 2 && matching.matchingSize == count)
            for person in graph.leftPartition() {
                precondition(partners[person] == matching.partner(of: person))
            }
        }
        assign(shifts)

        func cover<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(
            _ matching: MatchingResult<G.VertexDescriptor, G.EdgeDescriptor>,
            in graph: G
        ) throws -> Set<G.VertexDescriptor> where G.EdgeDescriptor: Hashable {
            let verify: (G) throws -> Set<G.VertexDescriptor> = matching.verify(in:)
            return try verify(graph)
        }
        precondition((try? cover(cheapest, in: shifts)) == Set(shifts.leftPartition()))
        print("Verified \(#function)")
    }
#endif
