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
            (coordinate(a) - coordinate(b)).euclideanLength()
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
            (coordinate(a) - coordinate(b)).euclideanLength()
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
    @inlinable
    func squared() -> Self {
        self * self
    }

    @inlinable
    func euclideanLength() -> Scalar {
        let sum = squared().sum()
        if sum >= .leastNormalMagnitude, sum < .infinity { return sum.squareRoot() }
        return scaledEuclideanLength(sum)
    }

    // Keep rescaling out of the common path through the heuristic.
    @inlinable @inline(never)
    func scaledEuclideanLength(_ sum: Scalar) -> Scalar {
        if sum.isNaN { return sum }

        // Squaring can overflow or lose precision even when the length fits.
        // Scale by a power of two so the largest component lies in [1, 2).
        let largest = pointwiseMax(self, -self).max()
        guard largest.isFinite, largest > 0 else { return largest.magnitude }
        let scale = Scalar(sign: .plus, exponent: largest.exponent, significand: 1)
        let scaled = self / scale
        return scaled.squared().sum().squareRoot() * scale
    }
}
