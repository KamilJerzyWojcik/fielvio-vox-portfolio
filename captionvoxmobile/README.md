# FielvioVox

Aplikacja na iPhone, która zamienia dźwięk telefonu w napisy lub tłumaczenie głosowe. Po zalogowaniu przez ChatGPT wybierasz tryb i języki, a następnie włączasz sesję. Wymaga iOS 27 lub nowszego.

[Opis działania i ustawień](APP-BEHAVIOR.md) jest aktualną specyfikacją aplikacji. [Raport przebudowy UI](docs/UI-REDESIGN-2026-11-08.md) rozdziela kontrole programowe i rzeczywiste próby na iPhonie według wersji. [Raport odbioru](docs/ACCEPTANCE.md) zachowuje wcześniejsze dowody i nadal otwarte bramki.

## Jak powstaje wersja mobilna

SwiftUI odpowiada za ekran i sesję. ScreenCaptureKit dostarcza audio. Wąska biblioteka Rust obsługuje logowanie i protokół Live wydzielony z przypiętego forka Codex. WebRTC obsługuje tor mediów oraz moduł wyłącznie odtwarzający. Codex CLI, Python, terminal i procesowy agent kodujący nie są uruchamiane na telefonie.

Do Live potrzebne są internet i rzeczywiste uprawnienie własnego konta do wybranego modelu oraz głosu. Aplikacja nie podmienia niedostępnego modelu lub głosu ani nie przełącza się po cichu na płatne API lub Maca. Lista nazw głosów nie jest dowodem dostępu usługi.


## Uruchomienie przez agenta

Pracuj w tym folderze, zachowując istniejące zmiany innych osób. Nie kopiuj tokenów ani desktopowego `auth.json` do projektu.

1. Przeczytaj [instrukcję agenta](AGENTS.md) i [opis działania](APP-BEHAVIOR.md). Sprawdź [dalszy odbiór](PLAN.md), [wykonalność](docs/FEASIBILITY.md) i wyniki PASS, FAIL lub NOT_RUN. Przy każdej zmianie zachowania aktualizuj opis oraz odpowiednie testy.
2. Na Macu użyj pełnego Xcode 27 lub nowszego z SDK iOS 27, Python 3 oraz przypiętego toolchainu Rust dla bibliotek. Fizyczny test wymaga iPhone’a z iOS 27 lub nowszym i poprawnego podpisu deweloperskiego. Użytkownik sam obsługuje logowanie i zgody systemowe.
3. Wygeneruj i zweryfikuj współdzielone zasoby:

   ```sh
   python3 scripts/generate_resources.py
   python3 scripts/generate_resources.py --check
   ```

4. Zbuduj natywne biblioteki poleceniami opisanymi przez ich właścicieli. Sprawdź aktualne argumenty:

   ```sh
   python3 scripts/build_runtime.py --help
   python3 scripts/build_media.py --help
   ```

   Runtime wymaga przypiętego Rust/Cargo 1.95.0. Jeśli jest dostępny w PATH, zbuduj go poleceniem `python3 scripts/build_runtime.py`. W innym przypadku podaj `--cargo /pełna/ścieżka/do/cargo`. Opcja `--install-targets` pobiera brakujące biblioteki standardowe iOS przez wskazany `--rustup`; `--offline` korzysta wyłącznie z istniejącej pamięci podręcznej.

   Bibliotekę mediów buduje `python3 scripts/build_media.py --checkout /pełna/ścieżka/do/webrtc/src`. Wymaga kompletnego checkoutu zgodnego z wspólnym manifestem i nie pobiera po cichu innej rewizji. Nie używaj desktopowego `.dylib` jako biblioteki iOS. Docelowe artefakty to `Artifacts/CaptionVoxRuntime.xcframework` oraz `Artifacts/CaptionVoxMedia.xcframework`, a ich źródła i hashe opisują raporty budowania obok bibliotek.

5. Wygeneruj projekt i wykonaj build symulatora:

   ```sh
   python3 scripts/generate_project.py
   python3 scripts/build.py --configuration Debug --destination simulator
   ```

   Projekt to `FielvioVox.xcodeproj`, schemat to `FielvioVox`. Identyfikator iOS `pl.fielvio.captionvoxmobile` zachowuje ciągłość mobilnej aplikacji CaptionVox. Normalny build wymaga obu natywnych XCFrameworków. Do pracy nad samym UI istnieje jawny build diagnostyczny:

   ```sh
   python3 scripts/build.py --configuration Debug --destination simulator --allow-unavailable-native
   ```

   Taki build nie jest działającym modułem Live. Pokazuje niedostępny runtime zamiast udawanego połączenia.

   Wersja symulatora otrzymuje lokalny podpis ad hoc. Nie wyłączaj jej podpisywania: Xcode dołącza w ten sposób uprawnienia potrzebne do Keychain. Nie wymaga to zakupu konta Apple. ScreenCaptureKit nie występuje w SDK symulatora, więc Start pozostaje tam wyłączony.

6. Dla fizycznego urządzenia zbuduj target deweloperski, podając własny Team ID:

   ```sh
   python3 scripts/build.py --configuration Debug --destination device --team TWOJ_TEAM_ID --edition full
   ```

7. Sprawdź czystą sesję: własne logowanie ChatGPT na telefonie, wybór trybu i języków, Start, zgoda na pełny ekran i odtworzenie kontrolowanej próbki w innej aplikacji. Sprawdź osobno faktyczne PCM, tekst, lektora oraz Stop. Nie ogłaszaj gotowości na podstawie widoku, HTTP 200 ani SDP.
8. Dopisz rzeczywiste wyniki do raportu odbioru. Wydanie TestFlight lub App Store jest osobnym krokiem po zaliczeniu bramek i przeglądzie App Review.

## Konfiguracja edycji

`scripts/build.py` wybiera edycję parametrem `--edition full|lite`; domyślnie buduje `full`. [Opis edycji i limitu](APP-BEHAVIOR.md#wydanie-publiczne-i-konfiguracje-wewnętrzne) należy do specyfikacji zachowania. Przykłady budowania dla symulatora z przygotowanymi bibliotekami natywnymi:

```sh
python3 scripts/build.py --configuration Debug --destination simulator --edition full
python3 scripts/build.py --configuration Debug --destination simulator --edition lite
```

Dla iPhone’a użyj `--destination device --team TWOJ_TEAM_ID`, zachowując wybraną edycję. Obie konfiguracje korzystają z tego samego projektu i scheme. Parametry trafiają do bundla przez ustawienia `CAPTIONVOX_EDITION` i `CAPTIONVOX_FULL_VERSION_URL`; nazwa wyświetlana dla builda Lite to FielvioVox Lite.


[Instrukcja agenta](AGENTS.md#wersja-do-testów-na-iphonie) określa edycję instalowaną do testów użytkownika.

Adres pobrania pełnej wersji mobilnej pozostaje obecnie pusty zgodnie z decyzją użytkownika. Nie dodawaj zastępczego adresu. Po przygotowaniu prawdziwego adresu przypisz go do zmiennej `CAPTIONVOX_FULL_DOWNLOAD_URL` i przekaż przy budowaniu Lite:

```sh
python3 scripts/build.py --configuration Release --destination device --team TWOJ_TEAM_ID --edition lite \
  --full-version-url "$CAPTIONVOX_FULL_DOWNLOAD_URL"
```

Opcja `--full-version-url` przyjmuje adres HTTPS z hostem, bez nazwy użytkownika i hasła. Bez tej opcji adres pozostaje pusty. Sama konfiguracja adresu ani pomyślny build nie potwierdzają publikacji pełnej wersji; odbiór konkretnego wydania jest opisany w [PLAN.md](PLAN.md).

## Języki i instrukcje

Rejestr produktu należy do `../shared/resources/languages.json`; mobilny zakres wybiera `config/languages.json`. Reguły wyboru i migracji języków sesji opisuje [APP-BEHAVIOR.md](APP-BEHAVIOR.md#ekran-na-żywo), a zachowanie języka aplikacji jego część [Spójny język interfejsu](APP-BEHAVIOR.md#spójny-język-interfejsu). Jedyny opis utrzymania katalogu, typowanego API i bramek budowania znajduje się w [LOCALIZATION.md](docs/LOCALIZATION.md). Przeczytaj go przed dodaniem tekstu lub ekranu.

Domyślne prompty są eksportowane przez wspólny `LiveSpec`, bez drugiej implementacji reguł w Swift. Zasób `prompts.json` obejmuje 134 warianty trybów, języków i stylów, początkowe elementy sesji, konfigurację i hashe źródeł, w tym wspólny bank przykładów dla 30 kierunków. Nie importuje prywatnych nadpisań promptów Maca. [Badania i dobór przykładów](docs/TRANSLATION-RESEARCH-2026-11-08.md). Python jest narzędziem budowania na Macu i nie trafia do aplikacji iPhone.

Mobilny limit pojemności audio ma osobnego właściciela w `config/audio-input.json`: 0,5 s. Wspólny limit wieku danych nadal pochodzi z konfiguracji produktu i wynosi 1 s. Pojemność daje zapas na nierównomierne dostawy, bez czekania na wypełnienie bufora. [Pomiar błędu i uzasadnienie](docs/AUDIO-INPUT-RESEARCH.md).

## Kontrole lokalne

Przy zmianach interfejsu wykonaj najpierw [generację i kontrole lokalizacji](docs/LOCALIZATION.md#kontrole-przed-odbiorem), w tym test z różnym językiem systemu i aplikacji. Poniżej pozostaje szerszy zakres regresji projektu.

```sh
python3 scripts/generate_resources.py --check
python3 scripts/generate_project.py
python3 -m unittest discover -s Tests/ResourceTests -v
cargo test --manifest-path runtime/Cargo.toml --locked
swift build --scratch-path /private/tmp/cvx-mobile-core-build --disable-sandbox
xcrun simctl list devices available
xcodebuild -project FielvioVox.xcodeproj -scheme FielvioVox -destination 'platform=iOS Simulator,id=UUID_Z_LISTY' -parallel-testing-enabled NO test
```

W ostatnim poleceniu zastąp `UUID_Z_LISTY` identyfikatorem wybranego symulatora z poprzedniego polecenia. Testy UI sprawdzają rozdzielenie ekranów, wybory oraz układ. Zalogowane stany korzystają z oddzielnego hosta widoków bez prawdziwego konta ani sesji Live. Rzeczywistą autoryzację i działanie audio sprawdzaj osobno w aplikacji na iPhonie.

Na prośbę użytkownika 9 listopada 2026 usunięto obecne testy jednostkowe. [Zakres i weryfikacja usunięcia](docs/UNIT-TEST-REMOVAL-2026-11-09.md). Zestaw obejmuje testy UI, integrację z rzeczywistymi zasobami bundla, zapisem UserDefaults i widokami UIKit/SwiftUI, kontrole generowanych zasobów oraz trzy testy integracyjne Rust (dwa przez lokalny HTTP i jeden przez C ABI). Pomiar rzeczywistej usługi pozostaje osobną, jawnie uruchamianą próbą. Testy Rust wymagają przypiętego Cargo 1.95.0 i możliwości utworzenia lokalnego serwera na 127.0.0.1. Pakiet Swift zawiera teraz wyłącznie bibliotekę Core, bez targetu testów jednostkowych.

Kontrole integracyjne i testy UI nie zastępują fizycznego odbioru audio. [Lista wymaganych scenariuszy](docs/ACCEPTANCE.md).
