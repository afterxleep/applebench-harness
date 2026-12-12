import AppleBenchCore
import CoreGraphics
import Foundation
import ImageIO

/// How closely a captured screen matches a reference image, from 0 to 100,
/// judged the way a person compares two screens: is each piece of the design
/// there, does it look right, and is it where it should be.
///
/// Comparing the two images pixel by pixel, or with a structural measure over
/// the whole frame, does not do that. A screen that is right but sits eight
/// points low lines up with nothing and scores like an empty one, while a
/// screen with a whole section missing scores high because the rest lines up.
/// So the comparison is made piece by piece.
///
/// 1. The reference is cut into square tiles, 25 across (16 points on an
///    iPhone 17).
/// 2. A tile counts by how much is in it: how far it is from a flat tile of
///    the reference's main colour. Empty background counts for nothing.
/// 3. Each tile is looked for in the capture, first where it is, then anywhere
///    within `reach` of there. It earns
///    `likeness × closeness`: likeness is the structural similarity (SSIM,
///    on all three colour channels) of the tile and what was found, over and
///    above the flat tile's; closeness falls in a straight line from 1 in
///    place to 0 at `reach` away.
/// 4. The share of the design's content earned this way is **design found**.
/// 5. The same is done from the capture to the reference, which gives
///    **nothing extra**: how much of what the app draws belongs to the design.
/// 6. **Fidelity is the lower of the two.** A missing section lowers the
///    first; clutter the design never had lowers the second.
///
/// An identical screen scores 100, and a screen with only the right
/// background scores 0. The same two images always give the same number, and
/// nothing depends on another model's result.
public enum DesignFidelity {
    /// The largest per-channel difference, out of 255, that still counts as
    /// the same colour for the reported share of matching pixels.
    public static let tolerance = 24

    /// How many tiles the image is cut into across its width.
    public static let tilesAcross = 25

    /// How far from its place a tile may be found, as a share of the image's
    /// width: 64 points on an iPhone 17. A tile loses credit in a straight
    /// line with distance, about 1.5% a point, and beyond this it is missing.
    public static let reach = 0.16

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
        /// The headline number, 0 to 100: the lower of the two below.
        public var fidelity: Double
        /// How much of the design's content is in the capture, 0 to 100.
        public var designFound: Double
        /// How much of the capture's content belongs to the design, 0 to 100.
        public var nothingExtra: Double
        /// Reported only: the share of pixels, 0 to 100, within `tolerance`.
        public var pixelMatch: Double
    }

    /// Scores `candidate` against `reference`. Both must be the same size.
    ///
    /// `regions` are left out of the comparison (see `masking`): tiles that
    /// touch one count neither for nor against.
    public static func score(
        candidate: Bitmap, reference: Bitmap, ignoring regions: [(Double, Double, Double, Double)] = []
    ) -> Score {
        precondition(
            candidate.width == reference.width && candidate.height == reference.height,
            "bitmaps must be the same size"
        )
        let candidate = masking(candidate, with: reference, regions: regions)
        let background = dominantColor(of: reference)
        let designFound = found(reference, in: candidate, background: background, ignoring: regions, reach: reach)
        let nothingExtra = found(candidate, in: reference, background: background, ignoring: regions, reach: reach)
        return Score(
            fidelity: min(designFound, nothingExtra) * 100,
            designFound: designFound * 100,
            nothingExtra: nothingExtra * 100,
            pixelMatch: matchRate(candidate, reference) * 100
        )
    }

    /// Full SSIM (brightness, contrast, structure) of two square blocks, mean of the three channels.
    static func blockSimilarity(
        _ a: Bitmap, _ ax: Int, _ ay: Int, _ b: Bitmap?, _ bx: Int, _ by: Int, size: Int,
        flat: (UInt8, UInt8, UInt8) = (0, 0, 0)
    ) -> Double {
        let c1 = 6.5025, c2 = 58.5225
        let n = Double(size * size)
        var total = 0.0
        let flatValues = [Double(flat.0), Double(flat.1), Double(flat.2)]
        a.pixels.withUnsafeBufferPointer { pa in
            for channel in 0..<3 {
                var sumA = 0.0, sumB = 0.0, sumAA = 0.0, sumBB = 0.0, sumAB = 0.0
                if let b {
                    b.pixels.withUnsafeBufferPointer { pb in
                        for y in 0..<size {
                            var i = ((ay + y) * a.width + ax) * 3 + channel
                            var j = ((by + y) * b.width + bx) * 3 + channel
                            for _ in 0..<size {
                                let va = Double(pa[i]), vb = Double(pb[j])
                                sumA += va; sumB += vb; sumAA += va * va; sumBB += vb * vb; sumAB += va * vb
                                i += 3; j += 3
                            }
                        }
                    }
                } else {
                    let vb = flatValues[channel]
                    for y in 0..<size {
                        var i = ((ay + y) * a.width + ax) * 3 + channel
                        for _ in 0..<size {
                            let va = Double(pa[i])
                            sumA += va; sumAA += va * va; sumAB += va * vb
                            i += 3
                        }
                    }
                    sumB = vb * n; sumBB = vb * vb * n
                }
                let meanA = sumA / n, meanB = sumB / n
                let varA = max(0, sumAA / n - meanA * meanA), varB = max(0, sumBB / n - meanB * meanB)
                let cov = sumAB / n - meanA * meanB
                total += ((2 * meanA * meanB + c1) * (2 * cov + c2)) / ((meanA * meanA + meanB * meanB + c1) * (varA + varB + c2))
            }
        }
        return max(0, total / 3)
    }

    static func blockDifference(_ a: Bitmap, _ ax: Int, _ ay: Int, _ b: Bitmap, _ bx: Int, _ by: Int, size: Int, limit: Int) -> Int {
        var total = 0
        a.pixels.withUnsafeBufferPointer { pa in
            b.pixels.withUnsafeBufferPointer { pb in
                for y in 0..<size {
                    var i = ((ay + y) * a.width + ax) * 3
                    var j = ((by + y) * b.width + bx) * 3
                    for _ in 0..<(size * 3) {
                        total += abs(Int(pa[i]) - Int(pb[j]))
                        i += 1; j += 1
                    }
                    if total > limit { return }
                }
            }
        }
        return total
    }

    /// How much of `source`'s content is found in `target` near where it is, 0 to 1.
    static func found(
        _ source: Bitmap, in target: Bitmap, background: (UInt8, UInt8, UInt8),
        ignoring regions: [(Double, Double, Double, Double)], reach: Double
    ) -> Double {
        let block = max(8, source.width / tilesAcross)
        let factor = max(1, block / 8)
        let coarseBlock = block / factor
        let radius = reach * Double(source.width)
        let coarseSource = downsample(source, by: factor), coarseTarget = downsample(target, by: factor)
        let coarseRadius = Int((radius / Double(factor)).rounded(.up))
        var earned = 0.0, available = 0.0
        var by = 0
        while by + block <= source.height {
            var bx = 0
            while bx + block <= source.width {
                defer { bx += block }
                let skip = regions.contains { r in
                    Double(bx) < (r.0 + r.2) * Double(source.width) && Double(bx + block) > r.0 * Double(source.width)
                        && Double(by) < (r.1 + r.3) * Double(source.height) && Double(by + block) > r.1 * Double(source.height)
                }
                if skip { continue }
                let flat = blockSimilarity(source, bx, by, nil, 0, 0, size: block, flat: background)
                let weight = 1 - flat
                guard weight > 0.02 else { continue }
                available += weight

                // In place.
                let here = blockSimilarity(source, bx, by, target, bx, by, size: block)
                var best = max(0, here - flat)
                if here < 0.999 {
                    // Nearby: coarse search, then refine at full size.
                    let cx = bx / factor, cy = by / factor
                    var bestCost = Int.max, bestMove = (0, 0)
                    for dy in -coarseRadius...coarseRadius {
                        let ty = cy + dy
                        guard ty >= 0, ty + coarseBlock <= coarseTarget.height else { continue }
                        for dx in -coarseRadius...coarseRadius {
                            let tx = cx + dx
                            guard tx >= 0, tx + coarseBlock <= coarseTarget.width else { continue }
                            guard Double(dx * dx + dy * dy) <= Double(coarseRadius * coarseRadius) else { continue }
                            let cost = blockDifference(coarseSource, cx, cy, coarseTarget, tx, ty, size: coarseBlock, limit: bestCost)
                            if cost < bestCost || (cost == bestCost && dx * dx + dy * dy < bestMove.0 * bestMove.0 + bestMove.1 * bestMove.1) {
                                bestCost = cost; bestMove = (dx, dy)
                            }
                        }
                    }
                    var fineCost = Int.max, fineMove = (bestMove.0 * factor, bestMove.1 * factor)
                    for dy in (bestMove.1 * factor - factor)...(bestMove.1 * factor + factor) {
                        let ty = by + dy
                        guard ty >= 0, ty + block <= target.height else { continue }
                        for dx in (bestMove.0 * factor - factor)...(bestMove.0 * factor + factor) {
                            let tx = bx + dx
                            guard tx >= 0, tx + block <= target.width else { continue }
                            let cost = blockDifference(source, bx, by, target, tx, ty, size: block, limit: fineCost)
                            if cost < fineCost { fineCost = cost; fineMove = (dx, dy) }
                        }
                    }
                    let tx = bx + fineMove.0, ty = by + fineMove.1
                    if tx >= 0, ty >= 0, tx + block <= target.width, ty + block <= target.height {
                        let there = blockSimilarity(source, bx, by, target, tx, ty, size: block)
                        let distance = (Double(fineMove.0 * fineMove.0 + fineMove.1 * fineMove.1)).squareRoot()
                        let place = max(0, 1 - distance / radius)
                        best = max(best, max(0, there - flat) * place)
                    }
                }
                earned += best
            }
            by += block
        }
        return available > 0 ? earned / available : 1
    }

    /// Copies the reference's pixels into the candidate inside each region,
    /// so that part of the screen can neither gain nor lose anything.
    ///
    /// A region is `x, y, width, height` as fractions of the image. This is
    /// for the parts of a device screen no app controls and the simulator does
    /// not draw the same way twice, the Dynamic Island cut-out above all.
    public static func masking(
        _ candidate: Bitmap, with reference: Bitmap, regions: [(Double, Double, Double, Double)]
    ) -> Bitmap {
        var result = candidate
        for region in regions {
            let minX = max(0, Int((region.0 * Double(candidate.width)).rounded(.down)))
            let minY = max(0, Int((region.1 * Double(candidate.height)).rounded(.down)))
            let maxX = min(candidate.width, Int(((region.0 + region.2) * Double(candidate.width)).rounded(.up)))
            let maxY = min(candidate.height, Int(((region.1 + region.3) * Double(candidate.height)).rounded(.up)))
            guard minX < maxX, minY < maxY else { continue }
            for y in minY..<maxY {
                let start = (y * candidate.width + minX) * 3
                let end = (y * candidate.width + maxX) * 3
                result.pixels.replaceSubrange(start..<end, with: reference.pixels[start..<end])
            }
        }
        return result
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
