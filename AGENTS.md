# Working on Swift Graphs

- Use the repository vocabulary when naming public APIs, describing results, or writing tests. [Glossary](GLOSSARY.md)
- For builds, tests, formatting, and public API checks, see the [contributing guide](CONTRIBUTING.md) and [CI matrix](.github/workflows/ci.yml).
- For graph capabilities and storage changes, see [Graph Concepts](Sources/Graphs/Graphs.docc/Concepts/GraphConcepts.md#when-to-use-which-protocol) and [Choosing a Storage Backend](Sources/Graphs/Graphs.docc/Concepts/ChoosingStorageBackend.md).
- For strategy implementations, public factories, and feature guards, see [Adding a new algorithm](CONTRIBUTING.md#adding-a-new-algorithm).
- For edge costs and caller-owned data, see [Properties and Property Maps](Sources/Graphs/Graphs.docc/Concepts/PropertiesAndPropertyMaps.md).
- For events and traversal policies, see [Observing Algorithms](Sources/Graphs/Graphs.docc/Concepts/ObservingAlgorithms.md).
- For changes that affect library users, add an entry to the [changelog](CONTRIBUTING.md#changelog).
- For performance-sensitive changes, see the [benchmark guide](Benchmarks/README.md).
