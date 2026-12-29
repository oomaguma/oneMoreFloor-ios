// HeroEnding.swift
// What each hero finds on THE LAST FLOOR.
//
// Every hero went down for a reason of their own, and every ending gives away
// one piece of the same secret: whoever reaches the bottom becomes the Keeper.
//
// Two rules for editing these:
//   • Heroes can finish in any order, so no ending may lean on another one.
//   • Keep it to a few short lines. People read this with their heart rate up.

import Foundation

struct HeroEnding: Equatable {
    /// Why they came down, in a line.
    let reason: String
    /// What happens after the Keeper falls, one paragraph per entry.
    let lines: [String]

    static func ending(for heroID: String) -> HeroEnding { all[heroID] ?? fallback }

    static let all: [String: HeroEnding] = [
        "soldier": HeroEnding(
            reason: "You came down on the orders of a captain who never came back.",
            lines: ["The Keeper's coat has your captain's buttons on it.",
                    "You take out your orders and check the date. They were written a week after the captain reached this room.",
                    "Someone down here wanted company."]),
        "knight": HeroEnding(
            reason: "You swore to seal the dungeon.",
            lines: ["The door closes behind you. You try the lock. It works perfectly.",
                    "It just doesn't work from the outside. It never did.",
                    "You were right to swear it. You were only wrong about which side you'd be on."]),
        "knightTemplar": HeroEnding(
            reason: "You came looking for a holy relic.",
            lines: ["The Keeper falls, and the armor stays standing.",
                    "This is the relic. The old books never mentioned that somebody has to be inside it.",
                    "You try on one gauntlet, just to see. It fits."]),
        "swordsman": HeroEnding(
            reason: "You wanted an opponent worth losing to.",
            lines: ["You win. You stand there a while, waiting to feel something about it.",
                    "Then you see the marks on the wall. One for every duel you ever fought, all the way back to the first.",
                    "The dungeon has been watching you for years. It thinks you're ready."]),
        "lancer": HeroEnding(
            reason: "You came down to find your sister.",
            lines: ["Her name is scratched into the floor, next to a count of seventy.",
                    "She made it here. Then the dungeon built one more floor, and it built it out of her.",
                    "You walked through it on the way down. You remember thinking it was the only one that felt warm."]),
        "archer": HeroEnding(
            reason: "You were hunting the thing that took your village.",
            lines: ["You have one arrow left and nothing to aim at.",
                    "The monsters never came up to hunt. They came up to get away.",
                    "Whatever they were running from, it's under your feet. It has gone very quiet, the way things do when they notice you."]),
        "wizard": HeroEnding(
            reason: "You wanted to know how deep it goes.",
            lines: ["You find the book where the Keepers wrote down their names. You count them. You count the floors.",
                    "It's the same number.",
                    "It goes exactly as deep as the number of people who asked. There's a fresh line at the bottom, and a pen."]),
        "priest": HeroEnding(
            reason: "You came to bury the dead properly.",
            lines: ["You say the words over the Keeper. The Keeper thanks you, and goes.",
                    "So you try it on the others. None of them will lie down.",
                    "They aren't dead. They're waiting for someone to take over."]),
    ]

    /// Only seen if a hero is added without an ending. A test checks that
    /// nobody is.
    private static let fallback = HeroEnding(
        reason: "You wanted to see what was at the bottom.",
        lines: ["The Keeper falls. The room is very quiet.", "There's an empty chair."])
}
