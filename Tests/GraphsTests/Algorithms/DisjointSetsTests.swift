#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    private struct DisjointSetsTests {
        @Test func joinsAreIncrementalAndPreserveIsolatedVertices() {
            var sets = DisjointSets(["a", "b", "c", "a"])
            #expect(sets.componentCount == 3)
            #expect(!sets.union("a", "missing"))
            #expect(!sets.areConnected("missing", "missing"))
            #expect(sets.union("a", "c"))
            #expect(!sets.union("c", "a"))
            #expect(!sets.insert("c"))
            #expect(sets.componentSizes.sorted() == [1, 2])

            var copy = sets
            #expect(copy.insert("d"))
            #expect(copy.union("b", "d"))
            #expect(copy.union("c", "b"))
            #expect(copy.areConnected("a", "d"))
            #expect(copy.componentCount == 1)
            #expect(!sets.areConnected("a", "b"))
            #expect(sets.componentCount == 2)
        }
    }
#endif
