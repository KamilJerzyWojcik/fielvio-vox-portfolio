# Pomiar tłumaczenia Live V2: próba po potwierdzeniu dostępu Keychain

Stan: 8 listopada 2026, 19:45 UTC. Status końcowy: `BLOCKED_KEYCHAIN`. Próba pilotażowa ponownie zatrzymała się przed wysłaniem audio. Nie ma wyników jakości tłumaczenia ani porównania A/B.

## Zakres i niezmienność

Zamrożony protokół obejmuje 40 sesji: dziesięć kierunków EN↔PL/DE/FR/ES/IT, dwa nagrania na kierunek oraz bazę A i kandydata B. Materiał to syntetyczne WAV, a transport to natywny klient Maca z modelem `gpt-live-1-codex`, głosem Sol i wyciszonym odtwarzaniem. To oddzielny pomiar od odbioru UI i fizycznego iPhone'a.

Przed pilotem i po jego zakończeniu potwierdzono wszystkie 181 hashy plików z manifestu. Te same hashe sprawdzono po diagnostyce. Nie zmieniono harnessu pomiarowego, kolejności sesji, wejść audio, promptów ani rubryki. Manifest ma SHA-256 `88b9c5e264aa48df8ac6ed843293f98a26eeb0411b5ae0c484f8349b31cdc372`. Lokalny preflight potwierdził runtime `0.160.1-stella.1` i jego przypięty hash.

Przed rozpoczęciem uzgodniono wcześniejsze wyniki i procesy. V1 zachowuje wcześniejszy timeout z zerowym PCM i potwierdzonym zamknięciem. Katalog wyników V2 był pusty, a zapisany proces wcześniejszej diagnostyki już nie działał. Historyczny `preflight-status.json` pozostaje niezmienionym zapisem poprzedniej blokady.

## Wynik pilota

Próba `01-en-pl-development-A` rozpoczęła się o 19:42:14.694 UTC. Zakończyła się `TECHNICAL_FAILURE` po 20.012 s. Jedyną zarejestrowaną metodą RPC było `initialize`, oczekujące 19.819 s. Błąd to `STARTUP_TIMEOUT`, etap `cli_start`.

| Miara | Wynik |
| --- | --- |
| Zaplanowane sesje | 40 |
| Podjęte próby V2 | 1 |
| Technicznie kompletne sesje | 0 |
| Błędy techniczne | 1 |
| Sesje nieuruchomione | 39 |
| Próbki PCM złożone / zaakceptowane / wysłane | 0 / 0 / 0 |
| Tekst źródłowy / docelowy | brak / brak |
| Zaobserwowane zdekodowane audio | brak |
| Zamknięcie lokalne / próby | potwierdzone / potwierdzone |

Nie osiągnięto `account/read`, utworzenia wątku ani rozpoczęcia sesji dostawcy. Harness zakończył serię zgodnie z regułą STOP. Nie ponowiono pilota i nie uruchomiono pozostałych 39 sesji.

## Odczytowa diagnostyka po pilocie

Oddzielna, jednorazowa diagnostyka trwała 17.012 s. Zezwalała wyłącznie na `initialize` i `account/read` bez odświeżania tokenu; nie tworzyła wątku, sesji dostawcy ani toru mediów. Ponownie nie ukończyła `initialize`, więc `account/read` również nie zostało osiągnięte. Proces zakończono, odebrano kod `-15` i osobno potwierdzono brak PID po sprzątaniu. Nie odczytywano ani nie wypisywano zawartości poświadczeń.

Nowa próbka stosu wskazuje oczekiwanie w odczycie danych Keychain: `DirectKeyringAuthStorage` → `SecKeychainFindGenericPassword` → `Security::KeychainCore::ItemImpl::getData` → `SecurityServer::ClientSession::decrypt` → `mach_msg`. Wszystkie 176 próbek wątku `codex-main` przechodziły przez tę ścieżkę. To aktualny dowód blokady lokalnego odczytu Keychain, a nie błąd tłumaczenia lub wejściowego audio.

Zamrożony plik `codex` oraz pliki w zainstalowanym `CaptionVox.app` są bajtowo identyczne i mają ten sam podpis ad hoc oraz CDHash. Bieżący `Szept/runtime/codex` ma inny hash i CDHash. Nie ustalono, któremu procesowi użytkownik wcześniej udzielił zgody. Nie oglądano dialogu systemowego ani listy dostępu Keychain, dlatego nie ma podstaw do twierdzenia, że wystarczy ponownie zatwierdzić inny zainstalowany plik. Dokładny powód oczekiwania usługi Keychain pozostaje do wyjaśnienia.

## Ocena semantyczna i granice

Według zamrożonej rubryki liczba ocenialnych klipów wynosi **0**. Jedna próba jest nieocenialna z powodu błędu technicznego przed audio, a 39 nie zostało uruchomionych. Przegląd modelowy (`MODEL_REVIEW`) dotyczy tej kwalifikacji dowodów; nie jest niezależną oceną człowieka ani testem jakości przekładu.

Nie wyliczono skuteczności tłumaczenia, przewagi A/B, opóźnienia tekstu ani jakości słyszanego lektora. Brak odpowiedzi nie jest semantycznym zaliczeniem ani semantycznym błędem modelu. Nie zmieniono na tej podstawie przykładów w promptach.

## Dowody

- [Zamrożony protokół](evidence/six-languages-2026-11-08/v2/protocol-v2.json) i [manifest](evidence/six-languages-2026-11-08/v2/run-manifest-v2.json).
- [Audyt pilota i preflight](evidence/six-languages-2026-11-08/v2/pilot-after-keychain-confirmation.json) oraz [surowy wynik próby](evidence/six-languages-2026-11-08/v2/runs/01-en-pl-development-A/result.json).
- [Wynik diagnostyki](evidence/six-languages-2026-11-08/v2/diagnostic-after-keychain-confirmation/result.json), [próbka stosu](evidence/six-languages-2026-11-08/v2/diagnostic-after-keychain-confirmation/startup-stack.txt) i [ocena z hashami artefaktów](evidence/six-languages-2026-11-08/v2/diagnostic-after-keychain-confirmation/assessment.json).
- [Porównanie plików wykonywalnych](evidence/six-languages-2026-11-08/v2/diagnostic-after-keychain-confirmation/binary-identity-after-keychain-confirmation.json) oraz [oddzielny skrypt diagnostyczny](evidence/six-languages-2026-11-08/v2/diagnostic-after-keychain-confirmation/diagnose_after_keychain_confirmation.py).
