package struct EulerianReport: Codable {
    package let hasPath: Bool
    package let hasCycle: Bool
    package let bfsPath: Bool
    package let bfsCycle: Bool
    package let dfsPath: Bool
    package let dfsCycle: Bool
    package let path: Route?
    package let cycle: Route?
    package let rereads: [String]

    package init(
        hasPath: Bool,
        hasCycle: Bool,
        bfsPath: Bool,
        bfsCycle: Bool,
        dfsPath: Bool,
        dfsCycle: Bool,
        path: Route?,
        cycle: Route?,
        rereads: [String]
    ) {
        self.hasPath = hasPath
        self.hasCycle = hasCycle
        self.bfsPath = bfsPath
        self.bfsCycle = bfsCycle
        self.dfsPath = dfsPath
        self.dfsCycle = dfsCycle
        self.path = path
        self.cycle = cycle
        self.rereads = rereads
    }
}
