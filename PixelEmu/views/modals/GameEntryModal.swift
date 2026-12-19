//
//  GameEntryModal.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 10/18/24.
//

import SwiftUI
import UniformTypeIdentifiers

struct GameEntryModal: View {
    let gameType: GameType
    @Binding var entry: SaveEntry?
    @Binding var localSaves: [SaveEntry]
    @Binding var cloudSaves: [SaveEntry]
    @Binding var cloudService: CloudService?
    @Binding var loading: Bool
    @Binding var showDownloadAlert: Bool
    @Binding var showUploadAlert: Bool
    @Binding var showErrorAlert: Bool
    @Binding var showDeleteAlert: Bool
    @Binding var showDeleteDialog: Bool
    @Binding var memoryCard: String?
    @Binding var deleteAction: () -> Void

    @Binding var themeColor: Color

    let isCloudSave: Bool

    @State private var isPresented = false

    private let savType = UTType(filenameExtension: "sav", conformingTo: .data)

    private var memoryCardName: String {
        switch memoryCard {
        case "memory_card1.mcd": "memory card 1"
        case "memory_card2.mcd": "memory card 2"
        case "memory_card3.mcd": "memory card 3"
        case "memory_card4.mcd": "memory card 4"
        case "memory_card5.mcd": "memory card 5"
        default: "unknown memory card"
        }
    }

    private func deleteSave() {
        if let entry = entry {
            showDeleteDialog = true
            if !isCloudSave {
                let saveName = gameType != .ps1 ? replaceExtension() : memoryCard!
                let entryCopy = entry
                deleteAction = {
                    if BackupFile.deleteSave(saveName: saveName) {
                        showDeleteAlert = true
                        if let index = localSaves.firstIndex(of: entryCopy) {
                            localSaves.remove(at: index)
                        }
                    }
                }
            } else {
                let saveName = gameType != .ps1 ? replaceExtension() : memoryCard!
                let entryCopy = entry
                deleteAction = {
                    loading = true
                    Task {
                        let success =
                            await cloudService?.deleteSave(saveName: saveName, gameType: gameType)
                            ?? false

                        loading = false
                        if success {
                            if let index = cloudSaves.firstIndex(of: entryCopy) {
                                cloudSaves.remove(at: index)
                            }

                            showDeleteAlert = true
                        }
                    }
                }
            }
        }

        entry = nil
    }

    private func getExtension() -> String {
        return entry != nil
            ? String(entry!.game?.gameName[entry!.game!.gameName.lastIndex(of: ".")!...] ?? "") : ""
    }

    private func replaceExtension() -> String {
        return entry != nil
            ? entry!.game?.gameName.replacing(getExtension(), with: ".sav") ?? "" : ""
    }

    private func downloadCloudSave() {
        // download save for offline use
        let saveName = gameType != .ps1 ? replaceExtension() : memoryCard!

        loading = true
        Task {
            if let save = await cloudService?.getFile(fileName: saveName, gameType: gameType),
                let entry = entry
            {
                BackupFile.saveCloudFile(saveName: saveName, saveFile: save)
                let saveEntry = SaveEntry(game: entry.game)
                if !localSaves.contains(saveEntry) {
                    localSaves.append(saveEntry)
                }
                showDownloadAlert = true
            } else {
                showErrorAlert = true
            }
            entry = nil
            loading = false
        }
    }

    private func uploadSave() {
        // upload local entry to cloud
        loading = true
        Task {
            if let entry = entry {
                let saveName = gameType != .ps1 ? replaceExtension() : memoryCard!
                if let saveData = BackupFile.getSave(saveName: saveName) {
                    await self.cloudService?.uploadFile(
                        fileName: saveName, data: saveData, gameType: gameType)
                    loading = false
                    if cloudSaves.firstIndex(of: entry) == nil {
                        cloudSaves.insert(SaveEntry(game: entry.game), at: 0)
                    }

                    showUploadAlert = true
                }
            }
            entry = nil
        }
    }

    private func modifyCloudSave(_ result: Result<URL, any Error>) {
        do {
            let url = try result.get()

            if url.startAccessingSecurityScopedResource() {
                defer {
                    url.stopAccessingSecurityScopedResource()
                }

                let data = try Data(contentsOf: url)
                loading = true
                Task {
                    let fileName = gameType != .ps1 ? replaceExtension() : memoryCard!
                    await cloudService?.uploadFile(
                        fileName: fileName,
                        data: data,
                        gameType: gameType
                    )
                    showUploadAlert = true

                    loading = false
                    entry = nil
                }
            }
        } catch {
            print(error)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                if let game = entry?.game {
                    Text("Modify save for \(game.gameName)")
                        .foregroundColor(themeColor)
                } else {
                    Text("Modify PS1 \(memoryCardName)")
                }
                if isCloudSave {
                    Button {
                        isPresented = true
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                                .foregroundColor(.green)
                            Text("Modify save")
                        }
                    }
                    .padding(.top, 20)
                    Button {
                        downloadCloudSave()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.down")
                                .foregroundColor(.yellow)
                            Text("Download save")
                        }
                    }
                } else {
                    Button {
                        uploadSave()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.up")
                                .foregroundColor(.green)
                            Text("Upload save")
                        }
                    }
                }
                Button {
                    deleteSave()
                } label: {
                    HStack {
                        Image(systemName: "minus.circle")
                            .foregroundColor(.red)
                        Text("Delete save")
                    }
                }
            }
            .foregroundColor(.white)
            .padding()
        }

        .background(Colors.backgroundColor)
        .font(.custom("Departure Mono", size: 20))
        .border(.gray)
        .opacity(0.80)
        .frame(width: 225, height: 225)
        .fileImporter(isPresented: $isPresented, allowedContentTypes: [savType!]) { result in
            modifyCloudSave(result)
        }
    }
}
