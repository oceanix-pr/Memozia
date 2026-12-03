import AppKit

// A code-rendered layout using the unmodified app icon and real summary screenshot.
// Run from the repository root: swift .../render-social.swift <repository-root>
let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let icon = NSImage(contentsOf: root.appendingPathComponent("icon.png"))!
let screenshot = NSImage(contentsOf: root.appendingPathComponent("docs/assets/screenshots/en/03-summary.png"))!
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 640,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                              isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGraphicsContext.current?.imageInterpolation = .high
NSColor(srgbRed: 0.976, green: 0.969, blue: 0.953, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: 1280, height: 640).fill()
let ink = NSColor(srgbRed: 0.17, green: 0.19, blue: 0.21, alpha: 1)
let muted = NSColor(srgbRed: 0.43, green: 0.47, blue: 0.50, alpha: 1)
func text(_ string: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat,
          size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = ink) {
    let style = NSMutableParagraphStyle()
    style.lineSpacing = 4
    (string as NSString).draw(in: NSRect(x: x, y: y, width: width, height: height), withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color, .paragraphStyle: style
    ])
}
icon.draw(in: NSRect(x: 32, y: 500, width: 96, height: 96))
text("Memozia", x: 140, y: 510, width: 300, height: 74, size: 48, weight: .bold)
text("Record.\nReview.\nFollow through.", x: 48, y: 288, width: 380, height: 190, size: 38, weight: .semibold)
text("On-device transcription,\nsummaries and tasks.", x: 48, y: 197, width: 350, height: 78, size: 22)
text("Apple silicon · macOS 15+", x: 48, y: 80, width: 360, height: 30, size: 17, weight: .medium, color: muted)
text("github.com/oceanix-pr/Memozia", x: 48, y: 43, width: 390, height: 30, size: 16, color: muted)
text("OPEN SOURCE · MIT", x: 1060, y: 585, width: 200, height: 28, size: 13, weight: .semibold, color: muted)
let width: CGFloat = 780
let height = width * screenshot.size.height / screenshot.size.width
let rect = NSRect(x: 452, y: 98, width: width, height: height)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.1)
shadow.shadowBlurRadius = 18
shadow.shadowOffset = NSSize(width: 0, height: -4)
shadow.set()
NSColor.white.setFill()
NSBezierPath(roundedRect: rect, xRadius: 12, yRadius: 12).fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
NSBezierPath(roundedRect: rect, xRadius: 12, yRadius: 12).addClip()
screenshot.draw(in: rect)
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!
    .write(to: root.appendingPathComponent("docs/assets/social-preview.png"), options: .atomic)
