# Przewijana lista głosów

Aktualny opis zachowania należy do [APP-BEHAVIOR.md](../APP-BEHAVIOR.md). Ten raport zachowuje dowody zmiany z 9 listopada 2026.

Wybór głosu w Opcje → Lektor korzysta z jednej pionowo przewijanej listy. Wspólny `MobileChoiceList` obsługuje głosy i trzy wybory języka. Usunięto nieużywany pager głosów. Zaznaczenie, przewinięcie do bieżącej pozycji po otwarciu, wybór przez dotknięcie i powrót do ustawień mają jednego właściciela. Głos pozostaje zablokowany podczas sesji i pauzy.

Nie dodano nowych tekstów, głosów ani zmian silnika audio. Nagłówek korzysta z istniejącego tłumaczenia w sześciu językach, a nazwy głosów nadal pochodzą z runtime.

Red: nowy test wykazał brak jednej przewijanej listy w dotychczasowym ekranie. Dowód: `/private/tmp/cvx-voice-list-red.xcresult`. Nowy zakres sprawdza wybór pierwszego i ostatniego głosu, ponowne otwarcie z zaznaczeniem, brak stron i strzałek oraz 24 kombinacje sześciu języków, dwóch rozmiarów tekstu i obu orientacji. Powiązane testy sprawdzają listę języków oraz nawigację trybów i Lite.

Końcowe wyniki, hashe kodu i status pakietu są zapisywane w [readback.json](evidence/voice-list-2026-11-09/readback.json). Kontrolowany host UI współdzieli widoki z produkcją. Jego wynik nie stanowi odbioru rzeczywistego logowania, audio ani instalacji na iPhonie.

Zrzut z zaliczonego zakresu, największy tekst w poziomie:

![Przewijana lista głosów z zaznaczonym Sol](evidence/voice-list-2026-11-09/voice-list-polish-largest-landscape.png)

## Końcowy odbiór

Pełna regresja na zamrożonym kodzie: 74 testy aplikacji i 47 testów UI zaliczone, 1 pomiar rzeczywistego modelu jawnie pominięty, 0 niepowodzeń. Czas przebiegu Xcode: 1204,186 s. [Podsumowanie Xcode](evidence/voice-list-2026-11-09/xcode-summary.json). Dodatkowo zaliczone: 53 testy Swift Core, 33 testy zasobów Python, 3 testy istniejącego binarnego runtime oraz kontrola lokalizacji i generowanych zasobów. Źródła runtime pasują do potwierdzenia jego wcześniejszej budowy.

Release Full zbudowany, podpis zweryfikowany, kod zgodny z zapisanymi hashami. iPhone pozostaje sparowany bez aktywnego połączenia, dlatego tej wersji nie zainstalowano na urządzeniu. Zaliczenie hosta UI nie jest potwierdzeniem instalacji ani nowym testem fizycznego lektora.
