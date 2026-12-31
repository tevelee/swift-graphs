import Graphs

/// Independent copies of an empty map can record separate searches.
func hopMaps() {
    typealias Network = WeightedGraph<Int, Int>
    typealias Hops = DictionaryPropertyMap<Int, Int?>
    let graph = Network {
        (0, 1, 4)
        (1, 2, 4)
        (3, 2, 4)
    }

    // A single start needs two hops. Adding a second start puts the same goal one hop away.
    precondition(graph.shortestDistance(from: 0, to: 2) == 2)
    let goal = { (vertex: Int) in vertex == 2 }
    precondition(graph.shortestDistance(from: 0, until: goal) == 2)
    let starts = graph.fromAnyOf([0, 3])
    precondition(starts.shortestDistance(to: 2, using: .bfs()) == 1)
    precondition(starts.shortestDistance(until: goal) == 1)

    let empty = Hops(defaultValue: nil)
    var single = empty
    var several = empty
    graph.shortestDistances(from: 0, storingIn: &single)
    graph.fromAnyOf([0, 3]).shortestDistances(storingIn: &several)
    let project: (Hops) -> [Int?] = [0, 1, 2, 3].map
    precondition(project(single) == [0, 1, 2, nil])
    precondition([0, 1, 2, 3].map(several) == [0, 1, 1, 0])
    var point = empty
    precondition(graph.shortestDistance(from: 0, to: 2, storingIn: &point) == 2)
    precondition(point[2] == 2)
    precondition([0, 1, 2, 3].allSatisfy { empty[$0] == nil })

    let keys = [0, 1, 2, 3]
    let included = DictionaryPropertyMap([1: true, 3: true], defaultValue: false)
    let costs = DictionaryPropertyMap([3: 1], defaultValue: 2)
    let select: (DictionaryPropertyMap<Int, Bool>) -> [Int] = keys.filter
    let minimum: (DictionaryPropertyMap<Int, Int>) -> Int? = keys.min(by:)
    precondition(select(included) == [1, 3] && keys.filter(included) == [1, 3])
    precondition(minimum(costs) == 3 && keys.min(by: costs) == 3)

    // A retained seed, an explicitly borrowed seed and saved method references.
    typealias Step = (Int, (Int) -> Int?) throws -> Int?
    typealias Fill = ([Int], Step) throws -> Hops
    func extend(_ seed: borrowing Hops) -> Hops {
        (copy seed).tabulating([1, 2]) { i, read in (read(i - 1) ?? 0) + 1 }
    }
    let bound: Fill = empty.tabulating
    let unbound: (Hops) -> Fill = Hops.tabulating
    do {
        let first = try bound([0]) { _, _ in 2 }
        let second = try unbound(first)([1]) { _, read in read(0) }
        precondition(empty[0] == nil && first[0] == 2 && first[1] == nil && second[1] == 2)
        precondition(extend(first)[2] == 4 && first[2] == nil)
    } catch {
        preconditionFailure("Unexpected tabulation error: \(error)")
    }

    // A dictionary can clear one distance and replace another without changing the saved row.
    func labels(_ map: some PropertyMap<Int, Int?>) -> [Int?] { keys.map(map) }
    let changes: [Int: Int?] = [0: nil, 2: 5]
    precondition(labels(single.overriding(changes)) == [nil, 1, 5, nil])
    precondition(labels(single.overriding(changes.propertyMap)) == [nil, 1, 5, nil])
    precondition(labels(single) == [0, 1, 2, nil])

    // A statement can still ignore the completion flag and read the settled labels.
    var partial = empty
    graph.fromAnyOf([0, 3]).shortestDistances(storingIn: &partial, using: .bfs().stoppingAfterExpanding(2))
    precondition(labels(partial) == [0, nil, nil, 0])

    // Bind the sources inside a closure to keep the original writer type.
    let write: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Void = { sources, map, strategy in
        graph.fromAnyOf(sources).shortestDistances(storingIn: &map, using: strategy)
    }
    var saved = empty
    write([0, 3], &saved, .bfs())
    precondition(labels(saved) == [0, 1, 1, 0])

    let row: (Int, inout Hops) -> Void = graph.shortestDistances(from:storingIn:)
    let distance: (Int, Int, inout Hops) -> Int? = graph.shortestDistance(from:to:storingIn:)
    var fromOne = empty
    var fromTwo = empty
    row(1, &fromOne)
    precondition(fromOne[2] == 1)
    precondition(distance(2, 0, &fromTwo) == nil && fromTwo[2] == 0)
    print("Verified \(#function)")
}
