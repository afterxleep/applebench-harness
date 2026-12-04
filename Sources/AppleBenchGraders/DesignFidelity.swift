import AppleBenchCore
import CoreGraphics
import Foundation
import ImageIO

/// How closely a captured screen matches a reference image, from 0 to 100.
///
/// The obvious measure, the share of pixels that match, is useless on its own:
/// most of most screens is background, so an app that paints the background
/// and nothing else already "matches" two thirds of the design. And exact
/// pixels alone give a correct layout drawn two pixels low little more than an
/// empty screen gets. So the score rests on one rule and has two halves.
///
/// **Zero is a flat screen.** Each half is normalised against the best a
/// single flat colour can do, the reference's own most common colour. A
/// screen that only gets the background right scores 0, an identical screen
/// scores 100, and everything between is the share of the *rest* of the
/// design that was reproduced.
///
/// - **Pixel match** is strict. On the full-size images, a pixel matches when
///   no colour channel differs by more than `tolerance`; the half is the share
///   of pixels that match. It rewards pixel-accurate work.
/// - **Layout match** is forgiving. Both images are averaged down by
///   `layoutScale`, and the half is how much smaller the mean colour
///   difference is than the flat screen's. It rewards having the right blocks
///   of colour in the right places, so a small offset or a slightly different
///   font costs a little rather than everything.
///
/// Fidelity is the mean of the two. Nothing here depends on another model's
/// result, a tuned weight, or a judgement: the same two images always give
/// the same number.
public enum DesignFidelity {
    /// The largest per-channel difference, out of 255, that still counts as
    /// the same colour. Wide enough to absorb JPEG noise in a reference and
    /// colour-management rounding, narrow enough that a visibly different
    /// shade does not pass.
    public static let tolerance = 24

    /// The factor both images are averaged down by for the layout half.
    public static let layoutScale = 8

    /// An RGB bitmap, three bytes per pixel, row-major.
    public struct Bitmap: Equatable, Sendable {
        public var width: Int
        public var height: Int
        public var pixels: [UInt8]

        public init(width: Int, height: Int, pixels: [UInt8]) {
            precondition(pixels.count == width * height * 3, "three bytes per pixel")
            self.width = width
            self.height = height
            self.pixels = pixels
        }

        /// A bitmap of one colour.
        public init(width: Int, height: Int, red: UInt8, green: UInt8, blue: UInt8) {
            var pixels = [UInt8](repeating: 0, count: width * height * 3)
            for index in stride(from: 0, to: pixels.count, by: 3) {
                pixels[index] = red
                pixels[index + 1] = green
                pixels[index + 2] = blue
            }
            self.init(width: width, height: height, pixels: pixels)
        }
    }

    public struct Score: Equatable, Sendable {
        /// The headline number, 0 to 100: the mean of the two halves.
        public var fidelity: Double
        /// The strict half: matching pixels at full size.
        public var pixelMatch: Double
        /// The forgiving half: colour difference on the averaged-down images.
        public var layoutMatch: Double
    }

    /// Scores `candidate` against `reference`. Both must be the same size.
    public static func score(candidate: Bitmap, reference: Bitmap) -> Score {
        precondition(
            candidate.width == reference.width && candidate.height == reference.height,
            "bitmaps must be the same size"
        )
        let dominant = dominantColor(of: reference)
        let flat = Bitmap(
            width: reference.width, height: reference.height,
            red: dominant.0, green: dominant.1, blue: dominant.2
        )

        // A reference that is itself one flat colour leaves nothing to
        // reproduce beyond the background; matching it is full marks.
        let matched = matchRate(candidate, reference)
        let matchFloor = matchRate(flat, reference)
        let pixel = matchFloor >= 1
            ? (matched >= 1 ? 1 : 0)
            : (matched - matchFloor) / (1 - matchFloor)

        let coarseReference = downsample(reference, by: layoutScale)
        let difference = meanDifference(downsample(candidate, by: layoutScale), coarseReference)
        let differenceCeiling = meanDifference(downsample(flat, by: layoutScale), coarseReference)
        let layout = differenceCeiling <= 0
            ? (difference <= 0 ? 1 : 0)
            : 1 - difference / differenceCeiling

        let pixelMatch = min(1, max(0, pixel)) * 100
        let layoutMatch = min(1, max(0, layout)) * 100
        return Score(
            fidelity: (pixelMatch + layoutMatch) / 2, pixelMatch: pixelMatch, layoutMatch: layoutMatch
        )
    }

    /// The mean absolute per-channel difference, 0 to 255.
    static func meanDifference(_ first: Bitmap, _ second: Bitmap) -> Double {
        guard !first.pixels.isEmpty else { return 0 }
        var total = 0
        first.pixels.withUnsafeBufferPointer { a in
            second.pixels.withUnsafeBufferPointer { b in
                for index in 0..<a.count {
                    total += abs(Int(a[index]) - Int(b[index]))
                }
            }
        }
        return Double(total) / Double(first.pixels.count)
    }

    /// The share of pixels, 0 to 1, where every channel is within `tolerance`.
    static func matchRate(_ first: Bitmap, _ second: Bitmap) -> Double {
        let count = first.width * first.height
        guard count > 0 else { return 0 }
        var matched = 0
        first.pixels.withUnsafeBufferPointer { a in
            second.pixels.withUnsafeBufferPointer { b in
                var index = 0
                while index < a.count {
                    if abs(Int(a[index]) - Int(b[index])) <= tolerance,
                       abs(Int(a[index + 1]) - Int(b[index + 1])) <= tolerance,
                       abs(Int(a[index + 2]) - Int(b[index + 2])) <= tolerance {
                        matched += 1
                    }
                    index += 3
                }
            }
        }
        return Double(matched) / Double(count)
    }

    /// Averages `factor` x `factor` blocks into one pixel. Edge blocks that
    /// run off the image average what is there.
    static func downsample(_ bitmap: Bitmap, by factor: Int) -> Bitmap {
        guard factor > 1 else { return bitmap }
        let width = (bitmap.width + factor - 1) / factor
        let height = (bitmap.height + factor - 1) / factor
        var output = [UInt8](repeating: 0, count: width * height * 3)
        bitmap.pixels.withUnsafeBufferPointer { source in
            for blockY in 0..<height {
                for blockX in 0..<width {
                    var sums = (0, 0, 0)
                    var samples = 0
                    let endY = min(bitmap.height, (blockY + 1) * factor)
                    let endX = min(bitmap.width, (blockX + 1) * factor)
                    for y in (blockY * factor)..<endY {
                        var offset = (y * bitmap.width + blockX * factor) * 3
                        for _ in (blockX * factor)..<endX {
                            sums.0 += Int(source[offset])
                            sums.1 += Int(source[offset + 1])
                            sums.2 += Int(source[offset + 2])
                            offset += 3
                            samples += 1
                        }
                    }
                    let target = (blockY * width + blockX) * 3
                    output[target] = UInt8(sums.0 / samples)
                    output[target + 1] = UInt8(sums.1 / samples)
                    output[target + 2] = UInt8(sums.2 / samples)
                }
            }
        }
        return Bitmap(width: width, height: height, pixels: output)
    }

    /// The most common colour, counted in buckets of 16 levels per channel and
    /// reported as the mean of the pixels in the winning bucket.
    static func dominantColor(of bitmap: Bitmap) -> (UInt8, UInt8, UInt8) {
        var counts = [Int](repeating: 0, count: 4096)
        var sums = [(Int, Int, Int)](repeating: (0, 0, 0), count: 4096)
        var index = 0
        while index < bitmap.pixels.count {
            let red = Int(bitmap.pixels[index])
            let green = Int(bitmap.pixels[index + 1])
            let blue = Int(bitmap.pixels[index + 2])
            let bucket = (red >> 4) << 8 | (green >> 4) << 4 | (blue >> 4)
            counts[bucket] += 1
            sums[bucket].0 += red
            sums[bucket].1 += green
            sums[bucket].2 += blue
            index += 3
        }
        guard let winner = counts.indices.max(by: { counts[$0] < counts[$1] }), counts[winner] > 0 else {
            return (255, 255, 255)
        }
        let count = counts[winner]
        return (
            UInt8(sums[winner].0 / count), UInt8(sums[winner].1 / count), UInt8(sums[winner].2 / count)
        )
    }

    // MARK: - Loading

    /// Reads a PNG or JPEG, or the first page of a PDF, as an RGB bitmap.
    ///
    /// With `size`, the image is drawn to fill exactly that many pixels, which
    /// is how a reference of another size, or a vector one with no pixels of
    /// its own, is brought to the size of the captured screen. Everything is
    /// drawn over white, so transparency reads as a white page.
    public static func load(_ url: URL, size: (width: Int, height: Int)? = nil) throws -> Bitmap {
        if url.pathExtension.lowercased() == "pdf" {
            guard let document = CGPDFDocument(url as CFURL), let page = document.page(at: 1) else {
                throw unreadable(url)
            }
            let box = page.getBoxRect(.mediaBox)
            let width = size?.width ?? Int(box.width.rounded())
            let height = size?.height ?? Int(box.height.rounded())
            return try render(width: width, height: height) { context in
                context.scaleBy(x: CGFloat(width) / box.width, y: CGFloat(height) / box.height)
                context.translateBy(x: -box.minX, y: -box.minY)
                context.drawPDFPage(page)
            }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw unreadable(url) }
        let width = size?.width ?? image.width
        let height = size?.height ?? image.height
        return try render(width: width, height: height) { context in
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private static func render(width: Int, height: Int, draw: (CGContext) -> Void) throws -> Bitmap {
        guard width > 0, height > 0 else {
            throw BenchmarkFailure.graderFailure(grader: "design", message: "An image has no size")
        }
        var raw = [UInt8](repeating: 255, count: width * height * 4)
        let drawn: Bool = raw.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            draw(context)
            return true
        }
        guard drawn else {
            throw BenchmarkFailure.graderFailure(
                grader: "design", message: "Could not create a bitmap to compare images in"
            )
        }
        var pixels = [UInt8](repeating: 0, count: width * height * 3)
        var source = 0
        var target = 0
        while source < raw.count {
            pixels[target] = raw[source]
            pixels[target + 1] = raw[source + 1]
            pixels[target + 2] = raw[source + 2]
            source += 4
            target += 3
        }
        return Bitmap(width: width, height: height, pixels: pixels)
    }

    private static func unreadable(_ url: URL) -> BenchmarkFailure {
        BenchmarkFailure.graderFailure(
            grader: "design", message: "Could not read the image at \(url.lastPathComponent)"
        )
    }
}
