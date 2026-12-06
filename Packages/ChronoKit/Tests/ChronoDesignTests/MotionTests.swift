import ChronoDesign
import SwiftUI
import Testing

@Suite("Motion")
struct MotionTests {
    @Test("Spec durations: pulseGlow 2.5 s, standard 0.2 s")
    func durations() {
        #expect(Motion.pulseGlow.duration == 2.5)
        #expect(Motion.standard.duration == 0.2)
    }

    @Test("Pulses loop; the standard transition doesn't")
    func looping() {
        #expect(Motion.pulseGlow.repeatsForever)
        #expect(!Motion.standard.repeatsForever)
    }

    @Test(
        "With Reduce Motion, every motion resolves to no animation",
        arguments: [
            Motion.pulseGlow, Motion.standard,
        ])
    func reduceMotionDisablesAnimation(spec: Motion.Spec) {
        #expect(Motion.animation(spec, reduceMotion: true) == nil)
    }

    @Test("Without Reduce Motion, pulseGlow is a 2.5 s ease-in-out that loops back and forth")
    func pulseGlowAnimation() {
        let expected = Animation.easeInOut(duration: 2.5).repeatForever(autoreverses: true)

        #expect(Motion.animation(Motion.pulseGlow, reduceMotion: false) == expected)
    }

    @Test("Without Reduce Motion, standard is a 0.2 s ease-out")
    func standardAnimation() {
        #expect(Motion.animation(Motion.standard, reduceMotion: false) == .easeOut(duration: 0.2))
    }
}
