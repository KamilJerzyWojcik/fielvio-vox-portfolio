# Audio innych aplikacji po blokadzie: weryfikacja rozwiązań

Data sprawdzenia: 8 listopada 2026. Zakres: iOS 27.2, natywna aplikacja YouTube jako źródło, lektor CaptionVox. [Dowód z telefonu](SCREEN-LOCK-2026-11-08.md) potwierdził zatrzymanie strumienia przez obsługę blokady w systemie. Celem badania jest ciągłe otrzymywanie nowych próbek źródła, a nie samo utrzymanie połączenia lub odtwarzanie już zbuforowanego tłumaczenia.

## Wynik badania

Nie znaleziono potwierdzonej drogi przez publiczne API, która zachowuje wymagane źródło z innej aplikacji przy prawdziwej blokadzie telefonu. Poniższe wyniki nie są twierdzeniem o wszystkich przyszłych wersjach iOS. Brak wskazania funkcji w dokumentacji został zestawiony z aktualnymi nagłówkami SDK oraz konkretnym pomiarem urządzenia.

| Rozważana droga | Ustalenie i decyzja |
| --- | --- |
| ScreenCaptureKit z wyjściem tylko audio | CaptionVox już używa `capturesAudio`, wyklucza własny proces i rejestruje wyłącznie `.audio`. Mimo tego system zakończył stream przy blokadzie. Nie znaleziono publicznej opcji pozwalającej utrzymać go po blokadzie w nagłówkach SDK 27.2. |
| Tryby `audio`, `screen-capture` oraz `AVAudioSession.playback` | Są obecne w sprawdzonym pakiecie. Pozwalają na odpowiednie działanie w tle, ale nie zmieniły zaobserwowanej decyzji systemu o zakończeniu capture. |
| ReplayKit Broadcast Upload Extension | Tencent dokumentuje automatyczne zakończenie przechwytywania po blokadzie. Nie ma podstaw do dodawania rozszerzenia jako naprawy. Dokument Tencent opisuje starszy ReplayKit; nie jest samodzielnym dowodem zachowania ScreenCaptureKit 27.2. |
| Core Audio process tap | Nagłówek `AudioHardwareTapping.h` SDK macOS 27.2 deklaruje `AudioHardwareCreateProcessTap` jako `API_UNAVAILABLE(ios, watchos, tvos)`. Nagłówki publicznego CoreAudio w SDK iPhoneOS 27.2 nie udostępniają tego interfejsu. Nie przenosić rozwiązania macOS na iOS. |
| Ponowne uruchamianie po `userStopped` | Apple zaleca traktować ten kod jako intencjonalne zakończenie. Nie ma potwierdzenia, że restart dostarczy dźwięk pod blokadą; nie dodano pętli restartów ani ignorowania Stop. |
| Utrzymanie sieci, mikrofon albo ciche audio | Nie przywraca źródłowego strumienia zamkniętego przez ScreenCaptureKit. Zmiana sposobu zbierania dźwięku na mikrofon nie spełnia warunku cyfrowego audio z innej aplikacji. |

## Źródła producentów i praktyków

1. [Apple: Capturing screen content on iOS](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-on-ios). Opisuje przechwytywanie całego ekranu w tle i konfigurację `screen-capture`. Nie obiecuje działania po zablokowaniu urządzenia.
2. [Apple: Configuring your app for media playback](https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback). Potwierdza odtwarzanie po blokadzie przez właściwą kategorię i tryb audio. Dotyczy wyjścia, nie gwarantuje dalszego dostępu do dźwięku innych aplikacji.
3. [Tencent Cloud: Publishing from Screen, FAQ 1](https://www.tencentcloud.com/document/product/1071/50585). Autor SDK opisuje zakończenie screen recording po blokadzie i callback `broadcastFinished`. Strona oznaczona aktualizacją 13 stycznia 2024; wniosek ograniczono do ReplayKit.
4. [LiveKit: iOS Screen Sharing](https://github.com/livekit/client-sdk-swift/blob/main/Docs/ios-screen-sharing.md). Aktualna instrukcja implementatora SDK rozdziela ScreenCaptureKit na iOS 27+, ReplayKit Broadcast Extension i przechwytywanie własnej aplikacji. Wspiera wybór obecnej architektury; nie stanowi dowodu obejścia blokady.
5. [Apple: Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps). Przykład dla macOS. Dostępność iOS rozstrzygnięto również przez publiczne nagłówki używanego SDK.
6. [Apple: SCStreamError.Code.userStopped](https://developer.apple.com/documentation/screencapturekit/scstreamerror/code/userstopped). Zalecana obsługa intencjonalnego zakończenia.
7. [Apple: isIdleTimerDisabled](https://developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled). Steruje automatycznym usypianiem, nie jest trybem działania za ekranem blokady. Apple zaleca ograniczać jego użycie do rzeczywistej potrzeby i przywracać zwykłe zachowanie po jej ustaniu.

## Możliwa zmiana sposobu użycia, jeszcze niezaimplementowana

Przedstawiono użytkownikowi wariant ciemnego ekranu słuchania w CaptionVox: aplikacja pozostaje na pierwszym planie, telefon jest odblokowany, źródło musi nadal grać w tle, a ręczna blokada nadal kończy capture. Taki wariant wymaga świadomej decyzji użytkownika i rzeczywistego testu z YouTube. Nie jest przedstawiany jako realizacja wymagania prawdziwie wygaszonego, zablokowanego telefonu.

Druga architektura, własny odtwarzacz plików lub dozwolonych strumieni w CaptionVox, mogłaby dostarczać własne audio bez przechwytywania ekranu. Wykracza poza obecny moduł Na żywo i warunek korzystania z osobnej aplikacji YouTube. Nie została wdrożona ani zmierzona.

Nie zmieniono mechanizmu przechwytywania ani nie ogłoszono naprawy na podstawie samego researchu.
