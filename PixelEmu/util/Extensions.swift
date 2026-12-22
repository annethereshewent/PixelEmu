//
//  Extensions.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/19/26.
//

func getExtension(gameName: String) -> String {
    return String(gameName[gameName.lastIndex(of: ".")!...])
}

func replaceExtension(gameName: String, replacement: String = "") -> String {
    return gameName.replacing(getExtension(gameName: gameName), with: replacement)
}
