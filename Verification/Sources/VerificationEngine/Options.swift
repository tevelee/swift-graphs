import Foundation

enum Verbosity: String, Decodable { case quiet, normal, verbose }

private struct RunProfile: Decodable {
    let only: [String]?
    let candidates: Int?
    let examples: Int?
    let seed: UInt64?
    let cases: [String]?
    let timeoutMilliseconds: Int?
    let verbosity: Verbosity?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case only, examples, candidates, seed, cases, timeoutMilliseconds, verbosity
    }

    static func load(_ name: String, in directory: URL) throws -> Self {
        let path = name.contains("/") || name.hasSuffix(".json") ? name : "Profiles/\(name).json"
        let url = URL(fileURLWithPath: path, relativeTo: directory)
        do {
            let data = try Data(contentsOf: url)
            let fields = try JSONDecoder().decode([String: JSON].self, from: data)
            let unknown = Set(fields.keys).subtracting(CodingKeys.allCases.map(\.rawValue))
            guard unknown.isEmpty else { throw Usage("unknown fields: \(unknown.sorted().joined(separator: ", "))") }
            return try JSONDecoder().decode(Self.self, from: data)
        } catch { throw Usage("invalid profile \(url.path): \(error)") }
    }
}

package struct Options {
    let only: Set<String>
    let examples: Int
    let candidates: Int
    let seed: UInt64?
    let casePaths: [String]
    let timeoutMilliseconds: Int
    let verbosity: Verbosity
    var corpus = "results"
    var reportDir, replay, probe, caseFilter: String?
    var list = false, listCases = false, help = false
    var generateOnly = false
    var replaysOnly: Bool { replay != nil || caseFilter != nil }

    package init(_ arguments: [String], directory: URL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)) throws {
        var selectors: [String] = []
        var paths: [String] = []
        var pool: Int?
        var budget: Int?
        var timeout: Int?
        var runSeed: UInt64?
        var level: Verbosity?
        var profileName: String?
        var iterator = arguments.makeIterator()
        while let option = iterator.next() {
            func value() throws -> String {
                guard let next = iterator.next(), !next.isEmpty, !next.hasPrefix("--") else { throw Usage("\(option) needs a value") }
                return next
            }
            switch option {
                case "--generate-only": generateOnly = true
                case "--list": list = true
                case "--list-cases": listCases = true
                case "--case": caseFilter = try value()
                case "--help", "-h": help = true
                case "--only": selectors.append(try value())
                case "--profile": profileName = try value()
                case "--candidates":
                    guard let n = try Int(value()) else { throw Usage("--candidates requires an integer") }
                    pool = n
                case "--examples":
                    guard let n = try Int(value()) else { throw Usage("--examples requires a positive integer") }
                    budget = n
                case "--seed":
                    guard let s = try UInt64(value()) else { throw Usage("--seed requires an unsigned 64-bit integer") }
                    runSeed = s
                case "--timeout-ms":
                    guard let n = try Int(value()) else { throw Usage("--timeout-ms requires milliseconds as an integer") }
                    timeout = n
                case "--quiet": level = .quiet
                case "--verbose": level = .verbose
                case "--cases": paths.append(try value())
                case "--corpus": corpus = try value()
                case "--report-dir": reportDir = try value()
                case "--replay": replay = try value()
                case "--probe": probe = try value()
                default: throw Usage("unknown option \(option); see --help")
            }
        }
        let profile = try profileName.map { try RunProfile.load($0, in: directory) }
        only = Set(selectors.isEmpty ? profile?.only ?? [] : selectors)
        candidates = pool ?? profile?.candidates ?? 1
        guard (1 ... 16).contains(candidates) else { throw Usage("candidates must be between 1 and 16") }
        examples = budget ?? profile?.examples ?? 64
        seed = runSeed ?? profile?.seed
        casePaths = (profile?.cases ?? []) + paths
        timeoutMilliseconds = timeout ?? profile?.timeoutMilliseconds ?? Self.defaultTimeout
        verbosity = level ?? profile?.verbosity ?? .normal
        guard examples > 0 else { throw Usage("examples must be a positive integer") }
        guard (1 ..< Int(Int32.max)).contains(timeoutMilliseconds) else { throw Usage("timeout must be between 1 and 2147483646 milliseconds") }
        if generateOnly && (replaysOnly || listCases) { throw Usage("--generate-only conflicts with --case, --list-cases and --replay") }
        if list, caseFilter != nil { throw Usage("use --list-cases with --case to list matching fixed inputs") }
        guard !(list && listCases) else { throw Usage("choose --list for scenarios or --list-cases for fixed inputs") }
    }

    static let defaultTimeout = 3000

    static func help(command: String) -> String {
        """
        \(command) [options]

        Choose what to run
          --generate-only             Skip fixed cases and run the installed generators, including suite recipes
          --list                      List scenario IDs
          --list-cases                List the fixed cases selected for replay
          --only FAMILY|ID            Select a scenario or its family, including descendants (repeatable)
          --case TEXT                 Replay fixed cases whose name or filename contains TEXT (case-insensitive)
          --replay FILE|DIR|-         Replay a file, directory, or standard input
          --cases FILE|DIR            Include additional suites or records (repeatable)

        Configure a run
          --profile NAME|FILE         Load Profiles/NAME.json or a JSON file before applying CLI overrides
          --examples N                Generated inputs per scenario (default 64)
          --candidates N              Prefer unseen feature pairs among 1...16 candidates per input (default 1)
          --seed N                    Unsigned 64-bit seed (default random)
          --timeout-ms N              Deadline per worker query (default 3000)
          --probe EXECUTABLE          Run a different worker binary
          --corpus DIR                Read and save discovered examples (default results)
          --report-dir DIR            Write Markdown, JSON and JUnit reports here
          --quiet | --verbose         Show findings and totals only, or show each case with its input and worker output
          --help, -h                  Show this help

        \(command) --profile ci --list
        \(command) --list-cases
        """
    }
}
