/// Greedily apply strictly smaller candidates until no single simplification preserves the failed rule.
package func shrinking<Sample>(_ candidates: @escaping (Sample) -> [Sample]) -> Reducer<Sample> {
    { sample, observation, evaluate in
        var result = Reduction(input: sample, observation: observation)
        while true {
            var changed = false
            for candidate in candidates(result.input) {
                let next = try evaluate(candidate)
                result.probes += 1
                if let issue = next.issue, !issue.process, issue.rule == observation.issue?.rule {
                    result.input = candidate
                    result.observation = next
                    changed = true
                    break
                }
            }
            if !changed { break }
        }
        result.status = "no single remaining simplification preserves the failed rule"
        return result
    }
}
