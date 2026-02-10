import AppKit

protocol SelectionOverlayDelegate: AnyObject {
    func selectionDidComplete(rect: CGRect, screen: NSScreen)
    func selectionDidCancel()
}

final class SelectionOverlayView: NSView {
    weak var delegate: SelectionOverlayDelegate?

    private static let aspectRatios: [(name: String, ratio: CGFloat)] = [
        ("16:9", 16.0 / 9.0),
        ("16:10", 16.0 / 10.0),
        ("4:3", 4.0 / 3.0),
        ("21:9", 21.0 / 9.0),
    ]

    private var dragOrigin: CGPoint = .zero
    private var currentRect: CGRect = .zero
    private var isDragging = false
    private var lastMousePosition: CGPoint = .zero
    private var activeRatioName: String?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragOrigin = convert(event.locationInWindow, from: nil)
        currentRect = .zero
        isDragging = true
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        lastMousePosition = convert(event.locationInWindow, from: nil)
        currentRect = computeRect(to: lastMousePosition, shift: event.modifierFlags.contains(.shift))
        needsDisplay = true
    }

    override func flagsChanged(with event: NSEvent) {
        guard isDragging else { return }
        currentRect = computeRect(to: lastMousePosition, shift: event.modifierFlags.contains(.shift))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        isDragging = false
        guard currentRect.width > 10, currentRect.height > 10,
              let screen = window?.screen else {
            delegate?.selectionDidCancel()
            return
        }

        let screenRect = convertToScreenCoordinates(currentRect, in: screen)
        delegate?.selectionDidComplete(rect: screenRect, screen: screen)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            delegate?.selectionDidCancel()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.3).setFill()
        dirtyRect.fill()

        guard currentRect.width > 0, currentRect.height > 0 else { return }

        NSColor.clear.setFill()
        currentRect.fill(using: .copy)

        let border = NSBezierPath(rect: currentRect)
        NSColor.white.setStroke()
        border.lineWidth = 2
        border.stroke()

        var sizeText = "\(Int(currentRect.width)) × \(Int(currentRect.height))"
        if let ratioName = activeRatioName {
            sizeText += "  \(ratioName)"
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor.white,
            .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .medium),
        ]
        let textSize = sizeText.size(withAttributes: attrs)
        let textPoint = CGPoint(
            x: currentRect.midX - textSize.width / 2,
            y: currentRect.maxY + 8
        )
        sizeText.draw(at: textPoint, withAttributes: attrs)
    }

    private func computeRect(to point: CGPoint, shift: Bool) -> CGRect {
        var w = abs(point.x - dragOrigin.x)
        var h = abs(point.y - dragOrigin.y)

        activeRatioName = nil

        if shift, w > 10, h > 10 {
            let portrait = h > w
            let raw = portrait ? h / w : w / h
            var bestDist = CGFloat.greatestFiniteMagnitude
            var bestRatio: CGFloat = raw
            var bestName = ""
            for entry in Self.aspectRatios {
                let dist = abs(raw - entry.ratio)
                if dist < bestDist {
                    bestDist = dist
                    bestRatio = entry.ratio
                    bestName = entry.name
                }
            }
            if portrait {
                w = h / bestRatio
                let parts = bestName.split(separator: ":")
                activeRatioName = "\(parts[1]):\(parts[0])"
            } else {
                h = w / bestRatio
                activeRatioName = bestName
            }
        }

        let x = point.x < dragOrigin.x ? dragOrigin.x - w : dragOrigin.x
        let y = point.y < dragOrigin.y ? dragOrigin.y - h : dragOrigin.y
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func convertToScreenCoordinates(_ rect: CGRect, in screen: NSScreen) -> CGRect {
        guard let window = self.window else { return rect }
        let windowRect = convert(rect, to: nil)
        let screenRect = window.convertToScreen(windowRect)
        return CGRect(
            x: screenRect.origin.x - screen.frame.origin.x,
            y: screenRect.origin.y - screen.frame.origin.y,
            width: screenRect.width,
            height: screenRect.height
        )
    }
}
