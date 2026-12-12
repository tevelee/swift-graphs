import Foundation

/// A typed input, per-request fixture and algorithm call exposed through the JSON worker protocol.
package struct WorkerOperation {
    package let id: String
    package let response: (Data) throws -> Data

    package init<Input: Decodable, Fixture>(
        _ id: String,
        setup: @escaping (Input) throws -> Fixture,
        run: @escaping (Fixture) throws -> any Encodable
    ) {
        self.id = id
        response = { data in
            let input = try JSONDecoder().decode(Input.self, from: data)
            let fixture = try setup(input)
            return try JSONEncoder().encode(run(fixture))
        }
    }

    /// Use the decoded input directly when an algorithm needs no additional setup.
    package init<Input: Decodable>(_ id: String, run: @escaping (Input) throws -> any Encodable) {
        self.init(id, setup: { (input: Input) in input }, run: run)
    }
}

/// Resolves operation IDs for isolated one-shot and newline-delimited streaming workers.
package struct WorkerRegistry {
    private let operations: [String: WorkerOperation]

    package init(_ operations: [WorkerOperation]) throws {
        var registered: [String: WorkerOperation] = [:]
        for operation in operations {
            guard registered.updateValue(operation, forKey: operation.id) == nil else {
                throw Usage("duplicate worker operation \(operation.id)")
            }
        }
        self.operations = registered
    }

    package func operation(_ id: String) throws -> WorkerOperation {
        guard let operation = operations[id] else { throw Usage("unknown worker operation \(id)") }
        return operation
    }

    /// The first argument selects the operation. Streaming runs setup anew for every line.
    package func serve(arguments: [String]) throws {
        let streaming = arguments.count == 2 && arguments[1] == "--stream"
        guard arguments.count == 1 || streaming else { throw Usage("expected OPERATION [--stream]") }
        let handler = try operation(arguments[0])
        if streaming {
            while let line = readLine() {
                var response = try handler.response(Data(line.utf8))
                response.append(0x0a)
                try FileHandle.standardOutput.write(contentsOf: response)
            }
        } else {
            let input = FileHandle.standardInput.readDataToEndOfFile()
            try FileHandle.standardOutput.write(contentsOf: handler.response(input))
        }
    }
}
