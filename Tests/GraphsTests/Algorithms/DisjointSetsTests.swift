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

        @Test func componentSizeFollowsMergesAndDistinguishesMissingVertices() {
            var sets = DisjointSets([0, 1, 2, 3, 0])
            #expect(sets.componentSize(containing: 4) == nil)
            #expect(sets.componentSize(containing: 0) == 1)
            sets.union(0, 1)
            sets.union(2, 3)
            var copy = sets
            copy.union(3, 1)
            copy.union(0, 2)
            for vertex in 0 ..< 4 {
                #expect(sets.componentSize(containing: vertex) == 2)
                #expect(copy.componentSize(containing: vertex) == 4)
            }
            copy.insert(4)
            #expect(copy.componentSize(containing: 4) == 1)
            #expect(copy.componentCount == 2)
        }

        @Test func snapshotsReuseRegisteredKeys() {
            let vertices = (0 ..< 256).map { _ in Vertex() }
            var sets = DisjointSets(vertices)
            for vertex in vertices.dropFirst() { sets.union(vertex, vertices[0]) }
            for vertex in vertices { vertex.hashes = 0 }
            let partition = sets.partition()
            #expect(vertices.reduce(0) { $0 + $1.hashes } < vertices.count)
            #expect(partition.groups == [vertices])
            #expect(partition.groupIndex(for: vertices[0]) == 0)
        }

        @Test func snapshotsKeepInsertionOrderAcrossMerges() {
            var sets = DisjointSets<Int>()
            #expect(sets.partition().groups.isEmpty)
            for vertex in [7, 4, 7, 2, 8, 6] { sets.insert(vertex) }
            sets.union(8, 2)
            sets.union(8, 7)
            let saved = sets.partition()
            sets.union(6, 4)
            sets.insert(1)

            #expect(saved.groups == [[7, 2, 8], [4], [6]])
            #expect(saved.vertexToGroup == [7: 0, 4: 1, 2: 0, 8: 0, 6: 2])
            #expect(saved.groupIndex(for: 1) == nil)
            #expect(sets.partition().groups == [[7, 2, 8], [4, 6], [1]])
            #expect(sets.componentCount == 3)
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
