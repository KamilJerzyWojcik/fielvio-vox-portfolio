# CaptionVox: bezpłatne wydanie App Store

## Kontrakt wydania

Decyzja użytkownika z 10 listopada 2026: publikujemy publicznie, jako osoba prywatna, jedną bezpłatną aplikację **CaptionVox**, bez dziennego limitu. Nie publikujemy osobnej edycji Lite ani płatnej oferty. Brak limitu CaptionVox nie znosi dostępności ani limitów konta OpenAI. Użytkownik potwierdził prawo użycia obecnej integracji w bezpłatnej aplikacji (`OWNER_CONFIRMED`); jest to potwierdzenie właściciela, nie niezależnie zweryfikowane zatwierdzenie partnerstwa przez OpenAI.

Właściciele: konfiguracja pakietu w generatorze projektu, ustawienia użytkownika w MobileSettings/MobilePreferences, rozpoczęcie sesji w MobileModel, cykl audio w MobileLiveSession. Katalog lokalizacji pozostaje jedynym źródłem tekstów sześciu języków. Bez zmian protokołu OpenAI i bez przenoszenia audio na nowy serwer.

## Kolejność i odbiór

1. Utworzyć wpis iOS, identyfikator aplikacji i ustawić cenę 0 USD. Potwierdzić stan po zapisie.
2. Uzupełnić manifest prywatności, publiczny link polityki i jawną zgodę przed przesłaniem audio. Zgoda nie uruchamia audio bez ręcznego Start; odmowa nie otwiera połączenia. Wylogowanie usuwa zgodę lokalną. Zmiany poprzedzić testem granicy model -> capture/usługa.
3. Zbudować wersję 1.0 z rosnącym numerem, bez limitu. Sprawdzić zasoby, wszystkie lokalizacje, integrację i UI; zbudować archiwum Release i sprawdzić rzeczywistą zawartość pakietu.
4. Przygotować rzeczywiste zrzuty, opis funkcji i ograniczeń, informacje dla recenzenta, deklaracje prywatności oraz ustawienia dostępności. Udostępnienie publiczne wymaga zgodnego dostępu do usługi OpenAI i prawdziwego odbioru wydania.
5. Wysłać prawidłowo podpisany pakiet do Apple. Przejście do review i publikacja to osobne stany; potwierdzić końcowy stan w App Store Connect. Zaktualizować ofertę strony, bez aktywnego pobierania przed dostępnością aplikacji.

## Stan potwierdzony

- Utworzono App ID `pl.fielvio.captionvoxmobile`, zespół `453BU6449K`.
- Utworzono kartę CaptionVox, App Store ID `6832913671`, SKU `captionvox-ios`, podstawowy język English (U.S.), iOS 1.0 w stanie Prepare for Submission.
- Cena wynosi 0; publiczna nazwa to CaptionVox. Zapisano opisy, podtytuły i adresy polityki prywatności dla sześciu języków. Zatwierdzona przez użytkownika klasyfikacja 13+ jest zapisana. Nie wysłano aplikacji do review.
- Użytkownik jawnie zatwierdził deklarację DSA Non-trader. Zapisano ją w Apple; odczyt sekcji Business potwierdził Digital Services Act: Active, 10 Nov 2026. Deklaracja i decyzja o bezpłatnym publicznym wydaniu jako osoba prywatna są zamknięte. Formularz App Privacy pozostaje nieuzupełniony; zapisane adresy polityki nie zastępują tego formularza.
- Archiwum Release 1.0 (2) znajduje się w `/private/tmp/CaptionVox-1.0-2.xcarchive`. Pakiet ma nową nieprzezroczystą ikonę 1024 px, manifest prywatności, edycję bez dziennego limitu i wymaga iOS 27. Nie zawiera hosta UI ani rozszerzeń testowych.
- Pierwsze wysłanie pakietu podpisanego certyfikatem chmurowym zakończyło się błędem Invalid Signature. Potwierdzona przyczyna: różna normalizacja znaku ó w CN certyfikatu i designated requirement, odpowiadająca znanemu problemowi Apple. Nie wyłączano walidacji podpisu.
- Za zgodą użytkownika utworzono lokalny certyfikat Apple Distribution. Użytkownik zatwierdził dostęp codesign w pęku kluczy. Lokalnie wyeksportowany pakiet przeszedł `codesign --verify --deep --strict` i sprawdzenie designated requirement. Wysłanie do Apple zakończyło się `Upload succeeded` 10 listopada o 10:51; log: `/private/tmp/cvx-free-upload-local.log`. To dowód wysłania, nie zatwierdzenia przez App Review.
- Apple zakończyło przetwarzanie pakietu 1.0 (2): w TestFlight odczytano Ready to Submit. Build 2 wybrano i zapisano w wersji sklepowej 1.0. Nie oznacza to zatwierdzenia przez App Review ani publicznej dostępności.
- Przygotowano i zapisano w App Store Connect 48 plansz: po cztery w sześciu językach, osobno dla średniego i dużego iPhone'a. Każda galeria ma kolejność: lektor, tłumaczone napisy, widok poziomy, Opcje. Odczyt po wgraniu potwierdził cztery własne zasoby w obu rozmiarach każdej lokalizacji. Wcześniejsze surowe zrzuty usunięto wyłącznie z galerii, z zachowaniem ich w Apple Asset Library.
- Plansze łączą rzeczywiste zrzuty współdzielonego interfejsu z tłem wygenerowanym przez image_gen. Tekst i kompozycję składa deterministyczny renderer; AI nie przerysowuje interfejsu. Ekrany pokazują konfigurację i wbudowany podgląd wyglądu napisów, bez udawania sesji z usługą. Źródłem tekstów jest `release/presentation/copy.json`, prompt i opis procesu są obok. Hashe, wymiary i źródła wszystkich 48 eksportów: `release/presentation/manifest.json`. Podgląd: `release/presentation/index.html`.
- Strona produkcyjna przedstawia teraz jedną bezpłatną ofertę bez limitu. Wdrożenie `74ac0d73-0d67-47ae-b0fd-779cec8eea3a`; odczyt 36 plików produkcyjnych przeszedł. Raport: `services/captionvox-web/reports/free-2026-11-10/production-readback.json`. Link pobierania pozostaje nieaktywny do publicznej dostępności aplikacji.

## Nierozstrzygnięte przed wysłaniem do review

- App Privacy pozostaje nieuzupełnione. Otwarte są cele wtórnego użycia danych ChatGPT-authorized Live przez OpenAI i klasyfikacja tracking: użycie do reklam lub ich pomiaru, w tym łączenie z aktywnością w ChatGPT albo innych usługach, oraz zakres stosowania standardowych ustawień prywatności i treningu ChatGPT/Codex, włącznie z ewentualną osobną zgodą na udostępnianie audio. Nie stwierdzono dowodu użycia tych danych do reklam. Brak własnego backendu nie uzasadnia automatycznie Data Not Collected.
- Dostęp recenzenta do funkcji wymagających uprawnionego konta ChatGPT pozostaje nieuzgodniony. Aplikacja nie tworzy kont CaptionVox i nie ma produkcyjnego trybu demonstracyjnego. Instrukcja użycia własnego konta przez recenzenta nie jest potwierdzonym wyjątkiem od wymagań Apple; nie wolno opisywać jej jako zaakceptowanej. §2.1 wymaga dostępu do funkcji opartych na koncie, a dokumentacja App Store Connect obejmuje także zewnętrzny single sign-on. Trzeba uzgodnić konkretny sposób dostępu z App Review.
- Content Rights pozostaje niezadeklarowane. Odczytany formularz oferuje Yes, potwierdzenie niezbędnych praw, albo No. To osobne oświadczenie właściciela; użytkownik nie został jeszcze o nie zapytany.

Przygotowano lokalne [drafty zapytań do Apple i OpenAI](../release/support-requests-DRAFT.md). Nie zostały wysłane.

## Status integracji

Obecny kod korzysta z logowania urządzeniowego Codex i trasy `chatgpt.com/backend-api/codex/realtime/calls`, a nie z publicznego OpenAI Realtime API. Prawo użycia tej integracji w bezpłatnej aplikacji ma status `OWNER_CONFIRMED` zgodnie z potwierdzeniem użytkownika. Nie oczekujemy ponownej decyzji właściciela. Nie oznacza to niezależnego potwierdzenia partnerstwa OpenAI ani potwierdzenia zasad retencji audio.

Nie deklarujemy konkretnej liczby dni przechowywania audio. Sam brak dokładnego okresu retencji nie blokuje wydania ani nie wymaga oczekiwania na dokumentację konkretnego endpointu; otwarta deklaracja App Privacy dotyczy celów użycia danych i klasyfikacji tracking opisanych powyżej.

## Źródła sprawdzone 10 listopada 2026

- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/): 2.1, 2.3, 5.1.1, 5.1.2(i), 5.2.2.
- [Apple App Store Connect: Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information): dane konta demonstracyjnego również dla zewnętrznego single sign-on.
- [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/).
- [Apple required reason API types](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).
- [OpenAI app-server](https://learn.chatgpt.com/docs/app-server).
- [Sign in with ChatGPT terms](https://openai.com/policies/sign-in-with-chatgpt-terms/).
- [SIWC preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations).
- [Apple DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements): dla konta indywidualnego publiczny adres lub skrytka pocztowa, telefon i e-mail; kontakt podlega weryfikacji.
- [Prawo przedsiębiorców, art. 25](https://eli.gov.pl/api/acts/DU/2018/646/text/U/D20180646Lj.pdf).
- [Apple: podpis i normalizacja nazwiska](https://developer.apple.com/forums/thread/843700).

## Weryfikacja zakończona

- Test zgody najpierw wykazał brak bramki przed wysłaniem audio; po zmianie zaliczono zakres integracyjny. Zgoda, odmowa, lokalny zapis, wylogowanie i spóźniona zgoda po Stop mają osobne asercje.
- W pierwszej pełnej regresji test UI dotknął Start w trakcie animacji obrotu. Zachowano wynik i zrzut; poprawiono wyłącznie synchronizację testu, używając istniejącego oczekiwania na stabilny układ. Wyniku tego biegu nie zaliczamy jako PASS.
- Po poprawce oba testy UI (zgody w sześciu językach i orientacjach oraz zrzuty sklepu) przeszły: `/private/tmp/cvx-free-ui-stable.xcresult`.
- Kontrole zasobów: 24 PASS; katalog lokalizacji: 103 klucze w sześciu językach; generowane prompty: 134 warianty. Rust: 16 PASS.
- Końcowa pełna regresja: `/private/tmp/cvx-free-regression-final.xcresult`, TEST SUCCEEDED 10 listopada o 11:30. AppTests: 48 przypadków, 47 zaliczonych, jeden świadomie pominięty pomiar rzeczywistej usługi; UI: 58 zaliczonych, zero błędów. Kod produkcyjny pozostawał zamrożony podczas biegu. Test prawdziwej usługi z audio jest oddzielnym zakresem i nie jest potwierdzony przez host UI.
- Odświeżono 24 surowe zrzuty średniego ekranu z końcowej zaliczonej regresji i zapisano pochodzenie w `release/screenshots/source-manifest.json`. Prezentacja używa stabilnych zrzutów dużego ekranu z poprzedniego zaliczonego biegu, zgodnie z własnym manifestem. Kontrola 48 eksportów potwierdziła wymiary Apple, nieprzezroczystość, komplet lokalizacji oraz zgodność hashy.

Wersja 1.0 pozostaje w Prepare for Submission z wybranym buildem 2. Nie wysłano jej do App Review i nie jest publicznie dostępna. Ten raport nie potwierdza zatwierdzenia aplikacji przez Apple ani niezależnie zweryfikowanego partnerstwa z OpenAI; potwierdzenie właściciela ma osobny status `OWNER_CONFIRMED`.
