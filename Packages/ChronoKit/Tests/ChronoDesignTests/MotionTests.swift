import ChronoDesign
import SwiftUI
import Testing

@Suite("Motion")
struct MotionTests {
    @Test("Spec durations: pulseGlow 2.5 s, pulseDot 1.2 s, standard 0.2 s")
    func durations() {
        #expect(Motion.pulseGlow.duration == 2.5)
        #expect(Motion.pulseDot.duration == 1.2)
        #expect(Motion.standard.duration == 0.2)
    }

    @Test("Pulses loop; the standard transition doesn't")
    func looping() {
        #expect(Motion.pulseGlow.repeatsForever)
        #expect(Motion.pulseDot.repeatsForever)
        #expect(!Motion.standard.repeatsForever)
    }

    @Test(
        "With Reduce Motion, every motion resolves to no animation",
        arguments: [
            Motion.pulseGlow, Motion.pulseDot, Motion.standard,
        ])
    func reduceMotionDisablesAnimation(spec: Motion.Spec) {
        #expect(Motion.animation(spec, reduceMotion: true) == nil)
    }

    @Test("Without Reduce Motion, pulseGlow is a 2.5 s ease-in-out that loops back and forth")
    func pulseGlowAnimation() {
        let expected = Animation.easeInOut(duration: 2.5).repeatForever(autoreverses: true)

        #expect(Motion.animation(Motion.pulseGlow, reduceMotion: false) == expected)
    }

    @Test("Without Reduce Motion, pulseDot is a 1.2 s ease-in-out that loops back and forth")
    func pulseDotAnimation() {
        let expected = Animation.easeInOut(duration: 1.2).repeatForever(autoreverses: true)

        #expect(Motion.animation(Motion.pulseDot, reduceMotion: false) == expected)
    }

    @Test("Without Reduce Motion, standard is a 0.2 s ease-out")
    func standardAnimation() {
        #expect(Motion.animation(Motion.standard, reduceMotion: false) == .easeOut(duration: 0.2))
    }

    @Test("The recording dot pulses from full to 40% opacity and 85% scale")
    func pulseDotRange() {
        #expect(Motion.pulseDotMinimumOpacity == 0.4)
        #expect(Motion.pulseDotMinimumScale == 0.85)
    }
}
