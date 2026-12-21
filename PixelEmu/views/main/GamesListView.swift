//
//  GamesListView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 9/22/24.
//

import DSEmulatorMobile
import GBAEmulatorMobile
import SwiftData
import SwiftUI

struct GamesListView: View {
    @State private var showGameError = false

    let gameType: GameType
    @Binding var romData: Data?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var biosPS1Data: Data?
    @Binding var firmwareData: Data?
    @Binding var gbaBios: Data?

    @Binding var isRunning: Bool
    @Binding var workItem: DispatchWorkItem?
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var gameUrl: URL?
    @Binding var path: NavigationPath
    @Binding var game: (any Playable)?
    @Binding var filter: LibraryFilter
    @Binding var themeColor: Color
    @Binding var isPaused: Bool
    @Binding var ps1View: PS1UIView?
    @Binding var fromState: Bool

    var callback: () -> Void

    @Query private var games: [Game]
    @Query private var gbaGames: [GBAGame]
    @Query private var gbcGames: [GBCGame]
    @Query private var ps1Games: [PS1Game]

    private var filteredGames: [any Playable] {
        var sortedGames: [any Playable] = []

        switch gameType {
        case .nds:
            sortedGames = games
        case .gba:
            sortedGames = gbaGames
        case .gbc:
            sortedGames = gbcGames
        case .ps1:
            sortedGames = ps1Games
        }
        switch filter {
        case .all:
            return sortedGames.sorted {
                $0.lastPlayed > $1.lastPlayed
            }
        case .recent:
            return sortedGames.filter { game in
                let today = Date.now
                let diff = today.timeIntervalSince1970 - game.lastPlayed.timeIntervalSince1970

                return diff <= Double(TWELVE_HOURS)
            }.sorted {
                $0.lastPlayed > $1.lastPlayed
            }
        }
    }

    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        switch gameType {
        case .nds:
            GamesListViewInner(
                gameType: gameType,
                showGameError: $showGameError,
                gameUrl: $gameUrl,
                themeColor: $themeColor,
                romData: $romData,
                biosData: .constant(nil),
                bios7Data: $bios7Data,
                bios9Data: $bios9Data,
                biosPS1Data: .constant(nil),
                firmwareData: $firmwareData,
                emulator: $emulator,
                game: $game,
                workItem: $workItem,
                isRunning: $isRunning,
                path: $path,
                isPaused: $isPaused,
                ps1View: $ps1View,
                fromState: $fromState,
                filteredGames: filteredGames as! [Game]?,
                callback: callback
            )
        case .gba:
            GamesListViewInner(
                gameType: gameType,
                showGameError: $showGameError,
                gameUrl: $gameUrl,
                themeColor: $themeColor,
                romData: $romData,
                biosData: $gbaBios,
                bios7Data: .constant(nil),
                bios9Data: .constant(nil),
                biosPS1Data: .constant(nil),
                firmwareData: .constant(nil),
                emulator: $emulator,
                game: $game,
                workItem: $workItem,
                isRunning: $isRunning,
                path: $path,
                isPaused: $isPaused,
                ps1View: $ps1View,
                fromState: $fromState,
                filteredGbaGames: filteredGames as! [GBAGame]?,
                callback: callback
            )
        case .gbc:
            GamesListViewInner(
                gameType: gameType,
                showGameError: $showGameError,
                gameUrl: $gameUrl,
                themeColor: $themeColor,
                romData: $romData,
                biosData: .constant(nil),
                bios7Data: .constant(nil),
                bios9Data: .constant(nil),
                biosPS1Data: .constant(nil),
                firmwareData: .constant(nil),
                emulator: $emulator,
                game: $game,
                workItem: $workItem,
                isRunning: $isRunning,
                path: $path,
                isPaused: $isPaused,
                ps1View: $ps1View,
                fromState: $fromState,
                filteredGbcGames: filteredGames as! [GBCGame]?,
                callback: callback
            )
        case .ps1:
            GamesListViewInner(
                gameType: gameType,
                showGameError: $showGameError,
                gameUrl: $gameUrl,
                themeColor: $themeColor,
                romData: $romData,
                biosData: .constant(nil),
                bios7Data: .constant(nil),
                bios9Data: .constant(nil),
                biosPS1Data: $biosPS1Data,
                firmwareData: .constant(nil),
                emulator: $emulator,
                game: $game,
                workItem: $workItem,
                isRunning: $isRunning,
                path: $path,
                isPaused: $isPaused,
                ps1View: $ps1View,
                fromState: $fromState,
                filteredPs1Games: filteredGames as! [PS1Game]?,
                callback: callback
            )
        }
    }
}
