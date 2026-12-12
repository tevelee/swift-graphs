import Foundation

#if canImport(FoundationXML)
    import FoundationXML
#endif

/// Fixed inputs are individually addressable. A seeded batch is a single CI test per scenario.
func junitReport(rows: [Row], seed: UInt64?) -> Data {
    func clean(_ text: String) -> String {
        String(
            text.unicodeScalars.map { scalar -> Character in
                switch scalar.value {
                    case 9, 10, 13, 0x20 ... 0xD7FF, 0xE000 ... 0xFFFD, 0x10000 ... 0x10FFFF: Character(scalar)
                    default: "�"
                }
            }
        )
    }

    func attribute(_ key: String, _ value: String) -> XMLNode {
        let node = XMLNode(kind: .attribute)
        node.name = key
        node.stringValue = clean(value)
        return node
    }

    func element(_ name: String, _ attributes: [String: String]) -> XMLElement {
        let node = XMLElement(name: name)
        for (key, value) in attributes.sorted(by: { $0.key < $1.key }) {
            node.addAttribute(attribute(key, value))
        }
        return node
    }

    var total = 0
    var failures = 0
    let root = element("testsuites", ["name": "Algorithm verification"])
    for row in rows {
        let runs = row.replays + (row.generated > 0 ? 1 : 0)
        let failed = row.replayResults.filter { $0.issue != nil }.count + (row.generatedFailures > 0 ? 1 : 0)
        total += runs
        failures += failed
        let suite = element("testsuite", ["name": row.operation, "tests": String(runs), "failures": String(failed)])
        root.addChild(suite)
        func test(_ name: String, failure: CaseResult?) -> XMLElement {
            let result = element("testcase", ["classname": row.operation, "name": name])
            if let failure, let issue = failure.issue {
                let detail = element("failure", ["message": issue.rule])
                detail.stringValue = clean("\(failure.name)\nExpected: \(issue.expected.text)\nActual: \(issue.actual.text)")
                result.addChild(detail)
            }
            suite.addChild(result)
            return result
        }
        for replay in row.replayResults { _ = test(replay.name, failure: replay) }
        if row.generated > 0 {
            let batch = test("Generated inputs", failure: row.firstGeneratedFailure)
            let counts = "\(row.generated) evaluated, \(row.generatedFailures) failed" + (seed.map { ", seed \($0)" } ?? "")
            batch.addChild(XMLElement(name: "system-out", stringValue: counts))
        }
    }
    root.addAttribute(attribute("tests", String(total)))
    root.addAttribute(attribute("failures", String(failures)))
    let document = XMLDocument(rootElement: root)
    document.version = "1.0"
    document.characterEncoding = "UTF-8"
    return document.xmlData(options: [.nodePrettyPrint])
}
