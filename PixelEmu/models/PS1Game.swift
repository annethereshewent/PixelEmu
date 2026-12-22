//
//  PS1Game.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/9/26.
//

import Foundation
import SwiftData

@Model
class PS1Game: Playable {
    @Attribute(.unique)
    var gameName: String
    var bookmark: Data
    var binBookmarks: [Data]?
    var albumArt: Data? = nil
    var lastPlayed: Date

    @Transient
    var gameIcon: Data? = nil

    @Transient
    var type: GameType = .ps1

    @Transient
    var gbaSaveStates: [GBASaveState]? = nil

    @Transient
    var saveStates: [SaveState]? = nil
    @Transient
    var gbcSaveStates: [GBCSaveState]? = nil
    @Relationship(deleteRule: .cascade, inverse: \PS1SaveState.ps1Game)
    var ps1SaveStates: [PS1SaveState]?

    init(gameName: String, bookmark: Data, lastPlayed: Date, ps1SaveStates: [PS1SaveState]) {
        self.gameName = gameName
        self.bookmark = bookmark
        self.lastPlayed = lastPlayed
        self.ps1SaveStates = ps1SaveStates
    }

    static func storeGame(
        gameName: String, data: Data, url: URL, isZip: Bool, binUrls: [URL]? = nil
    ) -> (any Playable)? {
        if url.startAccessingSecurityScopedResource() {

            if let bookmark = try? url.bookmarkData(options: []) {
                var ps1Game =
                    PS1Game(
                        gameName: gameName, bookmark: bookmark, lastPlayed: Date.now,
                        ps1SaveStates: []
                    ) as any Playable

                if let binUrls = binUrls {
                    var binBookmarks: [Data] = []

                    for binUrl in binUrls {
                        if binUrl.startAccessingSecurityScopedResource() {
                            if let bookmark = try? binUrl.bookmarkData(options: []) {
                                binBookmarks.append(bookmark)
                            }
                        }
                    }
                    ps1Game.binBookmarks = binBookmarks
                }

                return ps1Game
            }
        }

        return nil
    }
}
