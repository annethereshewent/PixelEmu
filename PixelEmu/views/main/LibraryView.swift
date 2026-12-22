//
//  LibraryView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 10/17/24.
//

import DSEmulatorMobile
import GBAEmulatorMobile
import GBCEmulatorMobile
import SwiftData
import SwiftUI

let TWELVE_HOURS = 60 * 60 * 12

enum LibraryFilter {
    case recent
    case all
}

struct LibraryView: View {
    @State private var recentColor = Colors.accentColor
    @State private var allColor = Colors.primaryColor
    @State private var filter = LibraryFilter.recent

    @Binding var romData: Data?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var biosPS1Data: Data?
    @Binding var gbaBiosData: Data?
    @Binding var firmwareData: Data?
    @Binding var isRunning: Bool
    @Binding var workItem: DispatchWorkItem?
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var gameUrl: URL?
    @Binding var path: NavigationPath
    @Binding var game: (any Playable)?
    @Binding var gbaGame: (any Playable)?
    @Binding var gbcGame: (any Playable)?
    @Binding var ps1Game: (any Playable)?
    @Binding var themeColor: Color
    @Binding var isPaused: Bool
    @Binding var currentLibrary: String
    @Binding var ps1View: PS1UIView?
    @Binding var fromState: Bool

    var body: some View {
        VStack {
            Text("\(currentLibrary.uppercased()) library")
            TabView(selection: $currentLibrary) {
                MainLibraryView(
                    gameType: .gbc,
                    recentColor: $recentColor,
                    allColor: $allColor,
                    filter: $filter,
                    romData: $romData,
                    gbaBiosData: .constant(nil),
                    bios7Data: .constant(nil),
                    bios9Data: .constant(nil),
                    biosPS1Data: .constant(nil),
                    firmwareData: .constant(nil),
                    isRunning: $isRunning,
                    workItem: $workItem,
                    emulator: $emulator,
                    gameUrl: $gameUrl,
                    path: $path,
                    game: $gbcGame,
                    themeColor: $themeColor,
                    isPaused: $isPaused,
                    ps1View: $ps1View,
                    fromState: $fromState
                ) {
                    game = nil
                    gbaGame = nil
                    ps1Game = nil
                }
                .tag("gbc")
                MainLibraryView(
                    gameType: .gba,
                    recentColor: $recentColor,
                    allColor: $allColor,
                    filter: $filter,
                    romData: $romData,
                    gbaBiosData: $gbaBiosData,
                    bios7Data: .constant(nil),
                    bios9Data: .constant(nil),
                    biosPS1Data: .constant(nil),
                    firmwareData: .constant(nil),
                    isRunning: $isRunning,
                    workItem: $workItem,
                    emulator: $emulator,
                    gameUrl: $gameUrl,
                    path: $path,
                    game: $gbaGame,
                    themeColor: $themeColor,
                    isPaused: $isPaused,
                    ps1View: $ps1View,
                    fromState: $fromState
                ) {
                    game = nil
                    gbcGame = nil
                    ps1Game = nil
                }
                .tag("gba")
                MainLibraryView(
                    gameType: .nds,
                    recentColor: $recentColor,
                    allColor: $allColor,
                    filter: $filter,
                    romData: $romData,
                    gbaBiosData: .constant(nil),
                    bios7Data: $bios7Data,
                    bios9Data: $bios9Data,
                    biosPS1Data: .constant(nil),
                    firmwareData: $firmwareData,
                    isRunning: $isRunning,
                    workItem: $workItem,
                    emulator: $emulator,
                    gameUrl: $gameUrl,
                    path: $path,
                    game: $game,
                    themeColor: $themeColor,
                    isPaused: $isPaused,
                    ps1View: $ps1View,
                    fromState: $fromState
                ) {
                    gbcGame = nil
                    gbaGame = nil
                    ps1Game = nil
                }
                .tag("nds")
                MainLibraryView(
                    gameType: .ps1,
                    recentColor: $recentColor,
                    allColor: $allColor,
                    filter: $filter,
                    romData: $romData,
                    gbaBiosData: $gbaBiosData,
                    bios7Data: .constant(nil),
                    bios9Data: .constant(nil),
                    biosPS1Data: $biosPS1Data,
                    firmwareData: .constant(nil),
                    isRunning: $isRunning,
                    workItem: $workItem,
                    emulator: $emulator,
                    gameUrl: $gameUrl,
                    path: $path,
                    game: $ps1Game,
                    themeColor: $themeColor,
                    isPaused: $isPaused,
                    ps1View: $ps1View,
                    fromState: $fromState
                ) {
                    gbcGame = nil
                    gbaGame = nil
                    game = nil
                }
                .tag("ps1")
            }.tabViewStyle(.page)

        }
        .onAppear {
            recentColor = themeColor
            filter = LibraryFilter.recent
            allColor = Colors.primaryColor

            let defaults = UserDefaults.standard

            if let current = defaults.string(forKey: "currentLibrary") {
                currentLibrary = current
            }
        }
        .onChange(of: currentLibrary) {
            let defaults = UserDefaults.standard

            defaults.setValue(currentLibrary, forKey: "currentLibrary")
        }
        .font(.custom("Departure Mono", size: 24.0))
        .foregroundColor(Colors.primaryColor)
    }
}
