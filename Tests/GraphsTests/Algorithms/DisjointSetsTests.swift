#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    private struct DisjointSetsTests {
        @Test func joinsAreIncrementalAndPreserveIsolatedVertices() {
            var sets = DisjointSets(["a", "b", "c", "a"])
            #expect(sets.componentCount == 3)
            #expect(sets.union("a", "missing") == false)
            #expect(sets.areConnected("missing", "missing") == false)
            #expect(sets.union("a", "c") == true)
            #expect(sets.union("c", "a") == false)
            #expect(sets.insert("c") == false)
            #expect(sets.componentSizes.sorted() == [1, 2])

            var copy = sets
            #expect(copy.insert("d") == true)
            #expect(copy.union("b", "d") == true)
            #expect(copy.union("c", "b") == true)
            #expect(copy.areConnected("a", "d") == true)
            #expect(copy.componentCount == 1)
            #expect(sets.areConnected("a", "b") == false)
            #expect(sets.componentCount == 2)
        }
    }
#endif
