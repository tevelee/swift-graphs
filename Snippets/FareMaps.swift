import Graphs

struct Stop {
    let code: String
}

let network = InlineGraph(edges: [("Center", "Park"), ("Center", "Airport")])
var fares = network.makeVertexMap(default: 2)
fares["Airport"] = 8

let returnFare = fares.mapValues { $0 * 2 }
let fee = network.vertexMap { $0 == "Airport" ? 1 : 0 }
let total = returnFare.combining(fee, +)
let affordable = total.mapValues { $0 <= 5 }
let stops = ["Airport", "Park"]

precondition(stops.map(total) == [17, 4])
precondition(stops.filter(affordable) == ["Park"])
precondition(stops.sorted(by: total) == ["Park", "Airport"])
precondition(stops.min(by: total) == "Park")
precondition(stops.sum(of: total) == 21)

let byStop = total.pullback(\Stop.code)
precondition(byStop[Stop(code: "Park")] == 4)

let published = total.materialized(for: stops)
precondition(published == ["Airport": 17, "Park": 4])
