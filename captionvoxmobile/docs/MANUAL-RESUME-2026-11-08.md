# Ręczne wznowienie po blokadzie ekranu

Zakres rozpoczęty 8 listopada 2026. Aktualny opis produktu pozostaje w [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Ten raport zachowuje dowody zmiany i granice odbioru.

## Decyzja i implementacja

Na życzenie użytkownika usunięto eksperyment automatycznego restartu po odblokowaniu. Zakończenie przechwytywania z `capture_stopped_-3817` wycisza lektora i zamyka bieżącą sesję, zachowując wybory do ręcznego wznowienia. Sam powrót do aplikacji nie rozpoczyna capture, połączenia ani systemowej zgody.

Ekran pokazuje „Blokada ekranu przerywa słuchanie. Wybierz Wznów.”, przyciski Wznów i Zatrzymaj oraz dostęp do Opcji. Komunikat zastępuje wyjście napisów i zablokowane wybory sesji. Przy dużym tekście w poziomie przyciski są ułożone obok komunikatu. Treści i Pomoc zaktualizowano we wszystkich sześciu językach.

Usunięto stan oczekiwania na odblokowanie i obserwatory ochrony danych. Jedynym właścicielem przejścia z systemowego zakończenia capture do pauzy jest `MobileModel`. Kod `-3817` obejmuje też ręczne zakończenie udostępniania, dlatego komunikat opisuje zasadę blokady bez przypisywania konkretnej przyczyny każdemu zdarzeniu.

Wznów korzysta ze zwykłej ścieżki zgody systemowej. Anulowanie zgody pozostawia pauzę, bez ponawiania pytania. Zatrzymaj i wylogowanie usuwają gotowość do wznowienia. Spóźnione callbacki oraz zdarzenia zakończonej epoki nie mogą skasować pauzy lub otworzyć kolejnej sesji. Rzeczywiste błędy i niepotwierdzone zamknięcie pozostają jawne. Nie zmieniono protokołu OpenAI ani ABI bibliotek.

## Cykl jakości

- Red: test braku restartu po odblokowaniu na wcześniejszej implementacji wykazał 3 nieudane asercje, w tym dwa uruchomienia capture zamiast jednego. Dowód: `/private/tmp/cvx-manual-resume-red.xcresult`.
- Green: 42 testy sesji przeszły, w tym trzy kolejne ręczne wznowienia, zachowanie języków i głośności, spóźnione zdarzenia, Stop podczas zamykania, wylogowanie, anulowanie zgody, Lite i prawdziwe błędy. Dowód: `/private/tmp/cvx-manual-resume-scope.xcresult`.
- Pierwszy pomiar UI złapał animację obrotu w połowie. Zrzut i drzewo dostępności potwierdzają transformację ekranu podczas odczytu. Test czeka teraz na dwie identyczne serie granic oraz właściwą orientację. Wymagania pełnej widoczności, dostępności i braku przewijania pozostają bez zmian. Poprzedni wynik pozostaje w tym samym `xcresult`.
- Macierz UI obejmuje 48 kombinacji: 6 języków, 2 wielkości tekstu, napisy lub lektor, pion lub poziom. Macierz przeszła zarówno w biegu zakresowym, jak i w końcowej regresji. Wyniki i hashe są w [readback.json](evidence/manual-resume-2026-11-08/readback.json).

Zrzut z zaliczonej macierzy, największy tekst w poziomie:

![Komunikat o blokadzie ekranu oraz przyciski wznowienia i zatrzymania](evidence/manual-resume-2026-11-08/notice-polish-largest-landscape.png)

## Końcowe kontrole

Zakończono 9 listopada 2026 o 00:14 czasu lokalnego. Po ostatniej zmianie testu UI kod został zamrożony. Pełna regresja Xcode: 74 testy aplikacji oraz 45 testów UI zaliczone, 1 pomiar rzeczywistego modelu jawnie pominięty, 0 niepowodzeń. Czas całego przebiegu: 990,901 s. Dowód: `/private/tmp/cvx-manual-resume-regression.xcresult` oraz [podsumowanie](evidence/manual-resume-2026-11-08/xcode-summary.json).

Dodatkowo: 53 testy Swift Core, 33 testy zasobów Python, 3 zachowane testy integracyjne binarnego runtime, kontrakt lokalizacji, zgodność generowanych zasobów oraz kontrola diffu zaliczone. Runtime nie był przebudowywany, a jego źródła pasują do zachowanego potwierdzenia budowy. Release Full zbudowany i podpis zweryfikowany. Nie wykonywano nowego pomiaru jakości tłumaczeń.

## Granice odbioru

Symulator nie przechwytuje rzeczywistego dźwięku innych aplikacji. Testy kontrolowane sprawdzają stany, UI i granice integracji, nie stanowią potwierdzenia audio po kilku fizycznych blokadach. Pomiar prawdziwego modelu tłumaczącego jest celowo pomijany w zwykłej regresji; prompty nie zostały zmienione.

Pakiet Release Full jest przygotowany i podpisany. Instalacja oraz próba wielokrotnego ręcznego wznowienia na iPhonie wymagają połączenia urządzenia. Bieżący status należy odczytywać z manifestu, a nie z wyników wycofanego [eksperymentu automatycznego wznowienia](LOCK-PAUSE-RESUME-2026-11-08.md).
