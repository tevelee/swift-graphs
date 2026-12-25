/// A distance calculation algorithm for geometric coordinates.
///
/// DistanceAlgorithm provides various distance calculation methods for coordinates,
/// supporting both Euclidean and Manhattan distance calculations.
public struct DistanceAlgorithm<Coordinate, Distance> {
    /// Returns the distance between two coordinates.
    public let calculateDistance: (Coordinate, Coordinate) -> Distance

    /// Creates a distance from a closure.
    @inlinable
    public init(calculateDistance: @escaping (Coordinate, Coordinate) -> Distance) {
        self.calculateDistance = calculateDistance
    }
}

extension DistanceAlgorithm {
    /// Creates a Euclidean distance calculator for SIMD vectors.
    ///
    /// - Parameter coordinate: A function that extracts SIMD coordinates from a coordinate
    /// - Returns: A distance algorithm that calculates Euclidean distance
    @inlinable
    public static func euclidean<Vector: SIMD>(_ coordinate: @escaping (Coordinate) -> Vector) -> Self
    where Vector.Scalar: FloatingPoint, Distance == Vector.Scalar {
        .init { a, b in
            (coordinate(a) - coordinate(b)).squared().sum().squareRoot()
        }
    }

    /// Creates a Manhattan distance calculator for SIMD vectors.
    ///
    /// - Parameter coordinate: A function that extracts SIMD coordinates from a coordinate
    /// - Returns: A distance algorithm that calculates Manhattan distance
    @inlinable
    public static func manhattan<Vector: SIMD>(_ coordinate: @escaping (Coordinate) -> Vector) -> Self
    where Vector.Scalar: FloatingPoint, Distance == Vector.Scalar {
        .init { a, b in
            let difference = coordinate(a) - coordinate(b)
            return pointwiseMax(difference, -difference).sum()
        }
    }
}

extension DistanceAlgorithm where Distance == Double {
    /// Creates a Euclidean distance calculator for 2D double coordinates.
    ///
    /// - Parameter coordinate: A function that extracts 2D coordinates from a coordinate
    /// - Returns: A distance algorithm that calculates Euclidean distance
    @inlinable
    public static func euclidean(_ coordinate: @escaping (Coordinate) -> SIMD2<Double>) -> Self {
        .init { a, b in
            let d = coordinate(a) - coordinate(b)
            return (d.x * d.x + d.y * d.y).squareRoot()
        }
    }

    /// Creates a Manhattan distance calculator for 2D double coordinates.
    ///
    /// - Parameter coordinate: A function that extracts 2D coordinates from a coordinate
    /// - Returns: A distance algorithm that calculates Manhattan distance
    @inlinable
    public static func manhattan(_ coordinate: @escaping (Coordinate) -> SIMD2<Double>) -> Self {
        .init { a, b in
            let d = coordinate(a) - coordinate(b)
            return d.x.magnitude + d.y.magnitude
        }
    }
}

extension SIMD where Scalar: FloatingPoint {
    @usableFromInline
    func squared() -> Self {
        self * self
    }
}
