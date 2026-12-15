# Priorytet lektora: źródła i granice odbioru

Data: 8 listopada 2026. Użytkownik chce lepiej słyszeć tłumaczenie ponad oryginałem i sterować tym w Opcjach. Opis bieżącego zachowania należy do [APP-BEHAVIOR.md](../APP-BEHAVIOR.md); wyniki prób należą do [raportu UI](UI-REDESIGN-2026-11-08.md) i [VALIDATION.json](VALIDATION.json).

> Poniższa decyzja implementacyjna opisuje pierwotny prototyp z przełącznikiem. Późniejszą zmianę na stałe przyciszanie podczas lektora, bez ustawienia użytkownika, opisują [APP-BEHAVIOR.md](../APP-BEHAVIOR.md) i [odbiór zmiany](ALWAYS-ON-LECTOR-2026-11-08.md). Źródła i ograniczenia systemowego duckingu pozostają aktualne.

## Ustalenia z dokumentacji

Apple udostępnia `AVAudioSession.CategoryOptions.duckOthers`: system ścisza inne sesje audio, zachowując mieszanie. Efekt jest związany z aktywnością sesji, a nie automatycznie z obecnością mowy w buforze. Apple opisuje krótkie, czasowe użycie i zaleca ograniczenie do kilku sekund. Nie udostępnia tym API osobnego poziomu głośności każdej aplikacji ani ustalonego balansu głos/oryginał. [Apple: duckOthers](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers).

Zmiana kategorii aktywnej sesji jest dozwolona, ale może zmienić trasę audio. Dokumentacja nie gwarantuje płynnego przywrócenia głośności po samym usunięciu opcji `duckOthers`. Udokumentowany koniec ściszania to deaktywacja sesji. Deaktywowanie sesji z pracującymi obiektami audio może je zatrzymać i zwrócić `isBusy`. [Apple: setCategory](https://developer.apple.com/documentation/avfaudio/avaudiosession/setcategory(_:)), [Apple: setActive](https://developer.apple.com/documentation/avfaudio/avaudiosession/setactive(_:options:)), [Apple: QA1631](https://developer.apple.com/library/archive/qa/qa1631/_index.html).

Opcja `interruptSpokenAudioAndMixWithOthers` może zatrzymać źródłowy podcast. Nie odpowiada zadaniu ciągłego przechwytywania jego treści. Samo ustawienie trybu `spokenAudio` lub `voicePrompt` nie jest udokumentowanym wzmacniaczem lektora. [Apple: interruptSpokenAudioAndMixWithOthers](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/interruptspokenaudioandmixwithothers), [Apple: spokenAudio](https://developer.apple.com/documentation/avfaudio/avaudiosession/mode-swift.struct/spokenaudio), [Apple: voicePrompt](https://developer.apple.com/documentation/avfaudio/avaudiosession/mode-swift.struct/voiceprompt).

ScreenCaptureKit potwierdza wykluczanie dźwięku własnego procesu, ale dokumentacja tej opcji nie rozstrzyga, czy systemowe ściszanie innych aplikacji zmienia poziom przechwytywanego PCM. Nie wolno przedstawiać tego jako potwierdzonego wejścia sprzed miksowania. [Apple: excludesCurrentProcessAudio](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/excludescurrentprocessaudio).

## Wnioski praktyków

Igor Kulman pokazuje własne użycie duckingu z `AVAudioPlayer` i sprzątanie zarówno po zakończeniu odtwarzania, jak i po błędzie. Nie jest to próba RemoteIO ani ScreenCaptureKit, ale potwierdza znaczenie wszystkich ścieżek zakończenia. [Igor Kulman: Correctly playing audio in iOS apps](https://blog.kulman.sk/correctly-playing-audio-in-ios-apps/).

Matt Neuburg opisuje konieczność deaktywacji dla natychmiastowego przywrócenia tła. To historyczny materiał z iOS 6, przydatny jako ostrzeżenie, nie dowód zachowania iOS 27.2. [Programming iOS 6, rozdział 27](https://www.apeth.com/iOSBook/ch27.html).

## Decyzja implementacyjna

Najmniejsza zmiana zachowuje odtwarzanie `.playback`, tryb `.default` i `.mixWithOthers`. Opcja produktu „Wyraźniejszy lektor” prosi o `duckOthers` podczas rzeczywistego odtwarzania lektora i usuwa tę prośbę po ciszy. Sterowanie opiera się na istniejących licznikach wyrenderowanego PCM, a nie na zakończeniu transkrypcji lub odpowiedzi serwera. Obsługa sesji audio pozostaje w jednym kontrolerze, poza callbackiem czasu rzeczywistego.

Nie zmienia się publiczny ABI bibliotek, protokół OpenAI, mikrofon ani poziom PCM wysyłanego celowo przez aplikację do modelu. To ostatnie nie oznacza potwierdzenia niezmienionego poziomu wejścia samego ScreenCaptureKit. Nie deaktywujemy i nie uruchamiamy RemoteIO przy każdej krótkiej przerwie. Domknięcie całej sesji nadal kończy renderer i deaktywuje sesję audio.

Ten wybór jest prototypem wymagającym odsłuchu na urządzeniu. Długa, nieprzerwana wypowiedź wykracza poza krótki wzorzec duckingu opisany przez Apple i wymaga osobnego odbioru. Nie obiecujemy określonej różnicy decybeli ani tego, że lektor będzie głośniejszy od każdego możliwego źródła.

## Wymagany odbiór fizyczny

- Źródło nadal gra, napisy zachowują sens, a lektor nie jest przerywany podczas dodawania i usuwania duckingu.
- Słychać obniżenie tła podczas lektora i jego powrót po wypowiedzi, wyłączeniu opcji, wyciszeniu lektora, Pauzie, Stop i Wyloguj.
- Sam sukces `setCategory` lub odczyt `categoryOptions` nie zalicza odsłuchu przywrócenia tła.
- Osobne próby pozostają potrzebne dla podcastów, muzyki, różnych odtwarzaczy, Bluetooth, długich wypowiedzi, przerwań systemowych i porównania poziomu wejściowego PCM.

Jeśli aktywna zmiana opcji nie przywraca tła lub zatrzymuje źródło, tej ścieżki nie można uznać za odebraną. Wymaga poprawki lub wycofania ustawienia przed publikacją.
