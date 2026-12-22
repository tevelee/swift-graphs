"""Representative client stdout, independent of the runner's validation rules."""


def client_log(trait):
    names = [
        "adjacencyStorage", "customGraph", "customBinaryGraph", "searchFactories", "observedRoutes", "observedDistances", "savedTies",
        "dagAndDeepeningFactories", "goalFactories", "graphProperties", "inducedCuts", "composedViews",
        "memoizedRows", "boundRoutes", "visitProperties", "derivedProperties",
    ]
    if trait != "core":
        names.append("factoryReferences")
    if trait == "full":
        names.extend(["tourFactories", "observedFlows", "scaleFreeGraphs"])
    return "".join(f"Verified {name}()\n" for name in names) + f"{trait.title()} client passed"
