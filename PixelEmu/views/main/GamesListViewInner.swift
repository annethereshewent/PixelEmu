//
//  GamesListViewInner.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 7/18/25.
//

import SwiftData
import SwiftUI

struct GamesListViewInner: View {
    @Environment(\.modelContext) private var context
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    let gameType: GameType

    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false
    @State private var deleteAction: () -> Void = {}
    @State private var gameToDelete: (any Playable)?

    @State private var showResumeDialog = false
    @State private var resumeGame = false
    @State private var settingChanged = false
    @State private var isLoadStatesPresented = false
    @State private var selectedGame: (any Playable)? = nil

    @State private var dsGame: Game? = nil
    @State private var selectedDsGame: Game? = nil

    @State private var gbaGame: GBAGame? = nil
    @State private var selectedGbaGame: GBAGame? = nil

    @State private var gbcGame: GBCGame? = nil
    @State private var selectedGbcGame: GBCGame? = nil

    @State private var ps1Game: PS1Game? = nil
    @State private var selectedPs1Game: PS1Game? = nil

    @State private var showBiosError = false

    @State private var filteredGamesClosure: ((_ game: Game) -> Void)? = nil
    @State private var filteredGbcGamesClosure: ((_ game: GBCGame) -> Void)? = nil
    @State private var filteredGbaGamesClosure: ((_ game: GBAGame) -> Void)? = nil
    @State private var filteredPs1GamesClosure: ((_ game: PS1Game) -> Void)? = nil

    @Binding var showGameError: Bool
    @Binding var gameUrl: URL?
    @Binding var themeColor: Color
    @Binding var romData: Data?
    @Binding var biosData: Data?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var biosPS1Data: Data?
    @Binding var firmwareData: Data?
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var game: (any Playable)?
    @Binding var workItem: DispatchWorkItem?
    @Binding var isRunning: Bool
    @Binding var path: NavigationPath
    @Binding var isPaused: Bool
    @Binding var ps1View: PS1UIView?
    @Binding var fromState: Bool

    var filteredGames: [Game]? = nil
    var filteredGbcGames: [GBCGame]? = nil
    var filteredGbaGames: [GBAGame]? = nil
    var filteredPs1Games: [PS1Game]? = nil

    var callback: () -> Void

    private func updateLastPlayed() {
        switch gameType {
        case .gbc:
            if let game = game as! GBCGame? {
                game.lastPlayed = Date.now
            }
        case .gba:
            if let game = game as! GBAGame? {
                game.lastPlayed = Date.now
            }
        case .nds:
            if let game = game as! Game? {
                game.lastPlayed = Date.now
            }
        case .ps1:
            if let game = game as! PS1Game? {
                game.lastPlayed = Date.now
            }
        }
    }

    private func startNewGame(_ game: (any Playable)? = nil) {
        emulator = nil
        workItem?.cancel()
        isRunning = false

        workItem = nil

        callback()

        switch gameType {
        case .nds:
            if let game = game as! Game? {
                self.game = game
                game.lastPlayed = Date.now
                path.append("NDSGameView")
            } else if let game = self.game as! Game? {
                game.lastPlayed = Date.now
                path.append("NDSGameView")
            } else {
                showGameError = true
            }
        case .gba:
            if let game = game as! GBAGame? {
                self.game = game
                game.lastPlayed = Date.now
                path.append("GBAGameView")
            } else if let game = self.game as! GBAGame? {
                game.lastPlayed = Date.now
                path.append("GBAGameView")
            } else {
                showGameError = true
            }
        case .gbc:
            if let game = game as! GBCGame? {
                self.game = game
                game.lastPlayed = Date.now
                path.append("GBCGameView")
            } else if let game = self.game as! GBCGame? {
                game.lastPlayed = Date.now
                path.append("GBCGameView")
            } else {
                showGameError = true
            }
        case .ps1:
            if let game = game as! PS1Game? {
                self.game = game
                game.lastPlayed = Date.now
                path.append("PS1GameView")
            } else if let game = self.game as! PS1Game? {
                game.lastPlayed = Date.now
                path.append("PS1GameView")
            } else {
                showGameError = true
            }
        }
    }

    var body: some View {
        ZStack {
            ScrollView {
                LazyVGrid(columns: columns) {
                    switch gameType {
                    case .nds:
                        if let filteredGames = filteredGames {
                            ForEach(filteredGames) { game in
                                GameEntryViewWrapper(
                                    showDeleteConfirmation: $showDeleteConfirmation,
                                    deleteAction: $deleteAction,
                                    gameToDelete: $gameToDelete,
                                    isLoadStatesPresented: $isLoadStatesPresented,
                                    selectedGame: $selectedGame,
                                    themeColor: $themeColor,
                                    game: game
                                ) {
                                    filteredGamesClosure!(game)
                                }
                            }
                        }
                    case .gba:
                        if let filteredGbaGames = filteredGbaGames {
                            ForEach(filteredGbaGames) { game in
                                GameEntryViewWrapper(
                                    showDeleteConfirmation: $showDeleteConfirmation,
                                    deleteAction: $deleteAction,
                                    gameToDelete: $gameToDelete,
                                    isLoadStatesPresented: $isLoadStatesPresented,
                                    selectedGame: $selectedGame,
                                    themeColor: $themeColor,
                                    game: game
                                ) {
                                    filteredGbaGamesClosure!(game)
                                }
                            }
                        }
                    case .gbc:
                        if let filteredGbcGames = filteredGbcGames {
                            ForEach(filteredGbcGames) { game in
                                GameEntryViewWrapper(
                                    showDeleteConfirmation: $showDeleteConfirmation,
                                    deleteAction: $deleteAction,
                                    gameToDelete: $gameToDelete,
                                    isLoadStatesPresented: $isLoadStatesPresented,
                                    selectedGame: $selectedGame,
                                    themeColor: $themeColor,
                                    game: game
                                ) {
                                    filteredGbcGamesClosure!(game)
                                }
                            }
                        }
                    case .ps1:
                        if let filteredPs1Games = filteredPs1Games {
                            ForEach(filteredPs1Games) { game in
                                GameEntryViewWrapper(
                                    showDeleteConfirmation: $showDeleteConfirmation,
                                    deleteAction: $deleteAction,
                                    gameToDelete: $gameToDelete,
                                    isLoadStatesPresented: $isLoadStatesPresented,
                                    selectedGame: $selectedGame,
                                    themeColor: $themeColor,
                                    game: game
                                ) {
                                    filteredPs1GamesClosure!(game)
                                }
                            }
                        }
                    }
                }
                .onChange(of: settingChanged) {
                    if resumeGame {
                        emulator?.setPaused(false)
                        switch gameType {
                        case .nds: path.append("NDSGameView")
                        case .gba: path.append("GBAGameView")
                        case .gbc: path.append("GBCGameView")
                        case .ps1: path.append("PS1GameView")
                        }
                    } else {
                        startNewGame()
                    }
                }
                .onChange(of: game?.gameName) {
                    switch gameType {
                    case .gba:
                        gbaGame = game as! GBAGame?
                        dsGame = nil
                        gbcGame = nil
                        ps1Game = nil
                    case .nds:
                        dsGame = game as! Game?
                        gbcGame = nil
                        gbaGame = nil
                        ps1Game = nil
                    case .gbc:
                        gbcGame = game as! GBCGame?
                        dsGame = nil
                        gbaGame = nil
                        ps1Game = nil
                    case .ps1:
                        gbcGame = nil
                        dsGame = nil
                        gbaGame = nil
                        ps1Game = game as! PS1Game?
                    }
                }
                .onChange(of: selectedGame?.gameName) {
                    switch gameType {
                    case .nds:
                        selectedDsGame = selectedGame as! Game?
                        selectedGbaGame = nil
                        selectedGbcGame = nil
                        selectedPs1Game = nil
                    case .gba:
                        selectedGbaGame = selectedGame as! GBAGame?
                        selectedDsGame = nil
                        selectedGbcGame = nil
                        selectedPs1Game = nil
                    case .gbc:
                        selectedGbcGame = selectedGame as! GBCGame?
                        selectedDsGame = nil
                        selectedGbaGame = nil
                        selectedPs1Game = nil
                    case .ps1:
                        selectedPs1Game = selectedGame as! PS1Game?
                        selectedDsGame = nil
                        selectedGbaGame = nil
                        selectedGbcGame = nil
                    }
                }
                .onChange(of: gameToDelete?.gameName) {
                    deleteAction = {
                        if let game = gameToDelete {
                            switch gameType {
                            case .gba: context.delete(game as! GBAGame)
                            case .gbc: context.delete(game as! GBCGame)
                            case .nds: context.delete(game as! Game)
                            case .ps1: context.delete(game as! PS1Game)
                            }
                        } else {
                            showDeleteError = true
                        }
                    }
                }
                .onAppear {
                    switch gameType {
                    case .nds:
                        dsGame = game as! Game?
                        gbaGame = nil
                        gbcGame = nil
                        ps1Game = nil
                    case .gba:
                        gbaGame = game as! GBAGame?
                        gbcGame = nil
                        dsGame = nil
                        ps1Game = nil
                    case .gbc:
                        gbcGame = game as! GBCGame?
                        gbaGame = nil
                        dsGame = nil
                        ps1Game = nil
                    case .ps1:
                        ps1Game = game as! PS1Game?
                        gbcGame = nil
                        gbaGame = nil
                        dsGame = nil
                    }

                    filteredGamesClosure = { game in
                        // refresh the url's bookmark
                        var isStale = false
                        if let url = try? URL(
                            resolvingBookmarkData: game.bookmark,
                            options: [.withoutUI],
                            relativeTo: nil,
                            bookmarkDataIsStale: &isStale
                        ) {
                            if url.startAccessingSecurityScopedResource() {
                                gameUrl = url
                                defer {
                                    url.stopAccessingSecurityScopedResource()
                                }
                                if let data = try? Data(contentsOf: url) {
                                    romData = data

                                }

                                if bios7Data != nil && bios9Data != nil {
                                    let dsGame = self.game as! Game?
                                    if dsGame != nil && dsGame! == game {
                                        updateLastPlayed()
                                        showResumeDialog = true
                                    } else {
                                        startNewGame(game)
                                    }
                                }

                            }
                        }

                    }

                    filteredGbaGamesClosure = { game in
                        // refresh the url's bookmark
                        var isStale = false
                        if let url = try? URL(
                            resolvingBookmarkData: game.bookmark,
                            options: [.withoutUI],
                            relativeTo: nil,
                            bookmarkDataIsStale: &isStale
                        ) {
                            if url.startAccessingSecurityScopedResource() {
                                gameUrl = url
                                defer {
                                    url.stopAccessingSecurityScopedResource()
                                }
                                if let data = try? Data(contentsOf: url) {
                                    romData = data

                                }

                                let gbaGame = self.game as! GBAGame?
                                if gbaGame != nil && gbaGame! == game {
                                    updateLastPlayed()
                                    showResumeDialog = true
                                } else {
                                    startNewGame(game)
                                }

                            }
                        }
                    }

                    filteredGbcGamesClosure = { game in
                        // refresh the url's bookmark
                        var isStale = false
                        if let url = try? URL(
                            resolvingBookmarkData: game.bookmark,
                            options: [.withoutUI],
                            relativeTo: nil,
                            bookmarkDataIsStale: &isStale
                        ) {
                            if url.startAccessingSecurityScopedResource() {
                                gameUrl = url
                                defer {
                                    url.stopAccessingSecurityScopedResource()
                                }
                                if let data = try? Data(contentsOf: url) {
                                    romData = data
                                }

                                let gbcGame = self.game as! GBCGame?
                                if gbcGame != nil && gbcGame! == game {
                                    updateLastPlayed()
                                    showResumeDialog = true
                                } else {
                                    startNewGame(game)
                                }

                            }
                        }
                    }

                    filteredPs1GamesClosure = { game in
                        if biosPS1Data != nil {
                            var isStale = false
                            if let url = try? URL(
                                resolvingBookmarkData: game.bookmark,
                                options: [.withoutUI],
                                relativeTo: nil,
                                bookmarkDataIsStale: &isStale
                            ) {
                                if url.startAccessingSecurityScopedResource() {
                                    gameUrl = url

                                    if let binBookmarks = game.binBookmarks {
                                        for bookmark in binBookmarks {
                                            var isStale = false
                                            if let url = try? URL(
                                                resolvingBookmarkData: bookmark,
                                                options: [.withoutUI],
                                                relativeTo: nil,
                                                bookmarkDataIsStale: &isStale
                                            ) {
                                                if !url.startAccessingSecurityScopedResource() {
                                                    showGameError = true
                                                    return
                                                }
                                            } else {
                                                showGameError = true
                                                return
                                            }
                                        }
                                    }

                                    let ps1Game = self.game as! PS1Game?
                                    if ps1Game != nil && ps1Game! == game {
                                        updateLastPlayed()
                                        showResumeDialog = true
                                    } else {
                                        startNewGame(game)
                                    }
                                }
                            }
                        } else {
                            showBiosError = true
                        }
                    }

                }
                .sheet(isPresented: $isLoadStatesPresented) {
                    LoadStatesView(
                        emulator: $emulator,
                        selectedGame: $selectedGame,
                        game: $game,
                        isPresented: $isLoadStatesPresented,
                        romData: $romData,
                        biosData: $biosData,
                        bios7Data: $bios7Data,
                        bios9Data: $bios9Data,
                        biosPS1Data: $biosPS1Data,
                        firmwareData: $firmwareData,
                        path: $path,
                        isRunning: $isRunning,
                        workItem: $workItem,
                        gameUrl: $gameUrl,
                        ps1View: $ps1View,
                        fromState: $fromState
                    )
                }
            }
            if showResumeDialog {
                ResumeGameDialog(
                    showDialog: $showResumeDialog,
                    resumeGame: $resumeGame,
                    settingChanged: $settingChanged,
                    themeColor: $themeColor
                )
            } else if showDeleteConfirmation {
                DeleteDialog(
                    showDialog: $showDeleteConfirmation,
                    deleteAction: $deleteAction,
                    themeColor: $themeColor,
                    deleteMessage: "Are you sure you want to remove this game from your library?"
                )
            } else if showDeleteError {
                AlertModal(
                    alertTitle: "Oops!",
                    text: "There was an error removing the game.",
                    showAlert: $showDeleteError,
                    themeColor: $themeColor
                )
            } else if showGameError {
                AlertModal(
                    alertTitle: "Oops!",
                    text: "There was an error loading the specified game.",
                    showAlert: $showGameError,
                    themeColor: $themeColor
                )
            } else if showBiosError {
                AlertModal(
                    alertTitle: "Oops!",
                    text: "Please load the PS1 BIOS in settings to continue.",
                    showAlert: $showBiosError,
                    themeColor: $themeColor
                )
            }
        }

    }
}
