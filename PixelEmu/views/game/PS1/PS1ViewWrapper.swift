//
//  PS1ViewWrapper.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/12/26.
//

import SwiftUI

struct PS1ViewWrapper: View {
    let ps1View: PS1UIView
    
    var body: some View {
        ZStack {
            Image("Rectangle")
                .resizable()
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: 352)
            PS1View(view: ps1View)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: 320)
        }

    }
}
