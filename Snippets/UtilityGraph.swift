// snippet.hide
#if compiler(<6.2) || (GraphFamilies && Planarity)
    // snippet.show
    import Graphs

    let utilities = CompleteGraph(leftCount: 3, rightCount: 3)
    print(utilities.vertexCount, utilities.edgeCount)  // 6 9
    print(utilities.isPlanar())  // false

    let streets = utilities.undirected()
    print(streets.successors(of: 4).sorted())  // [0, 1, 2]
    // snippet.hide
    precondition(utilities.vertexCount == 6 && utilities.edgeCount == 9)
    precondition(!utilities.isPlanar() && streets.successors(of: 4).sorted() == [0, 1, 2])
#else
    print("Run swift run --traits GraphFamilies,Planarity UtilityGraph")
#endif
