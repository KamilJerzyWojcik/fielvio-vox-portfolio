# Pomiar tłumaczenia Live V3 po odblokowaniu pęku kluczy

Stan: 8 listopada 2026, 20:16 UTC. Status: **`BLOCKED_KEYCHAIN`**. Po jawnym potwierdzeniu odblokowania pęku kluczy logowania wykonano jeden nowy pilot. Ponownie zakończył się przed wysłaniem audio. Nie ma wyniku jakości tłumaczenia ani porównania A/B.

## Oddzielny przebieg, identyczny eksperyment

V1 i V2 pozostają niezmienione. Przed nową próbą sprawdzono wcześniejsze zamknięcie: V2 wysłało 0 PCM i potwierdziło `localClosed` oraz `attemptClosed`; diagnostyka również zakończyła proces. Zapisane PID wcześniejszych diagnostyk nie działały.

V3 korzysta z dokładnie tego samego `run_v2.py`, protokołu, 40-elementowej kolejności A/B, danych audio, promptów i rubryki. Wszystkie **181 hashy** z zamrożonego manifestu zgadzały się przed i po pilocie oraz diagnostyce. Oryginalny evaluator ma SHA-256 `e4554cfb8aa43edecc5f2533db5c56883cc1051311a9e65141e8110de18044fb`, a manifest `88b9c5e264aa48df8ac6ed843293f98a26eeb0411b5ae0c484f8349b31cdc372`.

Mały, jawny wrapper ładuje oryginalny moduł i wskazuje mu nowy katalog wyników `/private/tmp/cvx-six-language-eval-v3/runs-v2`. Nazwa `runs-v2` jest techniczną nazwą używaną przez niezmieniony evaluator; dane należą do nowego przebiegu V3. Wejścia w nowej przestrzeni są odnośnikami do tych samych zamrożonych bajtów. Wrapper dodatkowo odrzuca wznowienie po błędzie, niepełnym zamknięciu, brakującym wyniku lub nieciągłej kolejności. Pięć kontrolowanych testów tej granicy przeszło po cyklu RED/GREEN. To testy bezpieczeństwa wznowienia, nie jakości modelu.

Lokalny preflight potwierdził wersję runtime `0.160.1-stella.1` i przypięty hash. Oddzielnie zweryfikowano wszystkie 40 specyfikacji prób. Nie podmieniono modelu, źródła logowania ani instrukcji.

## Wynik pilota

Próba `01-en-pl-development-A` rozpoczęła się o **20:13:56.029 UTC**. Zakończyła się `TECHNICAL_FAILURE` po **20.016 s**. Jedyna zarejestrowana metoda RPC, `initialize`, oczekiwała 19.819 s i zakończyła się `STARTUP_TIMEOUT` na etapie `cli_start`.

| Miara | V3 |
| --- | --- |
| Zaplanowane sesje | 40 |
| Podjęte próby | 1 |
| Technicznie kompletne sesje | 0 |
| Błędy techniczne | 1 |
| Sesje nieuruchomione | 39 |
| PCM złożone / zaakceptowane / wysłane | 0 / 0 / 0 |
| Tekst źródłowy i docelowy | brak |
| Zdekodowane wyjściowe audio | brak |
| `localClosed` / `attemptClosed` | true / true |

Nie osiągnięto odczytu konta, utworzenia wątku ani rozpoczęcia sesji dostawcy. Harness wykonał STOP; nie uruchomiono pozostałych prób ani automatycznego ponowienia.

## Aktualna diagnostyka odczytowa

Po pilocie wykonano dokładnie jedną dodatkową diagnostykę tego samego zamrożonego pliku wykonywalnego. Użyto niezmienionego kodu poprzedniej ograniczonej diagnostyki, z osobnym katalogiem wyników. Dozwolone były wyłącznie `initialize` oraz odczyt konta bez odświeżania tokenu. Nie tworzono sesji dostawcy ani toru mediów.

Diagnostyka trwała **17.011 s** i ponownie zatrzymała się na `initialize`. Nowy stos potwierdził tę samą ścieżkę oczekiwania we wszystkich 176 próbkach wątku `codex-main`: `DirectKeyringAuthStorage` → `SecKeychainFindGenericPassword` → `Security::KeychainCore` → `SecurityServer::ClientSession::decrypt` → `mach_msg`.

Proces zakończono kodem `-15`, a osobny odczyt potwierdził brak jego PID. Nie ujawniano zawartości poświadczeń i nie zmieniano ustawień ani danych Keychain. Aktualny dowód wskazuje oczekiwanie w odczycie lub odszyfrowaniu danych pęku kluczy, przed ukończeniem inicjalizacji. **Nie ustalono, dlaczego usługa nadal oczekuje po zgłoszonym odblokowaniu.** Nie sprawdzano dialogu systemowego ani reguł dostępu i nie przypisuje się użytkownikowi błędnego wykonania odblokowania.

## Ocena i ograniczenia

Według niezmienionej rubryki **0 klipów nadaje się do oceny**. Jedna próba jest nieocenialna z powodu błędu technicznego, a 39 nie zostało uruchomionych. `MODEL_REVIEW` oznacza modelową kwalifikację tych dowodów, nie niezależną ocenę człowieka. Brak odpowiedzi nie jest semantycznym zaliczeniem ani błędem tłumaczenia modelu.

Nie ma podstaw do wyliczenia skuteczności, przewagi A/B, opóźnienia tłumaczenia lub jakości lektora. Limit oczekiwania na inicjalizację nie jest pomiarem opóźnienia tłumaczenia.

W tym samym czasie root prowadził automatyczne testy UI w symulatorze Xcode, bez rzeczywistego audio i bez zmian zamrożonych plików eksperymentu. Host nie był więc bezczynny; równoległe obciążenie jest dodatkowym ograniczeniem ewentualnego porównywania czasów. Nie zmieniono z tego powodu protokołu ani danych. W tym przebiegu nie uzyskano wyjścia, którego opóźnienie można byłoby porównywać.

Odbiór UI, działanie fizycznego iPhone'a i słuchowa jakość lektora pozostają oddzielnymi zakresami.

## Dowody

- [Status i uzgodnienie przebiegu](evidence/six-languages-2026-11-08/v3/status.json), [kontekst wrappera](evidence/six-languages-2026-11-08/v3/v3-context.json) i [manifest wszystkich nowych artefaktów](evidence/six-languages-2026-11-08/v3/artifact-manifest.json).
- [Surowy wynik pilota](evidence/six-languages-2026-11-08/v3/runs/01-en-pl-development-A/result.json) i [kwalifikacja według rubryki](evidence/six-languages-2026-11-08/v3/semantic-review.json).
- [Wynik diagnostyki](evidence/six-languages-2026-11-08/v3/diagnostic-after-keychain-confirmation/result.json), [nowa próbka stosu](evidence/six-languages-2026-11-08/v3/diagnostic-after-keychain-confirmation/startup-stack.txt) i [potwierdzenie zamknięcia](evidence/six-languages-2026-11-08/v3/cleanup-confirmation.json).
- [Niezmieniony protokół](evidence/six-languages-2026-11-08/v3/protocol-v2.json), [zamrożony manifest wejść](evidence/six-languages-2026-11-08/v3/run-manifest-v2.json), [wrapper V3](evidence/six-languages-2026-11-08/v3/run_v3.py) i [jego testy](evidence/six-languages-2026-11-08/v3/test_wrapper.py).
