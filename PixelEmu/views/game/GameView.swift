//
//  GameView.swift
//  PixelEmu
//
//  Created by Anne Castrillon on 9/18/24.
//

import DSEmulatorMobile
import GBAEmulatorMobile
import GBCEmulatorMobile
import GameController
import GoogleSignIn
import PSXMacIOSEmulator
import SwiftData
import SwiftUI

struct GameView: View {
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.modelContext) var context

    @State private var debounceTimer: Timer? = nil

    @State private var loading = false

    @State private var homePressed = false
    @State private var controlStickKeyPressed = false
    @State private var shouldGoHome = false

    @State private var buttonStarted: [PressedButton: Bool] = [PressedButton: Bool]()

    @State private var isHoldButtonsPresented = false
    @State private var heldButtons: Set<PressedButton> = []

    @State private var stateManager: StateManager?

    @State private var useControlStick = false
    @State private var quickSaveLoadKeyPressed = false

    @State private var controller: GCController? = GCController.controllers().first

    @State private var ps1View: PS1UIView? = nil
    @State private var windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene
    @State private var touchpadLatch = false
    @State private var ps1BackupFile: PS1BackupFile? = nil

    @Binding var isMenuPresented: Bool
    @Binding var emulator: (any EmulatorWrapper)?
    @Binding var bios7Data: Data?
    @Binding var bios9Data: Data?
    @Binding var biosPS1Data: Data?
    @Binding var firmwareData: Data?
    @Binding var gbaBiosData: Data?
    @Binding var romData: Data?
    @Binding var gameUrl: URL?
    @Binding var user: GIDGoogleUser?
    @Binding var cloudService: CloudService?
    @Binding var game: (any Playable)!
    @Binding var isSoundOn: Bool
    @Binding var themeColor: Color

    @Binding var gameName: String
    @Binding var backupFile: BackupFile?
    @Binding var gbBackupFile: GBBackupFile?
    @Binding var gameController: GameController?

    @Binding var audioManager: AudioManager?
    @Binding var isRunning: Bool
    @Binding var workItem: DispatchWorkItem?
    @Binding var topImage: CGImage?
    @Binding var bottomImage: CGImage?

    @Binding var image: CGImage?

    @Binding var isPaused: Bool
    @Binding var buttonDict: [ButtonMapping: PressedButton]

    @Binding var renderingData: RenderingData
    @Binding var renderingDataBottom: RenderingData
    @Binding var memoryCard: String?

    private let feedbackGenerator = UIImpactFeedbackGenerator(style: .light)

    private let graphicsParser = GraphicsParser()

    private var screenPadding: CGFloat {
        if gameController?.controller?.extendedGamepad == nil {
            if windowScene?.interfaceOrientation.isPortrait ?? false {
                return 120
            }

            return 0
        }

        return 30
    }

    private func getWidth() -> Int {
        switch game.type {
        case .gba: GBA_SCREEN_WIDTH
        case .gbc: GBC_SCREEN_WIDTH
        case .nds: NDS_SCREEN_WIDTH
        case .ps1: PS1_SCREEN_WIDTH
        }
    }

    private func getHeight() -> Int {
        switch game.type {
        case .gba: GBA_SCREEN_HEIGHT
        case .gbc: GBC_SCREEN_HEIGHT
        case .nds: NDS_SCREEN_HEIGHT
        case .ps1: PS1_SCREEN_HEIGHT
        }
    }

    private func goHome() {
        emulator?.setPaused(true)

        audioManager?.muteAudio()

        workItem?.cancel()
        workItem = nil
        isPaused = true

        presentationMode.wrappedValue.dismiss()
    }

    private func checkIfHotKey(_ mapping: ButtonMapping, _ pressed: Bool) -> Bool {
        if let value = buttonDict[mapping] {
            switch value {
            case .MainMenu:
                if pressed && !homePressed {
                    homePressed = true
                    isMenuPresented = !isMenuPresented

                    if isMenuPresented {
                        audioManager?.muteAudio()
                    }

                    emulator?.setPaused(isMenuPresented)

                    Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { _ in
                        homePressed = false
                    }
                }
                return true
            case .ControlStickMode:
                if game.type == .nds && pressed && !controlStickKeyPressed {
                    controlStickKeyPressed = true

                    useControlStick = !useControlStick

                    if let emu = emulator {
                        if useControlStick {
                            try! emu.pressScreen()
                            try! emu.touchScreenController(0, 0)
                        } else {
                            try! emu.releaseScreen()
                        }
                    }

                    Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { _ in
                        controlStickKeyPressed = false
                    }
                }
                return true
            case .QuickLoad:
                if pressed && !quickSaveLoadKeyPressed {
                    quickSaveLoadKeyPressed = true

                    do {
                        switch game.type {
                        case .nds:
                            try stateManager?.loadNdsSaveState(currentState: nil, isQuickSave: true)
                        case .gba, .gbc:
                            try stateManager?.loadGbSaveState(currentState: nil, isQuickSave: true)
                        case .ps1: break  // TODO: PS1 save states
                        }
                    } catch {
                        print(error)
                    }

                    Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { _ in
                        quickSaveLoadKeyPressed = false
                    }
                }

                return true
            case .QuickSave:

                if pressed && !quickSaveLoadKeyPressed {
                    quickSaveLoadKeyPressed = true

                    if let emu = emulator {
                        if game.type != .ps1 {
                            let dataPtr = try! emu.createSaveState()
                            let dataSize = try! emu.compressedLength()

                            let bufferPtr = UnsafeBufferPointer(
                                start: dataPtr, count: Int(dataSize))
                            let data = Data(bufferPtr)

                            do {
                                switch game.type {
                                case .nds:
                                    try stateManager?.createNdsSaveState(
                                        data: data, saveName: "quick_save.save",
                                        timestamp: Int(Date().timeIntervalSince1970))
                                case .gba, .gbc:
                                    try stateManager?.createGbSaveState(
                                        data: data, saveName: "quick_save.save",
                                        timestamp: Int(Date().timeIntervalSince1970))
                                case .ps1: break  // this will be handled in the else block below
                                }
                            } catch {
                                print(error)
                            }

                            Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { _ in
                                quickSaveLoadKeyPressed = false
                            }
                        } else {
                            // TODO: PS1 quick load save state
                        }
                    }
                }
                return true
            default: break
            }
        }

        return false
    }

    private func checkSaves() {
        if let emu = emulator {
            if game.type != .ps1 {
                if emu.hasSaved() {
                    if game.type != .gbc {
                        try! emu.setSaved(false)
                    }
                    debounceTimer?.invalidate()

                    debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: false) {
                        _ in
                        var gameType: GameType!
                        switch game.type {
                        case .nds: gameType = .nds
                        case .gbc: gameType = .gbc
                        case .gba: gameType = .gba
                        case .ps1: break
                        }
                        saveGame(gameType: gameType)
                    }
                }
            } else if let memoryBytes = try! emu.getMemoryBytes() {
                debounceTimer?.invalidate()

                debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: false) { _ in
                    savePs1Game(memoryBytes: memoryBytes)
                }
            }
        }
    }

    private func savePs1Game(memoryBytes: [UInt8]) {
        if let emu = emulator, let memoryCard = memoryCard {
            let data = Data(memoryBytes)
            if let cloudService = cloudService {
                Task {
                    await cloudService.uploadFile(
                        fileName: memoryCard,
                        data: data,
                        gameType: .ps1
                    )
                }
            } else {
                ps1BackupFile?.saveGame(data)
            }
        }
    }

    private func saveGame(gameType: GameType) {
        if let emu = emulator {
            let ptr = try! emu.backupPointer()
            let backupLength = try! Int(emu.backupLength())

            if let cloudService = cloudService {
                if let url = gameUrl {
                    let buffer = UnsafeBufferPointer(start: ptr, count: backupLength)

                    let data = Data(buffer)

                    Task {
                        await cloudService.uploadFile(
                            fileName: BackupFile.getSaveName(gameUrl: url),
                            data: data,
                            gameType: gameType
                        )
                    }
                }
            } else {
                backupFile?.saveGame(ptr: ptr, backupLength: backupLength)
            }
        }
    }

    private func updateInput(
        _ mapping: ButtonMapping, _ defaultButton: PressedButton, _ pressed: Bool
    ) {
        if let emu = emulator {
            if let value = buttonDict[mapping] {
                if value != .MainMenu {
                    try! emu.updateInput(value, pressed)
                }
            } else {
                try! emu.updateInput(defaultButton, pressed)
            }
        }
    }

    private func addPS1ControllerEventListeners(_ controller: GCController?) {
        if let controller = controller?.extendedGamepad as? GCDualSenseGamepad {
            handleExtendedGamepadInput(controller as GCExtendedGamepad)
            handleDsenseGamepadInput(controller)
        } else if let controller = controller?.extendedGamepad as? GCDualShockGamepad {
            handleExtendedGamepadInput(controller as GCExtendedGamepad)
            handleDshockGamepadInput(controller)
        } else if let controller = controller?.extendedGamepad {
            handleExtendedGamepadInput(controller)
        }
    }

    private func handleDsenseGamepadInput(_ controller: GCDualSenseGamepad) {
        controller.touchpadButton.pressedChangedHandler = { (button, value, pressed) in
            toggleDigitalMode(pressed)
        }
    }

    private func handleDshockGamepadInput(_ controller: GCDualShockGamepad) {
        controller.touchpadButton.pressedChangedHandler = { (button, value, pressed) in
            toggleDigitalMode(pressed)
        }
    }

    private func toggleDigitalMode(_ pressed: Bool) {
        if !touchpadLatch && pressed {
            touchpadLatch = true
        } else if touchpadLatch && !pressed {
            try! emulator?.toggleDigitalMode()
            Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { _ in
                self.touchpadLatch = false
            }
        }
    }

    // note: PS1 buttons are not configurable on gamepad as they all map 1:1 to the gamepad buttons
    // they also don't have hotkeys, which is a todo.
    // TODO: figure out how to go back to home screen and other hot key functions for PS1
    private func handleExtendedGamepadInput(_ controller: GCExtendedGamepad?) {
        if let controller = controller {
            controller.buttonB.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.circle, pressed)

            }
            controller.buttonA.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.cross, pressed)
            }
            controller.buttonX.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.square, pressed)
            }
            controller.buttonY.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.triangle, pressed)

            }
            controller.leftShoulder.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.l1, pressed)
            }
            controller.rightShoulder.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.r1, pressed)
            }
            controller.buttonMenu.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.start, pressed)
            }
            controller.buttonOptions?.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.select, pressed)
            }
            controller.dpad.up.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.up, pressed)
            }
            controller.dpad.down.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.down, pressed)
            }
            controller.dpad.left.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.left, pressed)
            }
            controller.dpad.right.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.right, pressed)
            }
            controller.buttonHome?.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.home, pressed)
            }
            controller.leftThumbstickButton?.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.leftStick, pressed)
            }

            controller.rightThumbstickButton?.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.rightStick, pressed)
            }

            controller.leftThumbstick.valueChangedHandler = { (controller, x, y) in
                let xValue =
                    if x < 0.0 {
                        (Int16(-x * -32768) >> 8)
                    } else {
                        (Int16(x * 32767) >> 8)
                    }

                let yValue =
                    if y < 0.0 {
                        (Int16(-y * 32767) >> 8)
                    } else {
                        (Int16(y * -32768) >> 8)
                    }

                let normalizedX = UInt8(xValue + 128)
                let normalizedY = UInt8(yValue + 128)

                try! emulator?.setLeftThumbstick(normalizedX, normalizedY)
            }

            controller.rightThumbstick.valueChangedHandler = { (controller, x, y) in
                let xValue =
                    if x < 0.0 {
                        (Int16(-x * -32768) >> 8)
                    } else {
                        (Int16(x * 32767) >> 8)
                    }

                let yValue =
                    if y < 0.0 {
                        (Int16(-y * 32767) >> 8)
                    } else {
                        (Int16(y * -32768) >> 8)
                    }

                let normalizedX = UInt8(xValue + 128)
                let normalizedY = UInt8(yValue + 128)

                try! emulator?.setRightThumbstick(normalizedX, normalizedY)
            }

            controller.leftTrigger.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.l2, pressed)

            }

            controller.rightTrigger.pressedChangedHandler = { (button, value, pressed) in
                updatePS1Input(.r2, pressed)
            }
        }
    }

    private func updatePS1Input(_ mapping: ButtonMapping, _ pressed: Bool) {
        try! emulator?.updatePS1Input(mapping, pressed)
    }

    private func addControllerEventListeners(_ controller: GCController) {
        if let controller = controller.extendedGamepad {
            controller.buttonB.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.circle, pressed) {
                    updateInput(.circle, .ButtonA, pressed)
                }
            }
            controller.buttonA.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.cross, pressed) {
                    updateInput(.cross, .ButtonB, pressed)
                }
            }
            controller.buttonX.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.square, pressed) {
                    updateInput(.square, .ButtonY, pressed)
                }
            }
            controller.buttonY.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.triangle, pressed) {
                    updateInput(.triangle, .ButtonX, pressed)
                }
            }
            controller.leftShoulder.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.l1, pressed) {
                    updateInput(.l1, .ButtonL, pressed)
                }
            }
            controller.rightShoulder.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.r1, pressed) {
                    updateInput(.r1, .ButtonR, pressed)
                }
            }
            controller.buttonMenu.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.start, pressed) {
                    updateInput(.start, .Start, pressed)
                }
            }
            controller.buttonOptions?.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.select, pressed) {
                    updateInput(.select, .Select, pressed)
                }
            }
            controller.dpad.up.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.up, pressed) {
                    updateInput(.up, .Up, pressed)
                }
            }
            controller.dpad.down.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.down, pressed) {
                    updateInput(.down, .Down, pressed)
                }
            }
            controller.dpad.left.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.left, pressed) {
                    updateInput(.left, .Left, pressed)
                }
            }
            controller.dpad.right.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.right, pressed) {
                    updateInput(.right, .Right, pressed)
                }
            }
            controller.buttonHome?.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.home, pressed) {
                    updateInput(.home, .MainMenu, pressed)
                }
            }
            controller.leftThumbstickButton?.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.leftStick, pressed) {
                    updateInput(.leftStick, .QuickSave, pressed)
                }
            }

            controller.rightThumbstickButton?.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.rightStick, pressed) {
                    updateInput(.rightStick, .QuickLoad, pressed)
                }
            }

            controller.leftThumbstick.valueChangedHandler = { (controller, x, y) in
                if useControlStick && game.type == .nds {
                    if let emu = emulator {
                        try! emu.touchScreenController(x, -y)
                    }
                }
            }

            controller.leftTrigger.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.l2, pressed) {
                    updateInput(.l2, .ControlStickMode, pressed)
                }
            }

            controller.rightTrigger.pressedChangedHandler = { (button, value, pressed) in
                if !checkIfHotKey(.r2, pressed) {
                    updateInput(.r2, .ControlStickMode, pressed)
                }
            }
        }
    }

    private func loadNdsSave(_ game: Game) async {
        let gameCode = try! emulator?.getGameCode()

        if let entries = GameEntry.decodeGameDb() {
            let entries = entries.filter { $0.gameCode == gameCode }
            if entries.count > 0 {
                if user != nil {
                    if let url = gameUrl {
                        loading = true
                        if let saveData = await self.cloudService!.getFile(
                            fileName: BackupFile.getSaveName(gameUrl: url), gameType: .nds)
                        {
                            let ptr = BackupFile.getPointer(saveData)
                            try! emulator?.setBackup(
                                entries[0].saveType, entries[0].ramCapacity, ptr)
                        } else {
                            let ptr = BackupFile.getPointer(Data())
                            try! emulator?.setBackup(
                                entries[0].saveType, entries[0].ramCapacity, ptr)
                        }

                        loading = false
                    }
                } else {
                    var isStale = false
                    do {
                        let url = try URL(
                            resolvingBookmarkData: game.bookmark, bookmarkDataIsStale: &isStale)
                        backupFile = BackupFile(entry: entries[0], gameUrl: url)
                        if let data = backupFile!.createBackupFile() {
                            try! emulator?.setBackup(
                                entries[0].saveType, entries[0].ramCapacity, data)
                        }
                    } catch {
                        print(error)
                    }
                }
            }
        }
    }

    private func loadGbSave(gameType: GameType) async {
        if let emu = emulator, let gameUrl = gameUrl {
            loading = true
            if let saveData = await self.cloudService?.getFile(
                fileName: BackupFile.getSaveName(gameUrl: gameUrl), gameType: gameType)
            {
                let ptr = BackupFile.getPointer(saveData)
                try! emu.loadSave(ptr)
            } else {
                gbBackupFile = GBBackupFile(
                    gameUrl: gameUrl, backupSize: Int(try! emu.backupLength()))

                if let ptr = gbBackupFile!.createBackupFile() {
                    try! emu.loadSave(ptr)
                }
            }
            if !emu.hasRtc() {
                loading = false
            }
        }
    }

    private func loadPS1Save(gameType: GameType) async {
        if let emu = emulator, let memoryCard = memoryCard {
            loading = true
            if let saveData = await cloudService?.getFile(fileName: memoryCard, gameType: .ps1) {
                let ptr = BackupFile.getPointer(saveData)
                try! emu.loadSave(ptr)
            } else {
                ps1BackupFile = PS1BackupFile(memoryCard)

                if let data = ps1BackupFile!.createBackupFile() {
                    try! emu.loadSave(data)
                }
            }

            loading = false
        }
    }

    private func updateRtc() async {
        if let cloudService = cloudService, let emu = emulator {
            let json = try! emu.fetchRtc()
            await cloudService.uploadFile(
                fileName: GBBackupFile.getRtcName(gameUrl: gameUrl!),
                data: json.data(using: .utf8)!, gameType: .gbc)
        } else {
            if let gbBackupFile = gbBackupFile {
                gbBackupFile.saveRtc(try! emulator!.fetchRtc())
            }
        }
    }

    private func run() async {
        var romPtr: UnsafeBufferPointer<UInt8>? = nil
        if game.type != .ps1 {
            let romArr = Array(romData!)

            romArr.withUnsafeBufferPointer { ptr in
                romPtr = ptr
            }
        }

        if emulator == nil {
            switch game.type {
            case .nds:
                let bios7Arr: [UInt8] = Array(bios7Data!)
                let bios9Arr: [UInt8] = Array(bios9Data!)
                let firmwareArr: [UInt8] =
                    if let firmware = firmwareData {
                        Array(firmware)
                    } else {
                        []
                    }

                var bios7Ptr: UnsafeBufferPointer<UInt8>? = nil
                var bios9Ptr: UnsafeBufferPointer<UInt8>? = nil
                var firmwarePtr: UnsafeBufferPointer<UInt8>? = nil

                bios7Arr.withUnsafeBufferPointer { ptr in
                    bios7Ptr = ptr
                }

                bios9Arr.withUnsafeBufferPointer { ptr in
                    bios9Ptr = ptr
                }

                firmwareArr.withUnsafeBufferPointer { ptr in
                    firmwarePtr = ptr
                }

                emulator = DSEmulatorWrapper(
                    emu: MobileEmulator(
                        bios7Ptr!,
                        bios9Ptr!,
                        firmwarePtr!,
                        romPtr!
                    )
                )
            case .gba:
                let biosArr = Array(gbaBiosData!)
                var biosPtr: UnsafeBufferPointer<UInt8>!

                biosArr.withUnsafeBufferPointer { ptr in
                    biosPtr = ptr
                }
                emulator = GBAEmulatorWrapper(emu: GBAEmulator())
                if let romPtr = romPtr {
                    try! emulator!.load(romPtr)
                }
                try! emulator!.loadBios(biosPtr)
            case .gbc:
                if let romPtr = romPtr {
                    emulator = GBCEmulatorWrapper(emu: GBCMobileEmulator())

                    try! emulator!.load(romPtr)
                }
            case .ps1:
                ps1View = PS1UIView(frame: .zero)

                emulator = PS1EmulatorWrapper(layer: ps1View!.metalLayer)

                if let url = gameUrl, let biosPS1Data = biosPS1Data {
                    let biosArr = Array(biosPS1Data)
                    var biosPtr: UnsafeBufferPointer<UInt8>!

                    biosArr.withUnsafeBufferPointer { ptr in
                        biosPtr = ptr
                    }

                    try! emulator!.loadBios(biosPtr)
                    try! emulator!.loadPath(path: url.path)
                }
            }

            let defaults = UserDefaults.standard

            let currentPalette = defaults.integer(forKey: "currentPalette")
            if let game = game {
                if game.type == .gbc {
                    try! emulator!.setPalette(UInt(currentPalette))
                }
            }

            stateManager = StateManager(
                emu: emulator,
                game: game,
                context: context,
                biosData: gbaBiosData,
                bios7Data: bios7Data,
                bios9Data: bios9Data,
                biosPS1Data: biosPS1Data,
                gameUrl: gameUrl,
                romData: romData,
                firmwareData: firmwareData
            )
        }

        if let game = game {
            switch game.type {
            case .nds: await loadNdsSave(game as! Game)
            case .gba: await loadGbSave(gameType: .gba)
            case .gbc:
                await loadGbSave(gameType: .gbc)
                if emulator!.hasRtc() {
                    loading = true
                    await loadRtc()
                    loading = false
                }
            case .ps1: await loadPS1Save(gameType: .ps1)
            }
            isRunning = true

            audioManager = AudioManager()

            audioManager?.startAudio(withMicrophone: game.type == .nds)

            if !isSoundOn {
                audioManager?.muteAudio()
            }

            if emulator!.hasRtc() {
                Timer.scheduledTimer(withTimeInterval: 60 * 30, repeats: true) { _ in
                    Task {
                        await updateRtc()
                    }
                }
            }

            workItem = DispatchWorkItem {
                mainGameLoop()
            }

            // just in case this was set to true in another game.
            isPaused = false

            DispatchQueue.global().async(execute: workItem!)
        }
    }

    private func loadRtc() async {
        if let cloudService = cloudService {
            if let data = await cloudService.getFile(
                fileName: GBBackupFile.getRtcName(gameUrl: gameUrl!), gameType: .gbc)
            {
                if let json = String(data: data, encoding: .utf8) {
                    try! emulator!.loadRtc(json)
                }
            } else {
                let json = try! emulator!.fetchRtc()

                await cloudService.uploadFile(
                    fileName: GBBackupFile.getRtcName(gameUrl: gameUrl!),
                    data: json.data(using: .utf8)!,
                    gameType: .gbc
                )
            }
        } else {
            if let ptr = gbBackupFile!.loadRtcFile() {
                if ptr.count > 0 {
                    let data = Data(ptr)

                    if let json = String(data: data, encoding: .utf8) {
                        try! emulator!.loadRtc(json)
                    }
                } else {
                    // create the file from scratch
                    let json = try! emulator!.fetchRtc()

                    gbBackupFile!.saveRtc(json)
                }
            }
        }
    }

    private func mainGameLoop() {
        if let emu = emulator, let game = game {
            while true {
                DispatchQueue.main.sync {
                    emu.stepFrame()
                    let playerPaused = audioManager?.playerPaused ?? true

                    if !playerPaused {
                        switch game.type {
                        case .nds:
                            let audioBufferLength = try! emu.audioBufferLength()
                            let audioBufferPtr = try! emu.audioBufferPtr()

                            let audioSamples = Array(
                                UnsafeBufferPointer(
                                    start: audioBufferPtr, count: Int(audioBufferLength)))

                            self.audioManager?.updateBuffer(samples: audioSamples)
                        case .gba, .gbc:
                            if !audioManager!.playerPaused {
                                let audioBufferPtr = try! emu.audioBufferPtr()
                                let audioBufferLength = try! emu.audioBufferLength()

                                let audioSamples = Array(
                                    UnsafeBufferPointer(
                                        start: audioBufferPtr, count: Int(audioBufferLength)))

                                audioManager?.updateBuffer(samples: audioSamples)
                            }
                            break
                        case .ps1:
                            let samples = try! Array(emu.drainSamples()).map({ Float($0) / 32768.0 }
                            )

                            audioManager?.updateBuffer(samples: samples)
                        }
                    }

                    if game.type == .nds {
                        if let player = audioManager {
                            if let bufferPtr = player.getBufferPtr() {
                                try! emu.updateAudioBuffer(bufferPtr)
                            }
                        }
                    }

                    switch game.type {
                    case .nds:
                        let aPixels = try! emu.getEngineAPicturePointer()
                        let bPixels = try! emu.getEngineBPicturePointer()

                        let aBuffer = Array(
                            UnsafeBufferPointer(
                                start: aPixels, count: NDS_SCREEN_WIDTH * NDS_SCREEN_HEIGHT * 4))
                        let bBuffer = Array(
                            UnsafeBufferPointer(
                                start: bPixels, count: NDS_SCREEN_WIDTH * NDS_SCREEN_HEIGHT * 4))

                        if emu.isTopA() {
                            renderingData.framebuffer = aBuffer
                            renderingDataBottom.framebuffer = bBuffer
                        } else {
                            renderingData.framebuffer = bBuffer
                            renderingDataBottom.framebuffer = aBuffer
                        }
                    case .gba:
                        let ptr = try! emu.getPicturePtr()
                        let arr = Array(
                            UnsafeBufferPointer(
                                start: ptr, count: GBA_SCREEN_HEIGHT * GBA_SCREEN_WIDTH * 4))

                        var arrCopy: [UInt8] = []

                        // cloning array because metal doesn't like the pointer above for some reason
                        for el in arr {
                            arrCopy.append(el)
                        }

                        renderingData.framebuffer = arrCopy
                    case .gbc:
                        if emu.isRtcDirty() {
                            try! emu.clearRtcDirty()
                            Task {
                                await updateRtc()
                            }
                        }

                        let ptr = try! emu.getPicturePtr()

                        let arr = Array(
                            UnsafeBufferPointer(
                                start: ptr, count: GBC_SCREEN_WIDTH * GBC_SCREEN_HEIGHT * 4))

                        var arrCopy: [UInt8] = []

                        // see above comment
                        for el in arr {
                            arrCopy.append(el)
                        }

                        renderingData.framebuffer = arrCopy
                    case .ps1: break  // no need to render a frame for PS1; this is handled automatically by metal
                    }

                    checkSaves()
                }

                if !isRunning || isPaused {
                    break
                }
            }
        }
    }

    func pauseGame() {
        if let emu = emulator {
            isPaused = true
            emu.setPaused(true)
            audioManager?.muteAudio()

            UIApplication.shared.isIdleTimerDisabled = false
            if game.type == .nds {
                audioManager?.stopMicrophone()
            }
        }
    }

    func resumeGame() {
        emulator?.setPaused(false)
        if audioManager == nil {
            audioManager = AudioManager()
        }

        audioManager?.startAudio(withMicrophone: game.type == .nds)

        if !isSoundOn {
            audioManager?.muteAudio()
        }

        isPaused = false

        if game.type == .ps1 && ps1View == nil {
            ps1View = PS1UIView(frame: .zero)

            (emulator as! PS1EmulatorWrapper?)?.layer = ps1View!.metalLayer

            try! emulator?.updateLayer()
        }

        workItem = DispatchWorkItem {
            mainGameLoop()
        }

        stateManager = StateManager(
            emu: emulator,
            game: game,
            context: context,
            biosData: gbaBiosData,
            bios7Data: bios7Data,
            bios9Data: bios9Data,
            biosPS1Data: biosPS1Data,
            gameUrl: gameUrl,
            romData: romData,
            firmwareData: firmwareData
        )

        DispatchQueue.global().async(execute: workItem!)
    }

    var body: some View {
        ZStack {
            if gameController?.controller?.extendedGamepad == nil {
                themeColor
            } else {
                Color.black
            }
            if !loading {
                VStack(spacing: 0) {
                    if windowScene?.interfaceOrientation.isPortrait ?? false {
                        Spacer()
                    }
                    switch game.type {
                    case .nds:
                        DualScreenViewWrapper(
                            gameController: $gameController,
                            topImage: $topImage,
                            bottomImage: $bottomImage,
                            emulator: $emulator,
                            buttonStarted: $buttonStarted,
                            audioManager: $audioManager,
                            isSoundOn: $isSoundOn,
                            isHoldButtonsPresented: $isHoldButtonsPresented,
                            heldButtons: $heldButtons,
                            themeColor: $themeColor,
                            renderingData: renderingData,
                            renderingDataBottom: renderingDataBottom
                        )
                        if gameController?.controller?.extendedGamepad == nil {
                            TouchControlsView(
                                emulator: $emulator,
                                audioManager: $audioManager,
                                workItem: $workItem,
                                isRunning: $isRunning,
                                buttonStarted: $buttonStarted,
                                bios7Data: $bios7Data,
                                bios9Data: $bios9Data,
                                firmwareData: $firmwareData,
                                romData: $romData,
                                gameName: $gameName,
                                isMenuPresented: $isMenuPresented,
                                isHoldButtonsPresented: $isHoldButtonsPresented,
                                heldButtons: $heldButtons
                            )
                        }
                    case .gba:
                        GBScreenViewWrapper(
                            gameType: .gba,
                            gameController: $gameController,
                            image: $image,
                            emulator: $emulator,
                            buttonStarted: $buttonStarted,
                            audioManager: $audioManager,
                            isSoundOn: $isSoundOn,
                            isHoldButtonsPresented: $isHoldButtonsPresented,
                            heldButtons: $heldButtons,
                            themeColor: $themeColor,
                            renderingData: renderingData
                        )
                        .padding(.top, screenPadding)
                        if gameController?.controller?.extendedGamepad == nil {
                            GBTouchControlsView(
                                gameType: .gba,
                                emulator: $emulator,
                                audioManager: $audioManager,
                                workItem: $workItem,
                                isRunning: $isRunning,
                                buttonStarted: $buttonStarted,
                                gameName: $gameName,
                                isMenuPresented: $isMenuPresented,
                                isHoldButtonsPresented: $isHoldButtonsPresented,
                                heldButtons: $heldButtons,
                                isPaused: $isPaused,
                                shouldGoHome: $shouldGoHome
                            )
                        }
                    case .gbc:
                        GBScreenViewWrapper(
                            gameType: .gbc,
                            gameController: $gameController,
                            image: $image,
                            emulator: $emulator,
                            buttonStarted: $buttonStarted,
                            audioManager: $audioManager,
                            isSoundOn: $isSoundOn,
                            isHoldButtonsPresented: $isHoldButtonsPresented,
                            heldButtons: $heldButtons,
                            themeColor: $themeColor,
                            renderingData: renderingData
                        )
                        .padding(.top, screenPadding)
                        if gameController?.controller?.extendedGamepad == nil {
                            GBTouchControlsView(
                                gameType: .gbc,
                                emulator: $emulator,
                                audioManager: $audioManager,
                                workItem: $workItem,
                                isRunning: $isRunning,
                                buttonStarted: $buttonStarted,
                                gameName: $gameName,
                                isMenuPresented: $isMenuPresented,
                                isHoldButtonsPresented: $isHoldButtonsPresented,
                                heldButtons: $heldButtons,
                                isPaused: $isPaused,
                                shouldGoHome: $shouldGoHome
                            )
                        }
                    case .ps1:
                        if let ps1View = ps1View {
                            PS1ViewWrapper(
                                gameController: $gameController,
                                ps1View: ps1View
                            )
                            Spacer()
                            Spacer()
                        }
                    }
                }
                .onLongPressGesture {
                    isMenuPresented = true
                }
            } else {
                VStack {
                    Image("LoadingIcon")
                        .resizable()
                        .frame(maxWidth: 342, maxHeight: 272)
                    ProgressView()
                }
            }
        }
        .sheet(
            isPresented: $isMenuPresented
        ) {
            if let game = game {
                GameMenuView(
                    gameType: game.type,
                    emulator: $emulator,
                    isRunning: $isRunning,
                    workItem: $workItem,
                    audioManager: $audioManager,
                    isMenuPresented: $isMenuPresented,
                    gameName: $gameName,
                    biosData: $gbaBiosData,
                    bios7Data: $bios7Data,
                    bios9Data: $bios9Data,
                    biosPS1Data: $biosPS1Data,
                    gameUrl: $gameUrl,
                    firmwareData: $firmwareData,
                    romData: $romData,
                    shouldGoHome: $shouldGoHome,
                    game: $game,
                    isHoldButtonsPresented: $isHoldButtonsPresented,
                    isSoundOn: $isSoundOn,
                    gameController: $gameController,
                    themeColor: $themeColor
                )
            }

        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true

            Task {
                if !isRunning {
                    gameController = GameController { controller in
                        if game.type == .ps1 {
                            addPS1ControllerEventListeners(controller)
                        } else {
                            addControllerEventListeners(controller)
                        }
                    }
                    await run()
                } else {
                    resumeGame()
                }
            }
        }
        .onDisappear {
            pauseGame()
        }
        .onChange(of: shouldGoHome) {
            if shouldGoHome {
                goHome()
            }
        }
        .onChange(of: gameController?.controller?.extendedGamepad) {
            if gameController?.controller?.extendedGamepad != nil {
                // Note: a timer is necessary to allow the view to render properly. Otherwise
                // the app will throw an error saying that only portrait mode is supported
                Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
                    windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) {
                        error in
                        print(error)
                    }
                }
            } else {
                Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
                    windowScene?.requestGeometryUpdate(
                        .iOS(interfaceOrientations: .allButUpsideDown)
                    ) {
                        error in
                        print(error)
                    }
                }
            }
        }
        .onChange(of: scenePhase) {
            switch scenePhase {
            case .active:
                if isPaused {
                    if gameController?.controller?.extendedGamepad != nil {
                        windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) {
                            error in
                            print(error)
                        }
                    }
                    resumeGame()
                }
                break
            case .inactive:
                break
            case .background:
                pauseGame()
                break
            default:
                break
            }
        }
        .navigationBarTitle("")
        .navigationBarHidden(true)
        .ignoresSafeArea(.all)
        .edgesIgnoringSafeArea(.all)
        .statusBarHidden()
    }

}
