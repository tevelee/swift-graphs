import Foundation
import Testing
import VerificationEngine

@Test func eachWorkerRequestBuildsANewTypedFixture() throws {
    struct Words: Codable { let values: [String] }

    final class WordList {
        var words: [String]
        init(_ input: Words) { words = input.values }
    }

    let pop = WorkerOperation("words/pop", setup: WordList.init) { list in list.words.popLast() }
    let count = WorkerOperation("words/count") { (input: Words) in input.values.count }
    let registry = try WorkerRegistry([pop, count])
    let payload = try JSONEncoder().encode(Words(values: ["one", "two"]))

    for _ in 0 ..< 2 {
        let response = try registry.operation("words/pop").response(payload)
        #expect(try JSONDecoder().decode(String.self, from: response) == "two")
    }
    let response = try registry.operation("words/count").response(payload)
    #expect(try JSONDecoder().decode(Int.self, from: response) == 2)
    #expect(throws: (any Error).self) { try WorkerRegistry([pop, pop]) }
    #expect(throws: (any Error).self) { try registry.operation("words/unregistered") }
}
