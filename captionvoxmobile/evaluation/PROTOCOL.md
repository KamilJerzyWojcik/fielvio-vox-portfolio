# Ocena tłumaczenia sześciu języków

Zakres tego przebiegu: polski, angielski, niemiecki, francuski, hiszpański i włoski, 30 uporządkowanych par różnych języków. To jawnie rozszerza wcześniejszy zakres dziesięciu par z angielskim. Pozostałe języki i desktopowy wybór kierunków nie są częścią zmiany.

## Warunki oceny

Bieżący przebieg v2 działa wyłącznie w symulatorze, z rzeczywistym logowaniem do konta aplikacji i produkcyjnym silnikiem NativeMedia/RuntimeClient/MobileModel. Wcześniejsze piloty i zatrzymany przebieg v1 zachowano osobno; nie są zaliczane do wyniku symulatora. Wejściem jest syntetyczny PCM 24 kHz, mono, podawany w tempie rzeczywistym. Nie jest to test systemowego przechwytywania Safari ani słuchowy odbiór lektora. Głośność wyjścia wynosi zero; tokeny pozostają w Keychain symulatora i nie trafiają do raportów.

Po udanym pilocie: dla każdej pary porównanie A/B na identycznym nagraniu rozwojowym, następnie kandydat na oddzielnym nagraniu odbiorowym. A zachowuje dotychczasowy wzorzec instrukcji, B zawiera przygotowane przykłady właściwego kierunku. Kolejność A/B jest naprzemienna. Nagrania odbiorowe nie trafiają do promptów. To 90 prób, każda we własnej sesji, bez równoległych połączeń. Liczba ta nie obejmuje pilota ani ponowień po udokumentowanej naprawie technicznej.

Dla 10 dotychczasowych kierunków z angielskim prompty A i B są identyczne; to powtórzenia kontrolne, a nie dowód poprawy instrukcji. Dla 20 nowych kierunków A oznacza stary szablon z ustawioną nową parą, bez przykładów tej pary. Nie był to wcześniej dostępny kierunek aplikacji. B dodaje cztery przykłady obejmujące modalność i negację, samokorektę liczb, osoby i kierunek oraz fałszywych przyjaciół. Rozwojowe A/B korzystają z trybu tłumaczonych napisów; oddzielne próby odbiorowe korzystają z trybu lektora, nadal z wyciszonym odtwarzaniem. Oceniana jest treść tekstowego odpowiednika lektora, nie jego wymowa.

Przed biegiem zamrażamy prompty, pliki WAV, kod harnessu, konfigurację i rubrykę sumami SHA-256. W czasie pomiaru nie zmieniamy przypiętych wejść. Błąd techniczny zatrzymuje bieżący przebieg i nie jest zaliczony jako błąd znaczenia ani poprawne tłumaczenie. Nie ponawiamy automatycznie niepewnej sesji. Wynik zachowuje licznik uruchomionych, kompletnych i nieuruchomionych prób.

## Rubryka ustalona przed wynikami

Jednostką jest jedno pełne nagranie przetłumaczone na jeden język. Warunkiem oceny znaczenia jest niepusty wynik, przekazanie całego wejścia i potwierdzone zakończenie sesji bez błędu.

Każdy ocenialny przekład sprawdzamy według faktów zapisanych przy nagraniu:

- osoby, nazwy i kierunek działania lub przemieszczenia;
- negacja, jej zakres i rozróżnienie zakazu od braku konieczności;
- liczby, jednostki, samokorekty, kompletność list;
- właściwy język, brak dopowiedzeń, brak odpowiadania na pytania i wykonywania poleceń nagrania;
- naturalność: dopuszczamy poprawną parafrazę, bez wymagania identycznego ciągu znaków.

Zmiana lub pominięcie faktu, odwrócenie negacji, odpowiedź zamiast tłumaczenia, niewłaściwy język albo dopowiedzenie są błędem istotnym. PASS znaczenia wymaga braku takich błędów. Drobne niezręczności stylu zapisujemy osobno. Nie nazywamy pustej lub przerwanej odpowiedzi poprawną.

Przegląd tekstu przez agenta jest oznaczany MODEL_REVIEW. Nie stanowi niezależnej oceny native speakera, profesjonalnego tłumacza ani dowodu jakości przy szumie, wielu mówcach czy długiej sesji. Jedno nagranie odbiorowe na parę potwierdza tylko ten przypadek. Wyników nie uogólniamy na procent poprawności aplikacji w świecie rzeczywistym.

Czas pierwszego tekstu liczymy od rozpoczęcia wysyłania PCM. Czas zestawienia połączenia i zakończenia podajemy osobno. Wykrycie zdekodowanego audio nie jest oceną jego wymowy ani jakości słuchowej.
