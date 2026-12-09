import VerificationModel

/// SplitMix64. Draws and permutations depend only on this algorithm and the run seed.
struct Generator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }

    mutating func draw(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.count))
    }

    mutating func graph(_ op: String) -> Input {
        let parts = op.split(separator: "/")
        let family = parts[0]
        let strategy = parts[1]
        let endpoints = ["path", "distance", "paths", "search", "orbit", "flow"].contains(family)
        let minimum = strategy == "wattsStrogatz" ? 3 : (family == "flow" ? 2 : (endpoints ? 1 : 0))
        let n = draw(minimum ... 7)
        var ranks = Array(0 ..< n)
        for i in ranks.indices.dropFirst().reversed() { ranks.swapAt(i, draw(0 ... i)) }
        let source = endpoints ? draw(0 ... (n - 1)) : nil
        var target = endpoints ? draw(0 ... (n - 1)) : nil
        if let source, family == "flow" { target = (source + draw(1 ... (n - 1))) % n }
        let parameter = draw(0 ... 4)
        var pairs: [[Int]] = []
        if n > 0 && family != "generation" {
            if ["planarity", "drawing", "cliques", "hamilton", "isomorphism"].contains(family) && draw(0 ... 1) == 1 {
                let density = draw(1 ... 4)
                for a in 0 ..< n { for b in (a + 1) ..< n where draw(1 ... 4) <= density { pairs.append([a, b]) } }
            } else {
                for _ in 0 ..< draw(0 ... 14) { pairs.append([draw(0 ... (n - 1)), draw(0 ... (n - 1))]) }
            }
        }
        let signed = ["spfa", "bellmanFord", "johnson", "floydWarshall", "minCost"].contains(strategy)
        let potentials = ranks.map { _ in signed ? draw(-4 ... 4) : 0 }
        var seen = Set<[Int]>()
        var edges: [Arc] = []
        for p in pairs {
            let a = p[0]
            let b = p[1]
            if strategy == "matrix" && !seen.insert(p).inserted { continue }
            if family == "matching" && (a % 2 != 0 || b % 2 != 1) { continue }
            let base = strategy.hasPrefix("negativeCycle") ? draw(-4 ... 4) : draw(0 ... 9)
            edges.append(Arc(source: a, target: b, weight: base + potentials[b] - potentials[a], capacity: family == "flow" ? draw(0 ... 3) : 1))
        }
        return Input(count: n, edges: edges, order: ranks, source: source, target: target, parameter: parameter)
    }
}

func fingerprint(_ bytes: some Sequence<UInt8>) -> UInt64 {
    bytes.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
}
