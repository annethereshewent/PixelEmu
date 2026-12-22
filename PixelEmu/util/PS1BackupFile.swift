//
//  PS1BackupFile.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 12/17/26.
//

import Foundation

let MEMORY_CARD_SIZE: Int = 0x20000

class PS1BackupFile {
    private let memoryCard: String
    private var saveUrl: URL?

    init(_ memoryCard: String) {
        self.memoryCard = memoryCard
    }

    func createBackupFile() -> UnsafeBufferPointer<UInt8>? {
        if var location = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) {
            location.appendPathComponent("saves")

            if !FileManager.default.fileExists(atPath: location.path) {
                try? FileManager.default.createDirectory(
                    at: location, withIntermediateDirectories: true)
            }

            // finally, see if the file exists in the directory and load that, otherwise create it
            location.appendPathComponent(memoryCard)

            saveUrl = location

            if FileManager.default.fileExists(atPath: location.path) {
                if let data = try? Data(contentsOf: location) {
                    return BackupFile.getPointer(data)
                }
            } else {
                let buffer: [UInt8] = Array(repeating: 0xff, count: MEMORY_CARD_SIZE)
                let data = Data(buffer)

                let ptr = buffer.withUnsafeBufferPointer { ptr in
                    ptr
                }

                do {
                    try data.write(to: location)
                } catch {
                    print(error)
                }

                return ptr
            }
        }

        return nil
    }

    func saveGame(_ data: Data) {
        if let url = saveUrl {

            do {
                try data.write(to: url)
            } catch {
                print(error)
            }
        }
    }
}
