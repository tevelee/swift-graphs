package struct StrongComponentTrace: Codable {
    package struct Run: Codable {
        package var groups: [[Int]]
        package var events: [[Int]]

        package init(_ groups: [[Int]] = [], events: [[Int]] = []) {
            self.groups = groups
            self.events = events
        }
    }

    package var tarjan = Run()
    package var stream = Run()
    package var kosaraju = Run()
    package var eventCounts: [Int] = []
    package var rereads: [String] = []

    package init() {}
}
