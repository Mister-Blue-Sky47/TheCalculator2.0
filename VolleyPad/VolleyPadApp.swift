//
//  VolleyPadApp.swift
//  VolleyPad
//
//  Created by Steffen Beier on 16.11.26.
//

import SwiftUI

@main
struct VolleyPadApp: App {
    @StateObject private var store = VolleyballTournamentStore()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                VolleyballView()
            }
            .environmentObject(store)
        }
    }
}
