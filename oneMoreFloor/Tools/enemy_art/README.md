# New enemies

Pixel art for 24 level-specific enemies, drawn to match the original sprite pack. **They are not in the game yet.** They go in after the scrolling backgrounds.

## The roster

Every enemy appears in one level only. New ones are in bold; the last in each row is the boss.

- **Sunset forest** (`entrance`): Slime, Werewolf, Werebear, **Sporecap**, **Elder Treant**
- **Moonlit graveyard** (`crypts`): Skeleton, Skeleton Archer, Armored Skeleton, **Grave Wisp**, **Gravedigger**, Greatsword Skeleton
- **Orc war camp** (`orc`): Orc, Orc Rider, Armored Orc, **Goblin Bomber**, Elite Orc
- **Drowned temple** (`sunken`): **Reef Crab**, **Tidefolk**, **Gloom Jelly**, **Spinepuff**, **Anchor Shark**
- **Black hole** (`abyss`): **Riftling**, **Void Eye**, **Void Acolyte**, **Shard Sentinel**, **Star Eater**
- **Foundry city** (`citadel`): Armored Axeman, **Clockwork Spider**, **Cog Drone**, **Foundry Welder**, **Furnace Golem**
- **Eclipse over lava** (`hellgate`): **Imp**, **Magma Crawler**, **Cinder Hound**, **Ash Knight**, **Pit Lord**

## The sheets

`sheets/` holds five strips per enemy: Idle (6 frames), Attack01, Attack02, Hurt (4) and Death (4). They use the same layout as `Sprites/Enemies`: 100x100 cells side by side, facing right, feet on row 56. Attack lengths vary, so read the frame count from the image width divided by 100.

## Redrawing

The art is typed out as letter grids in the scripts, so change a letter to change a pixel. With Pillow installed, run these in order (`more.py` builds on `levels.py`):

    python3 underwater.py
    python3 levels.py
    python3 more.py

`kit.py` holds the shared drawing tools. `lineups.py <layers folder>` makes the animated preview of each level. It needs that level's background layers as PNGs.

## Before they go in the game

- Werewolf and Werebear move from floors 31-40 to 1-10, and other enemies change levels too, so their stats need retuning.
- `zoneEnemyPools`, `zoneBossEnemies`, `Tools/raid_balance_sim.py` and the codex and bottle tests all name the current enemies.
