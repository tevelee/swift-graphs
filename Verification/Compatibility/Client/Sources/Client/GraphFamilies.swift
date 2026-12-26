#if FULL
    import Graphs

    /// Counts what each family is built from.
    func graphFamilies() {
        precondition(CycleGraph(vertexCount: 4).edgeCount == 4 && PathGraph(vertexCount: 4).edgeCount == 3)
        let star = StarGraph(leafCount: 4)
        precondition(star.vertexCount == 5 && star.outDegree(of: star.hub) == 4)
        precondition(WheelGraph(spokeCount: 4).vertexCount == 5 && LadderGraph(rungCount: 4).vertexCount == 8)
        precondition(CompleteGraph(vertexCount: 4).edgeCount == 12)
        precondition(CompleteGraph(leftCount: 2, rightCount: 3).edgeCount == 6)
        precondition(CompleteBipartiteGraph(leftCount: 2, rightCount: 3).edgeCount == 6)
        print("Verified \(#function)")
    }
#endif
