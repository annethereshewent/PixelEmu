//
//  AudioManager.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 9/26/24.
//

import AVFoundation
import Foundation

let FRAME_LENGTH = 8192
let NUM_SAMPLES = FRAME_LENGTH * 2

class AudioManager {
    // AVAudioSession is shared across games. Keep session and playback changes in order.
    private static let audioQueue = DispatchQueue(label: "PixelEmu.audio", qos: .userInitiated)

    private let audioEngine = AVAudioEngine()
    private let audioNode = AVAudioPlayerNode()
    private let audioFormat = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)
    private var mic: AVAudioInputNode?

    private let nslock = NSLock()

    private var buffer: [Float] = []

    private var sampleIndex = 0

    private var micBuffer: [Float] = []
    private var samples: [Float] = [Float](repeating: 0.0, count: 4800)

    private var isPlayerPaused = false

    var playerPaused: Bool {
        nslock.withLock { isPlayerPaused }
    }

    var bufferPtr: UnsafeBufferPointer<Float>? = nil

    func startAudio(withMicrophone: Bool) {
        Self.audioQueue.async {
            self.startAudioOnQueue(withMicrophone: withMicrophone)
        }
    }

    private func startAudioOnQueue(withMicrophone: Bool) {
        guard !audioNode.isPlaying else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setPreferredIOBufferDuration(0.005)
            try session.setCategory(.playAndRecord, options: [.allowAirPlay, .mixWithOthers])
            try session.setActive(true)
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try session.overrideOutputAudioPort(.speaker)

            if audioNode.engine == nil {
                audioEngine.attach(audioNode)
                audioEngine.connect(audioNode, to: audioEngine.outputNode, format: audioFormat)
            }

            if withMicrophone && mic == nil {
                installMicrophoneTap()
            }

            try audioEngine.start()
            if !playerPaused {
                audioNode.play()
            }
        } catch {
            print(error)
        }
    }

    private func installMicrophoneTap() {
        let mic = audioEngine.inputNode
        let micFormat = mic.inputFormat(forBus: 0)

        guard
            let outputFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: 44100.0, channels: 1,
                interleaved: false),
            let converter = AVAudioConverter(from: micFormat, to: outputFormat)
        else { return }

        mic.installTap(onBus: 0, bufferSize: 2048, format: micFormat) { [weak self] buffer, _ in
            guard let self else { return }
            if let outputBuffer = AVAudioPCMBuffer(
                pcmFormat: converter.outputFormat, frameCapacity: buffer.frameCapacity)
            {
                var error: NSError?

                _ = converter.convert(to: outputBuffer, error: &error) { _, inputStatus in
                    inputStatus.pointee = .haveData
                    return buffer
                }
                let samples = Array(
                    UnsafeBufferPointer(
                        start: outputBuffer.floatChannelData![0],
                        count: Int(outputBuffer.frameLength)))

                self.nslock.withLock {
                    self.micBuffer.append(contentsOf: samples)
                }
            }
        }
        self.mic = mic
    }

    func stopMicrophone() {
        Self.audioQueue.async {
            guard let mic = self.mic else { return }

            mic.removeTap(onBus: 0)
            self.audioEngine.stop()
            self.audioEngine.disconnectNodeOutput(mic)
            self.mic = nil

            do {
                try AVAudioSession.sharedInstance().setActive(false)
            } catch {
                print("Failed to update AVAudioSession: \(error)")
            }
        }
    }

    func getBufferPtr() -> UnsafeBufferPointer<Float>? {
        nslock.lock()
        if sampleIndex + micBuffer.count > samples.count {
            sampleIndex = 0
        }

        while micBuffer.count > 0 && sampleIndex < samples.count {
            samples[sampleIndex] = micBuffer.removeFirst()
            sampleIndex += 1
        }
        nslock.unlock()

        var bufferPtr: UnsafeBufferPointer<Float>!

        samples.withUnsafeBufferPointer { ptr in
            bufferPtr = ptr
        }

        return bufferPtr
    }

    func updateBuffer(samples: [Float]) {
        if audioNode.isPlaying {
            nslock.lock()

            buffer.append(contentsOf: samples)

            // note: this is incredibly hacky and not the
            // "correct" way to do this, but i couldn't
            // find any other way to minimize the number
            // of pops from the gameboy emulator otherwise.
            // TODO: find a way to get it to work correctly
            if buffer.count >= NUM_SAMPLES {
                DispatchQueue.global().async {
                    if let outputBuffer = self.playAudio() {
                        self.audioNode.scheduleBuffer(outputBuffer) {
                            [weak self, weak node = self.audioNode] in /* do nothing */
                        }
                    }
                }
            }
            nslock.unlock()
        }
    }

    func toggleAudio() {
        Self.audioQueue.async {
            guard self.audioEngine.isRunning else { return }

            let wasPlaying = self.audioNode.isPlaying
            self.nslock.withLock { self.isPlayerPaused = wasPlaying }
            if wasPlaying {
                self.audioNode.pause()
            } else {
                self.audioNode.play()
            }
        }
    }

    func muteAudio() {
        Self.audioQueue.async {
            if self.audioNode.isPlaying && !self.playerPaused {
                self.audioNode.pause()
            }
        }
    }

    func resumeAudio() {
        Self.audioQueue.async {
            if self.audioEngine.isRunning && !self.audioNode.isPlaying && !self.playerPaused {
                self.audioNode.play()
            }
        }
    }

    private func playAudio() -> AVAudioPCMBuffer? {
        if let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: self.audioFormat!, frameCapacity: AVAudioFrameCount(NUM_SAMPLES))
        {
            // we just need one inputBuffer
            if let floatBuffer = outputBuffer.floatChannelData {
                var isEven = true

                var leftIndex = 0
                var rightIndex = 0

                nslock.lock()
                let sampleCount = min(buffer.count, NUM_SAMPLES)
                for _ in 0..<sampleCount {
                    let sample = buffer.removeFirst()
                    if isEven {
                        floatBuffer[0][leftIndex] = sample
                        leftIndex += 1
                    } else {
                        floatBuffer[1][rightIndex] = sample
                        rightIndex += 1
                    }
                    isEven = !isEven
                }
                nslock.unlock()

                let frameLength = AVAudioFrameCount(FRAME_LENGTH)
                outputBuffer.frameLength = frameLength
            }

            return outputBuffer
        }

        return nil
    }
}
