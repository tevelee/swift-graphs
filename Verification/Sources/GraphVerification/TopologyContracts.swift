import VerificationEngine
import VerificationModel

extension Input {
    // Remove a whole independent set at once. A blocked remainder cannot run.
    fileprivate var readyBatches: [[Int]] {
        var pending = vertices.sorted { order[$0] < order[$1] }
        var batches: [[Int]] = []
        while !pending.isEmpty {
            let blocked = Set(edges.filter { pending.contains($0.source) }.map(\.target))
            let batch = pending.filter { !blocked.contains($0) }
            guard !batch.isEmpty else { break }
            batches.append(batch)
            pending.removeAll { !blocked.contains($0) }
        }
        return batches
    }

    // Recompute readiness from the input arcs, without a queue or in-degree counts.
    // The last completed predecessor releases the vertex at its final parallel arc.
    fileprivate func readyOrder(prioritized: Bool, ranks: [Int]) -> [Int] {
        var completed: [Int] = []
        func key(_ vertex: Int) -> (Int, Int, Int)? {
            let priority = prioritized ? vertex % 2 : 0
            var release = -1
            var position = ranks[vertex]
            for (id, edge) in edges.enumerated() where edge.target == vertex {
                guard let step = completed.firstIndex(of: edge.source) else { return nil }
                if step >= release {
                    release = step
                    position = id
                }
            }
            return (priority, release, position)
        }

        while true {
            let candidates = vertices.filter { !completed.contains($0) }
            let ready = candidates.compactMap { v in key(v).map { (vertex: v, key: $0) } }
            guard let next = ready.min(by: { $0.key < $1.key }) else { return completed }
            completed.append(next.vertex)
        }
    }

    fileprivate func checkCycle(_ witness: [Int], cyclic: Bool, origin: String) throws {
        if cyclic {
            let valid =
                !witness.isEmpty && Set(witness).count == witness.count
                && witness.indices.allSatisfy { index in
                    let next = witness[(index + 1) % witness.count]
                    return edges.contains { $0.source == witness[index] && $0.target == next }
                }
            try require(valid, "invalid cycle witness", "a simple directed cycle with an implicit closing edge", witness, ["origin": json(origin)])
        } else {
            try require(witness.isEmpty, "unexpected cycle witness", [Int](), witness, ["origin": json(origin)])
        }
    }

    fileprivate func checkOrder(_ actual: [Int], expected: [Int]) throws {
        try require(actual.sorted() == expected.sorted(), "invalid topological permutation", expected.sorted(), actual)
        let ranks = Dictionary(uniqueKeysWithValues: zip(actual, actual.indices))
        for edge in edges {
            guard let end = ranks[edge.target] else { continue }
            try require(ranks[edge.source].map { $0 < end } == true, "edge violates topological order", [edge.source, edge.target], actual)
        }
    }

    fileprivate func checkReads(_ reads: Topology.Reads, origin: String) throws {
        let context = ["origin": json(origin)]
        try require(reads.listings == 1, "repeated vertex listing", 1, reads.listings, context)
        try require(reads.rows.sorted() == Array(vertices), "incorrect outgoing row coverage", Array(vertices), reads.rows, context)
        try require(reads.edges.sorted() == Array(edges.indices), "incorrect destination coverage", Array(edges.indices), reads.edges, context)
    }
}

func checkTopology(_ input: Input, _ strategy: String, _ cyclic: Bool, _ result: Topology) throws {
    let batches = input.readyBatches
    let runnable = batches.flatMap { $0 }
    let schedule = result.schedule
    try require(result.cyclic == cyclic, "incorrect cycle decision", cyclic, result.cyclic)
    try input.checkCycle(result.witness, cyclic: cyclic, origin: "adjacency list")
    if !cyclic || strategy != "dfs" { try input.checkOrder(result.order, expected: runnable) }

    // Fixture inserts vertices by ID. The one-shot graph uses the input's shuffled ranks.
    let storedBatches = batches.map { $0.sorted() }
    let complete = cyclic ? nil : storedBatches
    try require(result.storedBatches == complete, "wrong adjacency list generations", complete, result.storedBatches)
    try require(result.rebuiltBatches == complete, "wrong reconstructed generations", complete, result.rebuiltBatches)

    try require(schedule.cyclic == cyclic, "incorrect single-pass cycle decision", cyclic, schedule.cyclic)
    try input.checkCycle(schedule.witness, cyclic: cyclic, origin: "single pass")
    if strategy != "dfs" {
        let prioritized = strategy == "priority"
        let storedOrder = input.readyOrder(prioritized: prioritized, ranks: Array(input.vertices))
        try require(result.order == storedOrder, "wrong adjacency list ready order", storedOrder, result.order)
        let expected = input.readyOrder(prioritized: prioritized, ranks: input.order)
        try require(schedule.order == expected, "wrong ready order", expected, schedule.order)
    } else if !cyclic {
        try input.checkOrder(schedule.order, expected: runnable)
    }

    let expected = cyclic ? nil : batches
    try require(schedule.batches == expected, "wrong earliest generations", expected, schedule.batches)
    try require(schedule.saved == expected, "wrong saved generations", expected, schedule.saved)
    let witness = cyclic ? schedule.witness : nil
    try require(schedule.blocking == witness, "wrong saved cycle", witness, schedule.blocking)
    try input.checkReads(result.reads, origin: "saved schedule")

    if strategy == "kahn" {
        try require(result.storedReady == storedBatches, "wrong adjacency list ready generations", storedBatches, result.storedReady)
        try require(result.stream?.batches == batches, "wrong lazy generations", batches, result.stream?.batches)
        guard let stream = result.stream else { return }
        let count = cyclic ? 1 : 0
        try require(stream.cycles.count == count, "wrong lazy cycle count", count, stream.cycles.count)
        for cycle in stream.cycles { try input.checkCycle(cycle, cyclic: true, origin: "lazy.topologicalGenerations") }
        try input.checkReads(stream.reads, origin: "lazy.topologicalGenerations")
    }
}
