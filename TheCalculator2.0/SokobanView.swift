//
//  SokobanView.swift
//  TheCalculator2.0
//
//  Created by Steffen Beier on 17.11.26.
//

import SwiftUI
import Combine

// MARK: - Spielerprofil, Highscore & Spielstand-Modelle

private struct SokobanLevelRecord: Codable {
    var bestMoves: Int
    var bestTimeSeconds: Int
    var bestScore: Int
}

private struct SokobanPlayerSave: Codable, Identifiable {
    var id: String { name }
    var name: String
    var currentLevel: Int
    var unlockedLevel: Int
    var bestMovesByLevel: [Int: Int]
    var recordsByLevel: [Int: SokobanLevelRecord]?
    var savedGrid: [[Int]]?
    var savedMoveCount: Int
    var savedElapsedSeconds: Int?
    var savedLevelNumber: Int?
    var campaignFinished: Bool?

    var totalHighscore: Int {
        if let records = recordsByLevel, !records.isEmpty {
            return records.values.reduce(0) { $0 + $1.bestScore }
        }
        return bestMovesByLevel.reduce(0) { partial, entry in
            partial + max(250, 1000 - entry.value * 10)
        }
    }

    var solvedLevelsCount: Int {
        max(recordsByLevel?.count ?? 0, bestMovesByLevel.count)
    }
}

private struct SokobanPersistenceBlob: Codable {
    var activePlayerName: String
    var players: [SokobanPlayerSave]
}

private struct SokobanCampaignLevel {
    let stageTitle: String
    let grid: [[Int]]
}

// MARK: - Sokoban View

struct SokobanView: View {
    private static let totalLevelCount = 40
    private static let storageKey = "SokobanView.profiles.v2"

    @State private var playerNameInput: String = ""
    @State private var activePlayerName: String = "Spieler 1"
    @State private var players: [SokobanPlayerSave] = []
    @State private var showPlayerSheet: Bool = false
    @State private var showHighscoreSheet: Bool = false
    @State private var showResultSheet: Bool = false
    @State private var showNewGameConfirm: Bool = false

    @State private var levelGrid: [[Int]] = []
    @State private var undoHistory: [[[Int]]] = []
    @State private var levelStageLabel: String = "Stufe 1"
    @State private var playerPos: (row: Int, col: Int) = (0, 0)
    @State private var moveCount: Int = 0
    @State private var elapsedSeconds: Int = 0
    @State private var lastEarnedScore: Int = 0
    @State private var isNewLevelRecord: Bool = false
    @State private var levelCompleted: Bool = false
    @State private var campaignFinished: Bool = false
    @State private var currentLevel: Int = 1
    @State private var unlockedLevel: Int = 1
    @State private var bestMovesByLevel: [Int: Int] = [:]
    @State private var recordsByLevel: [Int: SokobanLevelRecord] = [:]

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // 0: Boden, 1: Wand, 2: Ziel, 3: Kiste, 4: Spieler, 5: Kiste auf Ziel, 6: Spieler auf Ziel
    private let campaignLevels: [SokobanCampaignLevel] = [
        // MARK: Stufe 1 (Level 1–8): Einstieg & saubere Umlaufwege (1–2 Kisten)
        SokobanCampaignLevel(stageTitle: "Stufe 1: Der erste Stoß", grid: [
            [1,1,1,1,1,1,1],
            [1,0,0,0,0,0,1],
            [1,0,4,3,2,0,1],
            [1,0,0,1,0,0,1],
            [1,0,0,0,0,0,1],
            [1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Um die Ecke denken", grid: [
            [1,1,1,1,1,1,1],
            [1,0,0,0,0,2,1],
            [1,0,4,1,0,0,1],
            [1,0,3,0,0,0,1],
            [1,0,0,0,0,0,1],
            [1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Doppelpack", grid: [
            [1,1,1,1,1,1,1],
            [1,1,0,0,0,1,1],
            [1,0,0,3,2,0,1],
            [1,0,3,4,2,0,1],
            [1,1,0,0,0,1,1],
            [1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Der Mittelpfeiler", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,2,1],
            [1,0,3,0,1,0,0,1],
            [1,0,4,0,1,3,2,1],
            [1,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Engpass-Manöver", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,2,0,0,2,0,1],
            [1,0,0,3,4,3,0,1],
            [1,0,0,0,0,0,0,1],
            [1,1,1,0,1,1,1,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Kreuztausch", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,1],
            [1,0,0,3,0,0,2,1],
            [1,0,4,1,0,3,0,1],
            [1,0,2,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Der Vorraum", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,1],
            [1,0,3,0,1,0,2,1],
            [1,0,0,0,0,3,2,1],
            [1,0,4,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 1: Zwei Bahnen", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,1],
            [1,0,3,1,0,0,2,1],
            [1,0,4,0,0,3,2,1],
            [1,0,0,0,1,0,0,1],
            [1,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),

        // MARK: Stufe 2 (Level 9–18): Echte 2-Raum-Schleusen & Parkbuchten (2–3 Kisten)
        SokobanCampaignLevel(stageTitle: "Stufe 2: Die erste Schleuse (2 Räume)", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,1],
            [1,0,3,0,0,0,0,2,1],
            [1,0,4,0,1,0,3,2,1],
            [1,0,0,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Lagerhalle West → Ost", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,2,1],
            [1,0,3,3,0,0,0,2,1],
            [1,0,4,0,1,0,0,0,1],
            [1,0,0,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Nord-Süd-Passage", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,1],
            [1,0,3,0,3,0,0,1],
            [1,0,4,0,0,0,0,1],
            [1,1,1,0,1,1,1,1],
            [1,0,0,0,0,2,0,1],
            [1,0,0,0,0,2,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Drei Kisten im Saal", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,0,1,0,0,2,1],
            [1,0,4,3,0,0,0,2,1],
            [1,0,0,3,0,0,0,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Doppel-Schleuse", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,2,1],
            [1,0,3,0,0,0,0,2,1],
            [1,0,4,0,1,0,0,0,1],
            [1,0,3,0,0,0,0,2,1],
            [1,0,0,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Rangierbahnhof", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,0,3,0,0,2,1],
            [1,0,4,1,0,0,0,2,1],
            [1,0,0,3,0,0,0,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Zwischenlager", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,1],
            [1,0,3,0,0,0,3,2,1],
            [1,0,4,0,1,0,0,2,1],
            [1,0,3,0,0,0,0,2,1],
            [1,0,0,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Die Nische", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,0,2,2,2,0,1],
            [1,0,0,1,0,1,0,1],
            [1,0,3,0,3,0,0,1],
            [1,0,0,4,3,0,0,1],
            [1,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Tresorraum", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,2,2,2,1],
            [1,0,3,0,0,0,0,0,1],
            [1,0,4,3,1,0,0,0,1],
            [1,0,3,0,0,0,0,0,1],
            [1,0,0,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 2: Gegenverkehr", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,2,0,1,0,3,0,1],
            [1,0,2,0,0,0,4,0,1],
            [1,0,2,0,1,0,3,0,1],
            [1,0,0,0,0,0,3,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),

        // MARK: Stufe 3 (Level 19–30): Reihenfolge-Rätsel & Engpässe (3–4 Kisten)
        SokobanCampaignLevel(stageTitle: "Stufe 3: Die richtige Reihenfolge", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,2,2,1],
            [1,0,3,3,0,0,0,2,1],
            [1,0,4,0,1,0,0,0,1],
            [1,0,0,3,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Vier-Kammer-Taktik", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,2,1],
            [1,0,3,0,0,0,3,2,1],
            [1,0,4,1,1,0,0,0,1],
            [1,0,3,0,0,0,3,2,1],
            [1,0,0,0,1,0,0,2,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Säulenhalle", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,1,0,1,0,2,1],
            [1,0,4,0,3,0,0,2,1],
            [1,0,3,1,0,1,0,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: U-Turn", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,1,1,1,0,2,1],
            [1,0,4,3,0,0,0,2,1],
            [1,0,3,1,1,1,0,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Serverraum-Racks", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,2,1],
            [1,0,3,0,0,0,3,0,2,1],
            [1,0,4,0,1,0,0,0,2,1],
            [1,0,3,0,0,0,3,0,2,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Die Brücke", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,1],
            [1,0,3,3,1,0,2,2,1],
            [1,0,4,0,0,0,0,2,1],
            [1,0,3,0,1,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Parkplatz-Puzzle", grid: [
            [1,1,1,1,1,1,1,1],
            [1,0,2,2,2,2,0,1],
            [1,0,0,1,1,0,0,1],
            [1,0,3,3,3,3,0,1],
            [1,0,0,4,0,0,0,1],
            [1,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Kreuzung", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,1,0,0,2,0,0,1,1],
            [1,0,0,3,0,3,0,0,1],
            [1,2,3,0,4,0,3,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,0,0,2,0,0,1,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Zickzack-Korridor", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,2,1],
            [1,0,3,0,0,0,1,0,2,1],
            [1,0,4,0,1,0,3,0,2,1],
            [1,0,3,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Doppelturm", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,1,0,1,3,0,1],
            [1,0,0,0,4,0,0,0,1],
            [1,0,3,1,0,1,3,0,1],
            [1,0,2,2,0,2,2,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Die Schleuse II", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,2,2,1],
            [1,0,3,3,0,0,0,2,2,1],
            [1,0,4,0,1,0,0,0,0,1],
            [1,0,3,3,0,0,0,0,0,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 3: Ausweichbucht", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,3,3,0,1,2,1],
            [1,0,4,0,0,0,0,2,1],
            [1,0,0,1,0,0,0,2,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),

        // MARK: Stufe 4 (Level 31–40): Meister-Logistik (4 Kisten, mehrstufiges Rangieren)
        SokobanCampaignLevel(stageTitle: "Stufe 4: Logistikzentrum Alpha", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,2,2,1],
            [1,0,3,0,0,0,3,0,2,1],
            [1,0,4,1,0,0,0,0,2,1],
            [1,0,3,0,0,0,3,0,0,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Labyrinth-Speicher", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,2,2,1,0,0,0,0,1],
            [1,0,2,2,0,0,3,1,0,1],
            [1,0,0,0,1,0,3,0,0,1],
            [1,0,3,0,0,0,4,0,0,1],
            [1,0,3,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Vier Ecken", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,2,0,0,0,0,0,2,1],
            [1,0,3,0,1,0,3,0,1],
            [1,0,0,0,4,0,0,0,1],
            [1,0,3,0,1,0,3,0,1],
            [1,2,0,0,0,0,0,2,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Container-Terminal", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,0,1],
            [1,0,3,0,3,1,0,2,2,1],
            [1,0,4,0,0,0,0,2,2,1],
            [1,0,3,0,3,1,0,0,0,1],
            [1,0,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Hochsicherheitstrakt", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,2,2,2,2,1],
            [1,0,3,0,1,0,0,0,0,1],
            [1,0,3,0,0,0,1,0,0,1],
            [1,0,4,3,1,0,0,0,0,1],
            [1,0,3,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Die Insel", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,0,0,0,1],
            [1,0,3,1,1,3,0,0,1],
            [1,0,0,2,2,0,4,0,1],
            [1,0,0,2,2,0,0,0,1],
            [1,0,3,1,1,3,0,0,1],
            [1,0,0,0,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Doppel-Engpass", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,0,0,0,2,1],
            [1,0,3,3,0,0,1,0,2,1],
            [1,0,4,0,1,0,0,0,2,1],
            [1,0,3,3,0,0,1,0,2,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Symmetrie-Falle", grid: [
            [1,1,1,1,1,1,1,1,1],
            [1,0,2,0,1,0,2,0,1],
            [1,0,3,0,0,0,3,0,1],
            [1,0,0,1,4,1,0,0,1],
            [1,0,3,0,0,0,3,0,1],
            [1,0,2,0,1,0,2,0,1],
            [1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Der Rangiermeister", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,0,1,2,2,2,1],
            [1,0,3,3,0,0,0,0,2,1],
            [1,0,4,0,1,0,3,0,0,1],
            [1,0,3,0,0,0,0,0,0,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ]),
        SokobanCampaignLevel(stageTitle: "Stufe 4: Finale – maKI Zentrallager", grid: [
            [1,1,1,1,1,1,1,1,1,1],
            [1,0,0,0,1,2,2,2,2,1],
            [1,0,3,0,0,0,1,0,0,1],
            [1,0,3,1,0,0,0,0,0,1],
            [1,0,4,3,0,1,0,0,0,1],
            [1,0,3,0,0,0,0,0,0,1],
            [1,0,0,0,1,0,0,0,0,1],
            [1,1,1,1,1,1,1,1,1,1]
        ])
    ]

    private var totalPlayerScore: Int {
        recordsByLevel.values.reduce(0) { $0 + $1.bestScore }
    }

    private var isAnySheetOpen: Bool {
        showPlayerSheet || showHighscoreSheet || showResultSheet || showNewGameConfirm
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                playerHeaderBar
                levelStatusBar
                boardCard
                dPadControls

                if levelCompleted {
                    completionBanner
                }
            }
            .padding()
        }
        .navigationTitle("Sokoban")
        .sheet(isPresented: $showPlayerSheet) {
            playerLoginSheet
        }
        .sheet(isPresented: $showHighscoreSheet) {
            highscoreSheet
        }
        .sheet(isPresented: $showResultSheet) {
            campaignResultSheet
        }
        .alert("Neues Spiel starten?", isPresented: $showNewGameConfirm) {
            Button("Ja, neues Spiel starten", role: .destructive) {
                restartCampaignFromLevelOne()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Dein aktueller Kampagnen-Fortschritt (Level \(unlockedLevel), \(totalPlayerScore) Punkte) wird für ein frisches Spiel ab Level 1 zurückgesetzt.")
        }
        .onAppear {
            loadProfilesAndResume()
        }
        .onReceive(timer) { _ in
            guard !levelCompleted, !isAnySheetOpen, !levelGrid.isEmpty else { return }
            elapsedSeconds += 1
            if elapsedSeconds % 5 == 0 {
                persistCurrentPlayerState(clearSavedGrid: false)
            }
        }
    }

    // MARK: - Spieler-Login-, Ergebnis- & Gesamt-Score-Leiste

    private var playerHeaderBar: some View {
        HStack(spacing: 8) {
            Label(activePlayerName, systemImage: "person.crop.circle.fill")
                .font(.subheadline.bold())
                .lineLimit(1)

            Text("Lvl \(unlockedLevel)")
                .font(.caption.bold())
                .lineLimit(1)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color.teal.opacity(0.18))
                .foregroundColor(.teal)
                .cornerRadius(6)

            Button {
                showHighscoreSheet = true
            } label: {
                Label {
                    Text("\(totalPlayerScore)")
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } icon: {
                    Image(systemName: "trophy.fill")
                }
                .font(.caption.bold())
            }
            .buttonStyle(.bordered)
            .tint(.yellow)

            Button {
                showResultSheet = true
            } label: {
                Label("Ergebnis", systemImage: "flag.checkered")
                    .font(.caption.bold())
                    .lineLimit(1)
            }
            .buttonStyle(.bordered)
            .tint(.blue)

            Spacer()

            Button {
                playerNameInput = ""
                showPlayerSheet = true
            } label: {
                Label("Login", systemImage: "key.fill")
                    .font(.caption.bold())
                    .lineLimit(1)
            }
            .buttonStyle(.bordered)
            .tint(.orange)
        }
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }

    // MARK: - Level-, Zug-, Zeit- & Rekord-Anzeige

    private var levelStatusBar: some View {
        VStack(spacing: 8) {
            HStack {
                Stepper("Level: \(currentLevel) / \(Self.totalLevelCount)", value: Binding(
                    get: { currentLevel },
                    set: { newVal in
                        let maxAllowed = max(unlockedLevel, currentLevel)
                        let clamped = min(max(newVal, 1), min(maxAllowed, Self.totalLevelCount))
                        startFreshLevel(clamped)
                    }
                ), in: 1...Self.totalLevelCount)
                .font(.headline)

                Button {
                    undoMove()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.title3)
                }
                .disabled(undoHistory.isEmpty || levelCompleted)
                .padding(.leading, 4)

                Button(action: resetLevel) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.title3)
                }
                .padding(.leading, 2)
            }

            HStack(spacing: 12) {
                Text(levelStageLabel)
                    .font(.caption.bold())
                    .foregroundColor(.teal)
                    .lineLimit(1)

                Spacer()

                Label("Züge: \(moveCount)", systemImage: "figure.walk")
                    .font(.system(.caption, design: .monospaced).bold())

                Label("Zeit: \(formatDuration(elapsedSeconds))", systemImage: "timer")
                    .font(.system(.caption, design: .monospaced).bold())
                    .foregroundColor(.orange)
            }

            if let rec = recordsByLevel[currentLevel] {
                HStack {
                    Spacer()
                    Text("Best: \(rec.bestScore) Pkt (\(rec.bestMoves)Z / \(formatDuration(rec.bestTimeSeconds)))")
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Spielfeld

    private var boardCard: some View {
        let cols = max(1, levelGrid.first?.count ?? 7)
        let tileSize: CGFloat = cols > 9 ? 28 : 35

        return VStack(spacing: 2) {
            ForEach(0..<levelGrid.count, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<levelGrid[row].count, id: \.self) { col in
                        tileView(for: levelGrid[row][col], size: tileSize)
                    }
                }
            }
        }
        .padding(12)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }

    @ViewBuilder
    private func tileView(for type: Int, size: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(type == 1 ? Color.gray.opacity(0.6) : Color(UIColor.systemBackground))
                .frame(width: size, height: size)
                .cornerRadius(4)

            switch type {
            case 1:
                Image(systemName: "square.fill")
                    .font(.system(size: size * 0.45))
                    .foregroundColor(.gray)
            case 2:
                Circle()
                    .fill(Color.orange.opacity(0.45))
                    .frame(width: size * 0.34, height: size * 0.34)
            case 3:
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.brown)
                    .frame(width: size * 0.78, height: size * 0.78)
            case 4:
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.48))
                    .foregroundColor(.blue)
            case 5:
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.green)
                    .frame(width: size * 0.78, height: size * 0.78)
            case 6:
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.48))
                    .foregroundColor(.green)
            default:
                EmptyView()
            }
        }
    }

    // MARK: - Steuerkreuz

    private var dPadControls: some View {
        VStack(spacing: 8) {
            Button(action: { move(dRow: -1, dCol: 0) }) {
                Image(systemName: "chevron.up.circle.fill")
                    .font(.system(size: 42))
            }
            HStack(spacing: 44) {
                Button(action: { move(dRow: 0, dCol: -1) }) {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.system(size: 42))
                }
                Button(action: { move(dRow: 0, dCol: 1) }) {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 42))
                }
            }
            Button(action: { move(dRow: 1, dCol: 0) }) {
                Image(systemName: "chevron.down.circle.fill")
                    .font(.system(size: 42))
            }
        }
        .foregroundColor(.blue)
        .padding(.top, 4)
    }

    private var completionBanner: some View {
        VStack(spacing: 10) {
            if currentLevel >= Self.totalLevelCount {
                Text("🏆 Finale geschafft! Alle \(Self.totalLevelCount) Level gemeistert!")
                    .font(.headline)
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)

                Text("Level \(Self.totalLevelCount): \(moveCount) Züge • \(formatDuration(elapsedSeconds)) • +\(lastEarnedScore) Punkte")
                    .font(.subheadline.bold())

                Text("Gesamt-Highscore: \(totalPlayerScore) Punkte")
                    .font(.caption.bold())
                    .foregroundColor(.teal)

                Button("Neues Spiel starten") {
                    showNewGameConfirm = true
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            } else {
                Text("🎉 Level \(currentLevel) geschafft!")
                    .font(.headline)
                    .foregroundColor(.green)

                Text("\(moveCount) Züge • Zeit: \(formatDuration(elapsedSeconds)) • +\(lastEarnedScore) Punkte")
                    .font(.subheadline.bold())

                if isNewLevelRecord {
                    Text("🏆 Neuer Level-Rekord!")
                        .font(.caption.bold())
                        .foregroundColor(.orange)
                }

                HStack(spacing: 12) {
                    Button("Nächstes Level") {
                        nextLevel()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Ergebnis / Neustart") {
                        showResultSheet = true
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background((currentLevel >= Self.totalLevelCount ? Color.orange : Color.green).opacity(0.12))
        .cornerRadius(12)
    }

    // MARK: - Ergebnisübersicht & Frage nach neuem Spiel

    private var campaignResultSheet: some View {
        let solvedCount = recordsByLevel.count
        let bestSingle = recordsByLevel.values.max(by: { $0.bestScore < $1.bestScore })

        return NavigationStack {
            List {
                Section(header: Text("Aktuelles Ergebnis (\(activePlayerName))")) {
                    LabeledContent("Gesamtpunktzahl", value: "\(totalPlayerScore) Pkt")
                        .font(.headline)
                    LabeledContent("Gelöste Level", value: "\(solvedCount) / \(Self.totalLevelCount)")
                    LabeledContent("Aktuelles Level", value: "Level \(currentLevel)")
                    LabeledContent("Freigeschaltet bis", value: "Level \(unlockedLevel)")
                    if let top = bestSingle {
                        LabeledContent("Bester Einzel-Score", value: "\(top.bestScore) Pkt (\(top.bestMoves)Z / \(formatDuration(top.bestTimeSeconds)))")
                    }
                }

                Section(header: Text("Neues Spiel?")) {
                    Text("Möchtest du ein neues Spiel starten? Dabei beginnt deine Kampagne wieder bei Level 1 und der aktuelle Spielstand wird zurückgesetzt.")
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    Button(role: .destructive) {
                        showResultSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            showNewGameConfirm = true
                        }
                    } label: {
                        Label("Neues Spiel starten (ab Level 1)", systemImage: "arrow.triangle.2.circlepath")
                            .font(.headline)
                    }

                    Button("Weiterspielen") {
                        showResultSheet = false
                    }
                }
            }
            .navigationTitle("Spielergebnis")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { showResultSheet = false }
                }
            }
        }
    }

    // MARK: - Highscore-Übersicht

    private var highscoreSheet: some View {
        NavigationStack {
            List {
                Section(header: Text("Gesamtwertung (Alle Spieler)")) {
                    let sortedPlayers = players.sorted { $0.totalHighscore > $1.totalHighscore }
                    ForEach(Array(sortedPlayers.enumerated()), id: \.element.id) { idx, player in
                        HStack {
                            Text("#\(idx + 1)")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(idx == 0 ? .orange : .secondary)
                                .frame(width: 34, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.name)
                                    .font(.headline)
                                Text("Gelöste Level: \(player.solvedLevelsCount) • Max: Level \(player.unlockedLevel)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text("\(player.totalHighscore) Pkt")
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundColor(.teal)
                        }
                    }
                }

                Section(header: Text("Deine Level-Rekorde (\(activePlayerName))")) {
                    let sortedLevels = recordsByLevel.keys.sorted(by: >)
                    if sortedLevels.isEmpty {
                        Text("Noch keine abgeschlossenen Level mit Zeitwertung.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(sortedLevels, id: \.self) { lvl in
                            if let rec = recordsByLevel[lvl] {
                                HStack {
                                    Text("Level \(lvl)")
                                        .font(.subheadline.bold())
                                    Spacer()
                                    Text("\(rec.bestMoves) Züge • \(formatDuration(rec.bestTimeSeconds))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(.secondary)
                                    Text("\(rec.bestScore) Pkt")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(.green)
                                        .frame(width: 78, alignment: .trailing)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Sokoban Highscores")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { showHighscoreSheet = false }
                }
            }
        }
    }

    // MARK: - Login- & Profil-Sheet

    private var playerLoginSheet: some View {
        NavigationStack {
            List {
                Section(header: Text("Neuer Spieler / Login")) {
                    HStack {
                        TextField("Spielername eingeben", text: $playerNameInput)
                            .textFieldStyle(.roundedBorder)

                        Button("Login") {
                            let clean = playerNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !clean.isEmpty else { return }
                            loginAsPlayer(name: clean)
                            showPlayerSheet = false
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(playerNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section(header: Text("Gespeicherte Spielerprofile")) {
                    ForEach(players) { profile in
                        Button {
                            loginAsPlayer(name: profile.name)
                            showPlayerSheet = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(profile.name)
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    Text("Gesamt: \(profile.totalHighscore) Pkt • Freigeschaltet bis Level \(profile.unlockedLevel)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if profile.name == activePlayerName {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Spieler-Login")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Schließen") { showPlayerSheet = false }
                }
            }
        }
    }

    // MARK: - Spiel-, Undo-, Punkte- & Speicherlogik

    private func campaignEntry(for levelNumber: Int) -> SokobanCampaignLevel {
        let idx = min(max(levelNumber - 1, 0), campaignLevels.count - 1)
        return campaignLevels[idx]
    }

    private func startFreshLevel(_ levelNumber: Int) {
        currentLevel = min(max(levelNumber, 1), Self.totalLevelCount)
        let entry = campaignEntry(for: currentLevel)
        levelGrid = entry.grid
        levelStageLabel = entry.stageTitle
        undoHistory = []
        moveCount = 0
        elapsedSeconds = 0
        lastEarnedScore = 0
        isNewLevelRecord = false
        levelCompleted = false
        locatePlayer()
        persistCurrentPlayerState(clearSavedGrid: true)
    }

    private func restartCampaignFromLevelOne() {
        campaignFinished = false
        unlockedLevel = 1
        recordsByLevel = [:]
        bestMovesByLevel = [:]
        startFreshLevel(1)
    }

    private func locatePlayer() {
        for r in 0..<levelGrid.count {
            for c in 0..<levelGrid[r].count {
                if levelGrid[r][c] == 4 || levelGrid[r][c] == 6 {
                    playerPos = (r, c)
                    return
                }
            }
        }
    }

    private func resetLevel() {
        startFreshLevel(currentLevel)
    }

    private func undoMove() {
        guard !levelCompleted, let previous = undoHistory.popLast() else { return }
        levelGrid = previous
        moveCount = max(0, moveCount - 1)
        locatePlayer()
        persistCurrentPlayerState(clearSavedGrid: false)
    }

    private func nextLevel() {
        if currentLevel >= Self.totalLevelCount {
            campaignFinished = true
            persistCurrentPlayerState(clearSavedGrid: true)
            showResultSheet = true
            return
        }
        let next = min(currentLevel + 1, Self.totalLevelCount)
        if next > unlockedLevel {
            unlockedLevel = next
        }
        startFreshLevel(next)
    }

    private func move(dRow: Int, dCol: Int) {
        guard !levelCompleted else { return }

        let newR = playerPos.row + dRow
        let newC = playerPos.col + dCol

        guard newR >= 0 && newR < levelGrid.count && newC >= 0 && newC < levelGrid[0].count else { return }

        let targetVal = levelGrid[newR][newC]
        if targetVal == 1 { return }

        if targetVal == 0 || targetVal == 2 {
            undoHistory.append(levelGrid)
            updatePlayerPosition(newR: newR, newC: newC)
            moveCount += 1
            persistCurrentPlayerState(clearSavedGrid: false)
        } else if targetVal == 3 || targetVal == 5 {
            let nextBoxR = newR + dRow
            let nextBoxC = newC + dCol

            guard nextBoxR >= 0 && nextBoxR < levelGrid.count && nextBoxC >= 0 && nextBoxC < levelGrid[0].count else { return }
            let behindBoxVal = levelGrid[nextBoxR][nextBoxC]

            if behindBoxVal == 0 || behindBoxVal == 2 {
                undoHistory.append(levelGrid)
                levelGrid[nextBoxR][nextBoxC] = (behindBoxVal == 2) ? 5 : 3
                levelGrid[newR][newC] = (targetVal == 5) ? 6 : 4

                let oldR = playerPos.row
                let oldC = playerPos.col
                let oldVal = levelGrid[oldR][oldC]
                levelGrid[oldR][oldC] = (oldVal == 6) ? 2 : 0

                playerPos = (newR, newC)
                moveCount += 1
                checkWinCondition()
                persistCurrentPlayerState(clearSavedGrid: levelCompleted)
            }
        }
    }

    private func updatePlayerPosition(newR: Int, newC: Int) {
        let oldR = playerPos.row
        let oldC = playerPos.col

        let oldVal = levelGrid[oldR][oldC]
        levelGrid[oldR][oldC] = (oldVal == 6) ? 2 : 0

        let newVal = levelGrid[newR][newC]
        levelGrid[newR][newC] = (newVal == 2) ? 6 : 4

        playerPos = (newR, newC)
    }

    private func calculateLevelScore(level: Int, moves: Int, seconds: Int) -> Int {
        let boxCount = levelGrid.reduce(0) { sum, row in
            sum + row.filter { $0 == 3 || $0 == 5 }.count
        }
        let basePoints = 1000 + (level * 20) + (boxCount * 150)
        let movePenalty = max(0, moves - boxCount * 4) * 8
        let rawPoints = max(250, basePoints - movePenalty)

        let targetSeconds = max(12, boxCount * 14 + (level / 3))
        let ratio = Double(targetSeconds) / Double(max(1, seconds))
        let timeMultiplier = min(1.50, max(0.70, 0.70 + 0.40 * ratio))

        return max(100, Int((Double(rawPoints) * timeMultiplier).rounded()))
    }

    private func checkWinCondition() {
        for row in levelGrid {
            if row.contains(3) { return }
        }
        levelCompleted = true

        let earned = calculateLevelScore(level: currentLevel, moves: moveCount, seconds: elapsedSeconds)
        lastEarnedScore = earned

        if let prevBestMoves = bestMovesByLevel[currentLevel] {
            bestMovesByLevel[currentLevel] = min(prevBestMoves, moveCount)
        } else {
            bestMovesByLevel[currentLevel] = moveCount
        }

        if let prevRecord = recordsByLevel[currentLevel] {
            if earned > prevRecord.bestScore {
                isNewLevelRecord = true
            }
            recordsByLevel[currentLevel] = SokobanLevelRecord(
                bestMoves: min(prevRecord.bestMoves, moveCount),
                bestTimeSeconds: min(prevRecord.bestTimeSeconds, elapsedSeconds),
                bestScore: max(prevRecord.bestScore, earned)
            )
        } else {
            isNewLevelRecord = true
            recordsByLevel[currentLevel] = SokobanLevelRecord(
                bestMoves: moveCount,
                bestTimeSeconds: elapsedSeconds,
                bestScore: earned
            )
        }

        if currentLevel >= Self.totalLevelCount {
            campaignFinished = true
        } else if currentLevel >= unlockedLevel {
            unlockedLevel = currentLevel + 1
        }
    }

    private func formatDuration(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Persistenz pro Spieler

    private func loadProfilesAndResume() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let blob = try? JSONDecoder().decode(SokobanPersistenceBlob.self, from: data),
           !blob.players.isEmpty {
            players = blob.players
            let active = blob.players.first(where: { $0.name == blob.activePlayerName }) ?? blob.players[0]
            applyProfile(active)
        } else {
            let defaultProfile = SokobanPlayerSave(
                name: "Spieler 1",
                currentLevel: 1,
                unlockedLevel: 1,
                bestMovesByLevel: [:],
                recordsByLevel: [:],
                savedGrid: nil,
                savedMoveCount: 0,
                savedElapsedSeconds: 0,
                savedLevelNumber: nil,
                campaignFinished: false
            )
            players = [defaultProfile]
            applyProfile(defaultProfile)
            saveAllProfiles()
        }
    }

    private func loginAsPlayer(name: String) {
        persistCurrentPlayerState(clearSavedGrid: false)
        if let existing = players.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            applyProfile(existing)
        } else {
            let created = SokobanPlayerSave(
                name: name,
                currentLevel: 1,
                unlockedLevel: 1,
                bestMovesByLevel: [:],
                recordsByLevel: [:],
                savedGrid: nil,
                savedMoveCount: 0,
                savedElapsedSeconds: 0,
                savedLevelNumber: nil,
                campaignFinished: false
            )
            players.append(created)
            applyProfile(created)
        }
        saveAllProfiles()
    }

    private func applyProfile(_ profile: SokobanPlayerSave) {
        activePlayerName = profile.name
        unlockedLevel = min(max(profile.unlockedLevel, 1), Self.totalLevelCount)
        bestMovesByLevel = profile.bestMovesByLevel
        campaignFinished = profile.campaignFinished ?? false
        recordsByLevel = profile.recordsByLevel ?? [:]
        undoHistory = []

        if let grid = profile.savedGrid, !grid.isEmpty, let lvl = profile.savedLevelNumber,
           lvl >= 1 && lvl <= Self.totalLevelCount {
            currentLevel = lvl
            levelGrid = grid
            levelStageLabel = campaignEntry(for: lvl).stageTitle
            moveCount = profile.savedMoveCount
            elapsedSeconds = profile.savedElapsedSeconds ?? 0
            lastEarnedScore = 0
            isNewLevelRecord = false
            levelCompleted = false
            locatePlayer()
        } else {
            let clamped = min(max(profile.currentLevel, 1), Self.totalLevelCount)
            currentLevel = clamped
            let entry = campaignEntry(for: clamped)
            levelGrid = entry.grid
            levelStageLabel = entry.stageTitle
            moveCount = 0
            elapsedSeconds = 0
            lastEarnedScore = 0
            isNewLevelRecord = false
            levelCompleted = false
            locatePlayer()
        }
    }

    private func persistCurrentPlayerState(clearSavedGrid: Bool) {
        let updated = SokobanPlayerSave(
            name: activePlayerName,
            currentLevel: currentLevel,
            unlockedLevel: unlockedLevel,
            bestMovesByLevel: bestMovesByLevel,
            recordsByLevel: recordsByLevel,
            savedGrid: clearSavedGrid ? nil : levelGrid,
            savedMoveCount: clearSavedGrid ? 0 : moveCount,
            savedElapsedSeconds: clearSavedGrid ? 0 : elapsedSeconds,
            savedLevelNumber: clearSavedGrid ? nil : currentLevel,
            campaignFinished: campaignFinished
        )
        if let idx = players.firstIndex(where: { $0.name == activePlayerName }) {
            players[idx] = updated
        } else {
            players.append(updated)
        }
        saveAllProfiles()
    }

    private func saveAllProfiles() {
        let blob = SokobanPersistenceBlob(activePlayerName: activePlayerName, players: players)
        if let data = try? JSONEncoder().encode(blob) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
