#if os(macOS)
    import Graphs
    import GraphsSwiftUI
    import SnapshotTesting
    import SwiftUI
    import Testing

    @MainActor
    struct DiagramSnapshots {
        enum StateMachines: String, CaseIterable {
            case recordingSession, trainDoor, passcode, parcelLocker, readingTimer, espressoCycle
        }

        @Test(arguments: StateMachines.allCases)
        func stateMachines(_ scenario: StateMachines) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .recordingSession: try compare(recordingSession, named: scenario.rawValue)
                case .trainDoor: try compare(trainDoor, named: scenario.rawValue)
                case .passcode: try compare(passcode, named: scenario.rawValue)
                case .parcelLocker: try compare(parcelLocker, named: scenario.rawValue)
                case .readingTimer: try compare(readingTimer, named: scenario.rawValue)
                case .espressoCycle: try compare(espressoCycle, named: scenario.rawValue)
            }
        }

        enum Interaction: String, CaseIterable {
            case permissions, ferryCrossing, seating, sensorReadout, patchBay, moderation, warehouseReader
        }

        @Test(arguments: Interaction.allCases)
        func interaction(_ scenario: Interaction) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .permissions: try compare(permissions, named: scenario.rawValue)
                case .ferryCrossing: try compare(ferryCrossing, named: scenario.rawValue)
                case .seating: try compare(seating, named: scenario.rawValue)
                case .sensorReadout: try compare(sensorReadout, named: scenario.rawValue)
                case .patchBay: try compare(patchBay, named: scenario.rawValue)
                case .moderation: try compare(moderation, named: scenario.rawValue)
                case .warehouseReader: try compare(warehouseReader, named: scenario.rawValue)
            }
        }

        enum Annotations: String, CaseIterable {
            case tideTimes, captionSides, borderCrossing, modelLayers, soundStage, serverRooms, warehouse, foldedWorkflow, bikeLoop
        }

        @Test(arguments: Annotations.allCases)
        func annotations(_ scenario: Annotations) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .tideTimes: try compare(tideTimes, named: scenario.rawValue)
                case .captionSides: try compare(captionSides, named: scenario.rawValue)
                case .borderCrossing: try compare(borderCrossing, named: scenario.rawValue)
                case .modelLayers: try compare(modelLayers, named: scenario.rawValue)
                case .soundStage: try compare(soundStage, named: scenario.rawValue)
                case .serverRooms: try compare(serverRooms, named: scenario.rawValue)
                case .warehouse: try compare(warehouse, named: scenario.rawValue)
                case .foldedWorkflow: try compare(foldedWorkflow, named: scenario.rawValue)
                case .bikeLoop: try compare(bikeLoop, named: scenario.rawValue)
            }
        }

        enum Highlights: String, CaseIterable {
            case expressRoute, maintenanceWindow, relayIslands, importCycles, coldChain, evacuation
        }

        @Test(arguments: Highlights.allCases)
        func highlights(_ scenario: Highlights) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .expressRoute: try compare(expressRoute, named: scenario.rawValue)
                case .maintenanceWindow: try compare(maintenanceWindow, named: scenario.rawValue)
                case .relayIslands: try compare(relayIslands, named: scenario.rawValue)
                case .importCycles: try compare(importCycles, named: scenario.rawValue)
                case .coldChain: try compare(coldChain, named: scenario.rawValue)
                case .evacuation: try compare(evacuation, named: scenario.rawValue)
            }
        }

        enum Specialized: String, CaseIterable {
            case pastryTree, fileOutline, radioHops, researchNetwork, climbingPartners, tutoring, farmSuppliers, serviceTiers, studioLanes, flightTimeline
        }

        @Test(arguments: Specialized.allCases)
        func specialized(_ scenario: Specialized) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .pastryTree: try compare(pastryTree, named: scenario.rawValue)
                case .fileOutline: try compare(fileOutline, named: scenario.rawValue)
                case .radioHops: try compare(radioHops, named: scenario.rawValue)
                case .researchNetwork: try compare(researchNetwork, named: scenario.rawValue)
                case .climbingPartners: try compare(climbingPartners, named: scenario.rawValue)
                case .tutoring: try compare(tutoring, named: scenario.rawValue)
                case .farmSuppliers: try compare(farmSuppliers, named: scenario.rawValue)
                case .serviceTiers: try compare(serviceTiers, named: scenario.rawValue)
                case .studioLanes: try compare(studioLanes, named: scenario.rawValue)
                case .flightTimeline: try compare(flightTimeline, named: scenario.rawValue)
            }
        }

        enum Clusters: String, CaseIterable {
            case systemMap, nestedStudio, expandableOrders
        }

        @Test(arguments: Clusters.allCases)
        func clusters(_ scenario: Clusters) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .systemMap: try compare(systemMap, named: scenario.rawValue)
                case .nestedStudio: try compare(nestedStudio, named: scenario.rawValue)
                case .expandableOrders: try compare(expandableOrders, named: scenario.rawValue)
            }
        }

        enum Components: String, CaseIterable {
            case nightBus, accessTree
        }

        @Test(arguments: Components.allCases)
        func components(_ scenario: Components) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .nightBus: try compare(nightBus, named: scenario.rawValue)
                case .accessTree: try compare(accessTree, named: scenario.rawValue)
            }
        }

        enum Labels: String, CaseIterable {
            case alpineTrail, transferWindow, parallelQuotes, feedbackLoop
        }

        @Test(arguments: Labels.allCases)
        func labels(_ scenario: Labels) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .alpineTrail: try compare(alpineTrail, named: scenario.rawValue)
                case .transferWindow: try compare(transferWindow, named: scenario.rawValue)
                case .parallelQuotes: try compare(parallelQuotes, named: scenario.rawValue)
                case .feedbackLoop: try compare(feedbackLoop, named: scenario.rawValue)
            }
        }

        enum Ports: String, CaseIterable {
            case mixingConsole, trailPlan, arrowLegend
        }

        @Test(arguments: Ports.allCases)
        func ports(_ scenario: Ports) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .mixingConsole: try compare(mixingConsole, named: scenario.rawValue)
                case .trailPlan: try compare(trailPlan, named: scenario.rawValue)
                case .arrowLegend: try compare(arrowLegend, named: scenario.rawValue)
            }
        }

        enum Crossings: String, CaseIterable {
            case baggageBelts, buildAgents
        }

        @Test(arguments: Crossings.allCases)
        func crossings(_ scenario: Crossings) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .baggageBelts: try compare(baggageBelts, named: scenario.rawValue)
                case .buildAgents: try compare(buildAgents, named: scenario.rawValue)
            }
        }

        enum Expansion: String, CaseIterable {
            case freightHubs, apiRegions, campusNetwork
        }

        @Test(arguments: Expansion.allCases)
        func expansion(_ scenario: Expansion) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .freightHubs: try compare(freightHubs, named: scenario.rawValue)
                case .apiRegions: try compare(apiRegions, named: scenario.rawValue)
                case .campusNetwork: try compare(campusNetwork, named: scenario.rawValue)
            }
        }

        enum Morphing: String, CaseIterable {
            case handoffRoutes, busDiversion
        }

        @Test(arguments: Morphing.allCases)
        func morphing(_ scenario: Morphing) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .handoffRoutes: try compare(handoffRoutes, named: scenario.rawValue)
                case .busDiversion: try compare(busDiversion, named: scenario.rawValue)
            }
        }

        enum Collisions: String, CaseIterable {
            case crossingRoutes, platformNotice, dispatchWindow
        }

        @Test(arguments: Collisions.allCases)
        func collisions(_ scenario: Collisions) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .crossingRoutes: try compare(crossingRoutes, named: scenario.rawValue)
                case .platformNotice: try compare(platformNotice, named: scenario.rawValue)
                case .dispatchWindow: try compare(dispatchWindow, named: scenario.rawValue)
            }
        }

        enum Editing: String, CaseIterable {
            case lightingGrid, mixingDesk, deliveryHistory
        }

        @Test(arguments: Editing.allCases)
        func editing(_ scenario: Editing) throws {
            guard #available(macOS 13, *) else { return }
            switch scenario {
                case .lightingGrid: try compare(lightingGrid, named: scenario.rawValue)
                case .mixingDesk: try compare(mixingDesk, named: scenario.rawValue)
                case .deliveryHistory: try compare(deliveryHistory, named: scenario.rawValue)
            }
        }

        enum Appearance: String, CaseIterable {
            case rowAlignment, spacingComparison, triage, menu, radio, agenda, hebrew
            case trainLine, fulfillment
            case styleComparison, services, network, dispatch, tournament
            case hub, rotation, library, customLayout, floorPlan
        }

        enum Scenario: String, CaseIterable {
            case airport, transfers
            case pipeline, releases, organization, trainFares, tramStops, incidentResponse, retries, powerGrid, approval, delivery, sync, dependencies
        }

        @Test(arguments: Scenario.allCases)
        func diagram(_ scenario: Scenario) throws {
            guard #available(macOS 13, *) else { return }
            try compare(example(scenario), named: scenario.rawValue)
        }

        @Test(arguments: Appearance.allCases)
        func appearance(_ appearance: Appearance) throws {
            guard #available(macOS 13, *) else { return }
            try compare(example(appearance), named: appearance.rawValue)
        }

        @available(macOS 13, *)
        @ViewBuilder private func example(_ appearance: Appearance) -> some View {
            switch appearance {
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
            }
        }

        @available(macOS 13, *)
        private func compare(_ example: some View, named name: String) throws {
            let content =
                example
                .environment(\.locale, Locale(identifier: "en_US"))
                .environment(\.colorScheme, .light)
                .environment(\.displayScale, 2)
                .tint(Color.indigo)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.nsImage)
            // ImageRenderer can vary antialiased pixels by a color level between runs.
            // Compare every pixel, allowing a Delta E of 2.
            assertSnapshot(of: image, as: .image(perceptualPrecision: 0.98), named: name, testName: "diagram")
        }

        @available(macOS 13, *)
        @ViewBuilder private func example(_ scenario: Scenario) -> some View {
            switch scenario {
                case .airport: airport
                case .transfers: transfers
                case .pipeline:
                    GraphDiagram(InlineGraph(edges: [("Build", "Test"), ("Test", "Deploy")]))
                        .padding().background(.white)
                case .releases:
                    Panel("Release 2.4", subtitle: "Four checks passed · Packaging in progress", dark: true) {
                        let jobs = InlineGraph(edges: [
                            ("Compile", "Unit tests"), ("Compile", "UI tests"), ("Compile", "Lint"),
                            ("Unit tests", "Package"), ("UI tests", "Package"), ("Lint", "Package"), ("Package", "Publish"),
                        ])
                        GraphDiagram(jobs, layout: .layered(spacing: 44), selection: .constant("Package")) { job in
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
                    Panel("Riverside line", subtitle: "Northbound · Change at Market for the pier") {
                        let tracks = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5)])
                        let names = ["Park", "Museum", "Market", "Civic Hall", "Canal", "Pier"]
                        let stops = [
                            CGPoint(x: 0, y: 80), CGPoint(x: 100, y: 80), CGPoint(x: 200, y: 80),
                            CGPoint(x: 280, y: 0), CGPoint(x: 380, y: 0), CGPoint(x: 300, y: 180),
                        ]
                        GraphDiagram(tracks.indexingIncomingEdges().undirected(), layout: .positioned { stops[$0] }, selection: .constant(2)) { id in
                            Text(names[id]).font(.system(size: 13, weight: .semibold))
                                .offset(x: id == 2 ? -17 : 0, y: id == 3 || id == 4 ? -24 : 24)
                        }
                        .graphDiagramStyle(TramStyle())
                        .padding(.horizontal, 26).padding(.vertical, 25)
                    }
                case .incidentResponse:
                    Panel("Primary on-call", subtitle: "Weekly rotation · Next handoff on Monday", dark: true) {
                        let engineers = ["Mira", "Luis", "Ada", "Jules", "Eli", "Mia"]
                        let rota = InlineGraph(edges: engineers.indices.map { ($0, ($0 + 1) % engineers.count) })
                        GraphDiagram(rota, layout: .circular(spacing: 42), selection: .constant(0)) { index in
                            VStack(spacing: 3) {
                                Text(engineers[index]).bold()
                                Text(index == 0 ? "NOW" : "WK \(index + 1)").font(.caption.monospaced())
                            }
                            .frame(width: 48)
                        }
                        .tint(.mint)
                    }
                case .retries:
                    Panel("Payment processing", subtitle: "Retry failed authorizations before capture") {
                        let states = InlineGraph(edges: [("Cart", "Pending"), ("Pending", "Pending"), ("Pending", "Paid"), ("Paid", "Refunded")])
                        GraphDiagram(states, layout: .layered(spacing: 44), selection: .constant("Pending"))
                            .tint(.orange)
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
                    Panel("Delivery preferences", subtitle: "Choose an option after dispatch") {
                        let choices = InlineGraph(edges: [("Shipped", "Home"), ("Shipped", "Parcel locker")])
                        VStack(spacing: 24) {
                            GraphDiagram(choices, selection: .constant("Home"))
                            Divider().frame(width: 360)
                            GraphDiagram(choices, selection: .constant("Parcel locker")).graphDiagramStyle(.automatic)
                        }
                        .graphDiagramStyle(BuildStyle())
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
