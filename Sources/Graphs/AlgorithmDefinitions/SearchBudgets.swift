/// A lazy search that can bound the number of vertices examined by each iterator.
public protocol ExpansionLimitConfigurable {
    /// Counts actual examinations, including reopened vertices. A zero budget yields no visits.
    func stoppingAfterExpanding(_ limit: Int) -> Self
}

/// A lazy search that can stop accepting new vertices while finishing those already discovered.
public protocol DiscoveryLimitConfigurable {
    /// Includes the source in the budget. A zero budget yields no visits.
    func stoppingAfterDiscovering(_ limit: Int) -> Self
}
