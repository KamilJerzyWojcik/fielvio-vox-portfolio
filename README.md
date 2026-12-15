# FielvioVox

**Live captions and spoken translation for audio playing on an iPhone.**

Imagine watching a software tutorial in German. You can read the original captions to follow technical terms, choose Polish subtitles, or listen to a Polish voice while watching the instructor's screen. FielvioVox captures audio during playback, so you can start midway through a lesson without uploading a video file.

The app supports **30 translation directions** across English, French, German, Italian, Polish and Spanish. Each language can serve as the source or the target.

## How audio moves through the app

```mermaid
flowchart TD
    A["iPhone playback"] --> B["ScreenCaptureKit"]
    B -->|"24 kHz mono PCM"| C["WebRTC"]
    C --> D["OpenAI Live session"]
    E["Rust runtime"] -->|"Authentication and session setup"| D
    D --> F["SwiftUI captions"]
    D --> G["WebRTC voice playback"]
```

SwiftUI manages language selection, consent and session state. An embedded Rust library handles authentication and the Live protocol. The media engine uses a custom playback adapter with microphone input disabled. The user grants iOS screen-sharing permission before audio capture begins. Translation requires internet access and an eligible OpenAI account.

## Handling interruptions

When a screen lock interrupts capture, the app mutes the translated voice, closes the connection and keeps the selected languages and captions. The listener taps **Resume** to authorize capture again. Each session has a unique identity, so a delayed callback from the previous connection cannot restart capture or stop the new session.

## Verification

XCTest checks all 30 language directions in the bundled configuration. Integration tests exercise delayed connection events, cancellation during startup and cleanup on sign-out. A separate evaluation feeds synthetic speech into the live translation pipeline at playback speed. Verifying system audio capture and judging the translated voice still require listening on a physical iPhone.

## Try the interface

On macOS with Xcode 27+, the iOS 27 SDK and Python 3, run this from the repository root.

```sh
python3 captionvoxmobile/scripts/build.py --destination simulator --allow-unavailable-native
```

This diagnostic build previews the interface without the native media libraries. For live audio, build the pinned [Rust runtime](captionvoxmobile/runtime/README.md) and [WebRTC library](captionvoxmobile/native/README.md), configure your Apple signing team and follow the [device build guide](captionvoxmobile/README.md). Sign in with your own eligible ChatGPT account on the iPhone and allow screen sharing. Keep session tokens, signing keys and provisioning profiles outside Git. No API key needs to be pasted into source files.

[Audio capture](captionvoxmobile/Sources/Platform/ScreenCaptureService.swift) · [Session lifecycle](captionvoxmobile/Sources/App/MobileLiveSession.swift) · [Polish overview](README.pl.md)

## License

Original app code is [MIT licensed](LICENSE). The runtime retains [Apache 2.0](captionvoxmobile/runtime/LICENSE-APACHE) and its [NOTICE](captionvoxmobile/runtime/NOTICE). [WebRTC and dependency notices](shared/runtime/native/) apply separately.
