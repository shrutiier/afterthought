// Draws the 1024px app icon: a warm dark tile, the journal's multicolour glow at the top, and an italic serif "a".
// Usage: swift icon.swift out.png
import AppKit

let size = 1024.0
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: an 824px rounded square centred in 1024
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let shape = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(shape); ctx.setFillColor(NSColor(srgbRed: 0.078, green: 0.075, blue: 0.071, alpha: 1).cgColor); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(shape); ctx.clip()
// the glow: soft blobs in the app's gradient colours, along the top edge
let glow: [(Double, Double, Double, NSColor)] = [
  (300, 900, 420, NSColor(srgbRed: 1.0, green: 0.35, blue: 0.14, alpha: 0.75)),
  (520, 960, 440, NSColor(srgbRed: 1.0, green: 0.77, blue: 0.24, alpha: 0.6)),
  (740, 900, 420, NSColor(srgbRed: 0.66, green: 0.42, blue: 0.565, alpha: 0.8)),
  (600, 820, 360, NSColor(srgbRed: 0.90, green: 0.48, blue: 0.42, alpha: 0.6)),
  (400, 760, 300, NSColor(srgbRed: 0.31, green: 0.48, blue: 1.0, alpha: 0.35)),
]
for (x, y, r, c) in glow {
  let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c.cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
  ctx.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
}
// fade the glow into the dark lower half
let fade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
  colors: [NSColor(srgbRed: 0.078, green: 0.075, blue: 0.071, alpha: 1).cgColor, NSColor(srgbRed: 0.078, green: 0.075, blue: 0.071, alpha: 0).cgColor] as CFArray, locations: [0.3, 0.75])!
ctx.drawLinearGradient(fade, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])
// faint ruled lines, like the page
ctx.setStrokeColor(NSColor(white: 1, alpha: 0.06).cgColor); ctx.setLineWidth(3)
for y in stride(from: 190.0, through: 470.0, by: 70.0) { ctx.move(to: CGPoint(x: 100, y: y)); ctx.addLine(to: CGPoint(x: 924, y: y)) }
ctx.strokePath()
ctx.restoreGState()

// the letter
let font = NSFont(name: "Baskerville-SemiBoldItalic", size: 560) ?? NSFont(name: "Georgia-Italic", size: 560)!
let a = NSAttributedString(string: "a", attributes: [.font: font, .foregroundColor: NSColor(srgbRed: 0.94, green: 0.93, blue: 0.91, alpha: 1)])
let b = a.size()
a.draw(at: NSPoint(x: (size - b.width) / 2 + 10, y: (size - b.height) / 2 - 20))
img.unlockFocus()

let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
