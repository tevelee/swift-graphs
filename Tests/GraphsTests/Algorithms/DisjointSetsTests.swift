#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    private struct DisjointSetsTests {
        private final class Vertex: Hashable {
            var hashes = 0

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test func distinctListingsAvoidASecondLookupPerVertex() {
            let vertices = (0 ..< 4096).map { _ in Vertex() }
            let sets = DisjointSets(vertices)
            #expect(sets.componentCount == vertices.count)
            // Allow incidental hashing, but exclude a second lookup for every insertion.
            let hashes = vertices.reduce(0) { $0 + $1.hashes }
            #expect(hashes <= vertices.count * 3 / 2)
        }

        @Test func registrationContinuesAfterDuplicatesOnASinglePass() {
            let input = [7, 4, 7, 7, 2, 4, 8, 2]
            var reads = 0
            let vertices = AnyIterator<Int> {
                defer { reads += 1 }
                return reads < input.count ? input[reads] : nil
            }
            var sets = DisjointSets(vertices)
            #expect(reads == input.count + 1)
            #expect(sets.componentSizes == [1, 1, 1, 1])
            #expect(sets.union(7, 2) == true)
            #expect(sets.union(4, 8) == true)
            #expect(sets.areConnected(7, 8) == false)
            #expect(sets.componentSizes == [2, 2])
        }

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
