// RunMusic.swift
// Decides WHICH music plays during a run. MusicPlayer does the playing.
//
// Every level has two versions of one song: "floor", with drums, and "camp",
// without. They're the same length and share every beat, so MusicPlayer can fade
// between them mid-bar and it sounds like the drummer took a break. Bosses and
// hordes have their own tunes.
//
// All of it is original, composed by Tools/run_music.

import Foundation

nonisolated enum RunMusic {

    /// What to play and how loud (1 is normal).
    struct Cue: Equatable {
        let track: String
        var volume: Float = 1
    }

    /// Room for a fanfare, or for a boss to fall.
    static let dip: Float = 0.3

    static let boss = "music_boss"
    static let horde = "music_horde"
    static func floor(_ zoneID: String) -> String { "music_floor_\(zoneID)" }
    static func camp(_ zoneID: String) -> String { "music_camp_\(zoneID)" }

    /// The one place that picks a tune. Nil means silence.
    ///
    /// - isStampede: the hero is fighting a horde.
    /// - isResting: nobody is swinging a sword: a camp, an open menu, the "while
    ///   you were away" card, or a fallen hero.
    /// - isBigMoment: something else should be heard: a boss falling in slow motion, or
    ///   the victory card after it. The hero endings belong here too.
    static func cue(zoneID: String, isBossFloor: Bool, isStampede: Bool, isResting: Bool,
                    isBigMoment: Bool, isAdPlaying: Bool) -> Cue? {
        guard !isAdPlaying else { return nil }
        let track = isStampede ? horde
            : isResting ? camp(zoneID)
            : isBossFloor ? boss
            : floor(zoneID)
        return Cue(track: track, volume: isBigMoment ? dip : 1)
    }

    /// Two versions of one song, so a change between them keeps its place.
    static func areSameSong(_ a: String, _ b: String) -> Bool {
        func song(_ track: String) -> String {
            track.replacingOccurrences(of: "music_floor_", with: "").replacingOccurrences(of: "music_camp_", with: "")
        }
        return song(a) == song(b)
    }
}
