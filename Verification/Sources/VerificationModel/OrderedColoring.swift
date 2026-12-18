/// Evidence from independent, single-use inputs for ordering and coloring.
package struct OrderedColoring: Codable {
    package let order: [Int]
    package let assigned: [Int]
    package let examined: [Int]
    package let colors: [Int?]
    package let count: Int
    package let proper: Bool
    // Listing count, then incoming counts by vertex, then outgoing counts by vertex.
    package let orderReads: [Int]
    package let colorReads: [Int]

    package init(order: [Int], assigned: [Int], examined: [Int], colors: [Int?], count: Int, proper: Bool, orderReads: [Int], colorReads: [Int]) {
        self.order = order
        self.assigned = assigned
        self.examined = examined
        self.colors = colors
        self.count = count
        self.proper = proper
        self.orderReads = orderReads
        self.colorReads = colorReads
    }
}
