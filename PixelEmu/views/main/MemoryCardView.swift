//
//  MemoryCardView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/18/26.
//

import SwiftUI

struct MemoryCardView: View {
    let memoryCard: String
    let themeColor: Color
    let closure: () -> Void

    private var memoryCardName: String {
        switch memoryCard {
        case "memory_card1.mcd": return "Memory card 1"
        case "memory_card2.mcd": return "Memory card 2"
        case "memory_card3.mcd": return "Memory card 3"
        case "memory_card4.mcd": return "Memory card 4"
        case "memory_card5.mcd": return "Memory card 5"
        default: return "Unknown"
        }
    }

    var body: some View {
        VStack {
            ZStack {
                Image("Cartridge")
                    .resizable()
                    .frame(width: 80, height: 80)
                    .background(themeColor)
                Text("PS1")
            }
            Text(memoryCardName)
                .frame(width: 80, height: 80)
                .fixedSize(horizontal: false, vertical: true)
                .font(.custom("Departure Mono", size: 10))
                .foregroundColor(Colors.primaryColor)
        }
    }
}
