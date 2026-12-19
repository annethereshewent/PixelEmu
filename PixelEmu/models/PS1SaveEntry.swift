//
//  PS1SaveEntry.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/17/26.
//

import Foundation

class PS1SaveEntry: SaveEntry {
    static func == (lhs: PS1SaveEntry, rhs: PS1SaveEntry) -> Bool {
        lhs.memoryCard == rhs.memoryCard
    }

    let memoryCard: String

    init(memoryCard: String) {
        self.memoryCard = memoryCard
        super.init(game: nil)
    }
}
