import AppKit
import KiriKit
import QuartzCore

/// Visible diagnostics share the text geometry of find matches. Layers
/// keep them independent of syntax colors, the selection and undo.
final class PythonUnderlines {
    private weak var textView: KiriTextView?
    private let marks: [(range: Range<Int>, error: Bool)]
    private var layers: [CAShapeLayer] = []
    private var scheduled = false

    #if DEBUG || KIRI_SELFTEST
    var shownCount: Int { layers.count }
    #endif

    init(textView: KiriTextView, issues: [PythonLanguageServer.Diagnostic], lines: LineIndex) {
        self.textView = textView
        textView.wantsLayer = true
        func offset(_ line: Int, _ column: Int) -> Int? {
            guard line > 0, line <= lines.lineCount, column > 0 else { return nil }
            let range = lines.range(ofLine: line - 1)
            return range.lowerBound + min(column - 1, range.count)
        }
        marks = issues.compactMap { issue in
            guard let start = offset(issue.line, issue.column),
                  let end = offset(issue.endLine, issue.endColumn), end >= start else { return nil }
            return (start..<end, issue.severity == "Error")
        }
    }

    func remove() {
        layers.forEach { $0.removeFromSuperlayer() }
        layers.removeAll()
    }

    func setNeedsUpdate() {
        guard !scheduled else { return }
        scheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.scheduled = false
            self?.update()
        }
    }

    private func update() {
        guard let textView, let host = textView.layer, let visible = textView.visibleCharacters() else { return }
        let viewport = textView.visibleRect
        let thickness = EditorEffects.caretWidth
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var count = 0
        textView.effectiveAppearance.performAsCurrentDrawingAppearance {
            let error = NSColor.honey(Honey.danger).cgColor
            let warning = NSColor.honey(Honey.accentInk).cgColor
            for mark in marks {
                let range = mark.range
                let point = range.isEmpty && (visible.range.lowerBound...visible.range.upperBound).contains(range.lowerBound)
                guard point || range.overlaps(visible.range) else { continue }
                for rect in textView.rects(for: range.clamped(to: visible.range), near: visible) {
                    // A missing token may have a zero-width range.
                    let width = max(rect.width, thickness * 2)
                    let frame = CGRect(x: rect.minX, y: rect.maxY - thickness, width: width, height: thickness)
                    guard frame.intersects(viewport) else { continue }
                    if layers.count == count {
                        let layer = CAShapeLayer()
                        layer.lineWidth = thickness
                        layer.fillColor = nil
                        layers.append(layer)
                    }
                    let layer = layers[count]
                    layer.zPosition = mark.error ? 4 : 3
                    if layer.superlayer == nil { EditorMarks.add(layer, to: host) }
                    layer.frame = frame.intersection(viewport)
                    layer.strokeColor = mark.error ? error : warning
                    layer.lineDashPattern = mark.error ? nil : [2, 2]
                    let path = CGMutablePath()
                    path.move(to: CGPoint(x: 0, y: thickness / 2))
                    path.addLine(to: CGPoint(x: layer.bounds.width, y: thickness / 2))
                    layer.path = path
                    count += 1
                    if count == EditorMarks.limit { return }
                }
            }
        }
        while layers.count > count { layers.removeLast().removeFromSuperlayer() }
        CATransaction.commit()
    }
}
