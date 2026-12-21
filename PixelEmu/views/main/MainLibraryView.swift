//
//  MainLibraryView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 11/28/24.
//

import DSEmulatorMobile
import GBAEmulatorMobile
import GBCEmulatorMobile
import SwiftUI

struct MainLibraryView: View {
    let gameType: GameType

    @Binding var recentColor: Color
    @Binding var allColor: Color
    @Binding var filter: LibraryFilter

    @Binding var romData: Data?
    @Binding var gbaBiosData: Data?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var biosPS1Data: Data?
    @Binding var firmwareData: Data?
    @Binding var isRunning: Bool
    @Binding var workItem: DispatchWorkItem?
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var gameUrl: URL?
    @Binding var path: NavigationPath
    @Binding var game: (any Playable)?
    @Binding var themeColor: Color
    @Binding var isPaused: Bool
    @Binding var ps1View: PS1UIView?
    @Binding var fromState: Bool

    let callback: () -> Void

    var body: some View {
        VStack {
            HStack {
                Spacer()

                Button {
                    recentColor = themeColor
                    allColor = Colors.primaryColor
                    filter = .recent
                } label: {
                    HStack {
                        if filter == .recent {
                            Image("Caret")
                                .foregroundColor(themeColor)
                        }
                        Text("Recent")
                            .foregroundColor(recentColor)
                    }
                }

                Spacer()
                Button {
                    allColor = themeColor
                    recentColor = Colors.primaryColor
                    filter = .all
                } label: {
                    HStack {
                        if filter == .all {
                            Image("Caret")
                                .foregroundColor(themeColor)
                        }
                        Text("All")
                            .foregroundColor(allColor)
                    }
                }
                Spacer()
            }
            .padding(.top, 10)
            GamesListView(
                gameType: gameType,
                romData: $romData,
                bios7Data: $bios7Data,
                bios9Data: $bios9Data,
                biosPS1Data: $biosPS1Data,
                firmwareData: $firmwareData,
                gbaBios: $gbaBiosData,
                isRunning: $isRunning,
                workItem: $workItem,
                emulator: $emulator,
                gameUrl: $gameUrl,
                path: $path,
                game: $game,
                filter: $filter,
                themeColor: $themeColor,
                isPaused: $isPaused,
                ps1View: $ps1View,
                fromState: $fromState,
                callback: callback
            )
            Spacer()
            Spacer()
        }
        .onAppear {
            recentColor = themeColor
            filter = LibraryFilter.recent
            allColor = Colors.primaryColor
        }
        .font(.custom("Departure Mono", size: 24.0))
        .foregroundColor(Colors.primaryColor)
    }
}
