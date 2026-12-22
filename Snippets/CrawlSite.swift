import Graphs

let links = ["/": ["/docs", "/blog"], "/docs": ["/docs/start", "/"], "/blog": ["/docs/start"], "/docs/start": ["/docs"]]

let site = AsyncIncidenceGraph { (page: String) in
    // Download the page here and return the links it contains.
    try await Task.sleep(nanoseconds: 1_000_000)
    return links[page, default: []]
}

for try await visit in site.search(from: "/", maxConcurrentLoads: 8) {
    print(visit.depth, visit.currentVertex)
}

let clicks = try await site.shortestPath(from: "/", to: "/docs/start")
print(clicks?.vertices ?? [])  // ["/", "/docs", "/docs/start"]

let map = try await site.snapshot(from: "/", maximumDepth: 1)
print(map.edgeCount)  // 2
// snippet.hide
precondition(clicks?.vertices == ["/", "/docs", "/docs/start"])
precondition(map.edgeCount == 2)
