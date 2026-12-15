# Utrzymanie lokalizacji FielvioVox

Opis zachowania użytkowego należy do [APP-BEHAVIOR.md](../APP-BEHAVIOR.md#spójny-język-interfejsu). Ten dokument opisuje sposób wprowadzania zmian i kontroli, bez nadawania wynikom testów statusu odbioru na telefonie.

## Właściciele

- [Localizable.xcstrings](../Resources/Localizable.xcstrings) jest jedynym katalogiem tekstów aplikacji. Każdy klucz ma wersje `en`, `pl`, `de`, `fr`, `es`, `it` i komentarz kontekstowy. Mobilny zakres języków należy do [config/languages.json](../config/languages.json); nazwy języków nadal pochodzą ze wspólnego rejestru produktu.
- [MobileLocalization](../Sources/Core/MobileLocalization.swift) jest jedyną granicą wyboru tekstu i formatowania. Wybiera jawnie zasoby języka wskazanego przez przekazane `Locale`. [MobileLanguagePreference](../Sources/Core/MobileLanguagePreference.swift) rozwiązuje niezależną preferencję języka aplikacji.
- [MobileStringKey](../Sources/Core/MobileStringKey.swift) jest generowanym API kluczy. Nie edytuj go ręcznie i nie twórz równoległej listy kluczy w widoku.
- [localization_contract.py](../scripts/localization_contract.py) definiuje wykonywalny kontrakt katalogu, zgodność generowanych zasobów i uruchomienie [kontroli SwiftSyntax](../scripts/check_localization_syntax.swift). Szczegółowe reguły walidacji należą do tego kodu. [Testy integracyjne](../Tests/ResourceTests/test_localization_contract.py) sprawdzają pliki katalogu, generowane API, opis zgody i współpracę z kompilatorem oraz SwiftSyntax.

## Dodanie lub zmiana tekstu

Zmień katalog we wszystkich sześciu językach. Każda wartość ma być niepusta, oznaczona `translated` i zgodna znaczeniowo z działaniem opisanym w specyfikacji. Zachowaj identyfikatory oraz typy argumentów formatowania. Tłumaczenie może przestawiać argumenty przez pozycjonowane placeholdery, ale nie usuwać ich ani zmieniać typów. Uzupełnij komentarz o miejsce użycia, znaczenie akcji i nazwy własne. W tekstach nie używaj znaku Unicode U+2014.

W widoku używaj [MobileText i MobileLabel](../Sources/UI/MobileLocalizationView.swift) z `MobileStringKey`; dostępne są też `mobileTitle`, `mobileAccessibilityLabel` i `mobileAccessibilityHint`. Dla tekstu mierzonego przez UIKit, komunikatu formatowanego albo innego konsumenta `String` wywołaj `MobileLocalization`, przekazując `locale` z `@Environment(\.locale)`. Ten sam rozstrzygnięty tekst ma trafić do pomiaru i prezentacji.

```swift
@Environment(\.locale) private var locale

MobileText(.ready)
MobileLabel(.settings, systemImage: "gearshape")

let title = MobileLocalization.text(.helpChooseTitle, locale: locale)
let remaining = MobileLocalization.remaining(seconds, locale: locale)
```

Nie używaj `String(localized:)`, `NSLocalizedString`, `LocalizedStringKey` ani własnego wyboru bundla poza właścicielem lokalizacji. Sam argument `locale` w `String(localized:)` nie zastępuje wyboru właściwych zasobów. Nie formatuj liczb przez domyślne ustawienia procesu w widoku. `MobileLocalization` obsługuje liczby, procenty, opis pozycji strony i czas Lite.

`Text(verbatim:)` służy do już rozstrzygniętego tekstu lub jawnych danych: treści napisów, kodu logowania, nazw głosów i nazw języków z rejestru. Nazwy FielvioVox i FielvioVox Lite mają właściciela `MobileBrand`. OpenAI i ChatGPT pozostają nazwami własnymi wewnątrz tłumaczonych zdań. Nie oznaczaj całego zdania jako nazwy własnej i nie przenoś etykiety do zmiennej, aby ominąć katalog. Identyfikatory dostępności i nazwy SF Symbols są identyfikatorami technicznymi, nie tłumaczeniami.

Opis zgody na przechwytywanie należy do klucza `mobile.captureExplanation`. [generate_project.py](../scripts/generate_project.py) tworzy z niego `Resources/Privacy/<język>.lproj/InfoPlist.strings`, a angielską wartość przekazuje przez ustawienie budowania `CAPTIONVOX_CAPTURE_DESCRIPTION`. W `Resources/Info.plist` wymagany jest klucz `NSScreenCaptureUsageDescription` z dokładną wartością `$(CAPTIONVOX_CAPTURE_DESCRIPTION)`. To odwołanie do katalogu, nie drugie źródło tekstu. Kontrakt wymaga tego placeholdera i odrzuca ręcznie wpisany opis. Nie poprawiaj ręcznie wygenerowanych kopii. O języku wyświetlenia systemowej zgody decyduje iOS.

Sprawdź też bazowy `Info.plist` w rzeczywiście zbudowanej aplikacji: musi zawierać rozwinięty angielski opis zgodny z katalogiem. Sama obecność sześciu lokalizowanych `InfoPlist.strings` ani ustawienia `INFOPLIST_KEY_NSScreenCaptureUsageDescription` nie potwierdza obecności wymaganego klucza bazowego. Test `testBaseInfoPlistContainsTheGeneratedCaptureDescription` odczytuje `Bundle.main.infoDictionary` bez maskowania braku klucza przez lokalizowane zasoby i odrzuca nierozwinięty placeholder. Wynik tej kontroli raportuj dopiero po uruchomieniu testu na aktualnym artefakcie.

## Kontrole przed odbiorem

Opis dostępu do mikrofonu w module Rozmowy ma tego samego właściciela: klucz `mobile.callsMicrophoneExplanation` w katalogu. Generator tworzy sześć wartości `NSMicrophoneUsageDescription` w `InfoPlist.strings` oraz bazowe ustawienie `CAPTIONVOX_MICROPHONE_DESCRIPTION`. `Resources/Info.plist` odwołuje się do tego ustawienia placeholderem. Kontrakt odrzuca brak lub ręczną kopię opisu. Sprawdzaj obie zgody w finalnym bundlu: przechwytywanie ekranu dotyczy Na żywo, mikrofon dotyczy Rozmów.

Polecenia uruchamiaj z katalogu `captionvoxmobile`. Po zmianie katalogu lub zakresu języków odśwież generowane klucze i zasoby, a następnie wykonaj bramki:

```sh
python3 scripts/localization_contract.py --generate
python3 scripts/generate_resources.py
python3 scripts/generate_project.py
python3 scripts/localization_contract.py
python3 scripts/generate_resources.py --check
```

Generacja nie zastępuje walidacji. [build.py](../scripts/build.py) generuje zasoby i projekt, a następnie uruchamia kontrakt przed `xcodebuild`. Bezpośrednie budowanie w Xcode również uruchamia fazę `Validate localization contract` przed kompilacją aplikacji i hosta UI. Nieaktualne typowane klucze trzeba odświeżyć jawnie; nie wyłączaj tej fazy ani sprawdzania źródeł, żeby zaliczyć build.

Kontrole powiązanego zakresu:

```sh
python3 -m unittest discover -s Tests/ResourceTests -p 'test_localization_contract.py' -v
xcrun simctl list devices available
xcodebuild -project FielvioVox.xcodeproj -scheme FielvioVox \
  -destination 'platform=iOS Simulator,id=UUID_Z_LISTY' \
  -parallel-testing-enabled NO \
  -only-testing:FielvioVoxAppTests/MobileLocalizationResourceTests \
  -only-testing:FielvioVoxUITests/FielvioVoxUITests/testSelectedAppLanguageControlsHelpPreviewAndLiteOnPolishSystem \
  -only-testing:FielvioVoxUITests/FielvioVoxUITests/testAllSupportedLanguagesHaveReachableMainActions \
  -only-testing:FielvioVoxUITests/FielvioVoxUITests/testAutomaticLanguageUsesTheFirstSupportedSystemPreference \
  -only-testing:FielvioVoxUITests/FielvioVoxUITests/testRemovedAndUnsupportedSystemLanguagesUseTheSharedEnglishFallback \
  test
```

Wstaw identyfikator dostępnego symulatora zamiast `UUID_Z_LISTY`. Kontrakt i jego testy korzystają z SwiftSyntax w wybranym pełnym toolchainie Xcode. Końcową regresję i wymagane kontrole wydania wykonuj według wspólnego cyklu jakości oraz [instrukcji projektu](../README.md#kontrole-lokalne), po zakończeniu zmian.

## Co sprawdzają testy

| Warstwa | Wymagane sprawdzenie |
| --- | --- |
| Kontrakt zasobów | Brak języka, pusta wartość, stan `needs_review`, zły placeholder, nieaktualne klucze lub opis zgody oraz obejście katalogu w Swift powodują błąd. Bazowy plik źródłowy `Info.plist` musi zawierać dokładny placeholder opisu zgody, bez ręcznej kopii tekstu. Literówkę w typowanym kluczu odrzuca kompilator. |
| [MobileLocalizationResourceTests](../Tests/AppTests/MobileLocalizationResourceTests.swift) | Każdy typowany klucz rozwiązuje się w sześciu rzeczywistych lokalizacjach bundla aplikacji. Sekwencja języków w jednym procesie i `es_MX` sprawdzają zmianę języka oraz wariant regionalny. Osobny test wymaga rozwiniętego opisu zgody w bazowym `Info.plist` rzeczywistego bundla, zgodnego z angielską wersją katalogu. |
| [testSelectedAppLanguageControlsHelpPreviewAndLiteOnPolishSystem](../Tests/UITests/FielvioVoxUITests.swift) | Host ma `AppleLanguages=(pl)` i `AppleLocale=pl_PL`, a wybór aplikacji kolejno `en`, `de`, `fr`. Asercje porównują konkretną treść instrukcji, próbki napisów, opisu strony VoiceOver i informacji Lite z wybranym językiem. |
| [testPrivacyAndGuideFitAllLanguagesTextSizesAndOrientations](../Tests/UITests/FielvioVoxUITests.swift) | Oddzielne ekrany polityki i instrukcji: sześć języków aplikacji na polskim systemie, mały ekran, zwykły i największy tekst, jasny/ciemny wygląd oraz obie orientacje. Porównuje rzeczywiste tytuły i wstęp oraz sprawdza dostępność nawigacji i strzałek. |
| Pozostałe testy języka UI | Wszystkie sześć języków ma dostępne główne akcje. Automatyczny wybór bierze pierwszy obsługiwany język systemowy, a brak obsługi i dawny usunięty wybór przechodzą do określonego fallbacku. |

Nowy ekran rozszerza ten zakres o własne treści i stany, w tym błędy oraz oczekiwanie. Wymagaj asercji tekstu przy rozbieżności języków systemu i aplikacji, a nie tylko istnienia elementu. Obejmij sześć języków, zmianę wyboru bez restartu, zwykły i dostępnościowy rozmiar tekstu, obie orientacje, wartości suwaków, VoiceOver i dostępność przycisków. Zachowuj aktualny temat lub wybór przy ponownym podziale na strony.

Test hosta nie potwierdza prawdziwego logowania, uprawnień konta, sesji Live ani działania audio na iPhonie. Raportuj faktyczne wyniki osobno od wymaganego zakresu i nie przenoś PASS z wcześniejszej wersji na nowy build.
