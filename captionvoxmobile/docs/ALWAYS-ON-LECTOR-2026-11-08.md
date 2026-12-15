# Stałe przyciszanie tła podczas lektora

Data: 8 listopada 2026. Zmiana zaimplementowana, podpisany Release zainstalowany na iPhonie. Końcowa regresja: **69 testów PASS**. Faktyczny efekt systemowego przyciszania nadal wymaga odsłuchu na urządzeniu.

Aktualny opis zachowania należy do [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Usunięto przełącznik, jego podstronę, stan w modelu i preferencję zapisywaną na urządzeniu. Poprzednie `prioritizeLector: false` nie wyłącza już przyciszania; pozostałe preferencje są zachowane. Głos i suwak głośności lektora pozostają dostępne zgodnie z dotychczasowymi zasadami sesji. Komunikat błędu w 11 językach zaleca ponowny start sesji.

## Weryfikacja

| Zakres | Wynik |
| --- | --- |
| Swift Core | 18 PASS, w tym odczyt dawnych wartości preferencji i brak ich ponownego zapisu |
| Koordynator aplikacji | 20 PASS, w tym przyciszanie po odczycie starego `false`, cisza, gain 0, Pauza, Stop, Wyloguj i spóźnione zdarzenia |
| UIKit/TextKit | 8 PASS |
| Interfejs iOS | 17 PASS: 11 języków, brak przełącznika, rzeczywista zmiana głośności, zachowanie wartości po powrocie, największy tekst i obie orientacje |
| Integracja zasobów | 3 PASS |
| Integracja Rust | 3 PASS |
| Konwersja PCM | PASS |
| Zasoby i lokalizacje | PASS: 67 kluczy w 11 językach, 104 warianty promptów, odczyt skompilowanych tłumaczeń Release |
| Release i podpis | PASS |
| Instalacja na iPhonie | PASS, potwierdzony wynik CoreDevice |
| Automatyczne uruchomienie na iPhonie | NIE WYKONANO: iPhone był zablokowany; instalacja zakończyła się sukcesem. |

Zrzuty ustawień i głośności przy największym tekście obejrzano wizualnie. Suwak pozostaje dostępny bez przewijania. Wszystkie niezwiązane zmiany poza captionvoxmobile zachowane; status porównano z zapisem początkowym. Nie zmieniono publicznego ABI bibliotek ani protokołu OpenAI.

## Red, korekta pomiaru i green

Nowy test Core wykazał ponowny zapis usuniętej preferencji. Nowy test modelu wykazał brak przyciszania po odczycie starego `false`, a test UI wykazał nadal istniejący przełącznik. Logi: `cvx-always-priority-core-red.log`, `cvx-always-priority-xcode-red.log`.

Pierwsza pełna regresja miała jedną niepoprawną asercję nowego testu: wymóg 44 pt dla przycisków przypisano ramce dostępności natywnego Slidera, która ma 31 pt. Produkcyjny suwak nie został zmniejszony i nadal ma `.frame(minHeight: 44)`. Wymóg 44 pt przeniesiono na przycisk wejścia do głośności. Zachowano kontrole widoczności, osiągalności, położenia, aktywności oraz rzeczywistej zmiany wartości suwaka. Poprawiony test przeszedł osobno w obu orientacjach, po czym ponowiono pełną regresję. Stary log `cvx-always-priority-xcode-final.log` i xcresult zachowano; aktualny wynik jest w `cvx-always-priority-xcode-final-v3.log`.

Drugi pełny przebieg ujawnił błąd synchronizacji tego samego testu: tap Opcji 0,01 s po zmianie orientacji nie otwierał nawigacji. Zrzut i hierarchia dostępności potwierdziły pozostanie na ekranie Na żywo. Test statycznych orientacji ustawia teraz orientację przed uruchomieniem hosta, oczekuje właściwych proporcji okna i widocznego przycisku, a po pojedynczym tapie potwierdza ekran Opcji przed paginacją. Nie dodano ponawiania tapów ani opóźnień o stałym czasie. Zachowano log `cvx-always-priority-xcode-final-v2.log`; poprawiony zakres ma log `cvx-always-priority-ax-green-v2.log`.

## Granice odbioru

Testy z kontrolowanymi portami sprawdzają decyzje i zabezpieczenia aplikacji. Nie potwierdzają słyszalnej siły duckingu, przywrócenia głośności w każdej aplikacji źródłowej ani ciągłego odtwarzania. Te bramki pozostają otwarte zgodnie z [raportem audio](AUDIO-PRIORITY-2026-11-08.md). Samo usunięcie ustawienia nie zmienia mechanizmu iOS.

Pełne dowody, hashe źródeł i artefaktu: [VALIDATION.json](VALIDATION.json). Poprzedni stan zachowano w [snapshotcie](validation/2026-11-08-before-always-on-lector-priority.json).
