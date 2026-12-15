# Lektor po zablokowaniu ekranu: badanie 8 listopada 2026

Status po odczycie iPhone'a: **potwierdzone zatrzymanie ScreenCaptureKit przy blokadzie ekranu, kod -3817; brak zaimplementowanej poprawki**. Zgłoszenie użytkownika: po blokadzie iPhone'a aplikacja YouTube nadal odtwarza oryginał, a lektor CaptionVox milknie. Pierwsze badanie obejmowało wyłącznie symulator; później użytkownik zlecił aktualizację aplikacji, sam powtórzył próbę i upoważnił odczyt błędu z telefonu.

## Potwierdzona sekwencja na urządzeniu

Po autoryzacji administratora pobrano lokalnie log systemowy iPhone'a. Dla procesu CaptionVoxMobile 1999, z pakietu zainstalowanego w tym badaniu, zapisano:

| Czas lokalny CET | Zdarzenie |
| --- | --- |
| 22:44:25.425503 | `replayd`: `device locked notification` |
| 22:44:25.426666 | `SCCaptureSession handleSystemDeviceLockedWarning`: `will stop for device locked warning` |
| 22:44:25.437095 | Warstwa capture: `audioDidStop=1` |
| 22:44:25.440969 | CaptionVoxMobile, `SCStreamManager`: `com.apple.ScreenCaptureKit.SCStreamErrorDomain`, `Code=-3817` |
| 22:44:26.410388 | CaptionVoxMobile: dezaktywacja sesji AVAudioSession |

[Pięć wybranych wpisów i pochodzenie dowodów](evidence/screen-lock-2026-11-08/device-lock-cause.json). Apple nazywa kod `-3817` jako `userStopped`; zaleca traktowanie go jako działania użytkownika, nie awarii. [Opis Apple](https://developer.apple.com/documentation/screencapturekit/scstreamerror/code/userstopped). W tej konkretnej próbie log pokazuje blokadę urządzenia jako wyzwalacz, nie naciśnięcie Stop w CaptionVox. Numer pochodzi także z nagłówka SCError.h w SDK iOS 27.2.

Kod aplikacji zamienia ten callback na `capture_stopped_-3817`. To wniosek z implementacji i odczytanego callbacku, a nie odczyt pola `MobileModel.errorCode` debuggerem. Zrzut ekranu aplikacji potwierdził ogólny komunikat „Coś poszło nie tak”.

Pierwsze podłączenie debuggera zostało zablokowane przez automatyczną kontrolę. Po świadomej zgodzie użytkownika podłączenie było możliwe, ale odczyt pola nie powiódł się. Ograniczona próba po sprawdzeniu kodu narzędzia zakończyła się błędem synchronizacji attach; później stary proces przestał być dostępny. Ostateczna diagnoza opiera się na logach sprzed użycia debuggera. Na końcu odczyt procesu potwierdził ponownie działającą aplikację, PID 2024, z tego samego pakietu. Nie odczytano danych logowania ani treści transkrypcji z pamięci.

Wniosek dotyczy tej instalacji i iOS 27.2: lektor traci źródło audio, ponieważ system kończy capture po blokadzie. Prawidłowa konfiguracja odtwarzania w tle nie wystarcza do utrzymania tego źródła. Nie potwierdzono publicznego ustawienia SDK, które pozwalałoby ten strumień utrzymać po blokadzie. Nie zmieniono kodu programu w ramach odczytu błędu.

Poniższe sekcje zachowują chronologię pierwszego badania i aktualizacji; ich niepotwierdzone hipotezy zostały rozstrzygnięte powyższym pomiarem. Pełne archiwum pozostaje poza repozytorium. Narzędzie Apple zignorowało filtr przy pobieraniu z telefonu; do repozytorium zapisano tylko pięć wpisów dotyczących przyczyny.

## Ustalenia początkowe, przed logami z telefonu

- Apple dokumentuje odtwarzanie przy blokadzie dla kategorii `playback` i trybu audio w tle. Oba ustawienia są już obecne w CaptionVox. [Dokumentacja odtwarzania](https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback).
- Przykład ScreenCaptureKit opisuje przechwytywanie całego ekranu podczas działania w tle z `screen-capture`. Nie rozstrzyga ciągłości próbek audio z YouTube po blokadzie telefonu. [Przykład iOS](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-on-ios).
- Scena aplikacji nie kończy sesji przy przejściu w tło. Odtwarzacz iOS korzysta z RemoteIO z wyłączonym wejściem mikrofonowym. Dane logowania mają dostępność Keychain `AfterFirstUnlockThisDeviceOnly`.
- Systemowa dezaktywacja audio, błąd capture albo błąd połączenia mogą zakończyć sesję. Kod zachowuje odrębne przyczyny, ale dostępne historyczne logi nie zawierają zdarzenia przypisanego do zgłoszonej blokady.
- Obecny kod ignoruje dezaktywację zainicjowaną przez samą aplikację. To poprawka z wcześniejszego zadania, a nie potwierdzone rozwiązanie tego zgłoszenia. Nie instalowano jej w tym przebiegu na telefonie.

## Weryfikacja

`AudioDeactivationTests`: 1 test PASS na iPhone 18 Pro Simulator, iOS 27.2. Sprawdzono rozróżnienie źródła `.app`, `.system` oraz braku kontekstu. Jest to test decyzji aplikacji, nie test rzeczywistej blokady ani odsłuchu.

Odczyt zbudowanego pakietu potwierdził edycję `full` i tryby `screen-capture`, `audio`. Log testu oraz hashe sprawdzonych źródeł są w `evidence/screen-lock-2026-11-08/`. Nie zmieniono kodu programu, nie wykonywano pełnej regresji ani połączenia z OpenAI.

## Pierwotny plan pomiaru, wykonany w późniejszym odczycie logów

Po osobnej zgodzie na odejście od testów wyłącznie w symulatorze: powiązać konkretny pakiet iOS z próbą YouTube, odnotować moment blokady oraz przechwycić kod pierwszego przerwania. Rozróżnić zatrzymanie SCStream, dezaktywację AVAudioSession, brak dalszych próbek przy aktywnym streamie oraz utratę transportu. Przy braku wystarczających logów dodać ograniczoną diagnostykę stanów i liczników, bez treści audio, transkrypcji i tokenów.

Dopiero wynik wskazuje właściciela poprawki. Nie ignorować zatrzymania capture przez system, nie wznawiać odtwarzania po Stop i nie używać mikrofonu ani sztucznego cichego odtwarzania do podtrzymywania procesu. Potwierdzenie obsługi audio w tle nie jest odbiorem ciągłego tłumaczenia po blokadzie.

## Aktualizacja na życzenie użytkownika

Po badaniu użytkownik polecił zaktualizować aplikację na iPhonie i zapowiedział własny test. Zbudowano aktualny Release Full, sprawdzono generowane zasoby (134 prompty), komplet lokalizacji (81 kluczy w sześciu językach) i podpis. Zainstalowano pakiet na iPhone KW z iOS 27.2. Niezależny odczyt listy aplikacji potwierdził nazwę CaptionVox oraz nowy adres instalacji zgodny z wynikiem instalatora. Edycję Full i tryby audio w tle odczytano z instalowanego pakietu. Dowody: `device-full-artifact.json`, `device-install.json`, `device-install-readback.json` w folderze tego badania.

Aktualizacja obejmuje wcześniejsze zmiany, w tym rozróżnianie źródła dezaktywacji audio. Nie dodano nowej poprawki blokady ekranu i nie wykonano próby audio na telefonie za użytkownika. Odbiór po blokadzie pozostaje otwarty.
