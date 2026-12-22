# PixelEmu

# Installation

To install on iOS you will need to find a way to sideload the app onto your phone. AltStore is a good choice for doing so, there are many guides online that show how to do so.

## Building project

This is a mobile emulator that supports several emulator cores, including NDS, GBA, GBC, and PS1.

To get the project up and running locally, you'll need to go through the following steps:

1. install Rust toolchains for iOS: `rustup target add x86_64-apple-darwin aarch64-apple-darwin aarch64-apple-ios x86_64-apple-ios aarch64-apple-ios-sim
`
2. Install swift-bridge cli: `cargo install -f swift-bridge-cli`
3. Change directory to `external/nds-plus-emulator/mobile`
4. run `./build-rust.sh`
5. run the following command with swift-bridge:
  ```
    swift-bridge-cli create-package \
  --bridges-dir ./generated \
  --out-dir DSEmulatorMobile \
  --ios target/aarch64-apple-ios/release/libds_emulator_mobile.a \
  --simulator target/universal-ios/release/libds_emulator_mobile.a \
  --macos target/universal-macos/release/libds_emulator_mobile.a \
  --name DSEmulatorMobile
  ```
6. Change directory to `external/gba-plus/mobile`
7. Run `./compile.sh`
8. Change directory to `external/gbc-plus/mobile`
9. Run `./compile.sh`
10. Change directory to `external/rsx-redux/macos_ios`
11. Run `./compile.sh`
12. Install Cocoapods if it's not already installed, then in the root directory of this project, run `pod install`.
13. Open the generated workspace file from the above command, then go to `File -> Add Package Dependencies`
14. Select `Add Local` then select the `external/nds-plus-emulator/mobile/DSEmulatorMobile` directory.
15. Repeat steps 13-14 three more times, but select `GBAEmulatorMobile`, `GBCEmulatorMobile`, and `PSXMacIOSEmulator` from the appropriate `external` mobile directories instead.
16. For the PS1 emulator, under the xcode shaders directory, add the files `Shaders.metal` and `ShadersFb.metal` from the `rsx-redux/renderer-metal/src/shaders` directory.
17. Build/run the project like normal.

Supported features:

- Microphone support
- Audio support
- Supports gamepad controllers 
- Local and cloud saves
- Save states

Todo: 
- Debugging tools

## Screenshots

<img src="https://github.com/user-attachments/assets/9033e4d2-1be2-4210-922e-41cceeaefb0c" width="322" height="699">
<img src="https://github.com/user-attachments/assets/8723f63e-4876-4832-a005-d514c20672d8" width="322" height="699">

## Special Thanks

Thanks to [abdllrhmanzedan](https://github.com/abdllrhmanzedan) for helping out with the UX and designs of the app!


