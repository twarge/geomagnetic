// Sets the clock in an Apple Watch simulator screenshot.
//
//   swift watch-clock.swift <screenshot.png> <out.png> [<time>]
//
// A watchOS simulator takes no status bar overrides (simctl: "not supported on
// this platform"), so its clock shows the Mac's time. This finds the clock (the
// light pixels in the top right corner, above the app's content), paints it out,
// and, given a time such as 9:41, draws that in its place in the clock's own font,
// SF Compact, at the same height and right edge. With no time it only paints the
// clock out. Geomagnetic's own; not part of the shared kit.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 3 || arguments.count == 4 else {
    FileHandle.standardError.write(Data("usage: watch-clock <screenshot.png> <out.png> [<time>]\n".utf8))
    exit(2)
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("watch-clock: \(message)\n".utf8))
    exit(1)
}

guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("cannot read \(arguments[1])") }
let width = image.width, height = image.height
let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
let pixels = context.data!.bindMemory(to: UInt8.self, capacity: width * height * 4)

// The clock: light pixels in the top 14% of the right 45%, in top-left coordinates.
var minX = width, minY = height, maxX = -1, maxY = -1
for y in 0..<(height * 14 / 100) {
    for x in (width * 55 / 100)..<width {
        // Row 0 of the bitmap is the top of the image.
        let offset = (y * width + x) * 4
        let luma = (Int(pixels[offset]) * 3 + Int(pixels[offset + 1]) * 6 + Int(pixels[offset + 2])) / 10
        if luma > 90 {
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
        }
    }
}
guard maxX >= minX else { fail("no clock found in the top right corner") }

// Painted out; CoreGraphics counts y from the bottom.
let pad = 3
context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
context.fill(CGRect(x: minX - pad, y: height - (maxY + 1) - pad,
                    width: maxX - minX + 1 + 2 * pad, height: maxY - minY + 1 + 2 * pad))

if arguments.count == 4 {
    // Digits stand on the baseline and reach the cap height.
    let fonts = CTFontManagerCreateFontDescriptorsFromURL(
        URL(fileURLWithPath: "/System/Library/Fonts/SFCompact.ttf") as CFURL) as? [CTFontDescriptor] ?? []
    guard let regular = fonts.first(where: {
        (CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String) == ".SFCompact-Regular"
    }) else { fail("no SF Compact on this Mac") }
    // The clock is small text: SF Compact's text optical size (19 on its 19-20 axis).
    let opticalSize = 0x6F70737A  // 'opsz'
    let text = CTFontDescriptorCreateCopyWithVariation(regular, opticalSize as CFNumber, 19)
    let unit = CTFontCreateWithFontDescriptor(text, 100, nil)
    let size = 100 * CGFloat(maxY - minY + 1) / CTFontGetCapHeight(unit)
    let font = CTFontCreateWithFontDescriptor(text, size, nil)
    let string = NSAttributedString(string: arguments[3], attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 1, alpha: 1),
    ])
    let line = CTLineCreateWithAttributedString(string)
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.setShouldAntialias(true)
    context.textPosition = CGPoint(x: CGFloat(maxX + 1) - bounds.maxX, y: CGFloat(height - (maxY + 1)))
    CTLineDraw(line, context)
}

guard let output = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[2]) as CFURL,
                                                         UTType.png.identifier as CFString, 1, nil) else {
    fail("cannot write \(arguments[2])")
}
CGImageDestinationAddImage(destination, output, nil)
guard CGImageDestinationFinalize(destination) else { fail("cannot write \(arguments[2])") }
