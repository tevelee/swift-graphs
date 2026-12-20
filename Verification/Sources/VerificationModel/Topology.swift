package struct Topology: Codable, Hashable, Sendable {
    package struct Reads: Codable, Hashable, Sendable {
        package var listings = 0
        package var rows: [Int] = []
        package var edges: [Int] = []

        package init() {}
    }

    package struct Schedule: Codable, Hashable, Sendable {
        package var cyclic = false
        package var order: [Int] = []
        package var witness: [Int] = []
        package var batches: [[Int]]?
        package var saved: [[Int]]?
        package var blocking: [Int]?

        package init() {}
    }

    package struct Stream: Codable, Hashable, Sendable {
        package var batches: [[Int]] = []
        package var cycles: [[Int]] = []
        package var reads = Reads()

        package init() {}
    }

    package var cyclic: Bool
    package var order: [Int]
    package var witness: [Int]
    package var storedBatches: [[Int]]?
    package var rebuiltBatches: [[Int]]?
    package var storedReady: [[Int]]?
    package var schedule = Schedule()
    package var reads = Reads()
    package var stream: Stream?

    package init(cyclic: Bool, order: [Int], witness: [Int]) {
        self.cyclic = cyclic
        self.order = order
        self.witness = witness
    }
}
