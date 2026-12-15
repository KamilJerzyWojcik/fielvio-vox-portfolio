# Wykonalność techniczna

Stan wiedzy: 8 listopada 2026. Odczyt dokumentacji i źródeł nie jest testem audio na urządzeniu.

## Co potwierdzono

| Obszar | Dowód | Wniosek |
| --- | --- | --- |
| Przechwytywanie na iPhone | Oficjalny sample Apple „Capturing screen content on iOS”, minimum iOS 27 | ScreenCaptureKit obsługuje pełny ekran przez systemowy picker. |
| Tło | Sample Apple deklaruje `UIBackgroundModes = screen-capture` dla pełnego ekranu | Framework ma właściwą ścieżkę przechwytywania po przejściu do innej aplikacji. |
| Audio własnego procesu | Nagłówki iPhoneOS27.2 SDK: `capturesAudio` i `excludesCurrentProcessAudio` są dostępne od iOS 27 | Wykluczenie lektora jest prawidłową konfiguracją, ale trzeba je sprawdzić fizycznie. |
| Podproces CLI | Apple DTS stwierdza, że aplikacje iOS nie mogą tworzyć procesów potomnych | Nie przenosimy sposobu uruchamiania `codex app-server` z macOS. |
| Biblioteka Rust | Przypięty fork ma publiczny `RealtimeCallClient` i klienta sideband | Istnieje wąski punkt wyjścia do portu in-process. Nie jest to dowód kompilowalności całości. |
| WebRTC | ABI C CaptionVox rozdziela PCM od sterowania i nie wymaga AppKit | Można współdzielić źródła protokołu i mediów, ale potrzebny jest nowy build iOS. |

## Ważne ograniczenia

- „Dowolna aplikacja” nie jest obietnicą kompatybilności. Niektóre aplikacje i materiały chronione blokują przechwytywanie. Wtedy aplikacja ma pokazać stan bez sygnału lub błąd, a nie omijać blokadę.
- Pełnoekranowy picker nie daje macOS-owego katalogu procesów i PID. Interfejs mobilny nie powinien udawać wyboru pojedynczej aplikacji przez desktopowy tap CoreAudio.
- Powrót do CaptionVox może zatrzymać film w aplikacji źródłowej. Zależy to od obsługi odtwarzania w tle lub PiP przez tę aplikację.
- `excludesCurrentProcessAudio` eliminuje własny proces z przechwytywania cyfrowego. Nie stanowi mechanizmu eliminacji sprzężenia przez mikrofon. Mikrofon nie jest wejściem tego produktu.
- Domyślny backend WebRTC na iOS może aktywować `PlayAndRecord/VoiceChat`. Port wymaga modułu wyłącznie odtwarzającego, bez aktywnego fizycznego wejścia.
- Obecna biblioteka desktopowa ma platformę Mach-O `MACOS`. Samo podpisanie jej certyfikatem iOS nie zmienia platformy. Wymagane są slice’y iOS device oraz Simulator.
- Przypięty fork zawiera własne rozszerzenia Stella. Nie należy zastępować go dowolną wersją stock Codex ani deklarować zgodności wyłącznie na podstawie numeru upstream.
- Oficjalny Sign in with ChatGPT dla aplikacji open-source nie jest sam w sobie uprawnieniem do audio Live. Wybrany przepływ i dostęp modelu wymagają rzeczywistej walidacji. Brak dostępu zatrzymuje badanie, bez automatycznej zmiany dostawcy lub rozliczeń.
- App Review ogranicza wykonywanie pobieranego kodu i wykorzystanie usług tła. Biblioteka Rust nie znosi tych ograniczeń. Akceptacja w App Store nie została potwierdzona.

## Przypięty runtime

Źródłem rewizji i hashy pozostaje `Szept/runtime/source-manifest.json`. W chwili rozpoczęcia portu wskazuje upstream `d27764b82f7118f674371e6d6e76271d9d606edb` oraz fork `0.160.1-stella.1` z patchami voice i izolacji hosta. Minimalny port nie powinien linkować całego `core/app-server` z narzędziami. Nawet zależności typu leaf trzeba sprawdzić dla targetu iOS.

Tokenów nie przenosimy przez pliki desktopowego profilu. Własne logowanie iPhone, odświeżanie i Keychain stanowią osobną bramkę odbioru.

## Źródła pierwotne

- [Apple: Capturing screen content on iOS](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-on-ios)
- [Apple: ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit)
- [Apple: background execution modes](https://developer.apple.com/documentation/xcode/configuring-background-execution-modes)
- [Apple: excludesCurrentProcessAudio](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/excludescurrentprocessaudio)
- [Apple: duckOthers](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers), z zaleceniem tylko krótkotrwałego użycia
- [Apple DTS: procesy potomne w iOS](https://developer.apple.com/forums/thread/747499)
- [Apple: ograniczenia nagrywania ekranu](https://support.apple.com/guide/iphone/iph52f6e1987/ios)
- [Apple: App Review, software requirements](https://developer.apple.com/app-store/review/guidelines/#software-requirements)
- [OpenAI: źródło przypiętego Codex](https://github.com/openai/codex/tree/d27764b82f7118f674371e6d6e76271d9d606edb)
- [OpenAI: Sign in with ChatGPT, ograniczenia preview](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)
- [WebRTC: platformowy ADM](https://webrtc.googlesource.com/src/+/refs/heads/main/modules/audio_device/audio_device_impl.cc)
- [WebRTC: domyślna konfiguracja sesji iOS](https://webrtc.googlesource.com/src/+/refs/heads/main/sdk/objc/components/audio/RTCAudioSessionConfiguration.m)

Źródła WebRTC `main` służą do identyfikacji ryzyka. Nie zastępują weryfikacji zachowania rewizji przypiętej w projekcie.
