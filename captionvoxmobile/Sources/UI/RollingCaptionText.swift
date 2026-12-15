import SwiftUI
import UIKit

struct RollingCaptionText: UIViewRepresentable {
    let text: String
    let fontSize: Double

    func makeUIView(context: Context) -> RollingCaptionTextView { RollingCaptionTextView() }
    func updateUIView(_ view: RollingCaptionTextView, context: Context) {
        view.update(text: text, fontSize: fontSize)
    }
}

/// TextKit owns wrapping; the view draws the final two visual lines rather than
/// truncating the beginning of a growing SwiftUI Text.
final class RollingCaptionTextView: UIView {
    static let maximumLines = 2
    private static let lineSpacing: CGFloat = 4

    static func requiredHeight(fontSize: Double) -> CGFloat {
        // SwiftUI aligns UIKit frames to pixels. Round upward so that a fraction
        // of a point cannot discard the preceding visual line during layout.
        ceil(UIFont.systemFont(ofSize: fontSize, weight: .medium).lineHeight * CGFloat(maximumLines) + lineSpacing)
    }
    private let storage = NSTextStorage()
    private let manager = NSLayoutManager()
    private let container = NSTextContainer(size: .zero)
    private var text = ""
    private var fontSize = 0.0
    private var glyphs = NSRange(location: 0, length: 0)
    private var drawingOrigin = CGPoint.zero
    private(set) var visibleText = ""
    private(set) var visibleLineCount = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityIdentifier = "rollingCaptionText"
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }
    required init?(coder: NSCoder) { nil }

    func update(text: String, fontSize: Double) {
        let size = fontSize.isFinite ? max(1, fontSize) : 24
        guard self.text != text || self.fontSize != size else { return }
        self.text = text
        self.fontSize = size
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .left
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = Self.lineSpacing
        storage.setAttributedString(NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: .medium),
            .foregroundColor: UIColor.white,
            .paragraphStyle: paragraph,
        ]))
        updateVisibleLines()
        setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateVisibleLines()
        setNeedsDisplay()
    }

    private func updateVisibleLines() {
        guard bounds.width > 0, bounds.height > 0, storage.length > 0 else {
            glyphs = NSRange(location: 0, length: 0)
            visibleText = ""; visibleLineCount = 0
            accessibilityValue = ""
            return
        }
        container.size = CGSize(width: bounds.width, height: .greatestFiniteMagnitude)
        manager.ensureLayout(for: container)
        var lines: [(range: NSRange, rect: CGRect)] = []
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) { rect, _, _, range, _ in
            lines.append((range, rect))
            if lines.count > Self.maximumLines { lines.removeFirst() }
        }
        while lines.count > 1, let first = lines.first, let last = lines.last,
              last.rect.maxY - first.rect.minY > bounds.height {
            lines.removeFirst()
        }
        visibleLineCount = lines.count
        guard let first = lines.first, let last = lines.last else {
            glyphs = NSRange(location: 0, length: 0)
            visibleText = ""; accessibilityValue = ""
            return
        }
        glyphs = NSRange(location: first.range.location, length: NSMaxRange(last.range) - first.range.location)
        let height = last.rect.maxY - first.rect.minY
        drawingOrigin = CGPoint(x: 0, y: max(0, (bounds.height - height) / 2) - first.rect.minY)
        let characters = manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        visibleText = (storage.string as NSString).substring(with: characters)
        accessibilityValue = visibleText
    }

    override func draw(_ rect: CGRect) {
        guard glyphs.length > 0, let context = UIGraphicsGetCurrentContext() else { return }
        context.saveGState()
        context.clip(to: bounds)
        manager.drawGlyphs(forGlyphRange: glyphs, at: drawingOrigin)
        context.restoreGState()
    }
}

struct MobileCaptionPanel: View {
    let text: String
    let fontSize: Double
    let backgroundOpacity: Double
    var preview = false

    static func contentHeight(fontSize: Double) -> CGFloat {
        RollingCaptionTextView.requiredHeight(fontSize: fontSize)
    }

    var body: some View {
        Group {
            if text.isEmpty {
                MobileText(.noText).font(.subheadline).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(20)
            } else {
                RollingCaptionText(text: text, fontSize: fontSize)
                    .frame(height: Self.contentHeight(fontSize: fontSize))
                    .padding(.horizontal, 18).padding(.vertical, 22)
                    .background(Color.black.opacity(backgroundOpacity), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(preview ? "captionPreview" : "captionsPanel")
    }
}
