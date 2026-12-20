//
//  ImportGamesView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 10/17/24.
//

import DSEmulatorMobile
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

struct ImportGamesView: View {
    @State private var showRomDialog = false
    @State private var showErrorMessage = false
    @State private var gameNamesSet: Set<String> = []

    private let artworkService = ArtworkService()
    @Query private var games: [Game]
    @Query private var gbaGames: [GBAGame]

    @Environment(\.modelContext) private var context

    let ndsType = UTType(filenameExtension: "nds", conformingTo: .data)
    let gbaType = UTType(filenameExtension: "gba", conformingTo: .data)
    let gbType = UTType(filenameExtension: "gb", conformingTo: .data)
    let gbcType = UTType(filenameExtension: "gbc", conformingTo: .data)
    let zipType = UTType(filenameExtension: "zip", conformingTo: .data)
    let binType = UTType(filenameExtension: "bin", conformingTo: .data)
    let cueType = UTType(filenameExtension: "cue", conformingTo: .data)

    @Binding var romData: Data?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var path: NavigationPath
    @Binding var gameUrl: URL?
    @Binding var workItem: DispatchWorkItem?
    @Binding var isRunning: Bool
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var gameName: String
    @Binding var currentView: CurrentView
    @Binding var themeColor: Color
    @Binding var loading: Bool

    @Binding var currentLibrary: String

    private func storePs1Game(
        emu: (any EmulatorWrapper)?,
        url: URL,
        gameName: String,
        binUrls: [URL]? = nil
    ) async {
        if var game = PS1Game.storeGame(
            gameName: gameName,
            // TODO: is this even needed
            data: Data(),
            url: url,
            isZip: false,
            binUrls: binUrls
        ) {
            if !gameNamesSet.contains(game.gameName) {
                if let artwork = await artworkService.fetchArtwork(
                    for: game.gameName, systemId: PS1_ID)
                {
                    game.albumArt = artwork
                }
                context.insert(game as! PS1Game)
                gameNamesSet.insert(game.gameName)
            }
        }
    }

    private func storeGBAGame(
        data: Data,
        emu: (any EmulatorWrapper)?,
        url: URL,
        romData: Data,
        gameName: String,
        _ isZip: Bool
    ) async {
        if var game = GBAGame.storeGame(
            gameName: gameName,
            data: data,
            url: url,
            isZip: isZip
        ) {
            if !gameNamesSet.contains(game.gameName) {
                if let artwork = await artworkService.fetchArtwork(
                    for: game.gameName, systemId: GBA_ID)
                {
                    game.albumArt = artwork
                }
                context.insert(game as! GBAGame)
                gameNamesSet.insert(game.gameName)
            }
        }
    }

    private func storeGBCGame(
        data: Data,
        emu: (any EmulatorWrapper)?,
        url: URL,
        romData: Data,
        gameName: String,
        _ isZip: Bool
    ) async {
        if var game = GBCGame.storeGame(
            gameName: gameName,
            data: data,
            url: url,
            isZip: isZip
        ) {
            if !gameNamesSet.contains(game.gameName) {
                var id = 0
                if game.gameName.lowercased().contains(/\.gbc$/) {
                    id = GBC_ID
                } else {
                    id = GB_ID
                }
                if let artwork = await artworkService.fetchArtwork(for: game.gameName, systemId: id)
                {
                    game.albumArt = artwork
                }

                context.insert(game as! GBCGame)
                gameNamesSet.insert(game.gameName)
            }
        }
    }

    private func storeDSGame(
        data: Data,
        emu: (any EmulatorWrapper)?,
        url: URL,
        romData: Data,
        gameName: String,
        _ isZip: Bool
    ) async {
        if var game = Game.storeGame(
            gameName: gameName,
            data: romData,
            url: url,
            isZip: isZip
        ) {
            // check if album artwork exists before inserting game into DB
            if !gameNamesSet.contains(gameName) {
                if let artwork = await artworkService.fetchArtwork(for: gameName, systemId: DS_ID) {
                    game.albumArt = artwork
                } else {
                    var emu = emu
                    var romPtr: UnsafeBufferPointer<UInt8>!

                    let dataArr = Array(data)

                    dataArr.withUnsafeBufferPointer { ptr in
                        romPtr = ptr
                    }

                    if emu == nil {
                        if let bios7Data = bios7Data, let bios9Data = bios9Data {
                            var bios7Bytes: UnsafeBufferPointer<UInt8>!
                            var bios9Bytes: UnsafeBufferPointer<UInt8>!
                            var firmwareBytes: UnsafeBufferPointer<UInt8>!

                            Array(bios7Data).withUnsafeBufferPointer { ptr in
                                bios7Bytes = ptr
                            }
                            Array(bios9Data).withUnsafeBufferPointer { ptr in
                                bios9Bytes = ptr
                            }

                            Array([]).withUnsafeBufferPointer { ptr in
                                firmwareBytes = ptr
                            }

                            emu = DSEmulatorWrapper(
                                emu: MobileEmulator(bios7Bytes, bios9Bytes, firmwareBytes, romPtr))
                        }
                    } else {
                        try! emu?.reloadRom(romPtr)
                    }

                    try! emu?.loadIcon()

                    if let iconPtr = try! emu?.getGameIconPointer() {

                        let buffer = UnsafeBufferPointer(
                            start: iconPtr, count: ICON_WIDTH * ICON_HEIGHT * 4)

                        game.gameIcon = Data(buffer)
                    }

                }

                context.insert(game as! Game)
            }
        }

    }

    func unzipGame(url: URL, appSupportUrl: URL) -> (URL?, Data?) {
        let fileManager = FileManager()

        do {
            var destinationUrl = appSupportUrl

            var actualUrl = appSupportUrl

            destinationUrl.appendPathComponent("temp")

            if fileManager.fileExists(atPath: destinationUrl.path) {
                try fileManager.removeItem(at: destinationUrl)
            }
            try fileManager.createDirectory(at: destinationUrl, withIntermediateDirectories: true)

            try fileManager.unzipItem(at: url, to: destinationUrl)

            let contents = try fileManager.contentsOfDirectory(
                at: destinationUrl, includingPropertiesForKeys: nil)

            var tempUrl: URL!
            for content in contents {
                if ["nds", "gba", "gbc", "gb"].contains(content.pathExtension.lowercased()) {
                    tempUrl = content
                    break
                }
            }

            if tempUrl == nil {
                return (nil, nil)
            }

            let data = try Data(contentsOf: tempUrl)

            let fileName = tempUrl.lastPathComponent

            actualUrl.appendPathComponent("unzipped-roms")

            if !fileManager.fileExists(atPath: actualUrl.path()) {
                try fileManager.createDirectory(
                    at: actualUrl, withIntermediateDirectories: true, attributes: nil)
            }

            // overwrite the file if it exists
            actualUrl.appendPathComponent(fileName)

            if fileManager.fileExists(atPath: actualUrl.path) {
                try fileManager.removeItem(at: actualUrl)
            }

            // move file and remove temp directory
            try fileManager.moveItem(at: tempUrl, to: actualUrl)

            return (actualUrl, data)
        } catch {
            print("couldn't open application support directory")

            return (nil, nil)
        }
    }

    var body: some View {
        ZStack {
            VStack {
                Text("Import games")
                HStack {
                    Image("Import Cartridge")
                        .foregroundColor(themeColor)
                    Text(".nds, .gba, .gbc, .gb,  .bin, .cue")
                        .frame(width: 200, height: 60)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.custom("Departure Mono", size: 20))
                }
                Spacer()
                HStack {
                    Button {
                        showRomDialog = true
                    } label: {
                        Image("Browse")
                            .foregroundColor(themeColor)
                        Text("Browse files")
                            .foregroundColor(themeColor)
                            .font(.custom("Departure Mono", size: 20))
                    }
                }
                Spacer()
                Spacer()

            }
            .font(.custom("Departure Mono", size: 24))
            .foregroundColor(Colors.primaryColor)
            .fileImporter(
                isPresented: $showRomDialog,
                allowedContentTypes: [
                    ndsType!, gbaType!, gbType!, gbcType!, binType!, cueType!, zipType!,
                ],
                allowsMultipleSelection: true
            ) { result in
                var emu: (any EmulatorWrapper)?
                var urls: [URL] = []
                do {
                    urls = try result.get()
                } catch {
                    print(error)
                }
                loading = true
                var actualUrl: URL!
                var firstUrl: URL!
                var appSupportUrl: URL!

                do {
                    appSupportUrl = try FileManager.default.url(
                        for: .applicationSupportDirectory,
                        in: .userDomainMask,
                        appropriateFor: nil,
                        create: true
                    )
                } catch {
                    print(error)
                }

                if let index = urls.map({ $0.pathExtension.lowercased() }).firstIndex(of: "cue") {
                    let cueUrl = urls.remove(at: index)

                    let gameName = String(
                        cueUrl
                            .relativeString
                            .split(separator: "/")
                            .last
                            .unsafelyUnwrapped
                    )
                    .removingPercentEncoding
                    .unsafelyUnwrapped

                    Task {
                        await storePs1Game(
                            emu: emu,
                            url: cueUrl,
                            gameName: gameName,
                            binUrls: urls
                        )

                        // once done processing all games, return back to library view
                        currentView = .library
                        loading = false

                        currentLibrary = "ps1"

                        let defaults = UserDefaults.standard

                        defaults.set(currentLibrary, forKey: "currentLibrary")

                        emu = nil
                    }
                } else {
                    Task {
                        await withTaskGroup(of: Void.self) { group in
                            for url in urls {
                                group.addTask {
                                    do {
                                        if url.startAccessingSecurityScopedResource() {
                                            defer {
                                                url.stopAccessingSecurityScopedResource()
                                            }

                                            var data: Data!

                                            var isZip = false

                                            if url.pathExtension == "zip" {
                                                isZip = true
                                                (actualUrl, data) = await unzipGame(
                                                    url: url, appSupportUrl: appSupportUrl)
                                            } else if !["bin", "cue"].contains(
                                                url.pathExtension.lowercased())
                                            {
                                                data = try Data(contentsOf: url)
                                                actualUrl = url
                                            } else {
                                                actualUrl = url
                                            }

                                            if actualUrl == nil {
                                                return
                                            }

                                            if firstUrl == nil {
                                                firstUrl = actualUrl
                                            }

                                            let gameName = String(
                                                actualUrl
                                                    .relativeString
                                                    .split(separator: "/")
                                                    .last
                                                    .unsafelyUnwrapped
                                            )
                                            .removingPercentEncoding
                                            .unsafelyUnwrapped

                                            switch actualUrl.pathExtension.lowercased() {
                                            case "nds":
                                                await storeDSGame(
                                                    data: data,
                                                    emu: emu,
                                                    url: actualUrl,
                                                    romData: data!,
                                                    gameName: gameName,
                                                    isZip
                                                )
                                            case "gba":
                                                await storeGBAGame(
                                                    data: data,
                                                    emu: emu,
                                                    url: actualUrl,
                                                    romData: data!,
                                                    gameName: gameName,
                                                    isZip
                                                )
                                            case "gbc":
                                                await storeGBCGame(
                                                    data: data,
                                                    emu: emu,
                                                    url: actualUrl,
                                                    romData: data!,
                                                    gameName: gameName,
                                                    isZip
                                                )
                                            case "gb":
                                                await storeGBCGame(
                                                    data: data,
                                                    emu: emu,
                                                    url: actualUrl,
                                                    romData: data!,
                                                    gameName: gameName,
                                                    isZip
                                                )
                                            case "bin":
                                                await storePs1Game(
                                                    emu: emu,
                                                    url: actualUrl,
                                                    gameName: gameName,
                                                )
                                            default: break
                                            }

                                        }
                                    } catch {
                                        print(error)
                                    }
                                }
                            }
                        }

                        // once done processing all games, return back to library view
                        currentView = .library
                        loading = false

                        var current = firstUrl.pathExtension.lowercased()

                        if current == "gb" {
                            current = "gbc"
                        } else if ["bin", "cue"].contains(current) {
                            current = "ps1"
                        }
                        currentLibrary = current

                        let defaults = UserDefaults.standard

                        defaults.set(currentLibrary, forKey: "currentLibrary")

                        emu = nil
                    }
                }

            }
            .onAppear {
                for game in games {
                    gameNamesSet.insert(game.gameName)
                }

                for game in gbaGames {
                    gameNamesSet.insert(game.gameName)
                }
            }
            if showErrorMessage {
                AlertModal(
                    alertTitle: "Oops!",
                    text: "There was an error importing the game(s).",
                    showAlert: $showErrorMessage,
                    themeColor: $themeColor
                )
            }
        }
    }
}
