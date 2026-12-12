// snippet.hide
#if compiler(<6.2) || Optimization
    // snippet.show
    import Graphs

    let friends = InlineGraph(edges: [("Ana", "Bo"), ("Bo", "Cam"), ("Cam", "Ana"), ("Bo", "Dee")])
    let pairs = friends.maximumMatching(using: .blossom())
    print(pairs.matchingSize)  // 2
    if let partner = pairs.partner(of: "Ana") {
        print(partner)  // Cam
    }
    // snippet.hide
    precondition(pairs.matchingSize == 2 && pairs.partner(of: "Ana") == "Cam")
#else
    print("Run swift run --traits Optimization MatchFriends")
#endif
