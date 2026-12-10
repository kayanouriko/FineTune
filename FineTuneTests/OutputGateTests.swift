// FineTuneTests/OutputGateTests.swift
//
// Pure-value tests for ProcessTapController.advanceOutputGate. Phase encoding:
// 0 = armed (muted), 1 = ramping (half-cosine fade-in), 2 = open.
//
// After #388 the gate is no longer re-armed by input silence. Re-arming is
// driven by the audio callback on a real resume (IOProc gap) or the unmute
// edge, so the pure helper only advances armed → ramping → open.

import Testing
import Foundation
@testable import FineTune

// MARK: - Constants used across the suites

private let silenceThreshold: Float = 0.0001
private let belowThreshold: Float = 0.00005  // ½ of threshold → silent
private let aboveThreshold: Float = 0.01     // 100× threshold → non-silent
private let defaultRampSamples: Float = 1920  // 40 ms @ 48 kHz
private let cosineTolerance: Float = 1e-5

// MARK: - Armed phase

@Suite("OutputGate — armed phase (0)")
struct OutputGateArmedTests {

    @Test("Armed + silent input stays armed, returns 0")
    func armedAndSilentStaysArmed() {
        var phase: UInt8 = 0
        var progress: Float = 0

        let mult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: belowThreshold,
            frameCount: 512,
            rampSamples: defaultRampSamples
        )

        #expect(mult == 0)
        #expect(phase == 0)
        #expect(progress == 0)
    }

    @Test("Armed + non-silent input enters ramping; entry buffer outputs 0")
    func armedAndNonSilentEntersRamping() {
        var phase: UInt8 = 0
        var progress: Float = 0.5      // garbage prior value

        let mult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: 512,
            rampSamples: defaultRampSamples
        )

        #expect(mult == 0)
        #expect(phase == 1, "armed→ramping transition")
        #expect(progress == 0, "progress reset on entry to ramping")
    }

    @Test("Boundary: peak exactly == threshold is treated as silent")
    func peakEqualToThresholdIsSilent() {
        var phase: UInt8 = 0
        var progress: Float = 0

        let mult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: silenceThreshold,
            frameCount: 512,
            rampSamples: defaultRampSamples
        )

        #expect(mult == 0)
        #expect(phase == 0, "peak == threshold must NOT trigger ramping")
    }
}

// MARK: - Ramping phase

@Suite("OutputGate — ramping phase (1)")
struct OutputGateRampingTests {

    @Test("Progress advances by frameCount/rampSamples per call, clamped to 1.0",
          arguments: [256, 512, 1024])
    func progressAdvancesLinearlyPerCall(frameCount: Int) {
        var phase: UInt8 = 1
        var progress: Float = 0

        let delta = Float(frameCount) / defaultRampSamples
        _ = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: frameCount,
            rampSamples: defaultRampSamples
        )
        #expect(abs(progress - min(1.0, delta)) < 1e-6)
        #expect(phase == (delta >= 1.0 ? 2 : 1))

        _ = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: frameCount,
            rampSamples: defaultRampSamples
        )
        let expectedProgress = min(Float(1.0), 2 * delta)
        #expect(abs(progress - expectedProgress) < 1e-6)
        let expectedPhase: UInt8 = (2 * delta >= 1.0) ? 2 : 1
        #expect(phase == expectedPhase)
    }

    @Test("Ramping → open at progress >= 1.0; last ramping output ∈ [0,1), open output == 1.0")
    func rampingReachesOpenAtProgressOne() {
        var phase: UInt8 = 1
        var progress: Float = 0
        let frameCount = 256
        let stepsToOpen = Int((defaultRampSamples / Float(frameCount)).rounded(.up))

        var lastRampingOutput: Float = -1
        var openOutput: Float = -1
        var promotionStep: Int = -1

        for step in 1...(stepsToOpen + 1) {
            let mult = ProcessTapController.advanceOutputGate(
                phase: &phase,
                progress: &progress,
                maxPeak: aboveThreshold,
                frameCount: frameCount,
                rampSamples: defaultRampSamples
            )
            if phase == 2 && promotionStep < 0 {
                promotionStep = step
                openOutput = mult
            } else if phase == 1 {
                lastRampingOutput = mult
            }
        }

        #expect(promotionStep > 0, "ramping must transition to open within stepsToOpen+1 calls")
        #expect(lastRampingOutput >= 0 && lastRampingOutput < 1.0)
        #expect(openOutput == 1.0, "promotion-call output should be exactly 1.0")
        #expect(phase == 2)
    }

    @Test("Half-cosine ramp output values at progress 0/0.25/0.5/0.75/1.0",
          arguments: [
            (Float(0.0),  Float(0.0)),
            (Float(0.25), Float(0.5) * (1 - cos(Float.pi * 0.25))),
            (Float(0.5),  Float(0.5)),
            (Float(0.75), Float(0.5) * (1 - cos(Float.pi * 0.75))),
            (Float(1.0),  Float(1.0)),
          ])
    func halfCosineRampValues(target: Float, expected: Float) {
        var phase: UInt8 = 1
        var progress: Float = target

        let mult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: 0,
            rampSamples: defaultRampSamples
        )

        #expect(abs(mult - expected) < cosineTolerance)
        #expect(phase == (target >= 1.0 ? 2 : 1))
    }
}

// MARK: - Open phase

@Suite("OutputGate — open phase (2)")
struct OutputGateOpenTests {

    @Test("Open + non-silent input stays open and returns 1.0")
    func openAndNonSilentStaysOpen() {
        var phase: UInt8 = 2
        var progress: Float = 1.0

        let mult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: 512,
            rampSamples: defaultRampSamples
        )

        #expect(mult == 1.0)
        #expect(phase == 2)
    }

    @Test("Open + silence stays open (no silence-based re-arm after #388)")
    func openAndSilentStaysOpen() {
        var phase: UInt8 = 2
        var progress: Float = 1.0

        for _ in 0..<20 {
            let mult = ProcessTapController.advanceOutputGate(
                phase: &phase,
                progress: &progress,
                maxPeak: belowThreshold,
                frameCount: 1024,
                rampSamples: defaultRampSamples
            )
            #expect(mult == 1.0)
            #expect(phase == 2)
        }
    }
}

// MARK: - Full cycle

@Suite("OutputGate — full cycle")
struct OutputGateCycleTests {

    @Test("open stays open through silence; armed → ramping → open on sound")
    func fullCycleWithoutSilenceReArm() {
        var phase: UInt8 = 2
        var progress: Float = 1.0
        let frameCount = 1024

        // Silence must not re-arm the gate.
        for _ in 0..<20 {
            _ = ProcessTapController.advanceOutputGate(
                phase: &phase,
                progress: &progress,
                maxPeak: belowThreshold,
                frameCount: frameCount,
                rampSamples: defaultRampSamples
            )
        }
        #expect(phase == 2, "open gate must not re-arm on silence")

        // A callback-level re-arm (unmute / resume) puts it back to armed.
        phase = 0
        progress = 0

        let entryMult = ProcessTapController.advanceOutputGate(
            phase: &phase,
            progress: &progress,
            maxPeak: aboveThreshold,
            frameCount: frameCount,
            rampSamples: defaultRampSamples
        )
        #expect(entryMult == 0)
        #expect(phase == 1)
        #expect(progress == 0)

        var promoted = false
        for _ in 0..<5 {
            let mult = ProcessTapController.advanceOutputGate(
                phase: &phase,
                progress: &progress,
                maxPeak: aboveThreshold,
                frameCount: frameCount,
                rampSamples: defaultRampSamples
            )
            if phase == 2 {
                #expect(mult == 1.0)
                promoted = true
                break
            } else {
                #expect(mult >= 0 && mult < 1.0)
            }
        }
        #expect(promoted, "must have reached open phase")
    }
}
