# Odłączenie wyjścia audio podczas nagrywania

## Diagnoza

Próba na iPhonie 17 z iOS 27.2, 9 listopada 2026: napisy PL→EN działały podczas odtwarzania YouTube. Obrót telefonu do poziomu wystąpił o 13:26:02.540. QuickTime przerwał nagrywanie o 13:26:02.595 z kodem `AVError.mediaChanged (-11809)`. O 13:26:03.153 iOS przekazał CaptionVox `oldDeviceUnavailable`, a aplikacja sama wywołała `stopCapture` o 13:26:03.176.

Dotychczasowy wspólny callback traktował każdą utratę wyjścia jako błąd `audio_route_disconnected`, także w trybach napisów. Ten kod wynika z powiadomienia i mapowania w implementacji, nie z bezpośredniego odczytu pamięci aplikacji. [Wybrane zdarzenia](evidence/audio-route-2026-11-09/diagnosis.json). Pełne logi pozostają lokalnie poza repozytorium.

## Dokumentacja i zakres poprawki

- [Apple: zmiany trasy audio](https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes) oraz [przewodnik audio](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/AudioSessionProgrammingGuide/HandlingAudioHardwareRouteChanges/HandlingAudioHardwareRouteChanges.html): po utracie wyjścia odtwarzacz powinien przejść w pauzę; `override` nie wymaga pauzy. Parametry sprzętowe mogą się zmienić. Podłączenie nowego urządzenia nie jest błędem.
- [Apple: mediaChanged](https://developer.apple.com/documentation/avfoundation/averror-swift.struct/code/mediachanged): nagrywanie zatrzymano, ponieważ zmienił się format źródła. CaptionVox nie może naprawić zapisu pliku przez QuickTime.
- Wniosek dla naszego przepływu: tryby napisów nie odtwarzają lektora, a wejściem jest ScreenCaptureKit, nie odłączony mikrofon. Sama utrata wyjścia nie powinna kończyć napisów. Osobne błędy wejścia nadal kończą sesję.

Koordynator rozróżnia teraz odłączenie wyjścia od pozostałych przerwań. Napisy kontynuują sesję. Lektor zostaje natychmiast wyciszony i po potwierdzonym zamknięciu przechodzi w ręczną pauzę. UI zachowuje konfigurację i pokazuje krótki komunikat z Wznów oraz Zatrzymaj w sześciu językach. Nie ma automatycznego odtwarzania na innym urządzeniu. Obserwatory są przypisane do aktywacji audio, a callback do konkretnej sesji. Spóźnione zdarzenia nie zmieniają nowej sesji ani wyniku Stop. Diagnostyka `AudioRoute` zapisuje wyłącznie stały opis decyzji, bez treści, tokenów i nazw urządzeń.

## Odbiór

Test integracyjny przechodzi przez prawdziwe powiadomienie AVAudioSession, kontroler audio, produkcyjny MobileModel i zasoby bundla. Kontrolowane adaptery zastępują sieć i strumień capture. Red potwierdził niepoprawne zamykanie napisów i błąd zamiast pauzy lektora. Green: trzy testy zaliczone, w tym dalszy odbiór PCM w obu trybach napisów, ręczne wznowienie lektora, odrzucenie starego callbacku, Stop oraz zachowanie prawdziwego błędu capture.

Ukierunkowany test UI zaliczony: komunikat odłączenia i akcje mieszczą się w 24 kombinacjach języka, orientacji i rozmiaru tekstu, na małym ekranie, w jasnym i ciemnym wyglądzie. Kontrole zasobów (24), trzy testy integracyjne runtime oraz build Release zaliczone. Końcowa regresja nadal w toku.

Poprawiony pakiet Full zainstalowano i uruchomiono na iPhonie. Użytkownik po rzeczywistym odtwarzaniu YouTube i obrocie telefonu potwierdził: „Napisy działają po obrocie, bez błędu”. QuickTime nadal zakończył własne nagrywanie przy zmianie orientacji, co jest oddzielnym ograniczeniem zapisu. Fizyczna próba pauzy lektora po odłączeniu wyjścia pozostaje niepotwierdzona; pokrywają ją opisane wyżej testy integracyjne. Wynik symulatora nie zastępuje odsłuchu.
