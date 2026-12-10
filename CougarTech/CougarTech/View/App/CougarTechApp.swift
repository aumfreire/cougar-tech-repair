//
//  CougarTechApp.swift
//  CougarTech
//

import SwiftUI
import SwiftData

@main
struct CougarTechApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            WorkOrder.self,
            LogEntry.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.navy)
                .preferredColorScheme(.light)
        }
        .modelContainer(sharedModelContainer)
    }
}
