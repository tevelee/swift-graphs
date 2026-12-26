#if compiler(>=6.2)
    import Graphs
    import Testing

    struct PropertyMapMutationTests {
        // Count copy-on-write splits without relying on the allocator or array capacity.
        private struct Row {
            final class Storage { var vertices: [Int] = [] }
            private var storage = Storage()
            private(set) var copies = 0
            var vertices: [Int] { storage.vertices }

            mutating func append(_ vertex: Int) {
                if !isKnownUniquelyReferenced(&storage) {
                    let copy = Storage()
                    copy.vertices = storage.vertices
                    storage = copy
                    copies += 1
                }
                storage.vertices.append(vertex)
            }
        }

        @Test func dictionaryUpdatesCopyOnlyAfterTakingASnapshot() {
            var rows = [0: Row()]
            func append(_ map: inout some MutablePropertyMap<Int, Row?>, _ vertex: Int) {
                map[0]?.append(vertex)
                map[1]?.append(vertex)
            }
            for vertex in 0 ..< 16 { append(&rows.propertyMap, vertex) }
            #expect(rows[0]?.copies == 0)
            let snapshot = rows
            for vertex in 16 ..< 32 { append(&rows.propertyMap, vertex) }
            #expect(rows[0]?.copies == 1)
            #expect(rows[0]?.vertices == Array(0 ..< 32))
            #expect(snapshot[0]?.vertices == Array(0 ..< 16))
            #expect(rows[1] == nil)
        }

        @Test func collectionFieldsResolveOneIndexPerUpdate() {
            struct Stop { var arrivals = Row() }
            var stops = [Stop()]
            var indices: [Int] = []
            func index(_ key: Int) -> Int {
                indices.append(key)
                return key
            }
            stops.withPropertyMap(for: \.arrivals, index: index) { rows in
                for vertex in 0 ..< 32 { rows[0].append(vertex) }
            }
            #expect(indices.count == 32)
            #expect(stops[0].arrivals.copies == 0)
            #expect(stops[0].arrivals.vertices == Array(0 ..< 32))
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
            @Test func gridCellsSeparateSharedRowsOnce() {
                let grid = GridGraph(width: 2, height: 1)
                let origin = GridGraph.Vertex(x: 0, y: 0)
                var rows = grid.vertexMap(repeating: Row())
                for vertex in 0 ..< 32 { rows[origin].append(vertex) }
                #expect(rows[origin].copies == 1)
                #expect(rows[origin].vertices == Array(0 ..< 32))
                #expect(rows[.init(x: 1, y: 0)].vertices.isEmpty)
            }
        #endif
    }
#endif
