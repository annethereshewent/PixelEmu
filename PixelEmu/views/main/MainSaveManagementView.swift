//
//  MainSaveManagementView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/5/24.
//

import GoogleSignIn
import SwiftData
import SwiftUI

struct MainSaveManagementView: View {
    let gameType: GameType
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    @Binding var saveEntries: [SaveEntry]
    @Binding var cloudEntry: SaveEntry?
    @Binding var user: GIDGoogleUser?
    @Binding var loading: Bool
    @Binding var cloudService: CloudService?
    @Binding var themeColor: Color
    @Binding var memoryCard: String?

    @State private var showDownloadAlert = false
    @State private var showDeleteAlert = false
    @State private var showUploadAlert = false
    @State private var showErrorAlert = false
    @State private var showDeleteDialog = false
    @State private var localSaves: [SaveEntry] = []
    @State private var localEntry: SaveEntry? = nil

    @State private var deleteAction: () -> Void = {}

    @Query private var games: [Game]
    @Query private var gbaGames: [GBAGame]
    @Query private var gbcGames: [GBCGame]

    private let successTitle = "Success!"

    private var ps1SaveEntries: [PS1SaveEntry] {
        return saveEntries as! [PS1SaveEntry]
    }

    private var ps1LocalSaves: [PS1SaveEntry] {
        return localSaves as! [PS1SaveEntry]
    }

    private func setCloudEntry(_ saveEntry: SaveEntry) {
        let saveEntry = gameType != .ps1 ? saveEntry : saveEntry as! PS1SaveEntry
        let cloudEntry = gameType != .ps1 ? cloudEntry : cloudEntry as! PS1SaveEntry

        if cloudEntry == saveEntry {
            self.cloudEntry = nil
        } else {
            self.cloudEntry = saveEntry
        }
        print("test")
    }

    private func setLocalEntry(_ saveEntry: SaveEntry) {
        if localEntry == saveEntry {
            localEntry = nil
        } else {
            localEntry = saveEntry
        }
    }

    var body: some View {
        ZStack {
            ScrollView {
                Text("\(gameType.getConsoleName()) cloud saves")
                    .foregroundColor(Colors.primaryColor)
                if saveEntries.count > 0 {
                    LazyVGrid(columns: columns) {
                        if gameType != .ps1 {
                            ForEach(saveEntries, id: \.game?.gameName) { saveEntry in
                                GameEntryView(
                                    game: saveEntry.game!,
                                    themeColor: $themeColor
                                ) {
                                    setCloudEntry(saveEntry)
                                }
                            }
                            .presentationCompactAdaptation(.popover)
                            .padding(.leading, 20)
                        } else {
                            ForEach(ps1SaveEntries, id: \.memoryCard) { saveEntry in
                                MemoryCardView(
                                    memoryCard: saveEntry.memoryCard, themeColor: themeColor
                                ) {
                                    setCloudEntry(saveEntry)
                                }
                            }
                            .presentationCompactAdaptation(.popover)
                            .padding(.leading, 20)
                        }
                    }
                }
                if localSaves.count > 0 {
                    Text("\(gameType.getConsoleName()) local saves")
                        .foregroundColor(Colors.primaryColor)
                    LazyVGrid(columns: columns) {
                        if gameType != .ps1 {
                            ForEach(localSaves, id: \.game?.gameName) { saveEntry in
                                GameEntryView(
                                    game: saveEntry.game!,
                                    themeColor: $themeColor
                                ) {
                                    setLocalEntry(saveEntry)
                                }
                            }
                        } else {
                            ForEach(ps1LocalSaves, id: \.memoryCard) { saveEntry in
                                MemoryCardView(memoryCard: memoryCard!, themeColor: themeColor) {
                                    setLocalEntry(saveEntry)
                                }
                            }
                        }

                    }
                }
                if loading {
                    ProgressView()
                }

            }
            .onAppear {
                if user != nil {
                    if games.count > 0 {
                        Task {
                            if let cloudService = cloudService {
                                loading = true
                                saveEntries =
                                    switch gameType {
                                    case .nds:
                                        await cloudService.getSaves(
                                            games: games, gameType: gameType)
                                    case .gba:
                                        await cloudService.getSaves(
                                            games: gbaGames, gameType: gameType)
                                    case .gbc:
                                        await cloudService.getSaves(
                                            games: gbcGames, gameType: gameType)
                                    case .ps1:
                                        await cloudService.getSaves(games: nil, gameType: gameType)
                                    }
                                loading = false
                            }

                        }
                    }
                }
                // get any local saves
                switch gameType {
                case .nds: localSaves = BackupFile.getLocalSaves(games: games)
                case .gba: localSaves = BackupFile.getLocalSaves(games: gbaGames)
                case .gbc: localSaves = BackupFile.getLocalSaves(games: gbcGames)
                case .ps1: localSaves = BackupFile.getLocalPS1Saves()
                }
            }
            .onTapGesture {
                cloudEntry = nil
                localEntry = nil

                showDownloadAlert = false
                showUploadAlert = false
                showErrorAlert = false
                showDeleteAlert = false
            }
            if cloudEntry != nil {
                GameEntryModal(
                    gameType: gameType,
                    entry: $cloudEntry,
                    localSaves: $localSaves,
                    cloudSaves: $saveEntries,
                    cloudService: $cloudService,
                    loading: $loading,
                    showDownloadAlert: $showDownloadAlert,
                    showUploadAlert: $showUploadAlert,
                    showErrorAlert: $showErrorAlert,
                    showDeleteAlert: $showDeleteAlert,
                    showDeleteDialog: $showDeleteDialog,
                    memoryCard: $memoryCard,
                    deleteAction: $deleteAction,
                    themeColor: $themeColor,
                    isCloudSave: true
                )
            } else if localEntry != nil {
                GameEntryModal(
                    gameType: gameType,
                    entry: $localEntry,
                    localSaves: $localSaves,
                    cloudSaves: $saveEntries,
                    cloudService: $cloudService,
                    loading: $loading,
                    showDownloadAlert: $showDownloadAlert,
                    showUploadAlert: $showUploadAlert,
                    showErrorAlert: $showErrorAlert,
                    showDeleteAlert: $showDeleteAlert,
                    showDeleteDialog: $showDeleteDialog,
                    memoryCard: $memoryCard,
                    deleteAction: $deleteAction,
                    themeColor: $themeColor,
                    isCloudSave: false
                )
            } else if showDownloadAlert {
                AlertModal(
                    alertTitle: successTitle,
                    text: "Successfully downloaded save.",
                    showAlert: $showDownloadAlert,
                    themeColor: $themeColor
                )
            } else if showUploadAlert {
                AlertModal(
                    alertTitle: successTitle,
                    text: "Successfully uploaded save.",
                    showAlert: $showUploadAlert,
                    themeColor: $themeColor
                )
            } else if showDeleteAlert {
                AlertModal(
                    alertTitle: successTitle,
                    text: "Successfully deleted save.",
                    showAlert: $showDeleteAlert,
                    themeColor: $themeColor
                )
            } else if showErrorAlert {
                AlertModal(
                    alertTitle: "Oops!",
                    text: "There was an error performing the action.",
                    showAlert: $showErrorAlert,
                    themeColor: $themeColor
                )
            } else if showDeleteDialog {
                DeleteDialog(
                    showDialog: $showDeleteDialog,
                    deleteAction: $deleteAction,
                    themeColor: $themeColor,
                    deleteMessage: "Are you sure you want to delete this save?"
                )
            }
        }
    }
}
