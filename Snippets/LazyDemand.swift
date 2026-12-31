// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    // Eight forks, each followed by a merge. Every route costs 16.
    var roads = WeightedGraph<Int, UInt>()
    for fork in 0 ..< 8 {
        let start = 3 * fork
        for stop in [start + 1, start + 2] {
            roads.addEdge(from: start, to: stop, value: 1)
            roads.addEdge(from: stop, to: start + 3, value: 1)
        }
    }

    var examined = 0
    var reconstructed = 0
    let routes = roads.lazy.allShortestPaths(from: 0, to: 24, weight: .value)
        .observing { event in
            switch event {
                case .vertexExamined: examined += 1
                case .pathFound: reconstructed += 1
                default: break
            }
        }

    let iterator = routes.makeIterator()
    precondition(examined == 0 && reconstructed == 0)

    let first = iterator.next()
    let searchWork = examined
    precondition(searchWork > 0 && reconstructed == 1)

    let second = iterator.next()
    precondition(first?.vertices != second?.vertices)
    precondition(examined == searchWork && reconstructed == 2)

    // Request two routes again from the sequence, starting a fresh search.
    let pair = Array(routes.map(\.vertices).prefix(2))
    precondition(pair.count == 2 && reconstructed == 4)
    precondition(examined == 2 * searchWork)
    // snippet.hide
    precondition(first != nil && second != nil)
    precondition(Array(routes).count == 256)
#endif
