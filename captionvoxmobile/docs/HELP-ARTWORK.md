# Ilustracje pomocy CaptionVox

Data: 2026-11-08.

Trzy ilustracje są wygenerowanymi przez AI opracowaniami rzeczywistych zrzutów CaptionVox. Są pomocniczymi wizualizacjami instrukcji, nie dowodami wykonania sesji ani zrzutami produkcyjnego stanu. Właścicielem aktualnego zachowania pozostaje [APP-BEHAVIOR.md](../APP-BEHAVIOR.md).

## Narzędzie i przygotowanie

Użyto wyłącznie wbudowanego narzędzia `image_gen.imagegen` w trybie domyślnym, z `referenced_image_paths` i `transparent_background: false`. Narzędzie nie ujawniło identyfikatora ani wersji modelu, więc nie przypisujemy konkretnej nazwy modelu. Nie użyto CLI ani płatnego wywołania API przez lokalny skrypt.

Każdy zrzut wejściowy obejrzano przez `view_image` przed generowaniem. Wykonano trzy oddzielne generacje oraz jedną celowaną poprawkę ilustracji HelpChoose. Pierwszy wariant HelpChoose miał zabarwiony wiersz przypominający banner; poprawka przywróciła biały wiersz wyboru trybu i pojedynczy neutralny pasek etykiety. Żaden wariant nie używa dawnego `pl-light.png`.

Oryginały narzędzia pozostawiono w jego domyślnym folderze. Wybrane obrazy skopiowano do projektu z kodowaniem PNG i przeskalowaniem `sips --resampleHeightWidth 800 1200`. Nie wprowadzano innych zmian pikseli poza generatorem. Każdy finalny plik ma 1200 × 800 px (3:2); łączny rozmiar wynosi 2 412 750 bajtów.

## Odbiór wizualny i granice dokładności

Oryginały wygenerowane oraz finalne pliki projektu ponownie obejrzano lokalnie. Potwierdzono nazwy i istnienie zasobów wskazanych przez trzy pliki Contents.json.

- HelpChoose: biały wybór trybu, dwie karty języków, ikona zamiany kierunku; brak bannera Lite.
- HelpCaptions: układ poziomy wewnątrz CaptionVox, czarny panel z dokładnie dwoma białymi paskami, ikony pauzy i Stop. Brak nakładki nad obcą aplikacją.
- HelpLector: wybór głosu i dokładnie jeden suwak głośności lektora. Brak regulatora oryginału, regulatora systemowego i przełącznika priorytetu. Słuchawki są dodatkowym symbolem instruktażowym poza interfejsem.

Neutralne paski zastępują etykiety, nazwy języków, głos i tekst napisów, aby ilustracje pozostały wspólne dla 11 języków interfejsu. Słowo CaptionVox i symbol A w ikonie tłumaczenia nie są tekstem lokalizowanej instrukcji. Ramka urządzenia, delikatne cienie, słuchawki, położenie suwaka oraz stan pauzy/Stop są opracowaniem ilustracyjnym; proporcje i układ nie służą jako wzorzec testu pikselowego. Dokładne instrukcje są renderowane natywnie poza obrazem. Kontrola artefaktów nie zastępuje odbioru wbudowanego ekranu Pomocy, który prowadzi zadanie nadrzędne.

## Referencje

Wspólny folder referencji: `~/.codex/visualizations/2026/11/05/01a1ab17-2ba9-7942-9572-a51e91a4a842/captionvoxmobile/`.

| Plik | SHA-256 |
| --- | --- |
| `lite-main-pl.png` | `65dff1109763d12db5176effbeb33beac5fa70a9b59d080f12321d420a7ab59f` |
| `landscape-captions.png` | `ac22f731579a704fcaea15e5daa92cfef29f513e86109cec778952f7a92adaf7` |
| `iphone-lector-options.png` | `b1ebf24685b9e6212dea5cb7dd7c3bcf66049c99b2d8d52e9177953b3003adb8` |
| `lector-options-always-on.png` | `fdef55e6e5b93cef91841c0c87ac994a21a7f9844f191d3c7497c2e0e7c56edf` |

## Wybrane zasoby

### HelpChoose

- Zasób: `Resources/Assets.xcassets/HelpChoose.imageset/HelpChoose.png`.
- Rozmiar: 826866 bajtów; SHA-256: `18474292731e512ccd8caa43358644d021e3617204106643998251a7a3b5d048`.
- Wybrany oryginał: `~/.codex/generated_images/01a1bc41-d5e6-7aa2-b53c-4a8826e77754/exec-7f662fcd-2657-4c97-9086-f5d4b4d7f015.png`.
- SHA-256 oryginału: `07f308ff9de7aa0e4adbb321ea3b05cc90d8821176eab970a9727b21e0ff2f7b`.
- Referencje: `lite-main-pl.png`.

Prompt początkowy (dokładny):

```text
Use case: ui-mockup. Asset type: finished raster tutorial illustration for CaptionVox iPhone Help, wide 3:2 card.
Input image is a real CaptionVox screenshot. Create a polished AI-enhanced instructional crop derived closely from this actual screenshot, maintaining its recognizable rounded white panels, dark typography shapes, teal #007783 line icons and very pale lavender interface background.
Primary request: focus exclusively on choosing mode and the two-language pair with the real bidirectional swap icon between the two language cards. Enlarge these actual controls, centered in a single clean floating app-surface cutout occupying most of the wide image. Preserve the top CaptionVox heading and small settings-sliders icon, the wide mode row below it, and beneath that two separate language cards with the two opposite arrows centered between them. Remove the entire Lite quota/banner and remove all elements below the language cards from this tutorial crop.
Text policy: only the single exact brand word "CaptionVox" may appear. Every other text label must become a simple neutral grey rounded text bar, never pseudo lettering or readable language. Speech-bubble mode icon may contain tiny neutral lines instead of a letter. Each language card has one small muted label bar and one darker value bar. Keep the mode chevron and swap icon clear.
Style: sophisticated, exceptionally clear instructional product mockup, restrained realistic soft shadow under the UI surface, soft offwhite/lavender backdrop, teal accents. Straight-on, very slight depth, no tilted perspective. Usable at small sizes, large simple controls. No additional captions, numbered badges, decorative illustrations, hands, arrows outside the actual swap control, flags, screens, feature inventions, watermarks or ornamental clutter. This is screenshot-derived branded UI artwork, not a new app redesign.
```

Poprawka (dokładny prompt):

```text
Use case: precise-object-edit. Edit the supplied CaptionVox tutorial illustration. Change only the middle wide mode-selection row: its background must be solid white like the two language cards below, with NO teal fill and NO teal outline. It must contain exactly ONE grey horizontal neutral text bar, centered vertically alongside the existing speech-bubble icon and right chevron. Remove the second grey text bar completely. Preserve its existing overall width and height, corner radius, speech-bubble icon and right chevron. Keep all other pixels/composition as close as possible: CaptionVox wordmark, settings icon, two language cards, two-direction swap icon, pale lavender background and soft shadows. No other readable words, no extra symbols, no extra UI. This row is an ordinary white mode selector, not a promotional banner.
```

Wejściem poprawki był pierwszy wariant `~/.codex/generated_images/01a1bc41-d5e6-7aa2-b53c-4a8826e77754/exec-4b1d9a10-af77-4c07-a385-5c154db89e30.png`, SHA-256 `6e4a8c3afdb655f314840c926b0b45b69eb1fe3668d1621c49d9489543603cb7`. Wariant zachowany u generatora, niewłączony do aplikacji.

### HelpCaptions

- Zasób: `Resources/Assets.xcassets/HelpCaptions.imageset/HelpCaptions.png`.
- Rozmiar: 749630 bajtów; SHA-256: `26812130171eee2d171afca1d75f673bc87d93ac361a94d2246df17c61ed1f17`.
- Wybrany oryginał: `~/.codex/generated_images/01a1bc41-d5e6-7aa2-b53c-4a8826e77754/exec-14689820-48be-498d-8309-3aca96bbb55c.png`.
- SHA-256 oryginału: `f03323d3158450619f00bcd2e54510fe8366a1abe723a57365edc157fa59f989`.
- Referencje: `landscape-captions.png`.

Prompt początkowy (dokładny):

```text
Use case: ui-mockup. Asset type: finished raster tutorial illustration for CaptionVox iPhone Help, wide 3:2 card.
Input image is a real CaptionVox landscape screenshot. Produce a polished AI-enhanced product illustration closely preserving this actual landscape arrangement. Show one landscape phone/app surface front-on centered and large within the wide card, on a very pale lavender/offwhite background, with a fine restrained rim and soft shadow. Preserve CaptionVox header centered, teal #007783 settings-sliders icon top right, then two white rounded compact control pills side by side (mode icon left, globe/language selection right), then the full-width black rounded caption panel, then status left and two active-session controls right. The real app displays captions inside CaptionVox.
Black caption panel: exactly TWO horizontal white neutral text bars, one above the other, with comfortable spacing, no readable words, no extra lines, no line numbering. The bars should resemble two latest lines of captions, one slightly shorter.
Show a pause button with pause icon and a stop button with stop-square icon below the caption panel in the actual session-control region. Use teal for pause and a subdued secondary neutral style for stop. These replace the screenshot's Start control to illustrate the documented active state.
All localized text, language names, status and button labels must be removed and represented only as short neutral grey bars or icons. Only the exact brand word "CaptionVox" is permitted. No text in the black panel except those exactly two neutral white bars.
Color palette and rounded geometry must remain faithful to the reference, refined slightly for clear tutorial reading at a small card size. No Lite banner, foreign application, video player, caption overlay over another app, floating transcript history, microphone or camera, waveform decoration, extra controls, hands, surrounding copy, numbers, arrows, watermark or clutter.
```

### HelpLector

- Zasób: `Resources/Assets.xcassets/HelpLector.imageset/HelpLector.png`.
- Rozmiar: 836254 bajtów; SHA-256: `e035b46943aa563352ec96aadc9764a86d253364d69d440b08f6e90ff82afef5`.
- Wybrany oryginał: `~/.codex/generated_images/01a1bc41-d5e6-7aa2-b53c-4a8826e77754/exec-13fbb73c-2902-401b-ab93-c5a5e613efa9.png`.
- SHA-256 oryginału: `80583369aee6be052f7cec34be44c2a6e3623d8908fb2cbc58c30f43c8f794ed`.
- Referencje: `iphone-lector-options.png`, `lector-options-always-on.png`.

Prompt początkowy (dokładny):

```text
Use case: ui-mockup. Asset type: finished raster tutorial illustration for CaptionVox iPhone Help, wide 3:2 card.
Input 1 is a real dark CaptionVox narrator settings screenshot, input 2 is the same actual settings in light mode. Derive a polished instructional product cutout from these real controls, using the LIGHT mode pale lavender/offwhite surface, white rounded panels, teal #007783 accents and gentle shadows.
Primary request: clearly show the existing narrator voice-selection card above exactly ONE narrator-volume card. Crop away the empty lower screen and the status bar. The voice card must have the real teal vertical sound-bars icon at left, two neutral grey text bars in place of its label and selected voice, and one chevron at right. Beneath it, volume card contains a neutral dark-grey label bar and exactly ONE horizontal teal/grey volume track with a single white rounded thumb at about 65%, visually derived from the actual screenshot. No other sliders anywhere. Keep a small authentic round back-chevron control above the panels. All UI panels arranged vertically in a large main cutout on left/center of the wide canvas.
A single pair of subtle offwhite headphones with restrained teal accent sits beside the cutout as a small secondary product cue, not inside the settings interface. Keep the controls larger and dominant; headphones must not obstruct them.
No readable words or digits anywhere, no percentages; replace every text element by clean neutral bars, never pseudo lettering. These text bars carry no meaning because localized explanatory text will be rendered natively outside the image.
Sophisticated calm product mockup, straight-on lightly dimensional, large and legible at small sizes, simple shadows, ample but restrained spacing. No original-audio volume slider, system-volume slider, toggle, ducking switch, microphone, waveform display, play button, second volume track, decorative sound waves, number badges, captions, watermarks or invented features. Preserve the recognizable app panel geometry and actual voice/volume arrangement.
```
