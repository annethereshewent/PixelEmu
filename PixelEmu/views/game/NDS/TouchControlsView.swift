//
//  TouchControlsView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 9/22/24.
//

import DSEmulatorMobile
import SwiftUI

struct TouchControlsView: View {

    @Environment(\.presentationMode) var presentationMode

    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var audioManager: AudioManager?
    @Binding var workItem: DispatchWorkItem?
    @Binding var isRunning: Bool
    @Binding var buttonStarted: [PressedButton: Bool]
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var firmwareData: Data?
    @Binding var romData: Data?
    @Binding var gameName: String
    @Binding var isMenuPresented: Bool
    @Binding var isHoldButtonsPresented: Bool
    @Binding var heldButtons: Set<PressedButton>

    private let feedbackGenerator = UIImpactFeedbackGenerator(style: .light)

    @State private var buttons: [PressedButton: CGRect] = [PressedButton: CGRect]()
    @State private var controlPad: [PressedButton: CGRect] = [PressedButton: CGRect]()
    @State private var buttonsMisc: [PressedButton: CGRect] = [PressedButton: CGRect]()

    @EnvironmentObject var orientationInfo: OrientationInfo

    // for resizing images proportionately
    private let buttonImage = UIImage(named: "Buttons")
    private let controlPadImage = UIImage(named: "Control Pad")
    private let miscButtons = UIImage(named: "Buttons Misc")
    private let redButton = UIImage(named: "Red Button")

    private let allButtons: Set<PressedButton> = [
        PressedButton.ButtonA,
        PressedButton.ButtonB,
        PressedButton.ButtonL,
        PressedButton.ButtonR,
        PressedButton.ButtonX,
        PressedButton.ButtonY,
        PressedButton.Down,
        PressedButton.Left,
        PressedButton.Right,
        PressedButton.Down,
        PressedButton.Select,
        PressedButton.Start,
    ]

    private var buttonScale: CGFloat {
        if orientationInfo.orientation == .landscape {
            return 0.90
        }

        let rect = UIScreen.main.bounds

        if rect.height > 852.0 {
            return 1.3
        } else {
            return 1.05
        }
    }

    private func releaseHapticFeedback() {
        buttonStarted[PressedButton.ButtonA] = false
        buttonStarted[PressedButton.ButtonB] = false
        buttonStarted[PressedButton.ButtonY] = false
        buttonStarted[PressedButton.ButtonX] = false
    }

    private func checkForHapticFeedback(point: CGPoint, entries: [PressedButton: CGRect]) {
        for entry in entries {
            if entry.value.contains(point) && !buttonStarted[entry.key]! {
                feedbackGenerator.impactOccurred()
                buttonStarted[entry.key] = true
                break
            }
        }
    }

    private func initButtonState() {
        self.buttonStarted[PressedButton.Up] = false
        self.buttonStarted[PressedButton.Down] = false
        self.buttonStarted[PressedButton.Left] = false
        self.buttonStarted[PressedButton.Right] = false

        self.buttonStarted[PressedButton.ButtonA] = false
        self.buttonStarted[PressedButton.ButtonB] = false
        self.buttonStarted[PressedButton.ButtonY] = false
        self.buttonStarted[PressedButton.ButtonX] = false

        self.buttonStarted[PressedButton.ButtonL] = false
        self.buttonStarted[PressedButton.ButtonR] = false

        self.buttonStarted[PressedButton.Start] = false
        self.buttonStarted[PressedButton.Select] = false

        self.buttonStarted[PressedButton.Home] = false
    }

    private func handleControlPad(point: CGPoint) {
        self.handleInput(point: point, entries: controlPad)
    }

    private func handleInput(point: CGPoint, entries: [PressedButton: CGRect]) {
        if let emu = emulator {
            for entry in entries {
                if entry.value.contains(point) {
                    if isHoldButtonsPresented {
                        if heldButtons.contains(entry.key) {
                            heldButtons.remove(entry.key)
                        } else {
                            heldButtons.insert(entry.key)
                        }
                    } else {
                        if heldButtons.contains(entry.key) {
                            try! emu.updateInput(entry.key, false)
                            // exactly one frame delay
                            Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: false) { _ in
                                try! emu.updateInput(entry.key, true)
                            }
                        } else {
                            try! emu.updateInput(entry.key, true)
                        }
                    }
                } else if !heldButtons.contains(entry.key) {
                    try! emu.updateInput(entry.key, false)
                }
            }
        }
    }

    private func releaseControlPad() {
        if let emu = emulator {
            try! emu.updateInput(PressedButton.Up, false)
            try! emu.updateInput(PressedButton.Left, false)
            try! emu.updateInput(PressedButton.Right, false)
            try! emu.updateInput(PressedButton.Down, false)
        }
    }

    private func handleButtons(point: CGPoint) {
        self.handleInput(point: point, entries: buttons)
    }

    private func releaseButtons() {
        let buttons = [
            PressedButton.ButtonA, PressedButton.ButtonB, PressedButton.ButtonY,
            PressedButton.ButtonX,
        ]
        if let emu = emulator {
            for button in buttons {
                if !heldButtons.contains(button) {
                    try! emu.updateInput(button, false)
                }
            }
        }
    }

    private func goHome() {
        emulator?.setPaused(true)
        audioManager?.muteAudio()

        presentationMode.wrappedValue.dismiss()
    }

    private func handleMiscButtons(point: CGPoint) {
        for entry in buttonsMisc {
            if entry.value.contains(point) {
                if entry.key != PressedButton.Home {
                    if let emu = emulator {
                        try! emu.updateInput(entry.key, true)
                    }
                } else {
                    goHome()
                    break
                }
            } else if entry.key != PressedButton.Home {
                if let emu = emulator {
                    try! emu.updateInput(entry.key, false)
                }
            }
        }
    }

    private func releaseMiscButtons() {
        if let emu = emulator {
            try! emu.updateInput(PressedButton.Start, false)
            try! emu.updateInput(PressedButton.Select, false)
        }
    }

    private func recalculateButtonCoordinates() {
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: false) { _ in
            recalculateControlPad()
            recalculateButtons()
        }
    }

    private func recalculateControlPad() {

        let width = controlPadImage!.size.width * buttonScale
        let height = controlPadImage!.size.height * buttonScale

        let up = CGRect(x: 0, y: 0, width: width, height: height / 3)
        let down = CGRect(x: 0, y: (height / 3) * 2, width: width, height: height / 3)
        let right = CGRect(x: (width / 3) * 2, y: 0, width: width / 3, height: height)
        let left = CGRect(x: 0, y: 0, width: width / 3, height: height)

        controlPad[PressedButton.Up] = up
        controlPad[PressedButton.Down] = down
        controlPad[PressedButton.Left] = left
        controlPad[PressedButton.Right] = right
    }

    private func calculateMiscButtons() {
        let frameWidth = miscButtons!.size.width
        let frameHeight = miscButtons!.size.height

        // below numbers were gotten by dividing the heights of
        // buttons with the height of the entire button's image
        let divisor: CGFloat = 214.0 / 3.0

        let width = frameWidth
        let height = frameHeight * (16.0 / divisor)

        let selectY = frameHeight * (28.0 / divisor)
        let homeY = frameHeight * (54.0 / divisor)

        let startButton = CGRect(x: 0, y: 0, width: width, height: height)
        let selectButton = CGRect(x: 0, y: selectY, width: width, height: height)
        let homeButton = CGRect(x: 0, y: homeY, width: width, height: height)

        buttonsMisc[PressedButton.Start] = startButton
        buttonsMisc[PressedButton.Select] = selectButton
        buttonsMisc[PressedButton.Home] = homeButton

    }

    private func recalculateButtons() {
        let imageWidth = buttonImage!.size.width * buttonScale
        let imageHeight = buttonImage!.size.height * buttonScale
        let width = imageHeight * 0.35
        let height = imageHeight * 0.35

        let xButton = CGRect(x: imageWidth * 0.35, y: 0, width: width, height: height)
        let yButton = CGRect(x: 0, y: imageHeight * 0.35, width: width, height: height)
        let aButton = CGRect(
            x: imageHeight * 0.69, y: imageHeight * 0.35, width: width, height: height)
        let bButton = CGRect(
            x: imageWidth * 0.35, y: imageHeight * 0.69, width: width, height: height)

        buttons[PressedButton.ButtonA] = aButton
        buttons[PressedButton.ButtonX] = xButton
        buttons[PressedButton.ButtonY] = yButton
        buttons[PressedButton.ButtonB] = bButton
    }

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Image("Control Pad")
                    .resizable()
                    .background(
                        GeometryReader { geometry in
                            Color.clear
                                .onAppear {
                                    let frame = geometry.frame(in: .local)
                                    let up = CGRect(
                                        x: frame.minX, y: frame.minY, width: frame.width,
                                        height: frame.height / 3)
                                    let down = CGRect(
                                        x: frame.minX, y: (frame.maxY / 3) * 2, width: frame.width,
                                        height: frame.height / 3)
                                    let right = CGRect(
                                        x: (frame.maxX / 3) * 2, y: frame.minY,
                                        width: frame.width / 3, height: frame.height)
                                    let left = CGRect(
                                        x: frame.minX, y: frame.minY, width: frame.width / 3,
                                        height: frame.height)

                                    controlPad[PressedButton.Up] = up
                                    controlPad[PressedButton.Down] = down
                                    controlPad[PressedButton.Left] = left
                                    controlPad[PressedButton.Right] = right
                                }
                        }
                    )
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { result in
                                // you can use any of the control pad buttons here and it'll work ok
                                // the choice to use up is arbitrary
                                if !buttonStarted[PressedButton.Up]! {
                                    feedbackGenerator.impactOccurred()
                                    buttonStarted[PressedButton.Up] = true
                                }

                                handleControlPad(point: result.location)
                            }
                            .onEnded { result in
                                buttonStarted[PressedButton.Up] = false
                                Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: false) {
                                    _ in
                                    releaseControlPad()
                                }
                            }
                    )
                    .frame(
                        width: controlPadImage!.size.width * buttonScale,
                        height: controlPadImage!.size.height * buttonScale)
                Spacer()
                VStack {
                    Image("Buttons Misc")
                        .padding(.bottom, 10)
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { result in
                                    checkForHapticFeedback(
                                        point: result.location, entries: buttonsMisc)
                                    handleMiscButtons(point: result.location)
                                }
                                .onEnded { result in
                                    buttonStarted[PressedButton.Start] = false
                                    buttonStarted[PressedButton.Select] = false
                                    buttonStarted[PressedButton.Home] = false

                                    releaseMiscButtons()
                                }
                        )
                    Button {
                        isMenuPresented = !isMenuPresented
                        if let emu = emulator {
                            emu.setPaused(isMenuPresented)
                        }
                    } label: {
                        Image("Red Button")
                            .resizable()
                            .frame(width: redButton!.size.width, height: redButton!.size.height)
                    }
                }
                Spacer()
                Image("Buttons")
                    .resizable()
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { result in
                                checkForHapticFeedback(point: result.location, entries: buttons)
                                handleButtons(point: result.location)
                            }
                            .onEnded { result in
                                releaseHapticFeedback()
                                Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: false) {
                                    _ in
                                    releaseButtons()
                                }
                            }
                    )
                    .frame(
                        width: buttonImage!.size.width * buttonScale,
                        height: buttonImage!.size.height * buttonScale)
                Spacer()
            }
            Spacer()
        }
        .onChange(of: heldButtons) {
            if let emu = emulator {
                for button in heldButtons {
                    try! emu.updateInput(button, true)
                }

                let difference = allButtons.subtracting(heldButtons)

                for button in difference {
                    try! emu.updateInput(button, false)
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
        ) { _ in
            recalculateButtonCoordinates()
        }
        .onAppear {
            calculateMiscButtons()
            recalculateButtonCoordinates()
            initButtonState()
        }
    }
}
