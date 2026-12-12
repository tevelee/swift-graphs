// snippet.hide
#if compiler(<6.2) || (BipartiteGraph && Optimization)
    // snippet.show
    import Graphs

    var roster = BipartiteAdjacencyList()
    let ada = roster.addVertex(to: .left)
    let ben = roster.addVertex(to: .left)
    let morning = roster.addVertex(to: .right)
    let evening = roster.addVertex(to: .right)

    roster.addEdge(from: ada, to: morning)
    roster.addEdge(from: ada, to: evening)
    roster.addEdge(from: ben, to: morning)

    let plan = roster.maximumMatching(using: .hopcroftKarp())
    let workers = [ada: "Ada", ben: "Ben"]
    for (name, shift) in [("Morning", morning), ("Evening", evening)] {
        if let worker = plan.partner(of: shift), let person = workers[worker] {
            print(name, person)
        }
    }
    // snippet.hide
    precondition(plan.matchingSize == 2)
    precondition(plan.partner(of: morning) == ben && plan.partner(of: evening) == ada)
    precondition(roster.addEdge(from: ada, to: ben) == nil)
#else
    print("Run swift run --traits BipartiteGraph,Optimization StaffShifts")
#endif
