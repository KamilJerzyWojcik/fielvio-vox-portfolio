# Odbiór przebudowy CaptionVox Mobile

> Raport historyczny przebudowy z przełącznikiem priorytetu. Późniejszą zmianę i aktualny odbiór opisuje [stały priorytet lektora](ALWAYS-ON-LECTOR-2026-11-08.md).

Data: 8 listopada 2026. Implementacja i końcowa regresja programowa zakończone: **68 testów PASS**. Podpisany Release zainstalowano na iPhonie. Po ponownym podłączeniu telefonu instalacja i uruchomienie zakończyły się sukcesem; potwierdzono ekran logowania. Nowy przepływ autoryzacji, pełna szerokość napisów i systemowe ściszanie tła nadal oczekują odbioru użytkownika. To nie jest potwierdzenie wydania publicznego.

Aktualną specyfikacją jest [APP-BEHAVIOR.md](../APP-BEHAVIOR.md), a obowiązek jej utrzymania opisuje [AGENTS.md](../AGENTS.md). [VALIDATION.json](VALIDATION.json) zawiera hashe źródeł, artefaktów i dowodów. Wyniki pierwszej przebudowy sprzed rozszerzenia logowania i audio zachowano w [osobnym raporcie](validation/2026-11-08-ui-before-login-landscape-followup.json).

## Zakres odbioru

Przebudowano logowanie, ekran Na żywo i Opcje. Widoki mają osobny kontrakt prezentacji, reguły preferencji należą do modelu, a podgląd i napisy współdzielą renderer UIKit/TextKit. Zalogowane stany UI są sprawdzane w oddzielnym hoście; produkt nie ma przełącznika fikcyjnego logowania.

Po pierwszych próbach użytkownika poszerzono poziome napisy i podgląd do całej dostępnej szerokości. Dodano jawne kopiowanie kodu, instrukcję otwarcia OpenAI, oczekiwanie na autoryzację po ręcznym zamknięciu strony oraz świeżą próbę po błędzie. Opcja „Wyraźniejszy lektor” korzysta z rzeczywistej aktywności wyjściowego PCM i systemowego duckingu. Jej wykonalność, źródła oraz ograniczenia opisuje [raport audio](AUDIO-PRIORITY-2026-11-08.md).

Rejestr 11 języków, protokół OpenAI i publiczny ABI bibliotek pozostają zachowane. Katalog zawiera 69 używanych kluczy w każdym języku. Usunięcie dawnych testów jednostkowych było jednorazowe; nowe testy pozostają w repozytorium. Niezwiązane zmiany desktopowe zachowano: porównanie 279 wpisów statusu poza captionvoxmobile z zapisem początkowym jest identyczne.

## Regresja końcowa

Środowisko: Xcode 27.2, SDK iOS 27.2, symulator iPhone 18 Pro, arm64. Mały kontrolowany obszar ma 375 × 667 pt. Odbiór obejmuje oba układy ekranu, jasny i ciemny wygląd oraz największy wariant Dynamic Type. Nie jest to pełna macierz wszystkich kombinacji urządzeń, języków i ustawień dostępności.

| Kontrola | Wynik | Zakres |
| --- | --- | --- |
| Swift Core | 17 PASS | Preferencje, pary językowe, błędy, epoki, ochrona gain po Stop, obserwacja rzeczywistej mowy i ciszy. |
| Koordynator aplikacji | 20 PASS | Rzeczywisty MobileModel z kontrolowanymi zależnościami: logowanie, zamknięcie przeglądarki, timeout, anulowanie, Keychain, sesja, gain i priorytet lektora. |
| UIKit/TextKit | 8 PASS | Ostatnie dwa wizualne wiersze, korekty tekstu, szerokość, font 18–44 pt, hosting i zaokrąglanie do pikseli. |
| Interfejs iOS | 17 PASS | Logowanie i jego kroki, oczekiwanie/błąd, 11 języków, Opcje, suwaki, przełącznik podczas sesji, oba układy i duży tekst bez przewijania. |
| Integracja zasobów | 3 PASS | Wspólne parametry audio, pochodzenie konfiguracji i pojemność wejścia. |
| Integracja Rust | 3 PASS | Dwie kontrole lokalnego HTTP i jedna C ABI. |
| Konwersja PCM | PASS | Downmix stereo, 48/44,1 kHz, znaczniki czasu, zmiana formatu i reset. |
| Generator i lokalizacje | PASS | Rejestr, 69 × 11 tłumaczeń i 104 warianty promptów; odczyt skompilowanych katalogów. |
| Release i podpis | PASS | Kompilacja urządzenia i ścisła weryfikacja codesign przed instalacją. |

Pełny końcowy przebieg Xcode obejmuje 28 AppTests i 17 UITests, bez błędów: `/private/tmp/cvx-mobile-complete-final-xcode.log`, wynik `TEST SUCCEEDED`. Logi Core, Rust, zasobów i Release wskazuje VALIDATION.json. Nie zaliczano pustego wyboru testów jako regresji.

Testy UI sprawdzają istnienie, osiągalność i położenie kontrolek, brak ScrollView oraz rzeczywiste zmiany wartości. Zrzuty całego ekranu zweryfikowano wizualnie, w tym pełną szerokość napisów i podglądu. Host nie obcina natywnych pasków przy pełnym rozmiarze; ograniczenie ramki dotyczy tylko jawnego wariantu małego ekranu. Kontrola etykiet nie zastępuje ręcznego przejścia ze słyszalnym VoiceOver.

## Odtworzone błędy i dowody red-green

- Stop podczas oczekiwania na komendę start mógł ponownie uruchomić capture, a Stop podczas pierwszego gain mógł przywrócić stan słuchania. RED: `/private/tmp/cvx-model-races-red.log`; GREEN: `/private/tmp/cvx-model-races-green.log`.
- Zaokrąglenie wysokości panelu do pikseli usuwało drugi wiersz. RED: `/private/tmp/cvx-redesign-renderer-pixels-red.log`; GREEN: `/private/tmp/cvx-redesign-renderer-green.log`.
- Zamknięcie strony OpenAI anulowało trwające potwierdzanie kodu. Nowe testy obejmują sukces po zamknięciu, automatyczne zamknięcie, limit oczekiwania, jawne Anuluj i błędy. RED: `/private/tmp/cvx-model-auth-dismiss-red.log`; GREEN: `/private/tmp/cvx-model-auth-dismiss-green.log`.
- Poziome napisy miały 343 pt zamiast całej dostępnej szerokości; brakowało jawnej akcji kopiowania kodu. RED: `/private/tmp/cvx-mobile-width-login-red.log`; GREEN: `/private/tmp/cvx-mobile-width-login-green.log`.
- Anuluj wychodziło poza ekran przy największej czcionce w poziomym logowaniu. RED: `/private/tmp/cvx-mobile-ax-landscape-login-red.log`; GREEN: `/private/tmp/cvx-mobile-ax-landscape-login-green.log`.
- Nowa polityka priorytetu wymagała obserwacji PCM, ochrony kolejności zdarzeń i przywrócenia tła przed asynchronicznym cleanup. RED/GREEN: `/private/tmp/cvx-audio-priority-core-red.log`, `/private/tmp/cvx-audio-priority-core-green.log`, `/private/tmp/cvx-model-priority-red.log`, `/private/tmp/cvx-model-priority-green.log`.
- Przełącznik UI nie istniał w początkowym RED. Końcowy GREEN sprawdza jego natywny element, zmianę wartości i powrót do Opcji: `/private/tmp/cvx-mobile-priority-ui-red.log`, `/private/tmp/cvx-mobile-priority-ui-green-v2.log`. Pierwszy test dotykał środka etykiety zewnętrznego elementu SwiftUI zamiast natywnego UISwitch; poprawiono cel interakcji, zachowując asercje zachowania.

## Fizyczny iPhone i granice wersji

Urządzenie: iPhone 17, iOS 27.2, Tryb deweloperski. Bundle: `pl.fielvio.captionvoxmobile`.

Użytkownik potwierdził dla pierwszej przebudowy: działanie głośności i Stop, najwyżej dwa wiersze napisów wraz z ustawieniami oraz zwykłe wylogowanie i ponowne logowanie. Dowody tej wersji pozostają w osobnym historycznym raporcie. Zgłoszony później problem ręcznego zamykania OpenAI był odrębnym przypadkiem i nie został uznany za zaliczony na podstawie zwykłego przebiegu.

| Próba końcowej wersji | Status |
| --- | --- |
| Podpisany Release | PASS |
| Instalacja | PASS, odczyt `devicectl` zakończony success |
| Zdalne uruchomienie po ponownej instalacji | PASS, ekran logowania potwierdzony zrzutem |
| Logowanie po ręcznym zamknięciu OpenAI | PENDING_USER |
| Pełna szerokość rzeczywistych napisów i podglądu | PENDING_USER |
| Słyszalne ściszanie i przywracanie tła, ciągłość źródła i lektora | PENDING_USER |

Dowody ponownej instalacji i udanego uruchomienia: `/private/tmp/cvx-reinstall-device-install.json`, `/private/tmp/cvx-reinstall-device-launch.json` oraz `/private/tmp/cvx-reinstall-device-screen.png`. Wcześniejszą odmowę otwarcia zablokowanego telefonu zachowano jako historyczny log w VALIDATION.json. Instalacja i ekran logowania nie są dowodem odsłuchu ani nowej autoryzacji. Sukces zmiany kategorii AVAudioSession ani odczyt ustawienia nie dowodzą faktycznego przywrócenia głośności innych aplikacji.

Przygotowana syntetyczna próbka ma SHA-256 `d6593fd991cf6432cac2f5848ddc1def1e0e7ad433b2fb0381760f200dc10764`. Oczekiwany sens: 30, nie 13 dolarów; wtorek 9:15; trzy dokumenty; pokój 24, nie 42. Nie zapisano nagrań użytkownika ani tokenów w repozytorium.

## Dalszy odbiór

Otwarte pozostają powyższe trzy próby nowej wersji, ręczny VoiceOver, 30 minut wydajności, pełna macierz języków/głosów i odtwarzaczy, Bluetooth, przerwania, odświeżenie tokenu, porównanie amplitudy wejściowego PCM przy duckingu oraz długie wypowiedzi. TestFlight i App Review wymagają osobnego procesu. Opis ograniczeń nie zastępuje naprawy, jeśli fizyczna próba wykaże zatrzymywanie źródła lub brak powrotu głośności.
