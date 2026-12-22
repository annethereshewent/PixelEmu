//
//  Playable.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 7/16/25.
//
import Foundation

enum GameType {
    case nds
    case gba
    case gbc
    case ps1

    func getConsoleName() -> String {
        switch self {
        case .gba: return "GBA"
        case .nds: return "NDS"
        case .gbc: return "GBC"
        case .ps1: return "PS1"
        }
    }
}

protocol Playable: Identifiable {
    var gameName: String { get set }
    var bookmark: Data { get set }
    var binBookmarks: [Data]? { get set }
    var albumArt: Data? { get set }
    var lastPlayed: Date { get set }
    var gameIcon: Data? { get set }

    var saveStates: [SaveState]? { get set }
    var gbaSaveStates: [GBASaveState]? { get set }
    var gbcSaveStates: [GBCSaveState]? { get set }
    var ps1SaveStates: [PS1SaveState]? { get set }

    var type: GameType { get }

    static func storeGame(gameName: String, data: Data, url: URL, isZip: Bool, binUrls: [URL]?) -> (
        any Playable
    )?
}
