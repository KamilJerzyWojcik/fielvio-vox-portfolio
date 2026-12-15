# Komunikat pauzy na ekranie głównym

Aktualny opis produktu należy do [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Ten raport zachowuje dowody zmiany z 9 listopada 2026.

Po systemowym przerwaniu przechwytywania ekran zachowuje wybór trybu i języków nad komunikatem oraz przyciskami Wznów i Zatrzymaj. Wybory pozostają zablokowane podczas pauzy. Nie zmieniono logiki sesji, ręcznego wznowienia, audio ani promptów.

## Cykl zmiany

- Red: test zażądał widocznego, zablokowanego wyboru trybu oraz języków. Dotychczasowy ekran nie zawierał wyboru trybu. Wynik: `/private/tmp/cvx-pause-header-red.xcresult`.
- Pierwszy układ zachował konfigurację, ale największy tekst lektora w poziomie wypychał komunikat i przyciski poza ekran. Zrzut oraz opis dostępności potwierdziły przycięcie. Wynik: `/private/tmp/cvx-pause-header-scope.xcresult`.
- Komunikat otrzymał standardowy styl statusu aplikacji, bez limitowania Dynamic Type. Druga próba ujawniła zbyt wysoką nazwę trybu w niemieckim przy największym tekście. Wynik: `/private/tmp/cvx-pause-header-scope2.xcresult`.
- Wspólna krótka nazwa trybu obejmuje teraz także lektora we wszystkich sześciu językach. Pełna nazwa pozostaje etykietą VoiceOver i tytułem na liście wyboru. Trzecia próba zaliczyła 48 wariantów Full i wykazała oddzielnie kolizję z bannerem Lite. Wynik: `/private/tmp/cvx-pause-header-scope3.xcresult`.
- Przy dużym tekście w poziomie banner Lite zajmuje miejsce obok komunikatu, nad akcjami. Końcowy zakres zaliczył 3 testy: 48 wariantów Full, 12 wariantów Lite oraz kontrolę pełnych etykiet trybu dla VoiceOver. Wynik: `/private/tmp/cvx-pause-header-scope4.xcresult`.

## Granice odbioru

Testy osobnego hosta UI nie zastępują rzeczywistej sesji audio i wielokrotnego wznowienia na telefonie. Bieżąca poprawka została zainstalowana jako Full. Niezależny odczyt aplikacji i adres procesu potwierdziły nowy pakiet. Po uruchomieniu ekran główny zachował logowanie i wybór Lektor, Deutsch → Polski, ze statusem „Gotowe”, bez bannera Lite i bez widocznego błędu. Nie uruchamiano sesji audio. Użytkownik wykonuje osobny odbiór fizyczny.

## Dowody układu

![Komunikat pod zachowaną konfiguracją](evidence/pause-header-2026-11-09/landscape.png)

![Ten sam ekran przy największym tekście](evidence/pause-header-2026-11-09/largest-landscape.png)

Wyniki kontroli i hashe źródeł zawiera [readback.json](evidence/pause-header-2026-11-09/readback.json). Pakiet Release Full zbudowany i podpis zweryfikowany. Końcowa regresja Xcode zaliczona: 74 testy aplikacji i 50 testów UI, razem 124 zaliczone, 1 pomiar rzeczywistej usługi celowo pominięty, 0 niepowodzeń. Czas od rozpoczęcia do zakończenia z podsumowania Xcode: 1474.695 s. [Podsumowanie regresji](evidence/pause-header-2026-11-09/regression-summary.json). Po przebiegu hashe źródeł nadal zgadzają się z zamrożoną wersją.

Dowód uruchomienia na iPhonie: [zrzut ekranu](evidence/pause-header-2026-11-09/device-ready.png). Instalacja zachowała dane aplikacji.

Dodatkowo: 53 testy Swift Core i 33 testy zasobów Python zaliczone, kontrakt 83 kluczy w sześciu językach oraz generowane zasoby zgodne. Trzy testy istniejącego runtime zaliczone po przyznaniu dostępu do lokalnego serwera testowego; pierwsza próba w sandboxie odrzucała otwarcie lokalnego portu. Runtime nie był przebudowywany, a jego źródła pasują do zachowanego potwierdzenia budowy.
