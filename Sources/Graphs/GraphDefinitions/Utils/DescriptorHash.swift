/// Hashes a number that identifies a vertex or an edge within its graph.
///
/// Algorithms look up descriptors in hash tables on every step, so this hash is a large part of their running time.
/// Descriptors implement `_rawHashValue(seed:)` with it, which is what `Set`, `Dictionary` and Swift Collections call.
/// By default they would run SipHash, which protects a table from keys that an attacker chose. The library assigns these
/// numbers itself, so one multiplication that spreads them over the table is enough.
///
/// Folding the upper half of the product onto the lower half lets every bit of the number and the seed affect the
/// bucket. Two tables with different seeds then have unrelated orders, which keeps copying from one to the other linear.
/// To hash several numbers, pass the hash of one as the seed for the next.
@inlinable
func descriptorHash(_ number: Int, seed: Int) -> Int {
    let product = (UInt64(truncatingIfNeeded: number ^ seed) ^ 0x9E37_79B9_7F4A_7C15).multipliedFullWidth(by: 0xD6E8_FEB8_6659_FD93)
    return Int(truncatingIfNeeded: product.high ^ product.low)
}
