//
//  PS1ViewWrapper.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/12/26.
//

import SwiftUI

struct PS1ViewWrapper: View {
    @Binding var gameController: GameController?
    let ps1View: PS1UIView

    private var rectangleWidth: CGFloat {
        return screenWidth * 1.1
    }

    private var screenWidth: CGFloat {
        if gameController?.controller?.extendedGamepad == nil {
            return CGFloat(PS1_SCREEN_WIDTH) / 2.0
        }

        return CGFloat(PS1_SCREEN_WIDTH)
    }

    var body: some View {
        ZStack {
            if gameController?.controller?.extendedGamepad == nil {
                Image("Rectangle")
                    .resizable()
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    .frame(maxWidth: rectangleWidth)
            }
            PS1View(view: ps1View)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: screenWidth)
        }

    }
}
