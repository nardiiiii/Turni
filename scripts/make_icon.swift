import AppKit
// Genera l'icona: swift scripts/make_icon.swift icon.png icon-dark.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func render(dark: Bool, to path: String) {
    let S = 1024
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    // CG ha l'origine in basso a sinistra: lavoriamo in coordinate "dall'alto".
    ctx.translateBy(x: 0, y: CGFloat(S)); ctx.scaleBy(x: 1, y: -1)

    // Sfondo sfumato
    let bg = dark ? [rgb(0x26263A), rgb(0x0C0C14)] : [rgb(0xFFFFFF), rgb(0xE4E8F4)]
    let g = CGGradient(colorsSpace: cs, colors: bg as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: S, y: S), options: [])

    // Bagliore morbido in alto
    if false {
        let glow = CGGradient(colorsSpace: cs, colors: [rgb(0xFFFFFF, 0.22), rgb(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 300, y: 180), startRadius: 0,
                               endCenter: CGPoint(x: 300, y: 180), endRadius: 700, options: [])
    }

    let colors: [UInt32] = [0xFF9500, 0x0A84FF, 0x5E5CE6, 0x34C759]
    let tile: CGFloat = 318, gap: CGFloat = 44, radius: CGFloat = 78
    let origin = (CGFloat(S) - (tile * 2 + gap)) / 2
    let bar: CGFloat = 84, border: CGFloat = 16

    for i in 0..<4 {
        let x = origin + CGFloat(i % 2) * (tile + gap)
        let y = origin + CGFloat(i / 2) * (tile + gap)
        let rect = CGRect(x: x, y: y, width: tile, height: tile)
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let c = colors[i]

        // Ombra
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 16), blur: 36, color: rgb(c, dark ? 0.35 : 0.30))
        ctx.addPath(path); ctx.setFillColor(dark ? rgb(0x1C1C1E) : rgb(0xFFFFFF)); ctx.fillPath()
        ctx.restoreGState()

        // Velo colorato + barra in basso (ritagliati sul riquadro)
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.setFillColor(rgb(c, dark ? 0.16 : 0.10)); ctx.fill(rect)
        ctx.setFillColor(rgb(c)); ctx.fill(CGRect(x: x, y: y + tile - bar, width: tile, height: bar))
        ctx.restoreGState()

        // Bordo dello stesso colore
        let inset = rect.insetBy(dx: border / 2, dy: border / 2)
        ctx.addPath(CGPath(roundedRect: inset, cornerWidth: radius - border / 2, cornerHeight: radius - border / 2, transform: nil))
        ctx.setStrokeColor(rgb(c)); ctx.setLineWidth(border); ctx.strokePath()

        // Simbolo del turno, centrato sopra la barra
        let symbols = ["sunrise.fill", "sun.max.fill", "moon.stars.fill", "leaf.fill"]
        let cfg = NSImage.SymbolConfiguration(pointSize: 118, weight: .bold)
            .applying(.init(paletteColors: [NSColor(cgColor: rgb(c))!]))
        if let sym = NSImage(systemSymbolName: symbols[i], accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
            let sz = sym.size
            let area = CGRect(x: x, y: y, width: tile, height: tile - bar)
            let r = CGRect(x: area.midX - sz.width / 2, y: area.midY - sz.height / 2 + 4, width: sz.width, height: sz.height)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            sym.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    let img = ctx.makeImage()!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

render(dark: false, to: CommandLine.arguments[1])
render(dark: true, to: CommandLine.arguments[2])
