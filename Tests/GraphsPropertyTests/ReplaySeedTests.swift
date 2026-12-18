import Testing

@Suite struct ReplaySeedTests {
    @Test func acceptsBareSeedsAndPropertyBasedHints() throws {
        let seed = "9Z/pA7iElDRplH7dXcuKk1t3bfy7vA/B2HPY0ctjOLk="
        #expect(try Replay.generator(for: seed).currentSeed == seed)
        #expect(try Replay.generator(for: ".fixedSeed(\"\(seed)\")").currentSeed == seed)
    }

    @Test func rejectsInvalidAndZeroStates() {
        for seed in ["truncated", ".fixedSeed(\"bad\")", "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="] {
            #expect(throws: Replay.InvalidSeed.self) {
                try Replay.generator(for: seed)
            }
        }
    }
}
