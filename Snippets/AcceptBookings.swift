// snippet.hide
#if compiler(<6.2) || Optimization
    // snippet.show
    import Graphs

    struct Booking: Hashable {
        var name: String
        var hours: Range<Int>
        var price: Int
    }

    let bookings = [
        Booking(name: "Wedding", hours: 12 ..< 20, price: 900), Booking(name: "Yoga", hours: 8 ..< 10, price: 60),
        Booking(name: "Choir", hours: 9 ..< 12, price: 80), Booking(name: "Chess", hours: 11 ..< 14, price: 70),
        Booking(name: "Dance", hours: 14 ..< 17, price: 120),
    ]

    // Connect all bookings that need the hall at the same time.
    let pairs = bookings.indices.flatMap { index in bookings[(index + 1)...].map { (bookings[index], $0) } }
    let conflicts = InlineGraph(vertices: bookings, edges: pairs.filter { $0.hours.overlaps($1.hours) })

    let most = conflicts.maximumIndependentSet()
    print(most.vertices.map(\.name))  // ["Yoga", "Chess", "Dance"]

    let best = conflicts.maximumIndependentSet(value: \.price)
    print(best.vertices.map(\.name), best.value)  // ["Wedding", "Choir"] 980
    // snippet.hide
    precondition(most.vertices.map(\.name) == ["Yoga", "Chess", "Dance"] && most.isOptimal)
    precondition(best.vertices.map(\.name) == ["Wedding", "Choir"] && best.value == 980 && best.isOptimal)
#endif
