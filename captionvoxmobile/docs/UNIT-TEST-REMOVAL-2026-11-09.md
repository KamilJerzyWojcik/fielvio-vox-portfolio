# Usunięcie testów jednostkowych

9 listopada 2026, na wyraźną prośbę użytkownika, usunięto z CaptionVox Mobile 117 testów jednostkowych Swift, 9 testów jednostkowych Python oraz samodzielny test konwersji PCM. Usunięto target testów Core z Package.swift i odwołania do usuniętych plików z generowanego projektu Xcode. Z zestawów mieszanych zachowano wyłącznie kontrole integracyjne.

Pozostały testy UI w osobnym hoście, testy integracji bundla, UserDefaults, UIKit/SwiftUI, generacji zasobów i lokalizacji, natywnego linkowania, HTTP oraz C ABI. Historyczne raporty wcześniejszych prób zachowano. To jednorazowe usunięcie obecnego zestawu, nie zmiana zachowania produktu ani stała polityka zakazująca przyszłych testów.

Weryfikacja: biblioteka Core buduje się bez targetu testowego; projekt Xcode buduje aplikację i zalicza 10 testów integracyjnych, z jednym celowo pominiętym pomiarem rzeczywistej usługi. 24 testy integracji zasobów Python, kontrakt lokalizacji i zgodność wygenerowanych zasobów zaliczone. Zapis Xcode: `/private/tmp/cvx-unit-removal-integration.xcresult`. Sprawdzono brak usuniętych plików w projekcie i brak zmian kodu produkcyjnego. Niezmienionych 50 testów UI oraz testów Rust nie uruchamiano ponownie. Aplikacji na iPhonie nie reinstalowano, ponieważ zmiana dotyczy źródeł i konfiguracji testów.
