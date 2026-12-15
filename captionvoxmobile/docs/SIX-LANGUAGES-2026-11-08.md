# Sześć języków i wspólne przykłady tłumaczenia

8 listopada 2026. Zakres: CaptionVox Mobile, wspólny bank przykładów Live oraz wymagane kontrole jego desktopowego producenta. Kanoniczny opis zachowania: [APP-BEHAVIOR.md](../APP-BEHAVIOR.md).

## Zmiana

Aplikacja mobilna oferuje EN, PL, DE, FR, ES i IT w interfejsie, napisach oryginalnych i tłumaczeniu. Tłumaczenie pozostaje związane z angielskim: dziesięć kierunków. Usunięto mobilne lokalizacje PT, NL, CS, UK i RO. Desktopowy rejestr nadal ma jedenaście języków.

Zapisane ustawienia przechodzą migrację z zachowaniem kierunku względem angielskiego, trybu, głosu, głośności i wyglądu. Dawny usunięty język oryginału przechodzi na Automatycznie. Ręczny wybór usuniętego języka UI przechodzi na automatyczny wybór pierwszego obsługiwanego języka systemu, z angielskim jako ostatecznym wyborem. Nowe żądanie spoza zakresu jest odrzucane przed rozpoczęciem sesji.

## Prompty

Audyt potwierdził, że iPhone już eksportował domyślne instrukcje desktopowego `LiveSpec`. Zastane pliki generatora promptów miały te same hashe co zainstalowany runtime Maca; nie znaleziono lokalnego nadpisania promptów. iPhone nie synchronizuje prywatnych nadpisań i kontekstów Maca.

Bank rozszerzono do 23 dwujęzycznych par, czyli 46 przykładów kierunkowych: siedem dla każdego kierunku PL↔EN, po cztery dla pozostałych kierunków. Pięć wcześniejszych polskich par zachowano. Prompt otrzymuje tylko przykłady wybranej pary. Wspólny moduł jest uwzględniony w hashach pochodzenia eksportu; nie powstała oddzielna implementacja promptów iOS.

Wszystkie 104 desktopowe warianty Live zostały sprawdzone: 40 wariantów wybranych dziesięciu kierunków zmienia przykłady, 64 pozostałe zachowują identyczny tekst. Początkowe wiadomości, podstawowe instrukcje, model, głos i zgodność z edytorem własnych promptów są zachowane. Mobilny eksport zawiera 54 warianty. Zainstalowanego programu Maca nie przebudowywano w tym zadaniu.

[Badania, przykłady i ograniczenia](TRANSLATION-RESEARCH-2026-11-08.md) obejmują negację, liczby i samokorekty, nazwy, jawne wskazówki rodzaju, rejestr oraz idiomy i fałszywych przyjaciół. Osobny agent przejrzał 23 pary w obu kierunkach bez znalezienia błędu blokującego próbę A/B. To ocena modelowa, nie odbiór językowy przez człowieka. Szersze znaczenie włoskiego „soluzione alternativa” i wieloznaczność francuskiego „conférence” pozostają uwagami do przyszłych prób; poprawna parafraza nie powinna być odrzucana za inne brzmienie.

## Pomiar rzeczywistego tłumacza

**NOT_RUN_BLOCKED_KEYCHAIN.** Przygotowano dwanaście niezależnych nagrań syntetycznych i czterdzieści sesji A/B: dziesięć kierunków, dwa nagrania i dwa prompty. Materiał odbiorowy jest odrębny od przykładów w instrukcjach. Zamrożono audio, fakty do oceny, źródła, prompty i kolejność A/B.

Pierwsza próba zakończyła się po 20 s jako `STARTUP_TIMEOUT`, zanim wysłano jakąkolwiek próbkę audio. Diagnostyka oryginalnego i skopiowanego CLI wykazała oczekiwanie w systemowym odczycie `SecKeychainFindGenericPassword` przed odpowiedzią `initialize`. Nie otrzymano żadnego wyniku modelu: zero wysłanych próbek, zero ocen semantycznych. Nie wyliczono procentu poprawności ani rankingu języków. Nie wolno uznać tego timeoutu za błąd tłumaczenia.

Użytkownik został poproszony o potwierdzenie dostępu do pęku kluczy na Macu. Dalsze wywołania uwierzytelnienia i usługi są wstrzymane do jego odpowiedzi. Wersja V2 doprecyzowuje wyłącznie odniesienie „Paczka ważyła…” w jednym polskim nagraniu; żadnego wyniku modelu nie użyto do zmiany wzorca. V1 została zachowana. [Zamrożone dowody i status V2](evidence/six-languages-2026-11-08/v2/preflight-status.json).

Nie ma jeszcze dowodu, że nowe przykłady poprawiają jakość albo opóźnienie tego modelu. Planowana próba używa transportu Maca i tych samych instrukcji; nie zastąpi odsłuchu lektora i odbioru fizycznego iPhone’a.

## Wykryte problemy integracji

1. Zasoby źródłowe zawierały sześć języków, lecz incremental build pozostawiał pięć nieaktywnych katalogów `.lproj` w `.app`. Test rzeczywistego bundla odtworzył błąd. Dodana faza pakowania odczytuje zakres z gotowego rejestru, usuwa wyłącznie nieaktywne lokalizacje bieżącej aplikacji i działa także dla UIHost. Drugi build na tym samym katalogu danych Xcode przeszedł test bez ręcznego czyszczenia.
2. Systemowe opisy zgody miały literalne `uXXXX` zamiast znaków PL/FR/ES/IT, ponieważ zapis `.strings` używał sposobu escapowania JSON. Zmieniono zapis na UTF-8. Test przechodzi przez rzeczywisty parser `plutil`, a kontrola Release porównała pełną treść wszystkich sześciu opisów. [Wynik sprzed poprawki](evidence/six-languages-2026-11-08/privacy-encoding-before.json).

## Odbiór

| Kontrola | Wynik |
|---|---|
| Core, preferencje, locale, limit, bramki sesji | PASS, 50 testów |
| Generowanie, eksport promptów, pakowanie i Unicode Privacy | PASS, 19 testów |
| Kontrolowany runtime Rust | PASS, 3 testy; bez rzeczywistej usługi |
| Konwersja PCM | PASS: downmix stereo, 48/44,1 kHz, czas, zmiana formatu, reset |
| Wspólny producent promptów | PASS: 104 warianty, 121 kombinacji walidacji par, własne nadpisania |
| AppTests i UI | PASS: 62 testy AppTests i 34 testy UI; łącznie z Core, zasobami i Rust 168 testów programowych |
| Podpisany Release Lite | PASS: sześć lokalizacji, 492 wartości UI i sześć opisów zgody zgodnych ze źródłami, 54 prompty; pusty adres pełnej wersji |
| Instalacja fizyczna | PASS: devicectl zainstalował CaptionVox Lite, osobny odczyt listy aplikacji potwierdził nazwę, bundle ID i nowy katalog instalacji |
| Rzeczywista jakość tłumaczenia / lektora na iPhonie | NOT_RUN w tym cyklu |

Pierwszy pełny bieg Xcode został świadomie przerwany po odkryciu błędu kodowania w osobnej kontroli Release. Nie jest wykazywany jako zaliczona pełna regresja. Końcowy bieg otrzymuje oddzielny wynik i hashe. [Pakiet Release i źródła pomiaru](evidence/six-languages-2026-11-08/integration).

Wcześniejsze 137 testów i późniejsza zmiana etykiety wylogowania pozostają historycznymi wynikami. Zachowano [poprzedni manifest](validation/2026-11-08-before-six-languages.json). Pełny fizyczny odbiór nowego zakresu, dłuższych nagrań i akcentów pozostaje otwarty w [PLAN.md](../PLAN.md).
