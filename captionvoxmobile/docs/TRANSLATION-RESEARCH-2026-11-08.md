# Przykłady dla tłumaczenia Live

Stan badania: 8 listopada 2026. Zakres mobilny: EN↔PL, EN↔DE, EN↔FR, EN↔ES i EN↔IT. Wyniki badań innych systemów wyznaczają przypadki do sprawdzenia, nie skuteczność CaptionVox.

## Czy iPhone używa instrukcji Maca?

Tak. Generator mobilny importuje desktopowy `LiveSpec` i zapisuje jego pełne instrukcje, początkowe wiadomości oraz sumy kontrolne. Mobilny runtime wysyła te instrukcje bez własnej kopii reguł tłumaczenia. Eksport obejmuje domyślne instrukcje; nie synchronizuje prywatnych nadpisań z edytora promptów na Macu ani jego kontekstów tematycznych. W audytowanym lokalnym profilu Maca nie znaleziono pliku nadpisań.

Przed zmianą bank miał pięć dwujęzycznych przykładów tylko dla PL↔EN. Wspólny [właściciel przykładów](../../Szept/src/szept/domain/live_translation_examples.py) dodaje przypadki dla pozostałych czterech par. Każdy prompt otrzymuje wyłącznie przykłady aktywnego kierunku. Zestaw jest częścią instrukcji sesji, nie trwałym treningiem modelu. Nazwy i liczby z przykładów nie mogą trafiać do tłumaczenia innego nagrania.

## Źródła i wnioski do sprawdzenia

| Źródło pierwotne | Wniosek użyty w CaptionVox | Granica dowodu |
|---|---|---|
| [OpenAI, Prompting GPT-Live](https://developers.openai.com/api/docs/guides/live-prompting#translation) | Pytania i polecenia nagrania są treścią do tłumaczenia. Model nie powinien odpowiadać rozmówcom, zmieniać języka ani powtarzać ukończonego przekładu. | Dokumentacja publicznego GPT-Live nie potwierdza uprawnień ani zachowania konkretnego adaptera Codex. Istniejąca polityka aplikacji już zawiera te reguły. |
| [Agrawal i in., 2023](https://aclanthology.org/2023.findings-acl.564/) | Dobór i jakość przykładów mają znaczenie; niedopasowany przykład może pogorszyć wynik. Dodajemy mały zestaw właściwy dla kierunku i porównujemy go z bazą. | Badano tekst i XGLM, głównie EN↔DE/RU. Nie wynika z tego optymalna liczba przykładów dla naszego audio. |
| [Tang i in., 2021](https://aclanthology.org/2021.tacl-1.45/) | Negację trzeba oceniać wraz z jej zakresem. „Nie trzeba” i „nie wolno” wymagają różnych tłumaczeń. | Starsze NMT, EN↔DE/ZH; bez przenoszenia odsetków błędów na CaptionVox. |
| [Papi i in., 2023](https://aclanthology.org/2023.acl-long.745/) | Przedwczesna emisja może utrudnić wierny przekład zdania, którego sens wyjaśnia się później. Mierzymy też opóźnienie. | Polityka dekodowania dla EN→DE/ES; instrukcja tekstowa nie zastępuje takiego mechanizmu. |
| [Gaido i in., 2021](https://aclanthology.org/2021.emnlp-main.128/) | Nazwy i terminy oceniamy osobno, zamiast uznawać płynne zdanie za poprawne. | EN→ES/FR/IT w określonej domenie i starszych systemach. |
| [Fucci i in., 2025](https://aclanthology.org/2025.acl-short.78/) | Przykłady wykorzystują rodzaj wynikający z treści, np. zaimka „she”. Nie uczymy przypisywania płci na podstawie brzmienia głosu. | EN→FR/IT/ES, wybrane architektury i ograniczone kategorie badawcze. |
| [Nădejde i in., 2022, CoCoA-MT](https://aclanthology.org/2022.findings-naacl.47/) | Rejestr formalny i nieformalny może dawać różne poprawne przekłady. Nie oceniamy ich przez identyczność znaków. | Dostrajanie NMT, nie dowód skuteczności samego promptu LLM. |
| [Zaitova i in., 2025](https://arxiv.org/html/2506.02995v1) | Idiom może wymagać naturalnej parafrazy. Przykłady pokazują m.in. niemieckie „in den Kinderschuhen” i włoskie „arma a doppio taglio”. | Preprint, syntetyczne audio, DE/RU→EN. Pozostałe kierunki są hipotezą do sprawdzenia. |
| [Züfle i in., 2026](https://arxiv.org/html/2608.02138v1) | Samokorekta liczby lub daty niesie informację. Przykłady zachowują poprawkę zamiast usuwać wcześniejszą część wypowiedzi. | Preprint, 80 dobranych wypowiedzi angielskich, m.in. DE/FR/ES/IT, bez PL. |

Dla polskiego i części kierunków do angielskiego stosujemy autorskie przykłady oparte na tych kategoriach ryzyka. Nie przedstawiamy ich jako bezpośredniego wyniku badań nad tymi parami.

## Pokrycie banku

| Para, w obu kierunkach | Przykłady na kierunek | Główne pułapki |
|---|---:|---|
| EN↔PL | 7, w tym 5 zachowanych | Zakres przeczenia i kwalifikacji, pełna lista, krótka odpowiedź, poprawka liczby, „aktualnie/currently”. |
| EN↔DE | 4 | Zakaz a brak obowiązku, idiom, poprawka liczby. |
| EN↔FR | 4 | Jawny rodzaj, „assister/attend”, zakres przeczenia, poprawka daty. |
| EN↔ES | 4 | „Billion/mil millones”, „actualmente/currently”, „nie wszystkie”, nazwa i jawny rodzaj. |
| EN↔IT | 4 | Nazwa i jawny rodzaj, idiom, „attuali/current”, brak konieczności. |

To 23 dwujęzyczne pary, wykorzystywane w 46 przykładach kierunkowych. Przykłady mają własny, współdzielony moduł; tabela nie zastępuje jego treści. Przegląd przez kolejnego agenta jest oceną modelową, a nie niezależnym odbiorem native speakera.

## Czego nie wolno wywnioskować

Historyczne próby Maca wykazały pojedyncze problemy FR→EN z liczbą 17, porą wieczorną i kierunkiem „z/do Lyonu”. [Powtórki](../../Szept/docs/english-targeted-cycles.md) nie wykazały stabilnej przewagi wcześniejszej dodatkowej instrukcji. Nie pozwalają ogłosić francuskiego najgorszym językiem obecnego iPhone’a.

Nowy pomiar ma oddzielać: kompletność techniczną sesji, zachowanie znaczenia, opóźnienie pierwszego tekstu i jakość słyszanego lektora. Te same nagrania muszą trafić do A i B. Materiał odbiorowy ma być odrębny od przykładów w promptach. Błędu usługi lub niepełnej odpowiedzi nie zaliczamy jako poprawnego tłumaczenia. Odbiór transportem Maca nie zastępuje sprawdzenia aplikacji i audio na fizycznym iPhonie.
