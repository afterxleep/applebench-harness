import Foundation
import Testing
@testable import AppleBenchGraders

@Suite("Design fidelity")
struct DesignFidelityTests {
    /// A 64x64 white screen with a black 32x32 square in the top-left corner.
    private func reference() -> DesignFidelity.Bitmap {
        var bitmap = DesignFidelity.Bitmap(width: 64, height: 64, red: 255, green: 255, blue: 255)
        paint(&bitmap, x: 0, y: 0, width: 32, height: 32, value: 0)
        return bitmap
    }

    private func paint(_ bitmap: inout DesignFidelity.Bitmap, x: Int, y: Int, width: Int, height: Int, value: UInt8) {
        for row in y..<(y + height) {
            for column in x..<(x + width) {
                let index = (row * bitmap.width + column) * 3
                bitmap.pixels[index] = value
                bitmap.pixels[index + 1] = value
                bitmap.pixels[index + 2] = value
            }
        }
    }

    @Test("An identical screen scores 100 on both halves")
    func identical() {
        let score = DesignFidelity.score(candidate: reference(), reference: reference())
        #expect(score.fidelity == 100)
        #expect(score.pixelMatch == 100)
        #expect(score.layoutMatch == 100)
    }

    @Test("A screen that is only the background scores 0, however much of the picture that is")
    func backgroundOnly() {
        let blank = DesignFidelity.Bitmap(width: 64, height: 64, red: 255, green: 255, blue: 255)
        #expect(DesignFidelity.score(candidate: blank, reference: reference()).fidelity == 0)
    }

    @Test("The wrong background does not score below 0")
    func wrongBackground() {
        let dark = DesignFidelity.Bitmap(width: 64, height: 64, red: 0, green: 0, blue: 0)
        let score = DesignFidelity.score(candidate: dark, reference: reference())
        #expect(score.fidelity == 0)
    }

    @Test("A small offset costs something, not everything")
    func smallOffset() {
        var shifted = DesignFidelity.Bitmap(width: 64, height: 64, red: 255, green: 255, blue: 255)
        paint(&shifted, x: 2, y: 0, width: 32, height: 32, value: 0)
        let score = DesignFidelity.score(candidate: shifted, reference: reference())
        #expect(score.fidelity > 80)
        #expect(score.fidelity < 100)
        // The pixel half is the strict one.
        #expect(score.pixelMatch <= score.layoutMatch)
    }

    @Test("Half the design is about half the score")
    func halfTheDesign() {
        var half = DesignFidelity.Bitmap(width: 64, height: 64, red: 255, green: 255, blue: 255)
        paint(&half, x: 0, y: 0, width: 32, height: 16, value: 0)
        let score = DesignFidelity.score(candidate: half, reference: reference())
        #expect(abs(score.fidelity - 50) < 5)
    }

    @Test("A colour within tolerance matches, one outside it does not")
    func tolerance() {
        let base = DesignFidelity.Bitmap(width: 4, height: 4, red: 100, green: 100, blue: 100)
        let near = DesignFidelity.Bitmap(width: 4, height: 4, red: 100 + UInt8(DesignFidelity.tolerance), green: 100, blue: 100)
        let far = DesignFidelity.Bitmap(width: 4, height: 4, red: 101 + UInt8(DesignFidelity.tolerance), green: 100, blue: 100)
        #expect(DesignFidelity.matchRate(near, base) == 1)
        #expect(DesignFidelity.matchRate(far, base) == 0)
    }

    @Test("Downsampling averages whole blocks")
    func downsample() {
        var bitmap = DesignFidelity.Bitmap(width: 4, height: 4, red: 0, green: 0, blue: 0)
        paint(&bitmap, x: 0, y: 0, width: 2, height: 4, value: 200)
        let small = DesignFidelity.downsample(bitmap, by: 4)
        #expect(small.width == 1 && small.height == 1)
        #expect(small.pixels == [100, 100, 100])
    }
}
