//
//  PS1View.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/8/26.
//

import SwiftUI
import Foundation
import MetalKit

struct PS1View: UIViewRepresentable {
    let view: PS1UIView

    func makeUIView(context: Context) -> PS1UIView {
        view
    }

    func updateUIView(_ uiView: PS1UIView, context: Context) {
        // NOP
    }
}

class PS1UIView: UIView {
    override class var layerClass: AnyClass {
        CAMetalLayer.self
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        metalLayer.drawableSize = CGSize(
            width: bounds.width * contentScaleFactor,
            height: bounds.height * contentScaleFactor
        )
    }

    var metalLayer: CAMetalLayer {
        layer as! CAMetalLayer
    }
}



