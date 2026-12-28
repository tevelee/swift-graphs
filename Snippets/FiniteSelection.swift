import Graphs

let integers = LazyIncidenceGraph { (n: Int) in [n + 1, n + 2] }
let window = integers.induced(by: 0 ... 5)
let outside = window.edgesLeaving().compactMap(integers.destination)

print(window.vertexCount)  // 6
print(window.edgeCount)  // 9
print(outside)  // [6, 6, 7]

let visits = integers.search(from: 0, using: .bfs().withinHops(2))
let nearby = integers.induced(by: visits.lazy.map(\.currentVertex))
print(nearby.vertices())  // [0, 1, 2, 3, 4]

let stops = integers.induced(by: [0, 1, 4])
print(stops.isConnected())  // false

// snippet.hide
precondition(!stops.isConnected())
precondition(window.vertexCount == 6 && window.edgeCount == 9)
precondition(outside == [6, 6, 7])
precondition(nearby.vertices() == [0, 1, 2, 3, 4])
precondition(nearby.edgeCount == 7)
