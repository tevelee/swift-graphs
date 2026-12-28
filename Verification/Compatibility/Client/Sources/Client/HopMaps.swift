import Graphs

/// A map passed by value stays usable, whether the search borrows it or takes ownership.
func hopMaps() {
    typealias Network = WeightedGraph<Int, Int>
    typealias Hops = DictionaryPropertyMap<Int, Int?>
    let graph = Network {
        (0, 1, 4)
        (1, 2, 4)
        (3, 2, 4)
    }

    let empty = Hops(defaultValue: nil)
    let single = graph.unweightedDistances(from: 0, storingIn: empty)
    let several = graph.unweightedDistances(fromAnyOf: [0, 3], storingIn: empty)
    let project: (Hops) -> [Int?] = [0, 1, 2, 3].map
    precondition(project(single) == [0, 1, 2, nil])
    precondition([0, 1, 2, 3].map(several) == [0, 1, 1, 0])
    precondition(graph.unweightedDistance(from: 0, to: 2, storingIn: empty) == 2)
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
    graph.shortestDistances(fromAnyOf: [0, 3], storingIn: &partial, using: .bfs().stoppingAfterExpanding(2))
    precondition(labels(partial) == [0, nil, nil, 0])

    // A saved reference keeps its published function type.
    let write: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Void = graph.shortestDistances(fromAnyOf:storingIn:using:)
    var saved = empty
    write([0, 3], &saved, .bfs())
    precondition(labels(saved) == [0, 1, 1, 0])

    let row: (Int, Hops) -> Hops = graph.unweightedDistances(from:storingIn:)
    let distance: (Int, Int, Hops) -> Int? = graph.unweightedDistance(from:to:storingIn:)
    precondition(row(1, empty)[2] == 1)
    precondition(distance(2, 0, empty) == nil)
    print("Verified \(#function)")
}
