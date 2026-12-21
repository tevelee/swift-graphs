import Dispatch

// Time decisions and rotations separately on the same simple adjacency lists.
let width = 64
let count = width * width
let dumpRows = CommandLine.arguments.contains("--rotations")

for shape in ["path", "grid", "star", "isolates", "wheel"] {
    var rows = [[Int]](repeating: [], count: count)
    func add(_ a: Int, _ b: Int) {
        rows[a].append(b)
        rows[b].append(a)
    }
    for i in 1 ..< count {
        switch shape {
            case "path": add(i - 1, i)
            case "grid":
                if i >= width { add(i - width, i) }
                if i % width != 0 { add(i - 1, i) }
            case "star": add(0, i)
            case "wheel":
                add(0, i)
                add(i, i == count - 1 ? 1 : i + 1)
            default: break
        }
    }

    let expected = LeftRightPlanarity(n: count, adj: rows).planarEmbedding()!
    precondition(expected.count == count)
    for vertex in rows.indices {
        precondition(expected[vertex].sorted() == rows[vertex].sorted())
    }
    if dumpRows {
        print(shape, expected)
        continue
    }

    for extracting in [false, true] {
        var times: [UInt64] = []
        for _ in 0 ..< 7 {
            let start = DispatchTime.now().uptimeNanoseconds
            let engine = LeftRightPlanarity(n: count, adj: rows)
            if extracting {
                let rotation = engine.planarEmbedding()
                times.append(DispatchTime.now().uptimeNanoseconds - start)
                precondition(rotation == expected)
            } else {
                let planar = engine.isPlanar()
                times.append(DispatchTime.now().uptimeNanoseconds - start)
                precondition(planar)
            }
        }
        let phase = extracting ? "embedding" : "decision"
        print("\(shape)-\(phase)", Double(times.sorted()[times.count / 2]) / 1_000_000, "ms")
    }
}
