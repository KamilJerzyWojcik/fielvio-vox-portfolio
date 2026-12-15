# Odbiór CaptionVox Mobile

Data rozpoczęcia: 8 listopada 2026. To raport częściowy, aktualizowany po wykonaniu odpowiednich kontroli. Nie potwierdza gotowości do publikacji.

## Status sprawdzeń lokalizacji i zasobów

| Kontrola | Wynik | Dowód |
| --- | --- | --- |
| Generator odmawia braku wyników | PASS | Pierwsze `python3 scripts/generate_resources.py --check` zakończyło się odmową dla brakujących languages.json i prompts.json. |
| Kompletny rejestr i lokalizacje | PASS | Generator sprawdził identyczny zbiór języków w 61 kluczach UI i w rejestrze produktu. 11 języków, bez sv. |
| Eksport domyślnych promptów | PASS | 104 warianty z LiveSpec: 12 języków wejścia napisów oryginalnych (Auto + 11 języków), 20 par tłumaczenia w dwóch trybach oraz dwa style głosu. |
| Zgodność wyborów i placeholderów | PASS | Wszystkie 104 warianty są odrębne i nie zawierają nierozwiązanych placeholderów. Pary mają angielski po jednej stronie. |
| Odmowa starego artefaktu | PASS | Kontrola w oddzielnym katalogu odrzuciła zmieniony prompts.json. Źródłowe zasoby pozostały bez zmian. |
| Kompilacja katalogu String Catalog | PASS | `xcrun xcstringstool compile Resources/Localizable.xcstrings` wygenerował zasoby dla 11 języków. |
| Odczyt promptów w aplikacji | PASS | Swift odczytał faktyczny bundle: 104 warianty i 11 języków. UI uruchamia się bez błędu zasobów. |
| UI wszystkich języków, VoiceOver i Dynamic Type | NOT_RUN | Zautomatyzowane testy dotyczą polskiego UI. Ogląd ekranów PL/EN/DE nie zastępuje pełnego odbioru 11 języków, VoiceOver i Dynamic Type. |

## Końcowa regresja lokalna, 8 listopada 2026

Środowisko: Xcode 27.2, SDK iOS 27.2, Simulator iPhone 18 Pro z iOS 27.2, arm64. Użytkownik wybrał testowanie w symulatorze. Bez osobistego logowania ChatGPT i bez sesji Live w usłudze.

| Kontrola | Wynik | Zakres |
| --- | --- | --- |
| Pełny Xcode build dla urządzenia | PASS | Oba statyczne XCFrameworki linkują się z aplikacją. Build bez podpisu, bez instalacji na iPhonie. |
| Pełny Xcode build symulatora | PASS | Oba moduły C ABI są dostępne, aplikacja uruchamia się z lokalnym podpisem ad hoc. |
| Rdzeń Swift | PASS | 10 testów: granice sesji i epok, Stop, pary z rejestru, dosłowny tekst, powtórzone wypowiedzi, routing błędów i dowody zamknięcia. |
| Runtime Rust | PASS | 18 testów, w tym kontrolowany transport HTTP, ABI, protokół zamknięcia, ograniczenia kolejki i redakcja błędów. Bez logowania do prawdziwego konta. |
| Konwersja PCM | PASS | Rzeczywisty AVAudioConverter: stereo z przeciwnymi fazami, 48/44,1 kHz, mono 24 kHz, zmiana formatu i znaczniki czasu. |
| Interfejs w symulatorze | PASS | 3 testy: stały cały dźwięk telefonu bez wyboru aplikacji; etykiety i głos po wyborze lektora; EN→PL/DE i PL→EN bez PL→DE. Start wyłączony, widoczny komunikat o niedostępnym audio. |
| Zasoby i uprawnienia w gotowym bundle | PASS | 104 prompty, 11 języków, 11 lokalnych opisów zgody. Background modes: screen-capture/audio. Brak NSMicrophoneUsageDescription. |
| Pochodzenie bibliotek | PASS | Hashe źródeł i obu slice’ów zgodne z receiptami. Samodzielne archiwa mediów przeszły link GN oraz niezależnego klienta C z Xcode. |

Test wykrył problem Keychain w niepodpisanej aplikacji symulatora. Nie wyłączono ani nie zastąpiono magazynu tokenów. Skrypt i projekt używają lokalnego podpisu ad hoc, który zapewnia symulowane application-identifier. Test uruchomienia przeszedł po tej poprawce. Nie potwierdza to zapisu tokenów, ich odświeżania ani logowania w usłudze.

Oryginalne nieudane przebiegi zachowano w `/private/tmp/cvx-mobile-ui-tests.xcresult` oraz `cvx-mobile-ui-tests-v2.xcresult`. Końcowy wynik po poprawie kontrastu kart i przycisków to `/private/tmp/cvx-mobile-ui-tests-styled.xcresult` i log `cvx-mobile-ui-tests-styled.log`. Poprzedni zaliczony wynik zachowano w `cvx-mobile-ui-tests-final.xcresult`. Logi końcowe kompilacji i testów: `cvx-mobile-sim-build-final.log`, `cvx-mobile-device-build-styled.log`, `cvx-mobile-core-final.log`, `cvx-mobile-rust-tests-final.log`, wszystkie w `/private/tmp`. [Manifest walidacji i hashe](VALIDATION.json).

ScreenCaptureKit nie jest obecny w SDK symulatora. Aplikacja blokuje tam Start przed utworzeniem sesji zdalnej. Nie podstawia mikrofonu, syntetycznego nagrania ani fikcyjnych wyników.

## Odbiór fizyczny po poprawce audio

Na fizycznym iPhonie 17 z iOS 27.2 zainstalowano podpisany build. Wykryto i odtworzono przepełnienie wejścia 200 ms. Po poprawce mobilnego FIFO do 500 ms przeszły trzy krótkie próby: napisy oryginalne (trzy odtworzenia), EN→PL oraz polski lektor z wybranym Sol. Użytkownik potwierdził natychmiastowy Stop i brak zapętlenia; liczniki potwierdzają opróżnienie kolejek. Regresja aktualnego kodu: 25 Swift + 18 Rust + 7 zasobów + 3 UI, wszystkie PASS. [Pełne wyniki, dowody i granice](DEVICE-TEST-2026-11-08.md).

## Bramki implementacyjne

| Bramka | Aktualny wynik | Co stanowi zaliczenie |
| --- | --- | --- |
| Biblioteka Rust na iPhone | PASS | Uruchomienie na fizycznym iPhonie, własny OAuth i rzeczywiste sesje Live. |
| Native media na iPhone | PASS W KRÓTKIEJ PRÓBIE | Rzeczywiste wejście z Safari i słyszalny lektor. Zakres opisano w raporcie fizycznym. |
| Logowanie na telefonie | CZĘŚCIOWO | Własne logowanie i ponowny start aplikacji PASS; refresh i logout NOT_RUN. |
| Sesja Live w usłudze | PASS W KRÓTKIEJ PRÓBIE | Faktyczne napisy, tłumaczenie i głos z istniejącym modelem i logowaniem. |
| ScreenCaptureKit | PASS DLA SAFARI | Kontrolowane audio dociera z Safari przy CaptionVox w tle. Inne źródła i blokada ekranu NOT_RUN. |
| Brak sprzężenia i brak mikrofonu | CZĘŚCIOWO | Użytkownik nie słyszy zapętlenia w próbie. Konfiguracja wyłącza mikrofon; osobny pomiar input bus i tras NOT_RUN. |
| Rzeczywiste napisy i lektor | PASS W KRÓTKIEJ PRÓBIE | EN, EN→PL i lektor z wybranym Sol, potwierdzone tekstem i odsłuchem użytkownika. |
| 30 minut działania | NOT_RUN | Stabilne bufory, brak narastania opóźnienia, pomiary pamięci i energii. |
| TestFlight i App Review | NOT_RUN | Wymagają osobnego procesu wydania po zaliczeniu bramek technicznych. |

Inne wyniki kompilacji i testów programowych powinny być dopisywane osobno przez osobę integrującą. Nie zamieniać NOT_RUN na PASS na podstawie samego SDK, kodu przykładowego, mocka, widoku lub połączenia HTTP.

## Scenariusze wymagane na fizycznym urządzeniu

1. **Źródła:** Safari, Chrome, YouTube, aplikacja podcastowa i lokalny odtwarzacz z kontrolowanymi próbkami. Osobno materiał chroniony, którego blokady nie obchodzimy.
2. **Tryby:** oryginalne napisy, napisy tłumaczone, lektor; potwierdzone wyciszenie zdalnego głosu w obu trybach napisów.
3. **Języki:** pełna walidacja wszystkich par angielski ↔ pozostałe 10 języków. Próby jakości najpierw EN→PL i PL→EN na tych samych nagraniach co desktop, z negacjami, nazwami, liczbami i jednostkami. Pozostałe pary wymagają osobnego rzeczywistego odsłuchu.
4. **Uprawnienia:** anulowanie pickera, odmowa udostępniania, brak dostępnego przechwytywania i zakończenie udostępniania przez system.
5. **Cykl sesji:** Start, pauza, wznowienie, Stop podczas łączenia, Stop podczas odtwarzania, Stop podczas domykania, natychmiastowy kolejny Start, powrót po zamknięciu procesu. Brak spóźnionego głosu i zdarzeń starej epoki.
6. **Sieć i konto:** brak sieci, przerwa Wi-Fi, zmiana sieci, wygaśnięcie tokenu, odrzucony dostęp modelu lub głosu, wylogowanie podczas zadania i żądanie delegacji narzędzia.
7. **Audio:** głośnik, słuchawki przewodowe, Bluetooth, zmiana trasy i połączenie telefoniczne. Źródło nie może zostać niejawnie zatrzymane przez sesję audio CaptionVox.
8. **Tło:** przełączenie aplikacji, ekran blokady, powrót do CaptionVox. Wynik dla capture, sieci i odtwarzania raportujemy osobno.
9. **Wydajność:** 30 minut rzeczywistej pracy z pomiarem P50/P95 opóźnienia tekstu i głosu, pamięci, temperatury/energii oraz różnicy opóźnienia między początkiem i końcem sesji.

Każdy wynik powinien zawierać model urządzenia, wersję iOS, rewizję kodu, hash bibliotek, konto/uprawnienie bez sekretów, źródło próbki i bezpieczny opis błędu. Nagrania, tokeny i wrażliwe transkrypcje użytkownika nie należą do repozytorium.

## Przebudowa interfejsu, 8 listopada 2026

Interfejs jest zaimplementowany; odbiór pozostaje częściowy. Aktualnym właścicielem wyników tej wersji jest [raport przebudowy UI](UI-REDESIGN-2026-11-08.md), a opisem zachowania [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Powyższe historyczne wyniki dotyczą wcześniejszych wersji i nie stanowią odbioru nowych ekranów.

Jednorazowo usunięto poprzednie testy jednostkowe. Nowe powstały podczas implementacji i pozostają w repozytorium. Końcowa regresja: 46 testów PASS, czyli 14 Core, 17 App (9 koordynatora i 8 renderera), 9 UI, 3 integracji zasobów i 3 integracji Rust. Osobno PASS: konwersja PCM oraz podpisany build Release. Pełny końcowy przebieg Xcode obejmuje 17 App i 9 UI; log `/private/tmp/cvx-redesign-final-xcode-green.log`. Szczegółowe artefakty i zakres należą do bieżącego raportu.

Rust zachowuje dwie kontrole przez lokalny HTTP i jedną przez C ABI, bez zmian produkcyjnego protokołu. Lokalny HTTP wymagał uruchomienia poza sandboxem blokującym bind na 127.0.0.1. Katalog tej odebranej wersji miał 63 używane klucze w 11 językach, bez szwedzkiego. Wcześniejsze liczby testów i kluczy w tym dokumencie pozostają dowodami historycznymi.

Podpisany Release zainstalowano i uruchomiono na fizycznym iPhonie: PASS. Widok Opcje → Lektor oraz zachowane logowanie potwierdza `/private/tmp/cvx-redesign-iphone-ready.png`. Odtworzenie istniejącego konta z Keychain nie jest próbą świeżego logowania, odświeżenia tokenu ani wylogowania.

Użytkownik potwierdził trzy próby na fizycznym iPhonie: regulację lektora i Stop; dwuwierszowe napisy oraz ich ustawienia; wylogowanie i ponowne logowanie. Status tych scenariuszy dla testowanej wersji: PASS_USER_CONFIRMED. To potwierdzenie dotyczy faktycznego użycia, nie samej instalacji ani hosta testowego. Nie potwierdzono pełnego ręcznego odbioru VoiceOver ani pozostałych długich prób i tras audio.

## Pełna szerokość napisów i uproszczone logowanie

Po powyższym odbiorze wdrożono pełną szerokość napisów w poziomie, także w podglądzie Opcji, oraz doprecyzowanie logowania: skopiowanie kodu, otwarcie OpenAI i oczekiwanie na potwierdzony wynik. Ręczne zamknięcie przeglądarki zachowuje sprawdzanie tej samej autoryzacji; sukces wymaga poprawnego zapisu danych konta w Keychain. Błąd kończy się krótkim komunikatem i możliwością nowej próby. To odrębna zmiana; poprzednie PASS_USER_CONFIRMED nie zalicza nowego układu ani nowego cyklu autoryzacji. Granicę poprzedniego odbioru i hashe zachowuje [manifest sprzed tej zmiany](validation/2026-11-08-ui-before-login-landscape-followup.json). Nowe wyniki programowe i fizyczne odnotowuje [bieżący raport UI](UI-REDESIGN-2026-11-08.md).

Katalog po tej zmianie zawiera 66 rzeczywiście używanych kluczy w 11 językach. Kontrola odwołań źródłowych, generatora oraz kompilacja i odczyt 11 katalogów `.strings`: PASS. Odbiór fizyczny tej ścieżki logowania i pełnej szerokości napisów pozostaje osobny; jego wynik nie jest wyprowadzany z poprawnej kompilacji ani wcześniejszego logowania.

## Wyraźniejszy lektor: osobna bramka fizyczna

Nowa opcja czasowego przyciszania innych aplikacji została zaimplementowana jako osobna zmiana z niepotwierdzoną jeszcze bramką fizyczną. Dotychczasowe potwierdzenie suwaka lektora nie potwierdza działania tej opcji. Do odbioru na fizycznym iPhonie należą: faktyczne przyciszenie podczas głosu lektora, powrót po ciszy, Pauzie, Stop, wylogowaniu, głośności 0% i wyłączeniu opcji oraz nieprzerwane odtwarzanie źródła. Wynik pozostaje niepotwierdzony do czasu próby, bez wyprowadzania PASS z samego publicznego API albo testów kontrolowanego transportu.

Nowa opcja ma trzy krótkie teksty w 11 językach. Po jej dodaniu katalog obejmuje 69 kluczy. Błąd wskazuje nazwę „Wyraźniejszy lektor” i Opcje, bez kodu technicznego w interfejsie. Wartości 400 ms wygaszania aktywności i obserwacja co 100 ms opisują sterowanie aplikacji, nie gwarancję czasu systemowego przywrócenia głośności.

## Końcowa regresja po wszystkich zmianach, 8 listopada 2026

Końcowy zestaw ma 68 testów PASS: 17 Core, 20 koordynatora, 8 renderera, 17 UI, 3 integracji zasobów i 3 integracji Rust. Pełny log Xcode `/private/tmp/cvx-mobile-complete-final-xcode.log` potwierdza 28 App (koordynator i renderer) oraz 17 UI, bez błędów. Szczegółowy zakres, hashe i pozostałe artefakty należą do [bieżącego raportu UI](UI-REDESIGN-2026-11-08.md) oraz [manifestu walidacji](VALIDATION.json).

Podpisany końcowy Release został zainstalowany na iPhonie: PASS, potwierdzone przez `/private/tmp/cvx-mobile-priority-device-install.json`. Automatyczne uruchomienie tej wersji zostało zablokowane przez zablokowany telefon: LOCKED, `/private/tmp/cvx-mobile-priority-device-launch.json`. Nie jest to potwierdzenie uruchomienia ani fizycznej sesji audio tego buildu.

Nowe logowanie po ręcznym zamknięciu przeglądarki, pełna szerokość napisów i dynamiczne przyciszanie innych aplikacji pozostają PENDING_USER. Poprzednie trzy PASS_USER_CONFIRMED zachowują swoją wcześniejszą granicę wersji i nie są przenoszone na tę zmianę.

## Ponowna instalacja po podłączeniu telefonu, 8 listopada 2026

Na żądanie użytkownika ponownie zainstalowano tę samą przetestowaną wersję Release. Hash pliku wykonywalnego zgadza się z VALIDATION.json. Instalacja i uruchomienie: PASS; zrzut `/private/tmp/cvx-reinstall-device-screen.png` pokazuje ekran logowania na fizycznym iPhonie. Odbiór nowej autoryzacji, szerokich napisów i systemowego ściszania pozostaje PENDING_USER. Poprzednia blokada uruchomienia nie jest już aktualnym stanem.


## Stały priorytet lektora, 8 listopada 2026

Usunięto ustawienie priorytetu, zachowując automatyczne przyciszanie podczas rzeczywistej mowy. Regresja: 69 PASS, Release i podpis PASS, instalacja na iPhonie PASS. Uruchomienie: NIE WYKONANO: iPhone był zablokowany; instalacja zakończyła się sukcesem. Odsłuch przyciszania i przywracania tła pozostaje niepotwierdzony. [Dowody i ograniczenia](ALWAYS-ON-LECTOR-2026-11-08.md).
