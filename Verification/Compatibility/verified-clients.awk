# Read both client logs. Print one name per completed check only for a valid pair.
BEGIN {
    expected = toupper(substr(trait, 1, 1)) substr(trait, 2) " client passed"
    required = "adjacencyStorage labeledEdges customGraph customBinaryGraph searchFactories observedRoutes observedDistances pricedFlows savedTies"
    required = required " graphCapabilities"
    required = required " dagAndDeepeningFactories goalFactories graphProperties inducedCuts hopMaps partitionClusters diagramArrowheads"
    required = required " storedCollections"
    required = required " composedViews memoizedRows boundRoutes savedGraphs visitProperties derivedProperties strategyEvents strategyNames openEvents neighborDirection derivedGraphs planarGraphs hamiltonianConditions"
    required = required " searchRoutes vertexQueries minimumCuts costLiterals queryNames hopCounts"
    if (trait != "core") required = required " factoryReferences"
    required = required " graphInputs graphSequences"
    if (trait == "full") required = required " assignmentObjectives tourFactories observedFlows scaleFreeGraphs randomModels graphFamilies distanceMetrics"
    if (ENVIRON["REQUIRE_DIAGRAMS"] == "1") required = required " swiftUIArrowheads swiftUIClusters"
    split(required, names)
    for (i in names) checks[names[i]] = 1
}
function reject(message) {
    print message > "/dev/stderr"
    failed = 1
}
{
    last[FILENAME] = $0
}
/^Verified/ {
    if ($0 !~ /^Verified [a-zA-Z_][a-zA-Z_0-9]*\(\)$/) {
        reject(FILENAME ": malformed check: " $0)
        next
    }
    name = substr($2, 1, length($2) - 2)
    checks[name] = 1
    if (++seen[FILENAME, name] > 1) reject(FILENAME ": repeated check " name)
}
END {
    for (i = 1; i <= 2; i++) {
        file = ARGV[i]
        if (last[file] != expected) reject(file ": expected " expected)
        for (name in checks) {
            if (!seen[file, name]) reject(file ": missing check " name)
        }
    }
    if (failed) exit 1
    for (name in checks) print name
}
