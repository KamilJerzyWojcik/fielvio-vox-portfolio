# FielvioVox

FielvioVox na iPhone’a zamienia dźwięk odtwarzany na telefonie w napisy w oryginale, tłumaczone napisy lub tłumaczenie głosowe. Obsługuje polski, angielski, niemiecki, francuski, hiszpański i włoski. W aplikacji logujesz się własnym kontem OpenAI.

- [Aplikacja iOS i instrukcja budowania](captionvoxmobile/README.md)
- [Działanie aplikacji](captionvoxmobile/APP-BEHAVIOR.md)
- [Strona FielvioVox](https://fielviovox.fielvio.pl/)
- [Zasady dla współtwórców i agentów](captionvoxmobile/AGENTS.md)

Na Macu z Xcode i SDK iOS 27 lub nowszym uruchom poniższe polecenie z katalogu głównego. Zbuduje interfejs na symulatorze także przed przygotowaniem bibliotek tłumaczenia.

```sh
python3 captionvoxmobile/scripts/build.py --destination simulator --allow-unavailable-native
```

Działające przechwytywanie audio wymaga fizycznego iPhone’a, konta OpenAI i obu przypiętych bibliotek. [Instrukcja Rust](captionvoxmobile/runtime/README.md) oraz [instrukcja WebRTC](captionvoxmobile/native/README.md) prowadzą przez przygotowanie bibliotek z ich źródeł.

`shared/`, `captionvoxmobile/runtime/` i `captionvoxmobile/native/` są źródłem wspólnego rdzenia mobilnego. FielvioPhone używa przeglądanej, przypiętej migawki tej części bez dostępu do tego repozytorium podczas budowania. Pierwszy import pochodzi z commitu `ffd82e9b96017e8355634dbc2d1999fa6dba23e6` prywatnego `captionvox-mobile`.

Zmiany rozwijaj przez PR do `dev`. Publikacja z `main` następuje na polecenie właściciela. Kontrole GitHub budują interfejs w symulatorze i weryfikują zasoby aplikacji. Pełny build z bibliotekami i test na iPhonie są osobnymi krokami odbioru.

Kod aplikacji jest na licencji [MIT](LICENSE). Runtime i WebRTC zachowują [Apache 2.0](captionvoxmobile/runtime/LICENSE-APACHE), [NOTICE](captionvoxmobile/runtime/NOTICE) oraz [licencje WebRTC](shared/runtime/native/).

## Pomoc we wdrożeniu

Możesz pobrać kod i zbudować aplikację samodzielnie. Jeśli potrzebujesz pomocy w konfiguracji, wdrożeniu u siebie lub dopasowaniu FielvioVox do swojej pracy, [skontaktuj się przez stronę Fielvio](https://fielvio.pl/).
