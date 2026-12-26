import Graphs

/// Adds and compares costs with the literals that both releases accept.
func costLiterals() {
    let minutes: Cost<UInt> = 3
    let meters: Cost<Double> = 1.5
    precondition(minutes + 2 == 5 && minutes + (2 as UInt) == .finite(5) && minutes + .finite(2) == 5)
    precondition(meters + 0.5 == 2.0 && Cost<Double>.infinite + 0.5 == nil)
    precondition(Cost.finite(3) + 1 == .finite(4) as Cost<Int>)
    let add: (Cost<Int>, Int) -> Cost<Int> = (+)
    precondition(add(.finite(1), 2) == .finite(3))

    // The operator must not capture an ordinary sum.
    let total = [1, 2, 3].reduce(0, +)
    let half = [0.5, 1].reduce(0, +)
    precondition(total == 6 && half == 1.5)
    print("Verified \(#function)")
}
