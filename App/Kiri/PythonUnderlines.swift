import AppKit
import KiriKit
import QuartzCore
import SwiftUI

/// Visible diagnostics share the text geometry of find matches. Layers
/// keep them independent of syntax colors, the selection and undo.
final class PythonUnderlines {
    private struct Segment: Equatable {
        let rect: NSRect
        let mark: Int
    }

    private weak var textView: KiriTextView?
    private let marks: [(range: Range<Int>, issue: PythonLanguageServer.Diagnostic)]
    private var layers: [CAShapeLayer] = []
    private var segments: [Segment] = []
    private var hovering: [Segment] = []
    private var pending: Task<Void, Never>?
    private var panel: NSPanel?
    private var scheduled = false

    #if DEBUG || KIRI_SELFTEST
    var shownCount: Int { layers.count }

    var shownTip: NSPanel? { panel?.isVisible == true ? panel : nil }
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
            return (start..<end, issue)
        }
    }

    func remove() {
        hideTip()
        segments.removeAll()
        layers.forEach { $0.removeFromSuperlayer() }
        layers.removeAll()
    }

    func toolTip(at point: NSPoint) -> String? {
        // Different diagnostics can cover some or all of the same text.
        var seen = Set<String>()
        var messages: [String] = []
        for segment in segments where segment.rect.contains(point) {
            let issue = marks[segment.mark].issue
            let message = "\(issue.severity) · \(issue.message)"
            if seen.insert(message).inserted { messages.append(message) }
        }
        return messages.isEmpty ? nil : messages.joined(separator: "\n\n")
    }

    /// Moving within a word keeps the same timer, even on a long identifier.
    func hover(at point: NSPoint) {
        let hits = segments.filter { $0.rect.contains(point) }
        guard hits != hovering else { return }
        hideTip()
        guard !hits.isEmpty else { return }
        hovering = hits
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(Honey.quick)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.showTip(at: point)
        }
    }

    func hideTip() {
        pending?.cancel()
        pending = nil
        hovering = []
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        self.panel = nil
    }

    private func showTip(at point: NSPoint) {
        pending = nil
        guard let textView, textView.pythonUnderlines === self, let window = textView.window,
              window.isKeyWindow || KiriTextView.forceCaretActive, NSEvent.pressedMouseButtons == 0,
              let area = hovering.first?.rect, let message = toolTip(at: point), let content = window.contentView else {
            hideTip()
            return
        }
        // A palette or the find bar can cover text under the pointer.
        let location = textView.convert(point, to: content.superview)
        guard let hit = content.hitTest(location), hit === textView || hit.isDescendant(of: textView) else {
            hideTip()
            return
        }
        let anchor = window.convertToScreen(textView.convert(area, to: nil))
        let pointer = window.convertPoint(toScreen: textView.convert(point, to: nil))
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? window.screen else { return }
        let bounds = screen.visibleFrame.insetBy(dx: Honey.gap, dy: Honey.gap)
        let below = anchor.minY - Honey.gap - bounds.minY
        let above = bounds.maxY - anchor.maxY - Honey.gap
        let shape = RoundedRectangle(cornerRadius: Honey.Radius.control.value, style: .continuous)
        let label = Text(verbatim: message)
            .font(.honey(.title3, weight: .medium)).foregroundStyle(Color.honeyFg)
            .padding(Honey.gap)
        // Measure the height at the final width. A maximum width alone
        // lets the hosting view report a single line for wrapped text.
        let width = min(480, bounds.width, ceil(NSHostingView(rootView: label.fixedSize()).fittingSize.width))
        let tip = label
            .frame(width: width, alignment: .leading)
            .frame(maxHeight: max(below, above), alignment: .top)
            .background(Color.honeySurface, in: shape)
            .overlay(shape.strokeBorder(Color.honeyLine))
            .fixedSize()
        let host = NSHostingView(rootView: tip)
        let size = NSSize(width: width, height: ceil(host.fittingSize.height))
        host.sizingOptions = []
        let x = min(max(pointer.x - Honey.gap, bounds.minX), bounds.maxX - size.width)
        let y = below >= size.height ? anchor.minY - Honey.gap - size.height : anchor.maxY + Honey.gap
        // AppKit otherwise rounds both edges out for a fractional pointer position.
        let frame = NSRect(origin: NSPoint(x: x.rounded(), y: y.rounded()), size: size)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.appearance = window.effectiveAppearance
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.transient, .ignoresCycle]
        panel.contentView = host
        self.panel = panel
        window.addChildWindow(panel, ordered: .above)
        panel.orderFront(nil)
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
        guard let textView, textView.pythonUnderlines === self else { return }
        guard textView.window != nil, let host = textView.layer, let visible = textView.visibleCharacters() else {
            remove()
            return
        }
        let viewport = textView.visibleRect
        let thickness = EditorEffects.caretWidth
        segments.removeAll(keepingCapacity: true)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var count = 0
        textView.effectiveAppearance.performAsCurrentDrawingAppearance {
            let error = NSColor.honey(Honey.danger).cgColor
            let warning = NSColor.honey(Honey.accentInk).cgColor
            for (index, mark) in marks.enumerated() {
                let isError = mark.issue.severity == "Error"
                let range = mark.range
                let point = range.isEmpty && (visible.range.lowerBound...visible.range.upperBound).contains(range.lowerBound)
                guard point || range.overlaps(visible.range) else { continue }
                for rect in textView.rects(for: range.clamped(to: visible.range), near: visible) {
                    // A missing token may have a zero-width range.
                    let width = max(rect.width, thickness * 2)
                    let frame = CGRect(x: rect.minX, y: rect.maxY - thickness, width: width, height: thickness)
                    guard frame.intersects(viewport) else { continue }
                    // Hover anywhere on the text, including the stroke itself.
                    let area = CGRect(origin: rect.origin, size: CGSize(width: width, height: rect.height)).intersection(viewport)
                    segments.append(Segment(rect: area, mark: index))
                    if layers.count == count {
                        let layer = CAShapeLayer()
                        layer.lineWidth = thickness
                        layer.fillColor = nil
                        layers.append(layer)
                    }
                    let layer = layers[count]
                    layer.zPosition = isError ? 4 : 3
                    if layer.superlayer == nil { EditorMarks.add(layer, to: host) }
                    layer.frame = frame.intersection(viewport)
                    layer.strokeColor = isError ? error : warning
                    layer.lineDashPattern = isError ? nil : [2, 2]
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
        if !hovering.isEmpty && !hovering.allSatisfy(segments.contains) { hideTip() }
    }
}
