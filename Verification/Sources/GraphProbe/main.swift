import Foundation
import VerificationModel

let streaming = CommandLine.arguments.count == 3 && CommandLine.arguments[2] == "--stream"
guard CommandLine.arguments.count == 2 || streaming else { throw ProbeError.invalidInput }
let parts = CommandLine.arguments[1].split(separator: "/", maxSplits: 1).map(String.init)
guard parts.count == 2 else { throw ProbeError.invalidInput }
func response(to data: Data) throws -> Data {
    let input = try JSONDecoder().decode(Input.self, from: data)
    let fixture = try Fixture(input)
    let output: any Encodable
    switch parts[0] {
        case "search", "traversal":
            output = try fixture.searchResult(parts[0], parts[1])
        case "distance" where ["multiSourceHops", "bfsFiltered"].contains(parts[1]):
            output = try fixture.searchResult(parts[0], parts[1])
        case "path", "distance", "paths", "orbit":
            output = try fixture.pathResult(parts[0], parts[1])
        case "components", "topology", "properties", "articulation", "forest", "cut", "flow", "matching":
            output = try fixture.networkResult(parts[0], parts[1])
        case "color", "cliques", "communities", "centrality", "ordering", "euler", "hamilton", "isomorphism", "planarity", "drawing", "generation":
            output = try fixture.analysisResult(parts[0], parts[1])
        default: throw ProbeError.unknownOperation(parts[0])
    }
    return try JSONEncoder().encode(output)
}

if streaming {
    while let line = readLine() {
        var data = try response(to: Data(line.utf8))
        data.append(0x0a)
        try FileHandle.standardOutput.write(contentsOf: data)
    }
} else {
    try FileHandle.standardOutput.write(contentsOf: response(to: FileHandle.standardInput.readDataToEndOfFile()))
}
