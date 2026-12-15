# Odrzucenie wejścia audio na fizycznym iPhonie

Stan: 8 listopada 2026. Dotyczy własnego mostka CaptionVox, nie katalogu błędów Apple ani OpenAI.

## Dowód z urządzenia

Kod `MEDIA_INPUT_REJECTED` nadaje MobileModel, gdy natywna funkcja przyjmująca PCM zwraca odmowę. W odtworzonym przypadku: 24 kHz mono, nowa porcja 480 próbek (20 ms), kolejka 4560 próbek (190 ms), pojemność 4800 próbek (200 ms). Suma 5040 przekracza limit o 240 próbek, czyli 10 ms.

`input_stale=false`, `late_pacer_frames=0`, Start potwierdzony i wrapper nie był zatrzymany. Odstęp między wywołaniami append wyniósł 0,207 ms. To dowód gęstego dostarczenia do mostka. Nie rozstrzyga, czy zagęszczenie powstało w frameworku, kolejce aplikacji czy przez rozjazd osi czasu. Oryginalne napisy dotarły, ale ostatnia wypowiedź została ucięta. Wynik pozostaje częściowy.

Dowód lokalny: `/private/tmp/cvx-mobile-input-rejection-observed.json`; screenshot `/private/tmp/cvx-iphone-input-rejection-diagnostics.png`.

## Co potwierdzają źródła

- Apple opisuje dostarczanie CMSampleBuffer na wskazaną kolejkę, gdy dane są dostępne. Nie daje w tym materiale gwarancji równomiernego czasu wywołań. [Meet ScreenCaptureKit](https://developer.apple.com/videos/play/wwdc2022/10156/?time=736).
- CoreMedia rozdziela PTS i czas trwania próbek od chwili wykonania callbacku. Oś czasu dźwięku należy porównywać z czasem dostawy. [CMSampleBuffer](https://developer.apple.com/documentation/coremedia/cmsamplebuffer-api).
- `queueDepth` w prezentacji Apple dotyczy puli powierzchni wideo IOSurface. Nie jest ustawieniem naszej kolejki PCM. [Take ScreenCaptureKit to the next level](https://developer.apple.com/videos/play/wwdc2022/10155/).
- PortAudio opisuje przekazywanie danych między wątkami przez ograniczony ring buffer i unikanie blokowania callbacku. Przykład około pół sekundy jest wzorcem ogólnym, nie zaleceniem Apple dla iOS. [Tips_Callbacks](https://github.com/PortAudio/portaudio/wiki/Tips_Callbacks).
- Autorzy RecordKit opisują wykrywanie przerw przez ciągłość PTS i duration. Ich opis dotyczy macOS i nie dowodzi identycznej usterki iOS. [Nonstrict: Handling audio capture gaps](https://nonstrict.eu/blog/2024/handling-audio-capture-gaps-on-macos/).
- Produkcyjny moduł OBS ScreenCaptureKit zachowuje znacznik czasu źródła wraz z liczbą próbek. [Kod OBS](https://github.com/obsproject/obs-studio/blob/master/plugins/mac-capture/mac-sck-common.m).
- Fabian Renn-Giles rozdziela FIFO, domeny zegara i asynchroniczny resampling. Korekcja zegara wymaga dowodu driftu; samo powiększenie kolejki nie naprawi stałego wzrostu zaległości. [Synchronising Clocks, ADC 2021](https://data.audio.dev/talks/2021/synchronising-clocks/slides.pdf).

## Praktyki OpenAI i granice porównania z ChatGPT

Oficjalny przewodnik zaleca WebRTC dla klientów głosowych: audio biegnie ścieżkami mediów, a kanał danych obsługuje tekst i sterowanie. Format jest negocjowany przez SDP. Przechwycony dźwięk telefonu może pełnić rolę wejścia audio użytkownika. To wniosek integracyjny, nie opis prywatnego kodu ChatGPT. [OpenAI WebRTC](https://developers.openai.com/api/docs/guides/voice-webrtc).

OpenAI zaleca zachowywanie fragmentów tekstu oraz oddzielenie ich czasu od odtwarzania. Zakończenie wymaga odebrania potwierdzenia zamknięcia przed zwolnieniem transportu. CaptionVox utrzymuje to rozdzielenie i odwzorowuje semantykę zamknięcia na przypięty protokół Codex v3. Publiczny GPT-Live i ten przypięty protokół nie mają identycznego schematu zdarzeń. [Managing GPT-Live sessions](https://developers.openai.com/api/docs/guides/live-conversations).

Nie znaleziono publicznej specyfikacji pojemności wejściowego FIFO produkcyjnej aplikacji ChatGPT na iPhonie. Kod natywnego voice-host z przypiętego upstream Codex stanowi dodatkowy wzorzec implementacyjny; nie jest dowodem prywatnej architektury ChatGPT iOS. Audyt znalazł przechowywanie najstarszego timestampu i generacji, prealokowane bloki, osobny limit świeżości 1 s i pojemność obliczaną z budżetu pracy. W tym źródle 500 ms oznacza limit opóźnienia przetwarzania, a nie wielkość FIFO. Przykładowa pojemność wychodzi około 789 ms przy 48 kHz i 971 ms przy 24 kHz. Nie kopiujemy tych wartości ani bezpośredniego pakowania Opus do naszego odmiennego mostka WebRTC. Zachowujemy istniejący model, głos, logowanie i protokół, bez automatycznej migracji na inne API.

## Zakres poprawki i jej odbiór

1. Mobilna konfiguracja daje FIFO pojemności 0,5 s, czyli 12000 próbek. Wysyłka nadal zaczyna się natychmiast, bez oczekiwania na wypełnienie bufora. To kontrolowany wybór inżynierski dla zaobserwowanego szczytu ponad 200 ms, nie stała skopiowana z ChatGPT.
2. Limit wieku danych nadal wynosi 1 s. Kolejka pozostaje ograniczona; przekroczenie budżetu jest jawne. Nie pomijamy mowy i nie blokujemy callbacku ponawianiem.
3. Przekazujemy źródłowy PTS do diagnostyki i porównujemy ciągłość z czasem callbacków. Opcjonalne liczniki obserwują zajętość i przepływ danych bez PCM, tekstu ani tokenów.
4. Natywny pacer nadal przekazuje ramki 10 ms, a wyjście ma natychmiastową bramkę Stop. Nie dodajemy przyspieszonego odtwarzania ani zgadywanej korekcji zegara.
5. Warunkiem potwierdzenia jest ponowna próba fizyczna. Zaległość powinna opadać po serii dostaw, tekst obejmować końcówkę, a lektor działać bez pętli. Stały wzrost FIFO wymaga kolejnej diagnozy zamiast dalszego zwiększania pojemności.

## Pierwszy wynik poprawki na urządzeniu

Ponad 70 s obserwacji, trzy odtworzenia próbki, użytkownik potwierdził pełną końcówkę. W 139 odczytanych punktach zajętość wyniosła 0–330 ms, ostatnio 180 ms, bez odrzuceń i z input_stale=false. Różnica osi PTS i liczby dostarczonych próbek wyniosła około -0,707 ms na obserwowanym odcinku. 330 ms przekracza dawną pojemność 200 ms i mieści się w obecnej. To potwierdza przydatność rezerwy w tej próbie, ale nie zastępuje długiego testu ani pomiaru wszystkich chwilowych szczytów.

Dalszy odbiór obejmuje Stop, polskie napisy oraz lektora Sol.
