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

    // A saved reference keeps its published function type.
    let row: (Int, Hops) -> Hops = graph.unweightedDistances(from:storingIn:)
    let distance: (Int, Int, Hops) -> Int? = graph.unweightedDistance(from:to:storingIn:)
    precondition(row(1, empty)[2] == 1)
    precondition(distance(2, 0, empty) == nil)
    print("Verified \(#function)")
}
