//
//  RunMusicTests.swift
//  oneMoreFloorTests
//
//  The right tune at the right moment, and tune files that can do what
//  MusicPlayer asks of them. A misnamed file wouldn't crash: the level would
//  just be silent, which is easy to miss by hand.
//

import AVFoundation
import Testing
@testable import oneMoreFloor

struct RunMusicTests {

    /// A plain fight on a crypts floor, with one thing changed at a time.
    private func cue(boss: Bool = false, stampede: Bool = false, resting: Bool = false,
                     bigMoment: Bool = false, ad: Bool = false) -> RunMusic.Cue? {
        RunMusic.cue(zoneID: "crypts", isBossFloor: boss, isStampede: stampede, isResting: resting,
                     isBigMoment: bigMoment, isAdPlaying: ad)
    }

    // MARK: - Picking a tune

    @Test func aFightPlaysTheLevelsOwnTune() {
        #expect(cue()?.track == "music_floor_crypts")
        #expect(cue(boss: true)?.track == RunMusic.boss)
        #expect(cue(stampede: true)?.track == RunMusic.horde)
    }

    @Test func restingTakesTheDrumsAway() {
        #expect(cue(resting: true)?.track == "music_camp_crypts")
        // Opening a menu mid-boss calms the music too.
        #expect(cue(boss: true, resting: true)?.track == "music_camp_crypts")
    }

    @Test func aStampedeBeatsEverythingButAnAd() {
        #expect(cue(boss: true, stampede: true, resting: true)?.track == RunMusic.horde)
        #expect(cue(stampede: true, ad: true) == nil)
    }

    @Test func bigMomentsTurnTheMusicDownWithoutChangingIt() throws {
        let normal = try #require(cue(resting: true)), dipped = try #require(cue(resting: true, bigMoment: true))
        #expect(dipped.track == normal.track)
        #expect(dipped.volume < normal.volume)
    }

    // MARK: - Keeping the beat

    @Test func onlyVersionsOfOneSongKeepTheirPlace() {
        #expect(RunMusic.areSameSong(RunMusic.floor("orc"), RunMusic.camp("orc")))
        #expect(!RunMusic.areSameSong(RunMusic.floor("orc"), RunMusic.camp("crypts")))
        #expect(!RunMusic.areSameSong(RunMusic.floor("orc"), RunMusic.boss))
    }

    // MARK: - The files

    @Test func everyLevelHasBothVersionsAtTheSameLength() throws {
        for zone in DungeonGame.zones {
            let floor = try #require(Voice(track: RunMusic.floor(zone.id)), "No floor tune for \(zone.id)")
            let camp = try #require(Voice(track: RunMusic.camp(zone.id)), "No camp tune for \(zone.id)")
            // One sample off, and the two drift apart a little more every lap.
            #expect(floor.file.length == camp.file.length, "\(zone.id): floor and camp differ in length")
        }
    }

    @Test func bossAndHordeHaveTunes() {
        #expect(Voice(track: RunMusic.boss) != nil)
        #expect(Voice(track: RunMusic.horde) != nil)
    }

    /// 64 bars of four beats is 256 beats, so the tempo tells us exactly how long a lap
    /// is: 64 seconds at 240 beats a minute, 76.8 at the horde's calmer 200. Padding
    /// added by the audio encoder would show up here, and be heard as a hiccup on
    /// every lap. Change a tempo in Tools/run_music and it has to change here too.
    @Test func loopsHaveNoPadding() throws {
        let tempos: [(track: String, beatsPerMinute: Double)] = [
            (RunMusic.boss, 240), (RunMusic.horde, 200), (RunMusic.floor("hellgate"), 240),
        ]
        for (track, beatsPerMinute) in tempos {
            let voice = try #require(Voice(track: track))
            // Rounded to a whole sample, because 76.8 can't be stored exactly.
            let lap = (256 * 60 / beatsPerMinute * voice.file.processingFormat.sampleRate).rounded()
            #expect(Double(voice.file.length) == lap, "\(track)")
        }
    }
}
