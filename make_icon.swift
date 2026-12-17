// Draws a minimal app icon: black rounded square, thin white ring, one hand.
// Usage: swift make_icon.swift <out.png> <size>
import AppKit

let args = CommandLine.arguments
let out = args[1]
let size = CGFloat(Double(args[2]) ?? 1024)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let inset = size * 0.1
let rect = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
NSColor.black.setFill()
NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225).fill()

let c = NSPoint(x: size / 2, y: size / 2)
let r = rect.width * 0.30
NSColor.white.setStroke()
let ring = NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
ring.lineWidth = size * 0.018
ring.stroke()

let hand = NSBezierPath()
hand.move(to: c)
hand.line(to: NSPoint(x: c.x, y: c.y + r * 0.72))
hand.move(to: c)
hand.line(to: NSPoint(x: c.x + r * 0.5, y: c.y))
hand.lineWidth = size * 0.018
hand.lineCapStyle = .round
hand.stroke()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
