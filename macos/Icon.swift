import AppKit
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let s = CGFloat(pixels) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: s, y: s)
        NSColor(srgbRed: 0.07, green: 0.14, blue: 0.18, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 92,y: 92,width: 840,height: 840), xRadius: 192,yRadius: 192).fill()
        NSColor(srgbRed: 0.52, green: 0.95, blue: 0.75, alpha: 1).set()
        let screen = NSBezierPath(roundedRect: NSRect(x: 236,y: 346,width: 552,height: 410), xRadius: 60,yRadius: 60)
        screen.lineWidth = 54
        screen.stroke()
        NSBezierPath(roundedRect: NSRect(x: 369,y: 226,width: 286,height: 52), xRadius: 26,yRadius: 26).fill()
        let play = NSBezierPath()
        play.move(to: NSPoint(x: 448,y: 659))
        play.line(to: NSPoint(x: 636,y: 551))
        play.line(to: NSPoint(x: 448,y: 443))
        play.close()
        play.fill()
        NSGraphicsContext.current = nil
        let name = "build/App.iconset/icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
    }
}
