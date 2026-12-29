# Hero art

Pixel art for the eight heroes, in five tiers of armor and five of weapon.

## What makes each one different

- **Soldier**: a notched greatsword as long as they are. Slams crack the ground.
- **Knight**: a kite shield nearly as tall as the Knight. Charges behind it.
- **Knight Templar**: a warhammer with a head as big as their helm. Calls down light.
- **Swordsman**: two thin blades and long red hair. Attacks in flurries.
- **Lancer**: a draped warhorse and a huge lance. Gallops and tramples.
- **Archer**: a bow taller than the archer.
- **Wizard**: a crooked hat, glowing eyes, ragged fire and forked lightning.
- **Priest**: a tall mitre, a crook and a floating book. Light falls on enemies and rises around the Priest.

Damage, cooldowns and abilities are not part of this. They live in `CharacterClass.swift`.

## Gear tiers

Each tier recolors the trim and the magic, and adds parts:

- **Common**: tarnished brass, plain fire. Also what an empty slot looks like.
- **Uncommon**: verdigris green, a gem or a spiked shoulder
- **Rare**: cold blue steel, blades and slashes glow
- **Epic**: amethyst, crowns, horns, crystal shards, a few embers
- **Legendary**: old gold, wings and more embers

Armor and weapon each show their own tier. Rings don't show.

## The sheets

`build.py` writes over the sheets in `oneMoreFloor/Sprites/Characters/`. Frames run across, 100x100 pixels each, facing right, feet on row 56. Ten rows run down:

- Rows 0 to 4: the hero in each tier of armor, without the weapon
- Rows 5 to 9: the weapon in each tier, spells and swings included

The game puts one weapon row over one armor row (`HeroLook.swift`).

## Rules to keep

- The blow lands on the fourth frame, because the game shows the damage 0.3 seconds in.
- Frame counts must match `CharacterClass.swift`. `HeroLookTests` fails if they don't.
- Leave the shadow off. The camp paints its own.

## Redrawing

The art is typed out as letter grids, so change a letter to change a pixel. With Pillow installed:

    python3 build.py                      every sheet, a few seconds
    python3 build.py Knight-Idle          just this one

- `hero_kit.py`: colors per tier, the poser, the effects and the shared parts
- `knight.py`, `wizard.py`, `party.py`: each hero's parts, idle and first attack
- `moves.py`: the other attacks, hurt, death, block and heal, and the list of sheets

The title screen's Knight is built from `knight.py` too. After changing him, run `Tools/backdrops/build.py` as well.

The first sheets came from Zerie's Tiny RPG Character Asset Pack. These replace them, but keep its cell size, outline color and hurt flash.
