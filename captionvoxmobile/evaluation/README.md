# Pomiar rzeczywistego tłumaczenia

Aktualny protokół: [PROTOCOL.md](PROTOCOL.md). Zakres to wszystkie 30 kierunków między EN, PL, DE, FR, ES i IT.

Bieżący zestaw dla symulatora: [przykłady](runs/2026-11-08-simulator-v2/examples.md), [pełne prompty](runs/2026-11-08-simulator-v2/inputs/prompts-b.json), [plan 90 prób](runs/2026-11-08-simulator-v2/inputs/run.json), [nagrania i fakty do oceny](runs/2026-11-08-simulator-v2/inputs/fixtures.json). To zamrożone materiały pomiaru, nie drugi właściciel instrukcji aplikacji.

Instrukcje aplikacji nadal generuje `scripts/generate_resources.py` przez wspólny `LiveSpec`. Przykłady należą do `Szept/src/szept/domain/live_translation_examples.py`. Tłumaczone napisy i lektor otrzymują instrukcje właściwego kierunku. Przykłady nie trafiają do początkowej wypowiedzi.

## Uruchomienie

1. Zbuduj wersję Full dla symulatora. Zaloguj się naprawdę do OpenAI w aplikacji. Osobny symulator zapobiega konfliktowi z testem produkcyjnego ekranu wylogowanego użytkownika.
2. Użyj `xcodebuild build-for-testing` dla schematu CaptionVoxMobile z `-only-testing:CaptionVoxMobileAppTests/LiveTranslationEvaluationTests` i `CAPTIONVOX_EDITION=full`.
3. Skopiuj pliki z katalogu `inputs` do `Documents/CaptionVoxEvaluation` kontenera aplikacji na tym symulatorze. Nie kopiuj ani nie eksportuj danych Keychain.
4. W kopii wygenerowanego pliku `.xctestrun`, w sekcji `CaptionVoxMobileAppTests`, ustaw zmienną środowiskową `CVX_REAL_EVALUATION=1` oraz `OnlyTestIdentifiers` na `LiveTranslationEvaluationTests/testExplicitlyRequestedRealProviderMatrix`. Usuń sekcję testów UI z tej kopii. Zachowaj plik w tym samym katalogu Products, aby ścieżki `__TESTROOT__` pozostały poprawne.
5. Uruchom `xcodebuild test-without-building -xctestrun <kopia> -destination 'platform=iOS Simulator,id=<UDID>' -parallel-testing-enabled NO -resultBundlePath <nowy-katalog.xcresult>`.
6. Odczytaj `Documents/CaptionVoxEvaluation/results.json`. Wynik jest zapisywany atomowo po każdej próbie. Zestaw zatrzymuje się przy pierwszym błędzie technicznym. Przed ponowieniem zachowaj poprzednie wyniki i wyjaśnij przyczynę.

Domyślna regresja pomija ten test. Nie wymaga konta i nie wywołuje rzeczywistego modelu. Rzeczywisty pomiar wymaga jawnej zmiennej środowiskowej; na fizycznym telefonie jest wyłączony. W teście zastępowane jest tylko źródło PCM. Model, runtime, transport natywny i koordynator sesji pozostają rzeczywiste. Odtwarzanie jest wyciszone; oceniane są teksty, nie wymowa głosu ani przechwytywanie innych aplikacji.
