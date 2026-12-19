//
//  CloudService.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 9/22/24.
//

import Foundation
import GoogleSignIn

class CloudService {
    private var user: GIDGoogleUser
    private var dsFolderId: String? = nil
    private var gbaFolderId: String? = nil
    private var gbcFolderId: String? = nil
    private var ps1FolderId: String? = nil
    private let jsonDecoder = JSONDecoder()

    private let googleBase = "https://www.googleapis.com"
    private let drivesUrl = "https://www.googleapis.com/drive/v3/files"

    init(user: GIDGoogleUser) {
        self.user = user

        let defaults = UserDefaults.standard

        if let dsFolderId = defaults.string(forKey: "dsFolderId") {
            self.dsFolderId = dsFolderId
        }

        if let gbaFolderId = defaults.string(forKey: "gbaFolderId") {
            self.gbaFolderId = gbaFolderId
        }
        if let gbcFolderId = defaults.string(forKey: "gbcFolderId") {
            self.gbcFolderId = gbcFolderId
        }
        if let ps1FolderId = defaults.string(forKey: "ps1FolderId") {
            self.ps1FolderId = ps1FolderId
        }
    }

    private func cloudRequest(request: URLRequest, headers: [String: String]? = nil) async -> Data?
    {
        do {
            let user = try await self.user.refreshTokensIfNeeded()

            self.user = user
        } catch {
            print(error)
        }

        var request = request

        request.setValue(
            "Bearer \(self.user.accessToken.tokenString)", forHTTPHeaderField: "Authorization")

        if let headers = headers {
            for header in headers {
                request.setValue(header.value, forHTTPHeaderField: header.key)
            }
        }

        do {
            let (data, _) = try await URLSession.shared.data(for: request)

            return data
        } catch {
            print(error)
        }

        return nil
    }

    private func checkForGbcFolder() async -> String? {
        if let folderId = self.gbcFolderId {
            return folderId
        }
        return await checkForFolder(folderName: "gbc-saves")
    }

    private func checkForPs1Folder() async -> String? {
        if let folderId = self.ps1FolderId {
            return folderId
        }
        return await checkForFolder(folderName: "rsx-cards")
    }

    private func checkForGbaFolder() async -> String? {
        if let folderId = self.gbaFolderId {
            return folderId
        }
        return await checkForFolder(folderName: "gba-saves")
    }

    private func checkForDsFolder() async -> String? {
        if let folderId = self.dsFolderId {
            return folderId
        }
        return await checkForFolder(folderName: "ds-saves")
    }

    private func checkForFolder(folderName: String) async -> String? {
        let params = [
            URLQueryItem(
                name: "q",
                value:
                    "mimeType = \"application/vnd.google-apps.folder\" and name=\"\(folderName)\"")
        ]

        let url = buildUrl(params: params)

        let request = URLRequest(url: url)

        if let data = await self.cloudRequest(request: request) {
            do {
                let driveResponse = try jsonDecoder.decode(DriveResponse.self, from: data)
                if driveResponse.files.count > 0 {
                    let defaults = UserDefaults.standard

                    switch folderName {
                    case "ds-saves":
                        self.dsFolderId = driveResponse.files[0].id
                        defaults.set(self.dsFolderId, forKey: "dsFolderId")
                    case "gba-saves":
                        self.gbaFolderId = driveResponse.files[0].id
                        defaults.set(self.gbaFolderId, forKey: "gbaFolderId")
                    case "gbc-saves":
                        self.gbcFolderId = driveResponse.files[0].id
                        defaults.set(self.gbcFolderId, forKey: "gbcFolderId")
                    case "rsx-cards":
                        self.ps1FolderId = driveResponse.files[0].id
                        defaults.set(self.ps1FolderId, forKey: "ps1FolderId")
                    default: print("Warning: unknown folder received: \(folderName)")
                    }

                    return driveResponse.files[0].id
                }
            } catch {
                print(error)
            }
        }

        // create the folder
        let folderParams = [
            URLQueryItem(name: "uploadType", value: "media"),
            URLQueryItem(name: "fields", value: "id,name"),
        ]
        do {
            let url = buildUrl(params: folderParams)

            var request = URLRequest(url: url)

            let headers = ["Content-Type": "application/json"]

            request.httpMethod = "POST"

            request.httpBody = try JSONEncoder().encode(
                FileJSON(
                    name: folderName,
                    mimeType: "application/vnd.google-apps.folder"
                ))

            if let data = await self.cloudRequest(request: request, headers: headers) {
                do {
                    let fileResponse = try jsonDecoder.decode(File.self, from: data)

                    if fileResponse.name == folderName {
                        let defaults = UserDefaults.standard
                        if folderName == "ds-saves" {
                            self.dsFolderId = fileResponse.id
                            defaults.set(self.dsFolderId, forKey: "dsFolderId")
                        } else if folderName == "gba-saves" {
                            self.gbaFolderId = fileResponse.id
                            defaults.set(self.gbaFolderId, forKey: "gbaFolderId")
                        }

                        return fileResponse.id
                    }
                } catch {
                    print(error)
                }
            }

        } catch {
            print(error)
        }

        return nil
    }

    func getSavesData(gameType: GameType) async -> DriveResponse? {
        if let folderId =
            switch gameType {
            case .gba: await self.checkForGbaFolder()
            case .nds: await self.checkForDsFolder()
            case .gbc: await self.checkForGbcFolder()
            case .ps1: await self.checkForPs1Folder()
            }
        {
            let params = [URLQueryItem(name: "q", value: "parents in \"" + folderId + "\"")]

            let url = buildUrl(params: params)

            let request = URLRequest(url: url)

            if let data = await self.cloudRequest(request: request) {
                do {
                    return try jsonDecoder.decode(DriveResponse.self, from: data)
                } catch {
                    print(error)
                }
            }
        }

        return nil
    }

    func getSaves(games: [any Playable]?, gameType: GameType) async -> [SaveEntry] {
        if let driveResponse = await getSavesData(gameType: gameType) {
            if gameType != .ps1 {
                var gameDictionary = [String: any Playable]()

                if let games = games {
                    if games.count == 0 {
                        return []
                    }

                    for game in games {
                        // normalize game names so it's easier to match them with the dictionaries. that way
                        // we only need to match on gb and gba, and not GBA and gbc as well.
                        let gameName =
                            switch gameType {
                            case .gba: game.gameName.replacing(".GBA", with: ".gba")
                            case .gbc: game.gameName.replacing(".gbc", with: ".gb")
                            case .nds, .ps1: game.gameName  // ps1 should never happen here, so it doesn't matter that it's here lmao
                            }

                        gameDictionary[gameName] = game
                    }
                }

                var saveEntries = [SaveEntry]()

                let fileExtension =
                    switch gameType {
                    case .nds: ".nds"
                    case .gba: ".gba"
                    case .gbc: ".gb"
                    case .ps1: ".bin"
                    }

                for file in driveResponse.files {
                    let gameName = file.name.replacing(".sav", with: fileExtension)
                    if let game = gameDictionary[gameName] {
                        saveEntries.append(SaveEntry(game: game))
                    }
                }

                return saveEntries
            } else {
                var saveEntries = [PS1SaveEntry]()
                for file in driveResponse.files {
                    saveEntries.append(PS1SaveEntry(memoryCard: file.name))
                }

                return saveEntries
            }
        }
        return []
    }
    private func getSaveInfo(_ saveName: String, _ folderId: String) async -> DriveResponse? {
        let params = [
            URLQueryItem(name: "q", value: "name = \"\(saveName)\" and parents in \"\(folderId)\""),
            URLQueryItem(name: "fields", value: "files/id,files/parents,files/name"),
        ]

        let url = buildUrl(params: params)

        let request = URLRequest(url: url)

        if let data = await self.cloudRequest(request: request) {
            do {
                let driveResponse = try jsonDecoder.decode(DriveResponse.self, from: data)
                return driveResponse
            } catch {
                print(error)
            }
        }

        return nil
    }

    func getFile(fileName: String, gameType: GameType) async -> Data? {
        if let folderId =
            switch gameType {
            case .gba: await self.checkForGbaFolder()
            case .nds: await self.checkForDsFolder()
            case .gbc: await self.checkForGbcFolder()
            case .ps1: await self.checkForPs1Folder()
            }
        {
            if let driveResponse = await self.getSaveInfo(fileName, folderId) {
                if driveResponse.files.count > 0 {
                    let fileId = driveResponse.files[0].id

                    let params = [URLQueryItem(name: "alt", value: "media")]

                    let url = buildUrl(params: params, urlStr: "\(drivesUrl)/\(fileId)")

                    let request = URLRequest(url: url)

                    return await self.cloudRequest(request: request)
                }
            }
        }

        return nil
    }

    func deleteSave(saveName: String, gameType: GameType) async -> Bool {
        if let folderId =
            switch gameType {
            case .gba: await self.checkForGbaFolder()
            case .nds: await self.checkForDsFolder()
            case .gbc: await self.checkForGbcFolder()
            case .ps1: await self.checkForPs1Folder()
            }
        {
            if let driveResponse = await self.getSaveInfo(saveName, folderId) {
                if driveResponse.files.count > 0 {
                    let fileId = driveResponse.files[0].id

                    let url = buildUrl(params: [], urlStr: "\(drivesUrl)/\(fileId)")

                    var request = URLRequest(url: url)

                    request.httpMethod = "DELETE"

                    if await self.cloudRequest(request: request) != nil {
                        return true
                    }
                }
            }
        }

        return false
    }

    func uploadFile(fileName: String, data: Data, gameType: GameType) async {
        if let folderId =
            switch gameType {
            case .gba: await self.checkForGbaFolder()
            case .nds: await self.checkForDsFolder()
            case .gbc: await self.checkForGbcFolder()
            case .ps1: await self.checkForPs1Folder()
            }
        {
            if let driveResponse = await self.getSaveInfo(fileName, folderId) {
                var headers = [String: String]()

                headers["Content-Type"] = "application/octet-stream"
                headers["Content-Length"] = "\(data.count)"

                if driveResponse.files.count > 0 {
                    let fileId = driveResponse.files[0].id
                    let urlStr = "\(googleBase)/upload/drive/v3/files/\(fileId)"

                    let url = buildUrl(
                        params: [URLQueryItem(name: "uploadType", value: "media")], urlStr: urlStr)

                    var request = URLRequest(url: url)

                    request.httpMethod = "PATCH"

                    request.httpBody = data

                    let _ = await self.cloudRequest(request: request)

                    return
                }

                // save doesn't exist, create it
                let params = [
                    URLQueryItem(name: "uploadType", value: "media"),
                    URLQueryItem(name: "fields", value: "id,name,parents"),
                ]
                let urlStr = "\(googleBase)/upload/drive/v3/files"
                let url = buildUrl(params: params, urlStr: urlStr)

                var request = URLRequest(url: url)

                request.httpMethod = "POST"

                request.httpBody = data

                if let data = await self.cloudRequest(request: request, headers: headers) {
                    do {
                        let fileResponse = try jsonDecoder.decode(File.self, from: data)
                        // finally move the file to correct saves folder
                        let params =
                            switch gameType {
                            case .gba:
                                [
                                    URLQueryItem(name: "uploadType", value: "media"),
                                    URLQueryItem(name: "addParents", value: self.gbaFolderId),
                                ]
                            case .nds:
                                [
                                    URLQueryItem(name: "uploadType", value: "media"),
                                    URLQueryItem(name: "addParents", value: self.dsFolderId),
                                ]
                            case .gbc:
                                [
                                    URLQueryItem(name: "uploadType", value: "media"),
                                    URLQueryItem(name: "addParents", value: self.gbcFolderId),
                                ]
                            case .ps1:
                                [
                                    URLQueryItem(name: "uploadType", value: "media"),
                                    URLQueryItem(name: "addParents", value: self.ps1FolderId),
                                ]
                            }

                        let fileId = fileResponse.id
                        let urlStr = "\(drivesUrl)/\(fileId)"

                        let url = buildUrl(params: params, urlStr: urlStr)

                        var request = URLRequest(url: url)

                        request.httpMethod = "PATCH"

                        request.httpBody = try JSONEncoder().encode(
                            FileJSON(name: fileName, mimeType: "application/octet-stream"))

                        let _ = await self.cloudRequest(request: request)
                    } catch {
                        print(error)
                    }

                }
            }
        }
    }

    func buildUrl(params: [URLQueryItem], urlStr: String? = nil) -> URL {

        var urlComponents = URLComponents(string: urlStr ?? drivesUrl)

        urlComponents?.queryItems = params

        return urlComponents!.url!
    }
}
