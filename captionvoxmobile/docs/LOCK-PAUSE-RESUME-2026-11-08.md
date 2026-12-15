# Historyczny eksperyment: pauza i automatyczne przygotowanie wznowienia

Eksperyment wycofany na żądanie użytkownika po zgłoszeniu błędów w kolejnych próbach i niestabilnego zachowania Zatrzymaj. Końcowa regresja została przerwana. Aktualny wariant opisuje [raport ręcznego wznowienia](MANUAL-RESUME-2026-11-08.md). Nie traktować wcześniejszych wyników tego eksperymentu jako odbioru aktualnej wersji.

Data rozpoczęcia: 8 listopada 2026. Właścicielem bieżącego opisu funkcji jest [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Ten raport zachowuje dowody cyklu, a nie drugi opis produktu.

## Kontrakt i granice

Żądanie: po zablokowaniu telefonu pauza zamiast błędu, następnie wznowienie po odblokowaniu. Implementacja obejmuje przygotowanie wznowienia po powrocie do CaptionVox z normalną systemową zgodą. Nie obiecuje ciągłego przechwytywania za blokadą ani samoczynnego startu nad YouTube.

Publiczne sygnały UIKit potwierdzają dostępność chronionych danych. Nie są uniwersalnym, natychmiastowym API stanu ekranu. Właścicielem decyzji o wznowieniu jest `MobileModel`: samo `userStopped` nie wystarcza, ponieważ obejmuje również ręczne zatrzymanie udostępniania. Jeśli zatrzymanie capture wyprzedzi wiarygodne potwierdzenie blokady, aplikacja pozostaje przy ręcznym Wznów. Brak sygnału nie jest zastępowany opóźnieniem ani zgadywaniem.

Nie zmieniono publicznego ABI, protokołu OpenAI, promptów ani sposobu przechwytywania. Nowa próba korzysta z istniejącego systemowego pickera. Nie zachowuje filtra do niejawnego ponownego przechwytywania.

## Red i poprawki

1. Test zakończenia capture z `-3817` odtworzył brak pauzy, widoczny błąd i odblokowanie konfiguracji. Wynik: 1 test, 3 nieudane asercje. Dowód: `/private/tmp/cvx-lock-pause-red-allowed.xcresult` i odpowiadający log.
2. Po zmianie wspólnej obsługi zakończenia capture pierwsze 42 testy sesji przeszły. Rozszerzenie o anulowaną zgodę, różną kolejność sygnałów ochrony danych oraz nieudane zamknięcie także przeszło: 77 testów app/rendering/resource, 1 jawnie pominięty pomiar prawdziwego modelu. Dowód: `/private/tmp/cvx-lock-pause-green2.xcresult` (testy UI w tym samym wyniku miały oddzielną porażkę).
3. Test UI najpierw ujawnił wadę hosta: pionowa szerokość 375 pt pozostawała po obrocie. Naprawiono obrót wymiarów na 667 × 375 oraz ponowny odczyt granic podczas animacji. Nie zmniejszono wymagań widoczności. Zrzut drugiego biegu ujawnił rzeczywiste wypchnięcie przycisków przez niemiecki status przy największym tekście w poziomie. Wspólny widok lektora korzysta teraz z istniejących kompaktowych wyborów i pomija dekorację w tym układzie. Dowody: `/private/tmp/cvx-lock-pause-green2.xcresult`, `/private/tmp/cvx-lock-pause-layout.xcresult`.
4. Osobny test odtworzył kasowanie pauzy przez spóźnione `sideband.closed`: 1 test, 3 nieudane asercje. Zdarzenia zakończonej epoki są odrzucane na wejściu obu ścieżek zdarzeń modelu. Dowód: `/private/tmp/cvx-lock-pause-late-red.xcresult`.

## Źródła

- [Apple: SCStreamError](https://developer.apple.com/documentation/screencapturekit/scstreamerror), `userStopped` traktować jako zamierzone zakończenie, bez wnioskowania z samego kodu o blokadzie.
- [Apple: protectedDataWillBecomeUnavailableNotification](https://developer.apple.com/documentation/uikit/uiapplication/protecteddatawillbecomeunavailablenotification), sygnał poprzedza niedostępność chronionych plików.
- [Apple: protectedDataDidBecomeAvailableNotification](https://developer.apple.com/documentation/uikit/uiapplication/protecteddatadidbecomeavailablenotification), sygnał ponownej dostępności danych.
- [Apple: Capturing screen content on iOS](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-on-ios), normalna ścieżka systemowego wyboru i zgody na udostępnianie.
- [Pomiar na iPhonie przed zmianą](SCREEN-LOCK-2026-11-08.md) i [badanie możliwości](SCREEN-LOCK-RESEARCH-2026-11-08.md).

## Odbiór

Pakiet Release Full został podpisany i zainstalowany, lecz pełna regresja została przerwana po zgłoszeniu problemów. Użytkownik podał, że pierwsza próba wyświetliła zgodę, kolejne kończyły się błędem, a Zatrzymaj działało niestabilnie. Na jego prośbę eksperyment zastąpiono ręcznym wznowieniem. Wyniki kontrolowane tej wersji nie są odbiorem bieżącego rozwiązania.

## Informacja z próby fizycznej

Użytkownik zgłosił: „Jest pauza ale nie uruchamia się ponownie po odblokowaniu”. W odczytanym zrzucie na pierwszym planie pozostawała inna aplikacja z nagraniem, więc nie odczytano konkretnego statusu CaptionVox. Poproszono o powrót do CaptionVox bez naciskania Wznów i dokładny status. Do uzyskania odpowiedzi nie oznaczać automatycznego wznowienia jako działającego na telefonie. Zrzut innej aplikacji pozostaje wyłącznie lokalny i nie jest częścią raportu.

Następnie agent aktywował istniejący proces CaptionVox przez `devicectl`, bez naciśnięcia Wznów. [Zrzut po powrocie](evidence/lock-pause-resume-2026-11-08/device-sharing-after-return.png) pokazuje systemowy panel aktywnego udostępniania z licznikiem `00:02` i akcją zakończenia udostępniania. Jest to dowód panelu aktywnego capture po powrocie, a nie odbiór słyszalnego lektora ani wznowienia przy pozostawieniu innej aplikacji na pierwszym planie. Nie ustalono, czy w tym czasie użytkownik dodatkowo obsłużył zgodę systemową.
