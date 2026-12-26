import Graphs
import GraphsSwiftUI
import SwiftUI

typealias LinkEdge = SimpleEdge<String>

enum Sample: String, CaseIterable {
    case publishing = "Publishing"
    case ferries = "Island ferries"
    case recording = "Voice memo"
    case baggage = "Baggage reclaim"
    case bakery = "Bakery"
    case empty = "Blank canvas"

    var connections: [(String, String)] {
        switch self {
            case .publishing:
                [("Brief", "Design"), ("Brief", "Copy"), ("Design", "Review"), ("Copy", "Review"), ("Review", "Publish")]
            case .ferries:
                [("Eastport", "Muir"), ("Eastport", "Haven"), ("Muir", "Cove"), ("Haven", "Cove")]
            case .recording:
                [("Ready", "Recording"), ("Recording", "Paused"), ("Paused", "Recording"), ("Paused", "Saved")]
            case .baggage:
                [("Lisbon", "Belt 4"), ("Vienna", "Belt 8"), ("Porto", "Belt 4"), ("Prague", "Belt 8")]
            case .bakery:
                [
                    ("Pastries", "Laminated"), ("Pastries", "Choux"), ("Laminated", "Croissant"), ("Laminated", "Danish"),
                    ("Laminated", "Palmier"), ("Choux", "Éclair"), ("Choux", "Paris-Brest"),
                ]
            case .empty: []
        }
    }
}

struct Drawing: Equatable {
    let sample: Sample
    var names: [String] = []
    var edges: [LinkEdge] = []
    var offsets: [String: CGSize] = [:]
    var pinned: Set<String> = []

    init(_ sample: Sample) {
        self.sample = sample
        for (source, destination) in sample.connections {
            for name in [source, destination] where !names.contains(name) { names.append(name) }
            edges.append(LinkEdge(source: source, destination: destination))
        }
    }

    var graph: InlineGraph<String, LinkEdge> { InlineGraph(vertices: names, edges: edges) }

    mutating func remove(_ vertex: String) {
        names.removeAll { $0 == vertex }
        edges.removeAll { $0.source == vertex || $0.destination == vertex }
        pinned.remove(vertex)
        offsets[vertex] = nil
    }
}

struct Workspace {
    var history = GraphEditHistory(Drawing(.publishing))
    var settings = Presentation()
    var vertex: String?
    var edge: LinkEdge?
    var connecting = false

    mutating func deselect() {
        vertex = nil
        edge = nil
    }

    mutating func deleteSelection() {
        if let vertex {
            history.edit { $0.remove(vertex) }
        } else if let edge {
            history.value.edges.removeAll { $0 == edge }
        }
        deselect()
    }

    mutating func connect(_ source: String, _ destination: String, replacing original: LinkEdge? = nil) {
        let link = LinkEdge(source: source, destination: destination)
        guard source != destination, !history.value.edges.contains(link) else { return }
        if let original {
            guard let index = history.value.edges.firstIndex(of: original) else { return }
            history.value.edges[index] = link
        } else {
            history.value.edges.append(link)
        }
        vertex = nil
        edge = link
    }
}
