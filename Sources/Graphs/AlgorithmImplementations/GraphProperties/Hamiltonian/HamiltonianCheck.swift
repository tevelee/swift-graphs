#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// A built-in check can use rows shared with other stages of the same decision.
    /// Client strategies receive the original graph and may rely on additional capabilities.
    protocol HamiltonianCheck: AlgorithmObserving {
        associatedtype InputGraph: IncidenceGraph & VertexListGraph where InputGraph.VertexDescriptor: Hashable
        func check(_ input: HamiltonianInput<InputGraph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool
    }

    extension DiracProperty: HamiltonianCheck {}
    extension OreProperty: HamiltonianCheck {}

    extension ObservedAlgorithm: HamiltonianCheck where Base: HamiltonianCheck {
        func check(_ input: HamiltonianInput<Base.InputGraph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool {
            base.check(input, closed: closed, observation: combinedObservation(observation))
        }
    }

    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @inlinable
        func checkStandardHamiltonianConditions(closed: Bool) -> Bool {
            let input = HamiltonianInput(self)
            return decideHamiltonian(
                dirac: DiracProperty<Self>().check(input, closed: closed, observation: nil),
                ore: OreProperty<Self>().check(input, closed: closed, observation: nil),
                search: BacktrackingHamiltonianPath<Self>().search(for: closed ? .cycle : .path, from: nil, in: input, observation: nil) != nil
            )
        }
    }

    extension BacktrackingHamiltonianPath: HamiltonianCheck {
        func check(_ input: HamiltonianInput<Graph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool {
            search(for: closed ? .cycle : .path, from: nil, in: input, observation: observation) != nil
        }
    }

    extension HeuristicHamiltonianPath: HamiltonianCheck {
        func check(_ input: HamiltonianInput<Graph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool {
            search(for: closed ? .cycle : .path, from: nil, in: input, observation: observation) != nil
        }
    }

    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @usableFromInline
        func checkHamiltonianConditions(
            closed: Bool,
            dirac: some DiracPropertyAlgorithm<Self>,
            ore: some OrePropertyAlgorithm<Self>,
            fallback: some AlgorithmObserving,
            otherwise search: () -> Bool
        ) -> Bool {
            typealias Check = (HamiltonianInput<Self>) -> Bool
            // Open the strategy before casting the bound operation on older Swift runtimes.
            func specialize<A: HamiltonianCheck>(_ strategy: A) -> Check? {
                let check: Any = { (input: HamiltonianInput<A.InputGraph>) in strategy.check(input, closed: closed, observation: nil) }
                return check as? Check
            }
            guard !hasRunOut else { return false }
            if let first = dirac as? any HamiltonianCheck, let second = ore as? any HamiltonianCheck, let last = fallback as? any HamiltonianCheck,
                let checkDirac = specialize(first), let checkOre = specialize(second), let exact = specialize(last)
            {
                let input = HamiltonianInput(self)
                return decideHamiltonian(dirac: checkDirac(input), ore: checkOre(input), search: exact(input))
            }

            return decideHamiltonian(
                dirac: dirac.satisfiesDirac(in: self, observation: nil),
                ore: ore.satisfiesOre(in: self, observation: nil),
                search: search()
            )
        }

        @inlinable
        func decideHamiltonian(dirac: @autoclosure () -> Bool, ore: @autoclosure () -> Bool, search: @autoclosure () -> Bool) -> Bool {
            guard !hasRunOut else { return false }
            if dirac() { return !hasRunOut }
            guard !hasRunOut else { return false }
            if ore() { return !hasRunOut }
            return !hasRunOut && search() && !hasRunOut
        }
    }
#endif
