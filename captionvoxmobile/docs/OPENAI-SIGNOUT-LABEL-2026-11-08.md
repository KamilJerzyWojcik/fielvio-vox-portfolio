# Etykieta wylogowania z OpenAI

2026-11-08. Zmieniono wyłącznie `mobile.signOut` w 11 językach oraz nazwę przycisku w opisie działania. Polski tekst: „Wyloguj z OpenAI”.

Kontrola artefaktu potwierdziła zmianę jednego klucza i obecność nazwy OpenAI we wszystkich 11 skompilowanych etykietach. Kod aplikacji i testy pozostały bez zmian.

Trzy istniejące testy UI przeszły: Opcje i wylogowanie, osiągalność przy największym polskim tekście oraz ekrany w 11 językach przy zwykłym rozmiarze tekstu. Obejrzano polski zrzut Opcji. Podpisany Release Lite zbudowano, zainstalowano i odczytano jego obecność na iPhonie. Nie wylogowywano prawdziwego konta użytkownika na telefonie.

Pełna wcześniejsza regresja 137 przypadków pozostaje osobnym wynikiem w [zachowanym raporcie](validation/2026-11-08-before-openai-signout-label.json). Dla tej kosmetycznej zmiany nie dodawano testów ani nie powtarzano całego zestawu. Aktualne logi i hashe: [VALIDATION.json](VALIDATION.json). Opis aplikacji: [APP-BEHAVIOR.md](../APP-BEHAVIOR.md).
