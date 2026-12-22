import CoreImage
import FoldAwayCore
import SwiftUI
import Testing
@testable import FoldAway

/// The drawing shared by the overlay and the picture in Settings, on a plain
/// white screen so every change is the effect's own.
@MainActor
@Suite struct FoldPictureTests {
    private let size = CGSize(width: 200, height: 120)
    private var white: CIImage { CIImage(color: .white).cropped(to: CGRect(origin: .zero, size: size)) }

    /// Brightness 0…1 near the top and near the bottom, over the white screen.
    private func brightness(_ image: CIImage) throws -> (top: Double, bottom: Double) {
        let bounds = CGRect(origin: .zero, size: size)
        let context = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
        func at(_ y: Double) -> Double {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(image.composited(over: white), toBitmap: &pixel, rowBytes: 4,
                           bounds: CGRect(x: size.width / 2, y: y, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
            return Double(pixel[0]) / 255
        }
        #expect(image.extent.contains(bounds))
        return (at(size.height - 4), at(3))
    }

    @Test func anOpenLidLeavesTheScreenAlone() throws {
        let rest = EffectParameters(progress: 0, delta: 0)
        for image in [FoldPicture.full(white, size: size, params: rest), FoldPicture.lite(white, size: size, params: rest, blurScale: 0.1)] {
            let b = try brightness(image)
            #expect(b.top > 0.99 && b.bottom > 0.99)
        }
    }

    @Test func theFarEdgeDarkensFirstAndFollowsTheDirection() throws {
        for direction in FoldDirection.allCases {
            let half = EffectParameters(angle: 65, restAngle: 107, endAngle: 25, direction: direction)
            for image in [FoldPicture.full(white, size: size, params: half), FoldPicture.lite(white, size: size, params: half, blurScale: 0.1)] {
                let b = try brightness(image)
                let (far, hinge) = direction == .topDown ? (b.top, b.bottom) : (b.bottom, b.top)
                #expect(far < hinge - 0.2)
            }
        }
    }

    @Test func aShutLidIsBlack() throws {
        let shut = EffectParameters(angle: 25, restAngle: 107, endAngle: 25)
        for image in [FoldPicture.full(white, size: size, params: shut), FoldPicture.lite(white, size: size, params: shut, blurScale: 0.1)] {
            let b = try brightness(image)
            #expect(b.top < 0.01 && b.bottom < 0.01)
        }
    }

    @Test func thePictureInSettingsFillsItsFrame() throws {
        let image = try #require(FoldPreviewRenderer.shared.image(EffectParameters(angle: 72, restAngle: 107, endAngle: 25), full: true, dark: true))
        #expect(CGFloat(image.width) == FoldPreviewView.pictureSize.width * FoldPreviewRenderer.scale)
        #expect(CGFloat(image.height) == FoldPreviewView.pictureSize.height * FoldPreviewRenderer.scale)
    }
}

@MainActor
@Suite struct EffectPageTests {
    @Test func draggingPointsTheLidAtThePointer() {
        #expect(abs(MacSideView.angle(at: CGPoint(x: 250, y: 100)) - 90) < 1e-9)
        #expect(abs(MacSideView.angle(at: CGPoint(x: 350, y: 188)) - 45) < 1e-9)
        #expect(MacSideView.angle(at: CGPoint(x: 400, y: 310)) == 0)        // below the keyboard: shut
        #expect(MacSideView.angle(at: CGPoint(x: 100, y: 310)) == 140)      // below, behind the hinge: open
        #expect(MacSideView.angle(at: CGPoint(x: 100, y: 280)) == 140)
    }

    @Test func theDrawnLidStartsWhereTheRealOneRests() {
        #expect(EffectPage.restAngle(sensor: 112.4, endAngle: 25) == 112)
        #expect(EffectPage.restAngle(sensor: 160, endAngle: 25) == 140)
        #expect(EffectPage.restAngle(sensor: nil, endAngle: 25) == 107)
        #expect(EffectPage.restAngle(sensor: 0, endAngle: 25) == 107)       // shut, on an external display
    }

    @Test func playingClosesFullyAndComesBack() {
        func at(_ t: Double) -> Double { EffectPage.playedAngle(at: t, restAngle: 107, endAngle: 25) }
        #expect(at(0) == 107)
        #expect(at(0.5) == 10)
        #expect(at(1) == 107)
        #expect(at(0.2) < 107 && at(0.2) > 10)
    }

    /// The panel shows these sentences, which the catalog cannot collect from
    /// the code by itself.
    @Test func everyReasonForNoSensorIsTranslated() throws {
        let path = try #require(Bundle.main.path(forResource: "vi", ofType: "lproj"))
        let vietnamese = try #require(Bundle(path: path))
        var reasons = [LidMonitor.noSensorReason]
        for model in ["Macmini9,1", "Mac14,7", "MacBookPro15,1", "MacBookAir10,1", "MacBook10,1"] {
            guard case .unsupported(let reason) = LidHardware.support(for: model) else { Issue.record("\(model) is supported"); continue }
            reasons.append(reason)
        }
        for reason in reasons {
            #expect(vietnamese.localizedString(forKey: reason, value: nil, table: nil) != reason, "\(reason)")
        }
    }

    @Test func thePanelSaysWhatClosingTheLidDoes() {
        func title(_ angle: Double, _ enabled: Bool) -> LocalizedStringKey {
            MenuBarPanelContent.stateText(angle: angle, endAngle: 25, enabled: enabled).title
        }
        #expect(title(107, true) == "Lid is open")
        #expect(title(0, true) == "Lid is closed")
        #expect(title(107, false) == "The effect is off")
    }
}
