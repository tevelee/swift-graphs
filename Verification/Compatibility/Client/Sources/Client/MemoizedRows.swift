import Graphs

func memoizedRows() {
    typealias Roads = WeightedGraph<Int, Int>
    let roads = Roads {
        (0, 1, 5)
        (0, 1, 2)
        (1, 0, 9)
    }
    let express = roads.outgoingEdges(of: 0).first { roads[$0] == 2 }!
    var open = Set(roads.outgoingEdges(of: 0))
    open.remove(express)
    let available = ComputedPropertyMap { (edge: Roads.EdgeDescriptor) in
        open.contains(edge)
    }.memoized(capacity: 3)
    let routes = roads.reversed()
        .filterEdges { available[$0] }
        .orderingOutgoingEdges { roads[$0] < roads[$1] }
        .memoized(capacity: 2)
    let copy = routes

    func check(_ expected: [Int]) {
        let outgoing = routes.outgoingEdges(of: 1)
        let incoming = copy.incomingEdges(of: 0)
        precondition(outgoing.map { roads[$0] } == expected)
        precondition(incoming.count == outgoing.count && Set(incoming) == Set(outgoing))
        precondition(copy.edge(from: 1, to: 0) == outgoing.first)
        precondition(routes.edge(from: 0, to: 1) == nil)
    }

    check([5])
    open.insert(express)
    available.invalidate(express)
    copy.invalidate()
    check([2, 5])
    open.removeAll()
    available.invalidate()
    routes.invalidate()
    check([])
    print("Verified \(#function)")
}
