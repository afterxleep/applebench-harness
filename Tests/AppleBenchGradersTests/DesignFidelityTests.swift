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

    @Test("An identical screen scores 100")
    func identical() {
        let score = DesignFidelity.score(candidate: reference(), reference: reference())
        #expect(score.fidelity == 100)
        #expect(score.designFound == 100 && score.nothingExtra == 100)
        #expect(score.pixelMatch == 100)
    }

    @Test("A screen that is only the background scores 0, however much of the picture that is")
    func backgroundOnly() {
        let blank = DesignFidelity.Bitmap(width: 64, height: 64, red: 255, green: 255, blue: 255)
        let score = DesignFidelity.score(candidate: blank, reference: reference())
        #expect(score.fidelity == 0)
        #expect(score.designFound == 0)
    }

    @Test("A design nudged a little keeps most of its score; moved out of reach it keeps none")
    func displacement() {
        func screen(x: Int, y: Int) -> DesignFidelity.Bitmap {
            var bitmap = DesignFidelity.Bitmap(width: 100, height: 100, red: 255, green: 255, blue: 255)
            paint(&bitmap, x: x, y: y, width: 16, height: 16, value: 0)
            return bitmap
        }
        let design = screen(x: 40, y: 16)
        let nudged = DesignFidelity.score(candidate: screen(x: 40, y: 18), reference: design).fidelity
        let far = DesignFidelity.score(candidate: screen(x: 40, y: 72), reference: design).fidelity
        #expect(nudged > 75 && nudged < 100)
        #expect(far < 15)
    }

    @Test("A missing part lowers design found; an extra part lowers nothing extra")
    func missingAndExtra() {
        var design = DesignFidelity.Bitmap(width: 100, height: 100, red: 255, green: 255, blue: 255)
        paint(&design, x: 8, y: 8, width: 16, height: 16, value: 0)
        paint(&design, x: 8, y: 64, width: 16, height: 16, value: 0)
        var half = DesignFidelity.Bitmap(width: 100, height: 100, red: 255, green: 255, blue: 255)
        paint(&half, x: 8, y: 8, width: 16, height: 16, value: 0)

        let missing = DesignFidelity.score(candidate: half, reference: design)
        #expect(abs(missing.designFound - 50) < 10)
        #expect(missing.nothingExtra > 95)
        #expect(missing.fidelity == missing.designFound)

        let extra = DesignFidelity.score(candidate: design, reference: half)
        #expect(extra.designFound > 95)
        #expect(abs(extra.nothingExtra - 50) < 10)
        #expect(extra.fidelity == extra.nothingExtra)
    }

    @Test("The wrong colour does not count as the design")
    func wrongColour() {
        var design = DesignFidelity.Bitmap(width: 100, height: 100, red: 255, green: 255, blue: 255)
        paint(&design, x: 24, y: 24, width: 48, height: 48, value: 0)
        var grey = DesignFidelity.Bitmap(width: 100, height: 100, red: 255, green: 255, blue: 255)
        paint(&grey, x: 24, y: 24, width: 48, height: 48, value: 200)
        #expect(DesignFidelity.score(candidate: grey, reference: design).fidelity < 40)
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

    @Test("With variants the handed-over device carries 70% and the rest share 30%")
    func combine() {
        #expect(DesignGrader.combine(primary: 80, variants: []) == 80)
        #expect(abs(DesignGrader.combine(primary: 100, variants: [0]) - 70) < 1e-9)
        #expect(abs(DesignGrader.combine(primary: 50, variants: [100, 50]) - 57.5) < 1e-9)
    }

    @Test("A design text counts when the screen reads it out, whatever the case or wrapping")
    func missingTexts() {
        let screen = "Find your\nnext trail\n12.4 KM, Ridge loop"
        #expect(DesignGrader.missingTexts(["Find your next trail", "12.4 km", "Ridge loop"], in: screen).isEmpty)
        #expect(DesignGrader.missingTexts(["Get Started"], in: screen) == ["Get Started"])
        #expect(DesignGrader.missingTexts(["Skip"], in: "") == ["Skip"])
    }

    @Test("Characters that look the same on screen count as the same text")
    func lookAlikeCharacters() {
        let screen = "\u{2212}2:06, Don\u{2019}t stop\u{2026}, 5\u{2013}7 km, Halden Row \u{2022} Low Tide"
        let texts = ["-2:06", "Don't stop...", "5-7 km", "Halden Row \u{00B7} Low Tide"]
        #expect(DesignGrader.missingTexts(texts, in: screen).isEmpty)
        #expect(DesignGrader.missingTexts(["\u{2212}2:06"], in: "-2:06").isEmpty)
        #expect(DesignGrader.missingTexts(["+2:06"], in: screen) == ["+2:06"])
        #expect(DesignGrader.missingTexts(["PORTFOLIO VALUE"], in: "P O R T F O L I O   V A L U E").isEmpty)
    }

    @Test("An ignored region counts neither for nor against")
    func ignoredRegion() {
        var marked = reference()
        paint(&marked, x: 0, y: 0, width: 64, height: 8, value: 128)
        #expect(DesignFidelity.score(candidate: marked, reference: reference()).fidelity < 100)
        let ignoring = DesignFidelity.score(candidate: marked, reference: reference(), ignoring: [(0, 0, 1, 0.125)])
        #expect(ignoring.fidelity == 100)
    }

    @Test("Fidelity is 100 at no distance and 0 at a different screen or beyond")
    func lookScale() {
        #expect(DesignLook.score(distance: 0, zeroDistance: 0.6) == 100)
        #expect(abs(DesignLook.score(distance: 0.15, zeroDistance: 0.6) - 75) < 1e-9)
        #expect(DesignLook.score(distance: 0.6, zeroDistance: 0.6) == 0)
        #expect(DesignLook.score(distance: 1.2, zeroDistance: 0.6) == 0)
    }
}
