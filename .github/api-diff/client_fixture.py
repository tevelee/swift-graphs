"""Representative client stdout, independent of the runner's validation rules."""


def client_log(trait):
    names = [
        "graphInputs", "graphSequences", "scheduleBatches",
        "adjacencyStorage", "labeledEdges", "customGraph", "customBinaryGraph", "searchFactories", "observedRoutes", "observedDistances", "pricedFlows", "savedTies",
        "dagAndDeepeningFactories", "goalFactories", "graphProperties", "inducedCuts", "hopMaps", "partitionClusters", "diagramArrowheads", "composedViews", "graphCapabilities",
        "memoizedRows", "boundRoutes", "savedGraphs", "visitProperties", "derivedProperties", "strategyEvents", "strategyNames",
        "openEvents", "neighborDirection", "storedCollections", "derivedGraphs", "planarGraphs", "hamiltonianConditions",
        "searchRoutes", "vertexQueries", "minimumCuts", "costLiterals", "queryNames", "hopCounts",
    ]
    if trait != "core":
        names.append("factoryReferences")
    if trait == "full":
        names.extend(["assignmentObjectives", "tourFactories", "observedFlows", "scaleFreeGraphs", "randomModels", "graphFamilies", "distanceMetrics"])
    return "".join(f"Verified {name}()\n" for name in names) + f"{trait.title()} client passed"
