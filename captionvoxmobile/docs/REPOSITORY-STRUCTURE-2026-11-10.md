# Porządkowanie źródeł CaptionVox

Zmiana dotyczy prywatnego repozytorium `captionvox-mobile`, nie pierwotnego workspace FielvioTech.

## Zakres

- Historyczny katalog `Szept/` przeniesiono do `shared/`.
- Pakiet budowania `szept` przemianowano na `captionvox_shared`.
- Właścicielem ścieżek używanych przez generowanie zasobów i budowanie mediów/runtime jest `scripts/project_paths.py`.
- Zaktualizowano importy, pochodzenie generowanych zasobów, dokumentację oraz kontrole integracyjne.
- Własny kod iPhone'a, strona oraz historyczne manifesty zachowują zakres i odpowiedzialności. Nie zmieniono treści promptów, języków, protokołu ani C ABI.

## Odbiór

Dwa nowe testy przed zmianą zakończyły się błędem brakujących źródeł `shared`. Po przeniesieniu sprawdzają rzeczywistą generację zasobów z odseparowanego katalogu, także ze spacjami w ścieżce, oraz przygotowanie iOS-owego kodu mediów bez modyfikowania wspólnych oryginałów.

Końcowe wyniki:

- 26 kontroli integracyjnych zasobów: PASS.
- Kontrola lokalizacji: 103 typowane klucze w sześciu językach, PASS.
- 134 wygenerowane konfiguracje promptów: PASS. Porównanie przed i po wykazało identyczne instrukcje, początkowe elementy, konfigurację sesji, wartości domyślne i parametry audio. Zmieniły się ścieżki/hashe pochodzenia źródeł.
- Budowanie strony i kontrola 24 stron: PASS. Treść strony pozostała bez zmian.
- Release dla symulatora: BUILD SUCCEEDED, z istniejącymi bibliotekami natywnymi i lokalnym podpisem ad hoc.

Nie przebudowywano całego checkoutu WebRTC ani biblioteki Rust i nie powtarzano odsłuchu usługi, UI ani testu na fizycznym iPhonie. Kompilacja nie stanowi potwierdzenia jakości tłumaczenia. Kod natywnych bibliotek i Swift oraz treść promptów pozostały niezmienione; test natywnego przygotowania obejmuje przeniesione ścieżki.
