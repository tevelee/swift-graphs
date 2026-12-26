#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI

    /// The app and snapshot suite render the same set of examples.
    public enum DiagramExample: String, CaseIterable, Sendable {
        case lightingGrid, mixingDesk, deliveryHistory
        case permissions, ferryCrossing, seating, sensorReadout, patchBay, moderation, warehouseReader
        case recordingSession, trainDoor, passcode, parcelLocker, readingTimer, espressoCycle
        case freightHubs, apiRegions, campusNetwork
        case handoffRoutes, busDiversion
        case baggageBelts, buildAgents
        case crossingRoutes, platformNotice, dispatchWindow
        case airport, transfers, pipeline, releases, organization, trainFares, tramStops, incidentResponse, retries, powerGrid, approval, delivery, sync,
            dependencies
        case rowAlignment, spacingComparison, triage, menu, radio, agenda, hebrew, trainLine, fulfillment, styleComparison, services, network, dispatch,
            tournament, hub, rotation, library, customLayout, floorPlan
        case nightBus, accessTree
        case pastryTree, fileOutline, radioHops, researchNetwork, climbingPartners, tutoring, farmSuppliers, serviceTiers, studioLanes, flightTimeline
        case systemMap, nestedStudio, expandableOrders
        case tideTimes, captionSides, borderCrossing, modelLayers, soundStage, serverRooms, warehouse, foldedWorkflow, bikeLoop
        case expressRoute, maintenanceWindow, relayIslands, importCycles, coldChain, evacuation
        case mixingConsole, trailPlan, arrowLegend
        case alpineTrail, transferWindow, parallelQuotes, feedbackLoop

        public var section: String {
            switch self {
                case .lightingGrid, .mixingDesk, .deliveryHistory: "Editing"
                case .permissions, .ferryCrossing, .seating, .sensorReadout, .patchBay, .moderation, .warehouseReader: "Interaction"
                case .recordingSession, .trainDoor, .passcode, .parcelLocker, .readingTimer, .espressoCycle: "State machines"
                case .freightHubs, .apiRegions, .campusNetwork: "Expandable groups"
                case .handoffRoutes, .busDiversion: "Routing transitions"
                case .baggageBelts, .buildAgents: "Crossing reduction"
                case .crossingRoutes, .platformNotice, .dispatchWindow: "Label placement"
                case .airport, .transfers, .pipeline, .releases, .organization, .trainFares, .tramStops, .incidentResponse, .retries, .powerGrid, .approval,
                    .delivery, .sync, .dependencies:
                    "Everyday graphs"
                case .rowAlignment, .spacingComparison, .triage, .menu, .radio, .agenda, .hebrew, .trainLine, .fulfillment, .styleComparison, .services,
                    .network, .dispatch, .tournament, .hub, .rotation, .library, .customLayout, .floorPlan:
                    "Appearance"
                case .nightBus, .accessTree: "Component styles"
                case .pastryTree, .fileOutline, .radioHops, .researchNetwork, .climbingPartners, .tutoring, .farmSuppliers, .serviceTiers, .studioLanes,
                    .flightTimeline:
                    "Specialized layouts"
                case .systemMap, .nestedStudio, .expandableOrders: "Clusters"
                case .tideTimes, .captionSides, .borderCrossing, .modelLayers, .soundStage, .serverRooms, .warehouse, .foldedWorkflow, .bikeLoop: "Annotations"
                case .expressRoute, .maintenanceWindow, .relayIslands, .importCycles, .coldChain, .evacuation: "Highlights"
                case .mixingConsole, .trailPlan, .arrowLegend: "Connection points"
                case .alpineTrail, .transferWindow, .parallelQuotes, .feedbackLoop: "Edge labels"
            }
        }
    }

    @available(macOS 13, *)
    public struct GalleryDiagram: View {
        let example: DiagramExample

        public init(_ example: DiagramExample) {
            self.example = example
        }

        public var body: some View {
            switch example {
                case .lightingGrid: lightingGrid
                case .mixingDesk: mixingDesk
                case .deliveryHistory: deliveryHistory
                case .permissions: permissions
                case .ferryCrossing: ferryCrossing
                case .seating: seating
                case .sensorReadout: sensorReadout
                case .patchBay: patchBay
                case .moderation: moderation
                case .warehouseReader: warehouseReader
                case .recordingSession: recordingSession
                case .trainDoor: trainDoor
                case .passcode: passcode
                case .parcelLocker: parcelLocker
                case .readingTimer: readingTimer
                case .espressoCycle: espressoCycle
                case .freightHubs: freightHubs
                case .apiRegions: apiRegions
                case .campusNetwork: campusNetwork
                case .handoffRoutes: handoffRoutes
                case .busDiversion: busDiversion
                case .baggageBelts: baggageBelts
                case .buildAgents: buildAgents
                case .crossingRoutes: crossingRoutes
                case .platformNotice: platformNotice
                case .dispatchWindow: dispatchWindow
                case .rowAlignment: rowAlignment
                case .spacingComparison: spacingComparison
                case .triage: triage
                case .menu: menu
                case .radio: radio
                case .agenda: agenda
                case .hebrew: hebrew
                case .trainLine: trainLine
                case .fulfillment: fulfillment
                case .styleComparison: styleComparison
                case .services: services
                case .network: network
                case .dispatch: dispatch
                case .tournament: tournament
                case .hub: hub
                case .rotation: rotation
                case .library: library
                case .customLayout: customLayout
                case .floorPlan: floorPlan
                case .nightBus: nightBus
                case .accessTree: accessTree
                case .pastryTree: pastryTree
                case .fileOutline: fileOutline
                case .radioHops: radioHops
                case .researchNetwork: researchNetwork
                case .climbingPartners: climbingPartners
                case .tutoring: tutoring
                case .farmSuppliers: farmSuppliers
                case .serviceTiers: serviceTiers
                case .studioLanes: studioLanes
                case .flightTimeline: flightTimeline
                case .systemMap: systemMap
                case .nestedStudio: nestedStudio
                case .expandableOrders: expandableOrders
                case .tideTimes: tideTimes
                case .captionSides: captionSides
                case .borderCrossing: borderCrossing
                case .modelLayers: modelLayers
                case .soundStage: soundStage
                case .serverRooms: serverRooms
                case .warehouse: warehouse
                case .foldedWorkflow: foldedWorkflow
                case .bikeLoop: bikeLoop
                case .expressRoute: expressRoute
                case .maintenanceWindow: maintenanceWindow
                case .relayIslands: relayIslands
                case .importCycles: importCycles
                case .coldChain: coldChain
                case .evacuation: evacuation
                case .mixingConsole: mixingConsole
                case .trailPlan: trailPlan
                case .arrowLegend: arrowLegend
                case .alpineTrail: alpineTrail
                case .transferWindow: transferWindow
                case .parallelQuotes: parallelQuotes
                case .feedbackLoop: feedbackLoop
                case .airport: airport
                case .transfers: transfers
                case .pipeline:
                    GraphDiagram(InlineGraph(edges: [("Build", "Test"), ("Test", "Deploy")]))
                        .padding().background(.white)
                case .releases:
                    ExampleState(Optional("Package")) { selection in
                        Panel("Release 2.4", subtitle: "Four checks passed · Packaging in progress", dark: true) {
                            let jobs = InlineGraph(edges: [
                                ("Compile", "Unit tests"), ("Compile", "UI tests"), ("Compile", "Lint"),
                                ("Unit tests", "Package"), ("UI tests", "Package"), ("Lint", "Package"), ("Package", "Publish"),
                            ])
                            GraphDiagram(jobs, layout: .layered(spacing: 44), selection: selection) { job in
                                let waiting = job == "Publish"
                                let running = job == "Package"
                                HStack {
                                    Image(systemName: running ? "circle.dotted" : waiting ? "circle" : "checkmark.circle.fill")
                                        .foregroundStyle(running ? Color.cyan : waiting ? .gray : .mint)
                                    Text(job).font(.system(size: 13, weight: .medium, design: .monospaced))
                                }
                            }
                            .graphDiagramStyle(BuildStyle())
                        }
                    }
                case .organization:
                    Panel("Product team", subtitle: "Reporting lines · 6 people") {
                        let reports = InlineGraph(edges: [("Imani", "Tom"), ("Imani", "Ada"), ("Tom", "Sofia"), ("Tom", "Lee"), ("Ada", "Sam")])
                        let roles = ["Imani": "Director", "Tom": "Design lead", "Ada": "Tech lead", "Sofia": "Research", "Lee": "Design", "Sam": "iOS"]
                        GraphDiagram(reports, layout: .layered(axis: .vertical, spacing: 38, siblingSpacing: 28)) { name in
                            HStack {
                                Text(String(name.prefix(1))).fontWeight(.bold).foregroundStyle(.indigo)
                                    .frame(width: 30, height: 30).background(Color.indigo.opacity(0.1), in: Circle())
                                VStack(alignment: .leading) {
                                    Text(name).fontWeight(.semibold)
                                    Text(roles[name, default: ""]).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 110, alignment: .leading)
                        }
                        .graphDiagramStyle(ReportingStyle())
                    }
                case .trainFares:
                    Panel("Budapest to Vienna", subtitle: "Direct services · One adult") {
                        let services = railServices()
                        GraphDiagram(services, layout: .layered(spacing: 190)) { station in
                            Text(station).bold()
                        } edge: { service in
                            Text(services[service]).font(.system(size: 12, weight: .medium, design: .rounded))
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Color.white, in: Capsule())
                                .overlay { Capsule().strokeBorder(Color.indigo.opacity(0.35)) }
                        }
                    }
                case .tramStops:
                    ExampleState(Optional(2)) { selection in
                        Panel("Riverside line", subtitle: "Northbound · Change at Market for the pier") {
                            let tracks = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5)])
                            let names = ["Park", "Museum", "Market", "Civic Hall", "Canal", "Pier"]
                            let stops = [
                                CGPoint(x: 0, y: 80), CGPoint(x: 100, y: 80), CGPoint(x: 200, y: 80),
                                CGPoint(x: 280, y: 0), CGPoint(x: 380, y: 0), CGPoint(x: 300, y: 180),
                            ]
                            GraphDiagram(tracks.indexingIncomingEdges().undirected(), layout: .positioned { stops[$0] }, selection: selection) { id in
                                Text(names[id]).font(.system(size: 13, weight: .semibold))
                                    .offset(x: id == 2 ? -17 : 0, y: id == 3 || id == 4 ? -24 : 24)
                            }
                            .graphDiagramStyle(TramStyle())
                            .padding(.horizontal, 26).padding(.vertical, 25)
                        }
                    }
                case .incidentResponse:
                    ExampleState(Optional(0)) { selection in
                        Panel("Primary on-call", subtitle: "Weekly rotation · Next handoff on Monday", dark: true) {
                            let engineers = ["Mira", "Luis", "Ada", "Jules", "Eli", "Mia"]
                            let rota = InlineGraph(edges: engineers.indices.map { ($0, ($0 + 1) % engineers.count) })
                            GraphDiagram(rota, layout: .circular(spacing: 42), selection: selection) { index in
                                VStack(spacing: 3) {
                                    Text(engineers[index]).bold()
                                    Text(index == 0 ? "NOW" : "WK \(index + 1)").font(.caption.monospaced())
                                }
                                .frame(width: 48)
                            }
                            .tint(.mint)
                        }
                    }
                case .retries:
                    ExampleState(Optional("Pending")) { selection in
                        Panel("Payment processing", subtitle: "Retry failed authorizations before capture") {
                            let states = InlineGraph(edges: [("Cart", "Pending"), ("Pending", "Pending"), ("Pending", "Paid"), ("Paid", "Refunded")])
                            GraphDiagram(states, layout: .layered(spacing: 44), selection: selection)
                                .tint(.orange)
                        }
                    }
                case .powerGrid:
                    Panel("West feeder", subtitle: "Station C is offline · 2 live connections", dark: true) {
                        let lines = InlineGraph(vertices: ["A", "B", "C", "D"], edges: [("A", "B"), ("B", "D")])
                        GraphDiagram(lines.indexingIncomingEdges().undirected(), layout: .layered(spacing: 72)) { station in
                            let offline = station == "C"
                            HStack {
                                Image(systemName: offline ? "bolt.slash" : "bolt.fill").foregroundStyle(offline ? Color.orange : .mint)
                                Text("Station \(station)").font(.body.monospaced())
                            }
                        }
                        .tint(.mint)
                    }
                case .approval:
                    Panel("Travel authorization", subtitle: "Review required for international requests") {
                        let steps = InlineGraph(edges: [
                            ("Application", "Finance"), ("Application", "Manager"), ("Finance", "Approved"), ("Manager", "Approved"),
                        ])
                        GraphDiagram(steps, layout: .layered(axis: .vertical, spacing: 52)) { step in
                            Text(step).font(.system(size: 21, weight: .medium, design: .serif))
                        }
                    }
                case .sync:
                    Panel("Photo backup", subtitle: "Two-way sync over Wi-Fi") {
                        let sync = InlineGraph(edges: [("Phone", "Archive"), ("Archive", "Phone")])
                        GraphDiagram(sync, layout: .layered(spacing: 172)) { device in
                            HStack {
                                Image(systemName: device == "Phone" ? "iphone" : "externaldrive")
                                Text(device)
                            }
                        } edge: { edge in
                            Text(edge.source == "Phone" ? "Originals" : "Thumbnails")
                                .padding(.horizontal, 5).padding(.vertical, 2).background(.background, in: Capsule())
                        }
                    }
                case .dependencies:
                    Panel("Module dependencies", subtitle: "The app imports Core directly and through Search") {
                        let modules = InlineGraph(edges: [("App", "Search"), ("Search", "Core"), ("App", "Core")])
                        GraphDiagram(modules)
                    }
                case .delivery:
                    ExampleState(Optional("Home")) { selection in
                        ExampleState(Optional("Parcel locker")) { otherSelection in
                            Panel("Delivery preferences", subtitle: "Choose an option after dispatch") {
                                let choices = InlineGraph(edges: [("Shipped", "Home"), ("Shipped", "Parcel locker")])
                                VStack(spacing: 24) {
                                    GraphDiagram(choices, selection: selection)
                                    Divider().frame(width: 360)
                                    GraphDiagram(choices, selection: otherSelection).graphDiagramStyle(.automatic)
                                }
                                .graphDiagramStyle(BuildStyle())
                            }
                        }
                    }
            }
        }

        @available(macOS 13, *)
        private var airport: some View {
            Panel("Airport shuttle", subtitle: "Travel time between stops") {
                let trip = WeightedGraph<String, UInt> {
                    ("Terminal 1", "Car rental", 6)
                    ("Car rental", "Terminal 2", 4)
                }
                GraphDiagram(trip, edge: { Text("\(trip[$0]) min") })
            }
        }

        @available(macOS 13, *)
        private var transfers: some View {
            Panel("Fewest transfers", subtitle: "Central to Stadium · Change at North", dark: true) {
                let routes = InlineGraph(edges: [
                    ("Central", "North"), ("Central", "Lake"), ("North", "Stadium"),
                    ("Lake", "Garden"), ("Garden", "Stadium"),
                ])
                let best = routes.shortestPath(from: "Central", to: "Stadium")
                GraphDiagram(routes)
                    .vertexTint { best?.vertices.contains($0) == true ? .mint : .gray }
                    .edgeTint { best?.edges.contains($0) == true ? .mint : nil }
            }
        }

        private func railServices() -> KeyedGraph<String, NoValue, String> {
            var trains = KeyedGraph<String, NoValue, String>()
            for fare in ["07:40   €29", "09:40   €36", "11:40   €32"] {
                trains.addEdge(from: "Keleti", to: "Wien Hbf", value: fare)
            }
            return trains
        }
    }

    @available(macOS 13, *)
    struct Panel<Content: View>: View {
        let title: String
        let subtitle: String
        let dark: Bool
        let content: Content

        init(_ title: String, subtitle: String, dark: Bool = false, @ViewBuilder content: () -> Content) {
            self.title = title
            self.subtitle = subtitle
            self.dark = dark
            self.content = content()
        }

        var body: some View {
            VStack(spacing: 32) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(subtitle).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                content
            }
            .fixedSize()
            .padding(32)
            .background(dark ? Color(red: 0.06, green: 0.09, blue: 0.15) : Color(red: 0.965, green: 0.97, blue: 0.985))
            .environment(\.colorScheme, dark ? .dark : .light)
        }
    }
#endif
