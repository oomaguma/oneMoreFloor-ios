// NextEnemyDialog.swift
// What the next enemy says while it watches the fight (WaitingEnemy.swift,
// unfolded iPhone Duo only).
//
// Every enemy has three cocky lines for when the hero gets hit, and three
// nervous ones for when the hero lands a hit. House rules for a new enemy:
// 30 characters at most, so it fits the bubble; never the same line twice; and
// no mention of what the hero wears or carries, because it could be any of them.
// NextEnemyTests checks the first two.

import Foundation

enum NextEnemyDialog {

    struct Lines {
        let hyped: [String]
        let scared: [String]
    }

    /// Keyed by EnemyType id.
    static let lines: [String: Lines] = [

        // MARK: Entrance (sunset forest)
        "slime": Lines(
            hyped:  ["Bloop! Finish it!", "Leave the boots for me.", "I will digest this one."],
            scared: ["I am just a puddle.", "Bloop. Bad bloop.", "Can I ooze home now?"]),
        "werewolf": Lines(
            hyped:  ["I can smell the fear!", "Awoo! Hit it again!", "Save me a leg."],
            scared: ["Nice hero. Good hero. Sit.", "My tail is NOT tucked.", "Is it too late to play dead?"]),
        "werebear": Lines(
            hyped:  ["I skipped lunch for this.", "Bear with me. Almost my turn.", "Hugs are next. Big ones."],
            scared: ["I should be hibernating.", "This is un-bear-able.", "I bruise easily, you know."]),
        "sporecap": Lines(
            hyped:  ["Breathe deep, hero!", "You will make great compost.", "I am a fun guy. Watch."],
            scared: ["I peaked as a mushroom.", "Please do not saute me.", "Back to the dirt I go."]),
        "elderTreant": Lines(
            hyped:  ["I have waited 900 years.", "The roots are hungry.", "You will be a lovely shrub."],
            scared: ["Who brought an axe? WHO?", "I am shaking like a leaf.", "I should make like a tree..."]),

        // MARK: The Crypts (moonlit graveyard)
        "skeleton": Lines(
            hyped:  ["I am rattling with joy!", "We have a spare coffin.", "Dibs on the skull!"],
            scared: ["I have no guts for this.", "My knees are literally loose.", "I already died once!"]),
        "skeletonArcher": Lines(
            hyped:  ["Hold still. Lining it up.", "Easy target. Yawn.", "Bullseye is my middle name."],
            scared: ["My aim is shaking. All of me.", "I am more of a distance guy.", "Can I fight from over there?"]),
        "armoredSkeleton": Lines(
            hyped:  ["Try hitting THIS, hero.", "Polished up just for you.", "You look tired. Good."],
            scared: ["Is this helmet on right?", "Do dents buff out?", "I want thicker armor."]),
        "graveWisp": Lines(
            hyped:  ["Your light is going out...", "Boo! Practicing. Boo!", "Come haunt with us."],
            scared: ["I am a ghost. Why am I scared?", "Going out. Like a candle.", "I can see right through this."]),
        "gravedigger": Lines(
            hyped:  ["Six feet should do it.", "What size are you, hero?", "I dug it extra deep."],
            scared: ["Who is digging mine?", "I only work here!", "Time for my break."]),
        "greatswordSkeleton": Lines(
            hyped:  ["Bring me that spine.", "This crypt has a vacancy.", "Kneel. It saves time."],
            scared: ["I felt that in my marrow.", "This sword is mostly for show.", "Maybe rest in peace was nice."]),

        // MARK: Orc Stronghold (war camp)
        "orc": Lines(
            hyped:  ["SMASH! Then my SMASH!", "Me next! Me next!", "Hero go squish soon."],
            scared: ["Me left stew on fire.", "Orc strong. Orc also leaving.", "Me not even like fighting."]),
        "orcRider": Lines(
            hyped:  ["My mount is hungry too.", "I will run you down!", "Saddle up. Almost time."],
            scared: ["He wants to go home. Not me.", "Whoa, boy. WHOA.", "Which way is reverse?"]),
        "armoredOrc": Lines(
            hyped:  ["Soft hero. Hard orc.", "You hit like a goblin.", "Bonk time is coming."],
            scared: ["Me need second helmet.", "Armor feel thin today.", "Is there a back door?"]),
        "goblinBomber": Lines(
            hyped:  ["Tick tock, tick tock! Hehe!", "I packed the BIG one.", "Boom is coming, hero!"],
            scared: ["Oops. I lit it too early.", "Hands too shaky for bombs!", "Who wants to hold this?"]),
        "eliteOrc": Lines(
            hyped:  ["I sharpen this for YOU.", "The camp feasts tonight.", "Finally, a warm-up."],
            scared: ["I trained all of them. Oh no.", "Chief is just a title.", "Can we settle this with stew?"]),

        // MARK: Sunken City (drowned temple)
        "reefCrab": Lines(
            hyped:  ["Snip snip, hero!", "Save a piece for me!", "The hero is wobbling!"],
            scared: ["That was my best friend...", "Is it too late to be a rock?", "I am mostly shell. Honest."]),
        "tidefolk": Lines(
            hyped:  ["Catch of the day, right there.", "The tide is turning!", "I brought a big fork."],
            scared: ["I feel like a fish on land.", "Swim. Swim. SWIM.", "Fork for sale. Barely used."]),
        "gloomJelly": Lines(
            hyped:  ["Bzzt! My turn, my turn!", "Ooh, hit it again!", "This will be shocking."],
            scared: ["No bones, still shaking.", "I left the tide on. Bye!", "I am going to jelly."]),
        "spinepuff": Lines(
            hyped:  ["Go on, hero. Hug me.", "I get bigger, you know.", "Looking sharp. I mean me."],
            scared: ["I puff up when I am nervous.", "Deflating. I am deflating.", "Pointy outside, soft inside."]),
        "anchorShark": Lines(
            hyped:  ["Send up the snack.", "I smell a tired hero.", "Finally. Dinner."],
            scared: ["That is... a lot of hero.", "Nobody said it was good!", "I might just swim home."]),

        // MARK: The Abyss (black hole)
        "riftling": Lines(
            hyped:  ["I saw you lose. Tomorrow!", "Zip! Behind you! Kidding.", "Tear, tear, tear!"],
            scared: ["Where is my portal? WHERE?", "Wrong universe. Sorry!", "I saw how this ends. Bye."]),
        "voidEye": Lines(
            hyped:  ["I saw that. Beautiful.", "I never blink. Do you?", "Looking forward to this."],
            scared: ["I cannot look. I have to look.", "I have seen enough.", "Please, not the eye."]),
        "voidAcolyte": Lines(
            hyped:  ["The void says you taste good.", "Join us. It is very quiet.", "One more for the dark!"],
            scared: ["The void did not mention this.", "I just wear the robe.", "Void? Are you there? Hello?"]),
        "shardSentinel": Lines(
            hyped:  ["You will break before I do.", "Crystal clear: you lose.", "So fragile, hero."],
            scared: ["Is that a crack? I hear one.", "I am a collectible!", "Handle with care. Please."]),
        "starEater": Lines(
            hyped:  ["You are a crumb.", "I had a sun for breakfast.", "All light ends here."],
            scared: ["I may have a stomachache.", "I am suddenly quite full.", "That hero is very bright."]),

        // MARK: Iron Citadel (foundry city)
        "armoredAxeman": Lines(
            hyped:  ["One swing. That is my bet.", "The axe is thirsty.", "Keep the hero standing!"],
            scared: ["My axe feels heavy today.", "They said it was guard duty.", "Do we get sick days?"]),
        "clockworkSpider": Lines(
            hyped:  ["Click. Click. Click. Soon.", "All eight legs are wound up.", "Your time is running down."],
            scared: ["Unwinding. Unwinding!", "Eight legs, all running.", "Spring loose. Must dash."]),
        "cogDrone": Lines(
            hyped:  ["Target weak. Beep.", "Victory odds: excellent.", "Loading: your defeat."],
            scared: ["Error. Error. Hero found.", "Battery low. Must leave.", "Recalculating... run."]),
        "foundryWelder": Lines(
            hyped:  ["I will patch that hole. NOT.", "Things are heating up!", "Stand by for sparks."],
            scared: ["I fix things. I do not fight.", "Shift ends in five minutes.", "Mask down. Not looking."]),
        "furnaceGolem": Lines(
            hyped:  ["Fuel. You are fuel.", "Stoke the fire. It is time.", "I will melt you down."],
            scared: ["Losing steam. Literally.", "My warranty covers this?", "Cooling down. Very fast."]),

        // MARK: Hell's Gate (eclipse over lava)
        "imp": Lines(
            hyped:  ["Hehehe! Poke it again!", "I bet my horns on this!", "Welcome to Hell! Tip jar!"],
            scared: ["I am very small. Skip me.", "Boss! BOSS! Come up here!", "I quit. I super quit."]),
        "magmaCrawler": Lines(
            hyped:  ["You look undercooked.", "Medium rare, coming up.", "Floor is lava. So am I."],
            scared: ["I have gone cold.", "Hardening up. From fear.", "Crawling away. Slowly."]),
        "cinderHound": Lines(
            hyped:  ["Fetch? Oh, I will FETCH.", "Who is a bad dog? ME!", "Drop the hero. Drop it!"],
            scared: ["Whimper. I mean GRR.", "Bath time? Anything else?", "I will be under the bed."]),
        "ashKnight": Lines(
            hyped:  ["I was a hero too, once.", "Your ashes will match mine.", "Stand. I want a fair fight."],
            scared: ["I remember losing like this.", "Not again. Not again.", "I crumble under pressure."]),
        "pitLord": Lines(
            hyped:  ["So close. How sad for you.", "I saved you the worst room.", "All those floors, for this."],
            scared: ["Nobody gets this far. NOBODY.", "Who left the gate open?", "Shall we discuss a truce?"]),
    ]
}
