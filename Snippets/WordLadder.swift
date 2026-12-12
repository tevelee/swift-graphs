import Graphs

let words = ["cold", "gold", "cord", "bold", "ward", "warm", "card"]
let ladder = LazyIncidenceGraph { (word: String) in
    words.filter { zip(word, $0).filter(!=).count == 1 }
}

if let path = ladder.shortestPath(from: "cold", to: "warm") {
    print(path.vertices.joined(separator: " → "))  // cold → cord → card → ward → warm
}
// snippet.hide
precondition(ladder.shortestPath(from: "cold", to: "warm")?.vertices == ["cold", "cord", "card", "ward", "warm"])
