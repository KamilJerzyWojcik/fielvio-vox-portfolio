# Lokalizacja i czytelność interfejsu, 8 listopada 2026

Aktualne zachowanie opisuje [APP-BEHAVIOR](../APP-BEHAVIOR.md), a zasady kolejnych zmian [LOCALIZATION](LOCALIZATION.md). Ten raport zachowuje dowody konkretnego cyklu. Poprzedni [raport walidacji](validation/2026-11-08-before-localization-refactor.json) pozostaje niezmieniony.

## Przyczyna mieszania języków

Katalog miał tłumaczenia, lecz część konsumentów używała `String(localized:locale:)`. Argument `locale` wpływa na formatowanie, a nie wybór zasobów bundla. Pomoc, podgląd napisów, Lite i etykieta automatycznego języka mogły więc korzystać z języka systemu mimo ręcznego wyboru w aplikacji. SwiftUI i tekst mierzony przez UIKit nie miały jednego mechanizmu rozwiązywania treści.

`MobileLocalization` wybiera teraz jawny bundle językowy. Widoki korzystają z typowanych `MobileStringKey` przez `MobileText`, `MobileLabel` i wspólne modyfikatory. Ten sam tekst trafia do pomiaru i prezentacji. Liczby, procenty, licznik Lite oraz opis strony VoiceOver mają wspólnego właściciela formatowania. Nie zmieniono protokołu sesji ani natywnego ABI audio.

Katalog końcowy zawiera 81 kluczy i 486 wartości w sześciu językach. Uproszczono instrukcje logowania, pomocy, błędów oraz Lite bez zmiany znaczenia funkcji. Usunięto trzy martwe klucze. Nazwy własne, nazwy języków, głosy i treść sesji pozostają danymi; nie są błędami lokalizacji. Język systemowych formularzy nadal należy do iOS lub dostawcy logowania.

## Ochrona kolejnych zmian

Katalog jest źródłem generowanego enumu kluczy. Literówkę odrzuca kompilator. Bramka budowania sprawdza sześć języków, niepuste wartości, stan `translated`, argumenty formatowania, świeżość enumu oraz opisów zgody. Odrzuca także nieobsługiwane dyrektywy formatu i dynamiczną szerokość lub precyzję.

SwiftSyntax sprawdza bezpośrednie teksty i omijanie wspólnego resolvera, także w nowych widokach umieszczonych poza `Sources/UI`. Bramka działa w `build.py` i bezpośrednim buildzie Xcode. Nie zastępuje przeglądu znaczenia tłumaczeń ani oględzin nowych ekranów. Instrukcja agenta wymaga obu tych kontroli.

Kontrola podpisanego Release ujawniła jeszcze brak bazowego `NSScreenCaptureUsageDescription`: Xcode nie dołączył niestandardowego ustawienia `INFOPLIST_KEY_*`, mimo obecności sześciu `InfoPlist.strings`. Nowy test rzeczywistego `Bundle.main.infoDictionary` odtworzył brak klucza. Źródłowy plist zawiera teraz wyłącznie odwołanie do `CAPTIONVOX_CAPTURE_DESCRIPTION`, a generator pobiera wartość angielską z katalogu. Sprawdzenie artefaktu wymaga rozwiniętej wartości bazowej oraz sześciu opisów lokalizowanych.

## Czytelność i odbiór wizualny

Wybrany tryb otwiera się na swojej stronie i pozostaje widoczny po obrocie. Podczas sesji lektor nie twierdzi stale, że czeka na audio. Suwak rozmiaru i tła pokazuje bieżącą wartość również w poziomie. Kompaktowe wybory przy dużej czcionce mają tekstowe podpisy.

Pierwszy przegląd zrzutów wykazał wychodzenie polskich, niemieckich i angielskich etykiet poza tło kart. Test istnienia przycisku tego nie wykrył. Poprawka nadaje całej karcie wysokość wynikającą z treści i pionowy margines. Pionowy Lite z czcionką dostępności ma dwa pełnoszerokie wybory. W poziomie zwarte kontrolki sesji zostawiają więcej miejsca statusowi; napisy zachowują pełną szerokość. Font nie został zmniejszony.

Powtórna macierz sześciu języków w dwóch orientacjach oraz ustawienia napisów przeszły testy zakresu. Oględziny 20 nowych PNG nie wykazały wcześniejszych przepełnień ani nowych ucięć lub nakładania. To przegląd pokazanych ramek, a nie pełna certyfikacja dostępności.

Dowody przed i po:

- [PL, pion, przed](evidence/localization-2026-11-08/layout-before/AX-pl-portrait.png) i [po](evidence/localization-2026-11-08/layout-after/AX-pl-portrait.png).
- [DE, poziom, przed](evidence/localization-2026-11-08/layout-before/AX-de-landscape.png) i [po](evidence/localization-2026-11-08/layout-after/AX-de-landscape.png).
- [EN, poziom, przed](evidence/localization-2026-11-08/layout-before/AX-en-landscape.png) i [po](evidence/localization-2026-11-08/layout-after/AX-en-landscape.png).
- [Pomoc po niemiecku przy polskim systemie](evidence/localization-2026-11-08/german-help-on-polish-system.png).
- [Podgląd napisów po angielsku](evidence/localization-2026-11-08/english-caption-settings.png).

Korekta oceny: pierwotny test AX liczył potomne `StaticText` wewnątrz `NavigationLink`. Natywna, scalona etykieta dostępności ukrywa te potomki, choć tekst jest narysowany. Zachowano pierwotny wynik i zrzut; nowy test sprawdza faktyczną lokalizowaną etykietę i osiągalność, a widoczny tekst oceniono osobno na obrazach. Dodatkowo kontrole geometrii respektują granicę hosta 375×667 oraz rozłączne obszary kart, licznika i napisów. Nie traktujemy samego PASS automatyzacji jako dowodu poprawnego wyglądu.

Pełna regresja ujawniła także zbyt wysoki krok logowania przy największej czcionce. Instrukcja została skrócona we wszystkich językach, etapy kodu nie powtarzają nazwy aplikacji, a przycisk OpenAI zawija pełną etykietę. Odbiór 24 ramek kopiowania i otwierania OpenAI potwierdził czytelność tych etapów. Ten sam przegląd wykrył jeszcze wielokropek początkowego przycisku w dziewięciu wariantach, obcięcie informacji o prywatności w czterech oraz niemieckiego opisu w poziomie. Zachowano [pierwszą macierz logowania](evidence/localization-2026-11-08/login-before/manifest.json). Początkowy opis i informacja o przekazywaniu dźwięku są teraz krótsze, przycisk zawija tekst, a odstępy dostosowują się do tekstu dostępności. Test obejmuje granice całych opisów, nie tylko przycisku. Nie dodano przewijania ani zmniejszania fontu.

Kolejny przegląd odtworzył [francuski przycisk wychodzący poza własne tło](evidence/localization-2026-11-08/login-intermediate/manifest.json). Wspólny `MobileActionStyle` zachowuje teraz wysokość całego przycisku wynikającą z tekstu, a francuska akcja brzmi krótko „Connexion ChatGPT”. Końcowy test wykonał 12 wariantów języka i orientacji, wraz z kopiowaniem, otwarciem OpenAI, powrotem i anulowaniem. Oględziny 24 aktualnych PNG zaliczyły wszystkie 12 ekranów początkowych oraz 12 wybranych etapów kodu i OpenAI. [Macierz końcowa](evidence/localization-2026-11-08/login-after/manifest.json) zachowuje 36 zrzutów; nie oznacza to indywidualnego obejrzenia każdego z nich. Przykłady po poprawce: [PL pionowo](evidence/localization-2026-11-08/login-after/Login-start-AX-pl-portrait.png), [FR poziomo](evidence/localization-2026-11-08/login-after/Login-start-AX-fr-landscape.png).

## Końcowy odbiór

Końcowa regresja: **194 testy PASS**. Zamrożone 104 pliki źródeł, konfiguracji, zasobów i testów nie zmieniły się podczas pomiaru. Pełne logi, hashe, wynik instalacji i zakres ograniczeń zapisano w [VALIDATION.json](VALIDATION.json).

| Zakres | Wynik |
| --- | --- |
| Logika i preferencje Swift | 52 PASS |
| Integracja aplikacji i renderowanie | 65 PASS |
| UI w symulatorze | 44 PASS |
| Kontrakt i integracja zasobów | 30 PASS |
| Kontrolowana integracja runtime Rust | 3 PASS |
| Podpisany Release, zasoby bundla i podpis | PASS |

Finalny przebieg Xcode trwał 728,948 s. Kontrola gotowego Release potwierdziła 81 kluczy i 486 zgodnych wartości, sześć opisów zgody oraz rozwinięty opis bazowy. [Raport pakietu](evidence/localization-2026-11-08/release-artifact.json) zachowuje hashe aplikacji, katalogu i weryfikatora.

Na iPhonie KW zainstalowano i uruchomiono **CaptionVox Full**, bez dziennego limitu. Oddzielny odczyt urządzenia potwierdził nazwę CaptionVox i ten sam identyfikator aplikacji. Wydanie Full potwierdzono także w rzeczywistym `Info.plist` podpisanego pakietu. [Instrukcja agenta](../AGENTS.md#wersja-do-testów-na-iphonie) utrwala decyzję, że kolejne instalacje do testów użytkownika mają korzystać z pełnej edycji; scenariusze automatyczne nadal sprawdzają również Lite.

Wcześniejsze wyniki pozostają zachowane. Dwa pełne przebiegi przerwano przed poprawkami, a kolejny zakończył się dwoma błędami układu logowania i jedną nieaktualną asercją tekstu Lite. Nie liczą się jako końcowe zaliczenie. Po poprawkach ponownie wykonano testy zakresu, przegląd zrzutów oraz pełną regresję.

Prawdziwa sesja Live na fizycznym iPhonie nie jest częścią automatycznego hosta UI. Osobny [pomiar tłumaczeń V3](SIX-LANGUAGE-BENCHMARK-V3-2026-11-08.md) ponownie zatrzymał się w odczycie Keychain na Macu przed wysłaniem audio, mimo potwierdzenia odblokowania pęku kluczy przez użytkownika. Pilot zakończył się po 20,016 s; wysłano zero próbek PCM, uzyskano zero ocenialnych odpowiedzi. Nie ma na tej podstawie oceny jakości modelu ani przewagi nowych przykładów. Wcześniejsze próby V1 i V2 pozostają zachowane.
