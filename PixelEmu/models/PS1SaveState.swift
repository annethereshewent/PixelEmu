//
//  PS1SaveState.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/20/26.
//

import Foundation
import SwiftData

@Model
class PS1SaveState: Snapshottable {
    var saveName: String

    var screenshot: Data

    var bookmark: Data

    @Transient
    var game: Game? = nil
    @Transient
    var gbaGame: GBAGame? = nil
    @Transient
    var gbcGame: GBCGame? = nil

    var ps1Game: PS1Game?

    var timestamp: Int

    var width: Int?
    var height: Int?

    init(
        saveName: String, screenshot: [UInt8], bookmark: Data, ps1Game: PS1Game? = nil,
        timestamp: Int, width: Int, height: Int
    ) {
        self.saveName = saveName
        self.screenshot = Data(screenshot)
        self.bookmark = bookmark
        self.ps1Game = ps1Game
        self.timestamp = timestamp
        self.width = width
        self.height = height
    }

    func compare(_ rhs: PS1SaveState) -> Bool {
        return self.timestamp < rhs.timestamp
    }
}
