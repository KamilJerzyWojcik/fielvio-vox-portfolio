# Instrukcja obsługi i polityka prywatności

Aktualne zachowanie opisuje [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Ten raport dotyczy zmiany z 9 listopada 2026.

W Opcjach rozdzielono tekstową Politykę prywatności oraz Instrukcję obsługi. Instrukcja zachowuje pięć tematów i istniejące ilustracje. Natywne strony przesuwają całą kartę; gest jest interaktywny, a strzałki używają animacji przejścia. Kod produkcyjny odczytuje systemowe ograniczenie ruchu. Polityka jest pionowo przewijanym tekstem, z dostępnymi nagłówkami, kontaktem i odnośnikiem do OpenAI. Wszystkie nowe treści mają sześć wersji językowych.

## Podstawa treści

Opis przechwytywania i lokalnego przechowywania oparto na implementacji MobileModel, CredentialStore, DailyUsageStore i runtime. Nie zmieniono sposobu przetwarzania danych. Zasady wykorzystania i przechowywania po stronie dostawcy pozostają opisane w [polityce prywatności OpenAI](https://openai.com/policies/privacy-policy/) i jej [wersji europejskiej](https://openai.com/policies/eu-privacy-policy/). Ekran nie obiecuje braku retencji przez OpenAI ani usunięcia konta przy lokalnym wylogowaniu.

Mechanizm przewijania wykorzystuje [PageTabViewStyle SwiftUI](https://developer.apple.com/documentation/swiftui/pagetabviewstyle). Rozdziela ruch kart od dotychczasowego gestu stron menu Opcji i Lite.

## Weryfikacja

Red: brak osobnej pozycji polityki i brak widoku umożliwiającego rzeczywiste przesunięcie stron potwierdziły test UI i integracja UIKit/SwiftUI. Wynik: `/private/tmp/cvx-guide-privacy-red.xcresult`. Pierwszy build zakresu wykazał niemodyfikowalność publicznego klucza odczytu Reduce Motion; w osobnym hoście testowym zastosowano setter środowiska udostępniony przez bieżący SDK. Aplikacja produkcyjna korzysta wyłącznie z systemowej wartości, bez przełącznika testowego.

Zielone zakresy: integracja przesunięcia nagłówka i treści oraz nawigacji (3 PASS), podstawowe nowe ścieżki UI (3 PASS), sześć języków na małym ekranie przy dwóch rozmiarach tekstu i obu orientacjach, duży tekst instrukcji, menu Opcji i powrót (5 PASS). Rzeczywiste UILabel w hostowanej instrukcji przesunęły się o tę samą odległość równą 30% szerokości strony.

Próba szybkich trzech kliknięć początkowo odczytała poprzedni tytuł w trakcie przejścia. Zachowane drzewo UI w `/private/tmp/cvx-guide-privacy-final-scope.xcresult` pokazało następnie prawidłową kartę 4 i jej treść. Test doprecyzowano o oczekiwanie na końcowy tytuł, bez ponawiania kliknięć ani zmiany kodu produkcyjnego. Kontrola obrotu zachowuje temat, po powrocie do pionu gest przechodzi do poprzedniego tematu. Zakres: 2 PASS, `/private/tmp/cvx-guide-privacy-settled.xcresult`. Zrzuty w macierzy oczekują też na powrót karty do docelowej pozycji. Pomocnik Opcji sprawdza istnienie wiersza przed jego dostępnością, aby nie czekać na nieobecne wiersze innych stron; asercje dostępności pozostają zachowane.

Zrzuty [Opcji](evidence/guide-privacy-2026-11-09/options.png), [polityki](evidence/guide-privacy-2026-11-09/privacy-document.png), [kontaktu](evidence/guide-privacy-2026-11-09/privacy-contact.png), [instrukcji w pionie](evidence/guide-privacy-2026-11-09/guide-portrait.png) i [wybranego tematu po obrocie](evidence/guide-privacy-2026-11-09/guide-landscape-current-topic.png) pochodzą z rzeczywistych współdzielonych widoków w izolowanym hoście. Zrzuty zostały sprawdzone wizualnie. Nie są dowodem prawdziwej sesji audio.

Kontrole zasobów: 24 integracje PASS, kontrakt 98 kluczy w 6 językach PASS, 134 warianty promptów zgodne. Core build PASS. Trzy kontrolowane testy Rust PASS z istniejącego pliku wykonywalnego; źródła biblioteki nadal odpowiadają jej receipt. Pierwszy pakiet Release Full, przed poprawką pomiaru akapitów, miał hash `32b23ddaa3bcc5b58aaed3e17be8c7e0737c1bf6985885a6fc7469da04f80f9e`. Nie jest końcowym pakietem tego zadania.

Pierwsza pełna regresja ujawniła dopiero w kontroli obrazu ucięte słowo w małym układzie poziomym. Zestaw automatyczny odczytywał pełną etykietę dostępności, co nie dowodziło widoczności wszystkich glifów. Jeden fragment regresji zakończył się 16 PASS, pozostałe dwa zatrzymano przy 14 PASS + 1 SKIP i 17 PASS. Kody wyjścia 73 oznaczają przerwanie przez agenta, a nie zaliczenie. Wyniki zachowano w `/private/tmp/cvx-guide-privacy-regression-{1,2,3}.xcresult`; zamrożone wejścia nie zmieniły się podczas biegu.

Nowy test integrujący rzeczywisty UILabel i SwiftUI odtworzył problem: szerokość końcowa 368,667 pt, wysokość przydzielona 61 pt, potrzebna 81,333 pt. Ramka została zaokrąglona do siatki pikseli po pomiarze szerszej propozycji. Wspólny `MobileTextPagination.fittedSize` mierzy teraz szerokość zaokrągloną w dół do pełnego punktu. Korzystają z niego zarówno podział stron, jak i renderer `MobileInformationText`, również w Lite. Red: `/private/tmp/cvx-guide-privacy-text-red.xcresult`. Green: 2 integracje + 3 testy UI PASS, `/private/tmp/cvx-guide-privacy-text-green.xcresult`. Testy zachowano w repozytorium.

Ponowna końcowa regresja obejmuje wszystkie 55 testów UI i 13 prób targetu integracyjnego aplikacji. Jest podzielona na trzy izolowane symulatory z tym samym pakietem build-for-testing i ponownie zamrożonym kodem. Wynik: 67 PASS (55 UI i 12 integracji aplikacji), 1 celowy SKIP rzeczywistej usługi, 0 FAIL. Wszystkie trzy części zakończyły się kodem 0. Pokrycie identyfikatorów testów UI odpowiada całemu bieżącemu zestawowi, bez pominięć i duplikatów. Czas równoległej regresji: 1343 s. Hashe wszystkich 92 zamrożonych plików pozostały zgodne. [Końcowy wynik](evidence/guide-privacy-2026-11-09/regression-v2.json). Testy obejmują UI i integrację rzeczywistych komponentów; nie przywracają usuniętych testów jednostkowych.


## Końcowy pakiet i odbiór wizualny

Dodatkowy test UI sprawdza pełną treść, wysokość potrzebną do narysowania wszystkich wierszy i powrót na pierwszą kartę po przesunięciu. Wynik: 1 PASS, `/private/tmp/cvx-guide-privacy-text-ui.xcresult`. [Końcowy zrzut małego ekranu](evidence/guide-privacy-2026-11-09/guide-small-landscape-complete-paragraph.png) pokazuje całe zdanie, w tym słowo „językami.”, wcześniej ucięte. Obraz został sprawdzony wizualnie.

Końcowy Release Full ma hash pliku wykonywalnego `12a09b9091dac90649479252943bcd2dec0146466f50742d934360fe4667b32c`. Build i ścisła weryfikacja podpisu przeszły. Pakiet został zainstalowany na iPhonie z zachowaniem danych; niezależny odczyt potwierdził nowy adres instalacji i nazwę CaptionVox. [Potwierdzenie instalacji](evidence/guide-privacy-2026-11-09/device-installation-v2.json). Telefon pozostaje zablokowany, dlatego uruchomienie tej wersji i fizyczny odbiór nie są jeszcze potwierdzone. Sesji audio nie uruchamiano.

Dwa tymczasowe symulatory utworzone dla regresji zostały usunięte. Dotychczasowy symulator i artefakty testów zachowano.
