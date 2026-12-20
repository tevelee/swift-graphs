import Dispatch

// Compile with PlanarDrawingCore.swift to measure the drawing stage alone.
// The rotation is already known, so neither embedding nor verification is timed.
let width = 64
let count = width * width
let dumpCoordinates = CommandLine.arguments.contains("--coordinates")

for shape in ["path", "cycle", "star", "isolates", "grid"] {
    var rows = [[Int]](repeating: [], count: count)
    for vertex in rows.indices {
        switch shape {
            case "path":
                rows[vertex] = [vertex - 1, vertex + 1].filter { rows.indices.contains($0) }
            case "cycle":
                rows[vertex] = [(vertex + count - 1) % count, (vertex + 1) % count]
            case "star":
                rows[vertex] = vertex == 0 ? Array(1 ..< count) : [0]
            case "grid":
                if vertex >= width { rows[vertex].append(vertex - width) }
                if vertex % width != width - 1 { rows[vertex].append(vertex + 1) }
                if vertex + width < count { rows[vertex].append(vertex + width) }
                if vertex % width != 0 { rows[vertex].append(vertex - 1) }
            default: break
        }
    }

    let expected = PlanarDrawingCore.positions(rotation: rows)
    precondition(expected.count == count)
    if dumpCoordinates {
        for (x, y) in expected { print(shape, x, y) }
        continue
    }

    var samples: [UInt64] = []
    for _ in 0 ..< 15 {
        let start = DispatchTime.now().uptimeNanoseconds
        let actual = PlanarDrawingCore.positions(rotation: rows)
        samples.append(DispatchTime.now().uptimeNanoseconds - start)
        precondition(actual.elementsEqual(expected, by: ==))
    }
    print(shape, Double(samples.sorted()[samples.count / 2]) / 1_000_000, "ms")
}
