import Graphs

struct Stop {
    let index: Int
}

let connections = [[1, 2], [2], [], []]
let routes = LazyIncidenceGraph { (stop: Stop) in
    connections[stop.index].map(Stop.init(index:))
}
let start = Stop(index: 0)
let end = Stop(index: 2)
let isolated = Stop(index: 3)
var hops = IndexedPropertyMap(count: connections.count, repeating: Int?.none, index: \Stop.index)

// The search writes into this map. Unreachable stops keep their initial nil value.
routes.unweightedDistances(from: start, storingIn: &hops)
if let steps = hops[end] { print(steps) }  // 1
// snippet.hide
precondition(hops[start] == 0 && hops[end] == 1 && hops[isolated] == nil)
