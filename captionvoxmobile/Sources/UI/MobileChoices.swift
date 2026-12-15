import SwiftUI

struct MobileChoiceEntry: Identifiable {
    let id: String
    let title: String?
    let key: MobileStringKey?
    let hint: MobileStringKey?
    init(id: String, title: String) { self.id = id; self.title = title; key = nil; hint = nil }
    init(id: String, key: MobileStringKey, hint: MobileStringKey? = nil) {
        self.id = id; self.key = key; self.hint = hint; title = nil
    }
    @ViewBuilder var text: some View {
        if let key { MobileText(key) }
        else { Text(verbatim: title ?? id) }
    }
}

private struct MobileChoiceRow: View {
    let entry: MobileChoiceEntry
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                entry.text.font(.body.weight(.medium)).foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(MobilePalette.accent).accessibilityHidden(true)
                }
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .mobileCardSurface(selected: isSelected)
        }
        .buttonStyle(MobileSelectionButtonStyle())
        .accessibilityIdentifier("choice.\(entry.id.isEmpty ? "automatic" : entry.id)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(Text(verbatim: entry.hint.map { MobileLocalization.text($0, locale: locale) } ?? ""))
    }
}

struct MobileChoiceList: View {
    let title: MobileStringKey
    let listID: String
    let entries: [MobileChoiceEntry]
    let selected: String
    let choose: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(entries) { entry in
                            MobileChoiceRow(entry: entry, isSelected: entry.id == selected) {
                                choose(entry.id)
                                dismiss()
                            }
                            .id(entry.id)
                        }
                    }
                    .padding(20)
                }
                .scrollBounceBehavior(.basedOnSize)
                .accessibilityIdentifier(listID)
                .onAppear { proxy.scrollTo(selected, anchor: .center) }
                .onChange(of: geometry.size) { _, _ in proxy.scrollTo(selected, anchor: .center) }
            }
        }
        .mobileTitle(title)
    }
}

struct MobileModeChoiceView<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model

    var body: some View {
        MobileChoiceList(title: .mode, listID: "modeChoiceList",
            entries: LiveMode.allCases.map { .init(id: $0.rawValue, key: $0.key, hint: $0.presentationHint) },
            selected: model.mode.rawValue) { value in
                if let mode = LiveMode(rawValue: value) { model.selectMode(mode) }
            }
            .disabled(model.selectionLocked)
    }
}
