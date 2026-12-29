//
//  TitlePrologueTests.swift
//  oneMoreFloorTests
//
//  The prologue only works if pictures and music agree. These catch a cue that
//  drifts off the beat, and a music file that's a hair too long to loop cleanly.
//

import AVFoundation
import Testing
import UIKit
@testable import oneMoreFloor

struct TitlePrologueTests {

    // MARK: - Timing

    /// At 240 beats a minute, a beat is a quarter of a second.
    @Test func everyCueLandsOnABeat() {
        for cue in Prologue.cues where cue != Prologue.logoFalls {
            #expect((cue * 4).rounded() == cue * 4, "\(cue) s is between beats")
        }
    }

    @Test func oneLineAtATimeAndAllBeforeTheWords() {
        for (line, next) in zip(Prologue.lines, Prologue.lines.dropFirst()) {
            #expect(line.start < line.end)
            #expect(line.end <= next.start, "\"\(line.text)\" is still up when the next line starts")
        }
        #expect(Prologue.lines.last!.end <= Prologue.words.first!.time)
        #expect(Prologue.words.last!.time < Prologue.logoFalls)
    }

    // MARK: - Scenery

    @Test func everythingThatArrivesHasAPicture() {
        for (name, time) in Prologue.arrivals {
            #expect(UIImage(named: "title_\(name)") != nil, "No picture called title_\(name)")
            #expect(time < Prologue.slam)
        }
    }

    // MARK: - How it opens

    @MainActor @Test func everyLaunchStartsInTheDark() {
        let show = TitleShow(skipsPrologue: false)
        #expect(show.clock == 0)
        #expect(show.isPrologue)
        #expect(!show.showsButton)
    }

    @MainActor @Test func skippingItOpensOnTheSlam() {
        let show = TitleShow(skipsPrologue: true)
        #expect(!show.isPrologue)
        #expect(!show.hasSlammed)
        // All the land is already in place, waiting for the logo.
        #expect(Prologue.arrivals.values.allSatisfy { $0 <= show.clock })
    }

    // MARK: - Playing it again

    @Test func itComesBackAfterFifteenQuietSeconds() {
        var count = IdleCount(), seconds = 0.0
        repeat { seconds += IdleCount.step } while !count.isUp(busy: false)
        #expect(seconds == 15)
    }

    /// Closing a pop-up mustn't start the prologue half a second later.
    @Test func aPopUpStartsTheWaitOver() {
        var count = IdleCount()
        // The answer after each half second: 29 quiet ones, a pop-up, then 30 more.
        var answers = (1...29).map { _ in count.isUp(busy: false) }
        answers.append(count.isUp(busy: true))
        answers += (1...30).map { _ in count.isUp(busy: false) }
        #expect(answers.firstIndex(of: true) == answers.count - 1)
    }

    @MainActor @Test func startingOverGoesBackToTheDark() {
        let show = TitleShow(skipsPrologue: true)
        show.rewind()
        #expect(show.isPrologue && show.clock == 0)
        #expect(!show.showsButton, "A touch must skip, not press CONTINUE")
    }

    // MARK: - Music

    /// 32 bars at one second each. One stray sample of silence would be a click.
    @Test func theLoopIsExactlyThirtyTwoSeconds() throws {
        let loop = try #require(MusicPlayer.load("title_loop"))
        #expect(Double(loop.frameLength) == 32 * loop.format.sampleRate)

        // Going from the last sample back to the first is no bigger a step than
        // the music takes everywhere else.
        let wave = try #require(loop.floatChannelData)[0]
        let count = Int(loop.frameLength)
        let biggestStep = (1..<count).map { abs(wave[$0] - wave[$0 - 1]) }.max()!
        #expect(abs(wave[0] - wave[count - 1]) <= biggestStep)
    }

    @Test func thePrologueReachesTheSlam() throws {
        let prologue = try #require(MusicPlayer.load("title_prologue"))
        #expect(Double(prologue.frameLength) / prologue.format.sampleRate >= Prologue.slam)
        // Both files join on one engine connection, so their formats must match.
        let loop = try #require(MusicPlayer.load("title_loop"))
        #expect(loop.format.isEqual(prologue.format))
    }
}
