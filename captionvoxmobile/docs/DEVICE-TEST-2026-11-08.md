# Test fizycznego iPhone’a, 8 listopada 2026

## Przygotowanie

| Etap | Wynik | Dowód |
| --- | --- | --- |
| Urządzenie | PASS | Fizyczny iPhone 17, nazwa iPhone KW, przewodowo sparowany. |
| Stan początkowy | ZABLOKOWANE | iOS 26.6.2, Developer Mode wyłączony. Zachowany etap przed aktualizacją. |
| Po aktualizacji | PASS | iOS 27.2, Developer Mode enabled odczytane przez CoreDevice. |
| Podpis i profil | PASS | iOS App Development obejmuje ten telefon; codesign --verify --deep --strict. |
| Instalacja i uruchomienie | PASS | CoreDevice potwierdził CaptionVox 0.1.0 (1), pl.fielvio.captionvoxmobile. |
| Własne logowanie ChatGPT | PASS | Użytkownik zalogował się na telefonie. Pojawił się działający Start; sesje faktycznie otrzymały tekst i audio. |
| Logowanie po restarcie aplikacji | PASS | Po zakończeniu testów uruchomienie bez diagnostyki zachowało zalogowanie, widoczny przycisk Wyloguj się. |

## Wykryta usterka i naprawa

Pierwsza próba dostarczyła angielskie napisy, ale skończyła się MEDIA_INPUT_REJECTED i ucięciem końcówki. Powtórka z diagnostyką ustaliła 4560 oczekujących + 480 nowych próbek przy pojemności 4800: przepełnienie o 10 ms. Wiek danych był poprawny, pacer bez spóźnień. [Badanie dokumentacji i kodu OpenAI oraz decyzja](AUDIO-INPUT-RESEARCH.md).

Mobilne FIFO zwiększono z 200 do 500 ms, zachowując maksymalny wiek 1 s, natychmiastowe rozpoczęcie wysyłki i jawne odrzucenie po przekroczeniu budżetu. Dodano pomiar PTS i opcjonalne liczniki, bez PCM, tekstu i tokenów. Nie zmieniono modelu, głosu, logowania ani protokołu.

## Próby po poprawce

Źródło: lokalna, syntetyczna Samantha en_US odtwarzana w Safari. 15,700 s, dwie frazy i 5 s ciszy. M4A SHA-256: d6593fd991cf6432cac2f5848ddc1def1e0e7ad433b2fb0381760f200dc10764.

| Próba | Wynik | Dowód i zakres |
| --- | --- | --- |
| Oryginalne napisy EN | PASS | Użytkownik potwierdził trzy pełne odtworzenia, także końcówkę twenty-four, not forty-two. |
| Polskie napisy EN→PL | PASS | Użytkownik potwierdził pełny tekst. Screenshot po lektorze również pokazuje 30 nie 13, wtorek 9:15, trzy dokumenty, 24 nie 42. |
| Lektor, wybrany Sol | PASS MANUALNY | Użytkownik potwierdził polski głos i brak zapętlenia. Nie jest to pomiar tożsamości głosu ani test wszystkich głosów. |
| Stop podczas wypowiedzi | PASS MANUALNY + LICZNIKI | Użytkownik potwierdził natychmiastowe wyciszenie bez powrotu głosu i bez błędu. Screenshot: Sesja zakończona. Każda kolejka zeszła do 0, accepted=sent, output_muted=true. |
| Przejście Safari/CaptionVox | PASS W TEJ PRÓBIE | Dźwięk Safari był przechwytywany podczas pracy CaptionVox w tle. Nie testowano wszystkich odtwarzaczy. |

| Sesja | Punkty diagnostyczne | Ostatni czas od utworzenia | Największa obserwowana kolejka | Różnica osi PTS/liczby próbek |
| --- | --- | --- | --- | --- |
| Oryginał, trzy odtworzenia | 152 | 77,52 s | 330 ms | -0,773 ms |
| Napisy EN→PL | 60 | 30,60 s | 200 ms | -0,285 ms |
| Lektor EN→PL | 70 | 35,70 s | 140 ms | -0,293 ms |

Po poprawce brak zarejestrowanych odrzuceń i przeterminowanych danych. Pomiary okresowe nie gwarantują uchwycenia chwilowego maksimum. Próby są krótkie; nie są odbiorem 30 minut, wszystkich języków, źródeł, Bluetooth ani rozmów telefonicznych. Pauza/wznowienie, odświeżanie tokenu i wylogowanie pozostają do testu fizycznego.

## Regresja i artefakty

PASS: 25 testów Swift, 18 Rust, 7 polityki zasobów i 3 UI w symulatorze, łącznie 53 testy programowe. Ponadto konwersja PCM, generator zasobów i podpisany build urządzenia.

- [Manifest, hashe źródeł i wyniki liczbowe](VALIDATION.json).
- [Zachowany raport sprzed poprawki](validation/2026-11-08-before-audio-burst-fix.json).
- Log fizyczny: /private/tmp/cvx-mobile-device-burst-fix-console.log.
- Zrzut wyniku i zakończenia: /private/tmp/cvx-iphone-lector-stopped.png.
- Źródłowy błąd: /private/tmp/cvx-iphone-input-rejection-diagnostics.png.

Aplikacja została ponownie uruchomiona bez testowej flagi diagnostycznej. Serwer próbki wyłączono. Bieżąca sesja nie przechwytuje audio.

## Zainstalowany pakiet

Ścieżka: `/private/tmp/cvx-mobile-signed-device/Build/Products/Debug-iphoneos/CaptionVoxMobile.app`.

SHA-256 executable: `adf9f589b1b6c1a0ecee0c632513f9dcc15027fafc246855eda6b5b07e173b2f`.

SHA-256 kodu Swift/native: `17c8db24b0f85bf6063cc6217d999fd4356ca7fad38964ba9dd24b2c89db9ad6`.
