# DnDRTS

A mobile RTS in the style of Red Alert 2 where you train individual people in fantasy classes instead of building finished units. Made with Godot 4.8.

Run it: open the folder in Godot and press F5, or run `godot --path .`

## How to play

1. Choose **The Crown**, **The Ember Court**, **The Goblins of Galra** or **The Runeforged** (see below) and tap Start. Above the list you choose how many rivals play against you and how well everyone plays. **Free play** is the older way: commoners, all twelve classes and your own units, but no beasts.
2. The sidebar has four tabs. **Operational**: housing, gold and everything that opens something else. **Tactical**: walls, towers, abilities and superpowers. **Intelligent**: people. **Monstrous**: beasts, and the ones that fetch gold.
3. Build housing, then a way to get gold and a barracks, in the order you like. A dim button says what it still needs; tap it to read all of it.
4. People train on their own when you recruit them. Upgrade schools to raise the level cap: 3, 6, 10, 15, then 20. Select trained people and tap a school to teach them more.
5. With rivals, the last player standing wins, and everyone plays for themselves. The warchief keeps to himself in the middle: beat him for his hoard, or leave him alone, but not for too long. With no rivals, he is the one you have to destroy, along with his goblin outpost in the snow.

Gold is the only resource. Buildings need workers, and housing makes room for them: run short and everything you build or train takes twice as long. Your army needs no housing.

Without rivals you play on The Three Lands, 128 by 128 cells of forest, dead lands and snow. With rivals it is The Ring, 160 by 160, with a home for three around the warchief, each with the same gold as near. Lakes, gold, lights and camps stay put; trees and rocks change every game. A map is one row in `scripts/maps.gd`.

## The Crown

Knights, priests and griffins. All fixed factions share this tree, each with one branch bent:

```
Housing
|- Barracks (Man-at-Arms, Longbowman)
|  `- Menagerie (War Hound, Armored Bear)
|     `- Griffin Roost (Griffin, and the map in the corner)
|- Sunlit Vault (gold)
|  |- Forge (better weapons and armor for everyone)
|  |- Dawn Beacon (light)
|  `- Chapel (Priest)
`- Stone Wall, Ballista Tower      <- the Crown's bend: others need a barracks for these

Griffin Roost + Chapel -> Citadel
   (Templar, High Marshal, Leira, War Mammoth, Manor, Sunfire Tower, Dawn Altar, levels above 10)
```

- Lose a building and whatever it opened is locked again until it stands. What you already have stays.
- A **Gilded Aurochs** carries gold from the fallen hoards to the vault: far tougher than a wagon, but slower. Its shrine glows when it is full.
- Beasts arrive at full strength and never gain levels. They have orders of their own, so people and beasts are made at the same time.
- Walls: place one end, then the other in line with it, up to six cells further, and the gap fills up. Placing goes on until you tap Cancel. Leave a way out.
- The High Marshal is a hero: one at a time, level 10 on arrival, and everyone near him fights better.
- **Leira Battleforged** is the Crown's second hero, also one at a time. Her great sword cuts through everyone close to her foe, and she heals the worst hurt beside her.
- The map goes dark while you are short of housing.

## The Ember Court

Demon spawn, cultists and wyverns: early magic that hits hard, and falls quickly.

```
Bound Quarters
|- Brand Yard (Brandguard, Cultist, Bone Wall, Fire Spitter)
|  `- Hound Pit (Hellhound, Imp Swarm)
|     `- Wyvern Spire (Wyvern, and the map in the corner)
|- Soul Furnace (gold)
|  |- Hellfire Brazier (light)
|  `- Brand Forge
`- Pact Circle (Demon Spawn Warlock, Gloom Tower)      <- the Court's bend: others need their gold first

Wyvern Spire + Pact Circle -> Infernal Sanctum
   (Soulblade, Ember Prophet, Raven, Horned Colossus, Obsidian House, Pyre Tower, Burning Idol,
    levels above 10)
```

- A **Hoard Fiend** eats gold and spits it out in the furnace. It is quicker than an Aurochs, claws back at whoever strikes it, and bursts into flame when it dies.
- A **Goblin Witch** fetches gold for the Soul Furnace too. She floats on a spell, with the gold beside her. She digs more slowly and carries a little less, but is tougher and throws dark bolts at foes who come near, without stopping her work.
- An Imp Swarm is three imps for one order. They fly and throw fire.
- The Ember Prophet is the hero: fire on whole groups, and everyone nearby hits harder.
- **Raven, the Nightmother** is the Court's second hero, also one at a time. Darkness walks with her, 4.5 cells around: foes see her and whoever is near her only from close by. She holds groups fast with Grasping Dark and learns Grave Tide at level 15.

## The Goblins of Galra

Skirmishers, kobolds and bombs: early, fast, and always more of them. Each one falls quickly.

```
Warrens
|- War Camp (Skirmishers, Kobold Berserkers, Bomb Tower)
|- Kennels (Goblin Hounds)      <- the goblins' bend: others need a barracks for their beasts
|  `- Bat Roost (Giant Bats, and the map in the corner)
|- Loot Pile (gold)
|  `- Bomb Workshop (Bombardiers, better weapons and armor)
|- Firefly Lantern (light)
`- Spiked Palisade

Bat Roost + Bomb Workshop -> Galra's Throne
   (Terazora, Great Warren, Great Tunnel, levels above 10)
```

- Everyone but the hero comes in a group for one price: three skirmishers, two berserkers, two bombardiers, two hounds, two bats. They also learn faster and for less gold. The match begins with eight of them instead of five.
- **Fury**: every goblin that falls makes the others within six cells 20% faster, up to twice their speed after five deaths. It lasts 8 seconds from the last death, and they glow red. Kobolds and Terazora share it; beasts and witches do not.
- **Skirmishers** do far more damage to a foe one of their own is already fighting. **Berserkers** hit much harder below half health.
- **Bombardiers** and **Bomb Towers** hurt everyone near the target. The bombs of a Bombardier are the best thing against buildings.
- Skirmishers and berserkers cannot reach flyers. Against Wyverns and Imps, bring Bombardiers, bats and Bomb Towers early.
- **Goblin Witches** bring the gold, as they do for the Ember Court.
- **Terazora, Assassin of Galra** is the hero, one at a time: very fast, with four kicks in turn, and teleports to a target from up to six cells away (the reach of most casters), over walls and water too, every 3 seconds.
- The Goblin Hound and the Giant Bat are stand-ins until they get models of their own.

## The Runeforged

Rifles, rockets and machines of brass and runes. They reach farther than anyone, rule the air, and are in trouble when somebody gets close.

```
Boiler House
|- Skydock (Sky Eyes, and the map in the corner)   <- the Runeforged's bend: it opens with the first housing
|- Drill Hall (Riflemen, Boltcaster, Riveted Wall)
|  `- Machine Works (Clockwork Rhinos, Mechanists; with a Skydock also Siege Cannons)
`- Rune Foundry (gold)
   |- Rune Hall (Runewrights, Rune Scribes)
   |- Lens Works (better weapons and armor)
   `- Searchlight

Skydock + Machine Works + Rune Hall -> Grand Works
   (Longeyes, the Grand Artificer, Rune Spiders, Sky Marauders, Gear House, Thunder Cannon, Sky Mast, levels above 10)
```

Clockwork Falcons need only the Skydock.

- **Machines have three Marks**: brass, then steel, then dark metal with glowing runes. They earn them by the damage they do, not with gold. A Mark brings 25% more health and 20% more damage, and Mark III repairs itself.
- **Skylance rockets**: a **Siege Cannon** fires one 14 cells far, a **Rune Spider** three in a row 11 cells far. A rocket flies slowly to the spot where its target stood, so whoever walks on is safe, and it hurts everyone near that spot. Anyone who can hit flyers can shoot it down; about three good archers are enough for one. Then it bursts in the air and does nothing.
- Cannons, spiders and the realm's towers **cannot hit what is too close**. The big guns also see only 8 cells far themselves: bring a Sky Eye, or build a Searchlight.
- Everyone sees a rocket in the air, and whoever fires one, even in the fog.
- A **Clockwork Rhino** is a bodyguard and a battering ram: it shoves foes back and does three times the damage to buildings, but little to troops.
- A **Rune Spider** walks over rocks and trees. A **Mechanist** hits the ground and the air. A **Clockwork Falcon** does three times the damage to flyers. A **Sky Marauder** is slow, tough, and its shells hurt everyone near the target.
- **Runewrights** mend machines twice as well as people. The **Grand Artificer** is the hero, one at a time: everyone nearby takes less damage, and nobody mends machines faster.
- A **Brass Scarab** brings the gold.

Everything about a realm is one row in `scripts/realms.gd`; the numbers of its buildings and beasts are in `scripts/data.gd`.

## The sea

**Map: Sea** on the faction screen plays on The Sunken Sea, 144 by 144 cells: a sea in the middle, an arm of it reaching toward every hall, and the warchief in the fourth corner. Each faction can build a yard on the shore there, and each yard launches one thing that swims. On the other maps neither is offered.

| Faction | Yard (needs) | What swims | What it is |
| --- | --- | --- | --- |
| Crown | Royal Shipyard (Barracks) | **Sea Serpent**, 900 | Guards the coast, range 5 |
| Ember Court | Ashen Docks (Brand Yard) | **Magma Eel**, 850 | Spits fire, range 5.5, falls quicker |
| Goblins | Raft Yard (War Camp) | **Snapping Turtle**, 800 | Slow, very hard to kill, range 3 |
| Runeforged | Dry Dock (Drill Hall) | **Deep Sea Sub**, 1500 | Hides, range 11, a machine with three Marks |

- **The sub is under the water until it fires.** Then everyone sees it for 3 seconds. Its own side always sees it, faint. It has torpedoes for whatever swims and shells for targets ashore, and cannot hit what flies.
- **Only sea creatures and subs can find a hidden sub**, within 9 cells. Sonar, lights and towers cannot. They do extra damage to whatever swims.
- Swimmers never leave the water. Archers, casters, towers and flyers can reach them; swords cannot, unless they hug the shore.
- Computer players build a yard and send a few to sea. The number they keep grows with their skill.

## Abilities and superpowers

Each has a button at the left edge once you own it, and a tile in the Tactical tab. Tap it, then tap the map, or drag to aim and lift your finger. Cancel, or a second finger, puts it back.

| | Realm | Needs | What it does | Again after |
| --- | --- | --- | --- | --- |
| **Rally** | Crown | Griffin Roost | Your troops there take 40% less damage for 10 seconds | 1:30 |
| **Wings of Ash** | Ember Court | Wyvern Spire | Your people there fly for 20 seconds, over walls and water | 2:00 |
| **Frenzy** | Goblins | Bat Roost | Your troops there move and attack 40% faster for 10 seconds | 1:30 |
| **Repulse** | Runeforged | Rune Hall | Throws all foes there away from the spot and slows them for 3 seconds | 1:30 |
| **Dawn's Mercy** | Crown | Dawn Altar | Superpower: heals everyone there, and none of them can die for 10 seconds | 5:00 |
| **Avatar of the Burning God** | Ember Court | Burning Idol | Superpower: lands where you can see, burns everyone there and fights for you for 45 seconds | 5:00 |
| **Galra's Horde** | Goblins | Great Tunnel | Superpower: tunnels open where you can see, and 12 skirmishers of level 8 fight for you for 60 seconds | 5:00 |
| **Sky Armada** | Runeforged | Sky Mast | Superpower: two Sky Marauders and four Falcons of Mark II arrive where you can see, for 45 seconds | 5:00 |

Abilities are ready as soon as their building stands. Superpowers have to charge first, and are lost with their building. The warchief uses his too, and you are told when he raises the building for one.

Swords and claws cannot reach what flies high, such as a Wyvern or an Imp. Bring archers, casters, towers or flyers of your own. A Griffin can be hit while it strikes, and a dragon lands to fight.

## The dark

The map starts black. Whatever your people and buildings come near is uncovered for good, and from then on you see everything that moves there.

### Night

A day takes 12 minutes and begins at 8:00; the clock is next to your gold. From 22:00 to 4:00, for three minutes, it is night: you still know the land, but you only see who is there near your people, your buildings or a light. Buildings you have seen are remembered. The warchief sees no better.

| At night | Sees, in cells |
| --- | --- |
| Most people and beasts | 5, instead of 9 by day |
| Priest, Leira | 7.5, by the light they carry |
| Griffin, Hellhound, Raven | 15 |
| Giant Bats | 5, but every three seconds their call marks every foe within 15, even in a gloom tower's darkness, day and night |

Archers shoot farther than they see at night, so send someone ahead. **Firefly groves**, **lava pits**, **ice crystals** and old **torches** light the ground around them. Once you have found one, you always see who passes there. A Gloom Tower smothers them. Buildings light the ground around them too.

### Light towers

Each faction has a light of its own. It shines day and night.

| | Cost | Shines, in cells | And |
| --- | --- | --- | --- |
| Dawn Beacon (the Crown, needs a Sunlit Vault) | 700 | 15 | Shows everything within 9 even inside a gloom tower's darkness |
| Hellfire Brazier (the Ember Court, needs a Soul Furnace) | 700 | 10 | Foes within 6 catch fire, unless you are short of housing |
| Firefly Lantern (the goblins, needs Warrens) | 150 | 8 | Can stand anywhere near your troops, but breaks easily |
| Searchlight (the Runeforged, needs a Rune Foundry) | 650 | 18 | Reaches farther than any other light |

### Gloom Towers

A **Gloom Tower** (1000 gold, needs an Arcane Circle) spreads darkness nine cells around it. Foes in there see only what is right beside them, so your casters can shoot from the dark. Longbows cannot do so unseen, see below. You see through your own darkness. It goes out while you are short of housing.

The warchief has one too. Its darkness covers even ground you had found, until you tear the tower down. The rules are in `scripts/sight.gd`, the picture in `scripts/fog.gd`.

### Shooting from afar

Whoever attacks from 7 cells away or more, such as Longbowmen, Riflemen, Siege Cannons, Ballista Towers and Sunfire Towers, can be seen by everyone for 3 seconds after each shot, even at night or in the darkness of a Gloom Tower.

## Rivals

One or two of them. A rival is a player like you: a hall, five or more people, 4000 gold, the same prices, and only what their own side has seen. Everybody plays a different faction, and each has a colour of its own.

They scout, attack and hunt gatherers from early on, and they choose whom to go for: whoever looks weakest and is close by, which is not always you. The warchief is tempting because of his hoard, but they only go for him with an army they trust to win. A side that has nothing left but walls and lanterns is out, and its people leave the map.

Whoever takes the warchief's Stronghold gets his hoard: 5000 gold, and whatever he had saved.

`godot --headless --path . -s tests/match.gd -- normal 2 1` plays a whole match with the computer in your place.

## The warchief

He plays by your rules, with a faction you did not choose. He starts with the same gold, pays the same prices, needs housing and climbs the same tree, so his buildings tell your scouts what is coming. Take one down and what it opened is closed to him until he has built it again.

He keeps to himself. He builds, gathers and trains for as long as the match lasts, and fights whoever comes near his base. There are no raids.

**Do not ignore him forever.** Once his army is overwhelming, thirty to fifty trained people with their beasts, or up to ninety goblins, he goes to war with nearly all of it. Some minutes before that his scouts swarm out to find bases, and you are told. He marches on the nearest base he has found, whoever it belongs to, and goes on to the next. A Gloom Tower can hide you from his scouts, and he waits longer when he has just seen an army that matches his. Beat him, and he starts over and wants an even larger army the next time.

So it is your choice: strike early while he is weak, wear him down, or leave him and be ready. Take his gatherers, his source of gold and his schools away and his army stops growing.

Before a match you choose how well he plays. No level gives him gold, sight or prices that you do not have.

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| His army grows | Slowly | Steadily | Fast |
| Gatherers | Few | Two for each mine | The same, much sooner |
| Better schools | Late | Sooner | Soonest |
| Trains | Whatever comes to mind | Partly what beats the fighters he has met | What beats the fighters he has met |

How he decides is in `scripts/rival.gd`. `godot --headless --path . -s tests/war.gd -- hard ember` shows when he goes to war if nobody touches him, `tests/siege.gd -- hard ember 10` how his base holds against an army after ten minutes, and `tests/rival.gd -- ember hard 1` how he grows.

## Techniques

Barbarians, Fighters, Monks and Rogues learn a new technique each time their school can teach a higher level. They use the newest one by themselves whenever it is ready, with normal attacks in between.

| Level | Barbarian | Fighter | Monk | Rogue |
| --- | --- | --- | --- | --- |
| 3 | Wild Swing | Leg Sweep | Rapid Fists | Crippling Strike |
| 6 | Hew | Wide Arc | Whirling Kick | Venomed Edge |
| 10 | Ground Slam | Battle Rush | Flying Kick | Spray of Knives |
| 15 | Leaping Slam | Steel Tempest | Hundred Fists | Shadow Strike |
| 20 | World Breaker | Champion's Onslaught | Heartstopper | Killing Stroke |

They are rows of `MARTIAL` in `scripts/skills.gd`. An imported unit of these classes learns them too. If the creator ever exports one of their ids as an attack, that one is used instead.

## Monsters

They guard the warchief's huts and never leave them. The longer the match, the more and the tougher. Waves of them, one every 100 seconds, are in the code for a mode of its own (`_tick_raids` in `scripts/sim.gd`), but no match has them now. This is when each kind would join:

| Wave | Joins | Watch out for |
| --- | --- | --- |
| 1, 2 | Goblin, orc | |
| 3 | Skeleton | Shoots from range |
| 4 | Ogre | |
| 5 | Shaman | Chain lightning; heals other monsters |
| 6 | Troll | Heals all the time unless hurt by fire or acid |
| 9 | Frost giant | Stomps groups back |
| 11 | Lich | Death magic; raises the fallen as skeletons |
| 13 | Dragon | Flies over anything and breathes fire |

Nothing holds liches and dragons for more than a moment, and they cannot be charmed. The warchief's hall is guarded by all of them, with an ancient dragon, and by the people he has trained: bring about 25 at level 15 or more.

## Making your own units

The unit builder from the [Character Creator](https://github.com/cosmerearchives-creator/Character-Creator) is built in, cut down to what this game needs. Tap Your units on the faction screen or, in free play, on the Intelligent tab. New starts a unit, Random makes a finished one. There are five steps: class and specialty, race, background and focus, gear, spells (casters only, filled in with suggestions that you can change by hand), looks and name. The numbers on the left are what the unit has at level 20, which every unit can be trained to. Leaving without saving keeps a new unit among your units; one that is already in the game takes the changes.

Units exported from the separate app with Save RTS ZIP still work: tap Import ZIP. They show up in the built-in library too.

Each tap on a portrait buys one: they walk to the right school and train as that build. Hold a portrait to cancel one, or hold twice with none queued to take the build off the page (it stays in the library).

Besides the fixed factions you can still put together your own: a name, a banner color and up to eight saved units, the only ones you can recruit besides commoners and wagons. In free play, all twelve classes and every saved unit are available.

Units made in the unit builder also get one of three specialties for their class, a focus (Balanced, Tough, Deadly or Swift), and one bonus each from their race and background. All of them are listed in `scripts/perks.gd`.

## Turning a 3D model into a unit

`tools/hero.py` takes a rigged GLB with a walk and an attack animation and poses the 11 pictures a unit needs from them. Put the file in `build/models` (it stays out of the repository), add a row to `HEROES` (or `WORKERS` for one who fetches gold), then render its sheet with `tools/render_all.sh` and pack it with `tools/pack.py`.

## Damage, resistance and gear

Every attack hits and always does the same damage. Three numbers of the target change what happens:

- **Physical resistance** takes a share off weapons and techniques, **magical resistance** off spells. Neither goes above 75%.
- **Tenacity** shortens everything that holds, slows, scares or weakens. Being stunned, put to sleep, scared or charmed again within a few seconds lasts half as long each time.

Buildings have no resistance, but the kind of damage matters: crushing and force do half again as much, piercing, cold and holy half, poison, death and mind a quarter.

A unit has four gear slots: main hand, off hand, armor and trinket. A two-handed weapon leaves the off hand empty, and each class can only use some kinds of gear.
Plain gear is free. Each fine piece adds 50 gold to the price of the unit and 5% to its lessons, each masterwork 125 gold and 10%.
All of it is in `scripts/gear.gd`: add a row to add an item. The icons are simple shapes for now. On the figure, only weapons that have a painting are drawn.

A unit has one main attack, which changes at the levels chosen in the creator. All 98 attacks the creator offers work here; they are rows in `scripts/skills.gd`. Units with no attack chosen use their weapon.

## Touch controls

| Touch | Action |
| --- | --- |
| Tap | Select, move, attack, train |
| Double tap a unit | Select all of that type on screen |
| One finger drag | Draw a selection box (or move the building being placed) |
| Two finger drag | Move the map |
| Pinch | Zoom |
| Hold a build or recruit button | Cancel and refund |
| Attack move, then tap | Advance and fight anything on the way |
| Android back | Cancel, deselect, then pause |

## Mouse and keyboard (Windows)

| Left click with troops selected | What happens | Cursor |
| --- | --- | --- |
| on the ground | Move there | green |
| on a foe | Attack | red |
| with **Shift** | Move to that spot, whatever is there | green |
| with **Ctrl** | Attack that spot: a foe, your own people and buildings, or bare ground, until told otherwise | red |
| with **Alt** (or A first) | Move there and attack on the way | yellow |

On a phone the groups are a small row at the bottom left: hold a number to make the selected troops that group, tap it to select them.

Shift with a drag adds to the selection. A unit is in one number group at a time: a new group takes it out of the old one.

Left click or drag to select and give orders, right click to deselect or cancel, wheel to zoom,
arrows or middle drag to scroll, A attack-move, S stop, T select type, H home, P pause, Ctrl+1-9 groups,
F11 or Alt+Enter full screen.

## Code

- `scripts/gear.gd`: every weapon, shield, armor and trinket, what they do and cost
- `scripts/data.gd`: all costs, stats and balance numbers
- `scripts/skills.gd`: every attack from the Character Creator, one row each
- `scripts/builds.gd`: reads the creator's ZIP files
- `creator/`: the unit builder, grown from the Character Creator's alpha 12. `core/rules.gd` has the choices and numbers, `ui/builder.gd` the five steps, `ui/library.gd` the list of units
- `scripts/perks.gd`: what every specialty, race and background does, for the game and the builder alike
- `scripts/maps.gd`: every map, and what gives light on it
- `scripts/realms.gd`: the fixed factions: their tabs, their people and the order in which things open
- `scripts/factions.gd`: saves factions of your own, up to eight units each
- `scripts/muster.gd`: the screen before a match, where factions are chosen and built
- `scripts/workshop.gd`: opens the unit builder over the game and hands saved units over
- `scripts/sim.gd`: game rules, no drawing
- `scripts/view.gd`, `ground.gd`, `hud.gd`, `minimap.gd`: drawing and sidebar
- `art/`: every picture, rendered from 3D models. `tools/models.py`, `tools/crown.py`, `tools/ember.py`, `tools/horde.py`, `tools/rune.py` and `tools/machines.py` build the models, `tools/render.py` lights and renders them, `tools/pack.py` makes the atlas and `scripts/art.gd`. Redo everything with `bash tools/render_all.sh` then `blender -b -P tools/pack.py` (needs Blender 5.3)
- `art/ui/`: the faction screen's frames. `blender -b --factory-startup -P tools/ui.py` cuts them from the mockup in `build/ui/mockup.jpg`, which is not in the repository
- `scripts/glow.gd`: torchlight and magic light
- `scripts/main.gd`: input and camera
- `scripts/boot.gd`: runs first, looks for a newer version on GitHub and starts it
- `tests/run.gd`: rule tests (`godot --headless --path . -s tests/run.gd`)
- `tests/shots.gd`: plays the game with simulated touches on a phone-shaped window and saves screenshots
- `tests/realms.gd`: plays either faction with touches: every building, walls, people, beasts and the forge
- `tests/workshop.gd`: makes a unit in the creator, recruits it and deletes it again
- `tests/factions.gd`: builds a faction, plays with it and deletes it again
- `tests/update.py`: the updater against a stand-in for GitHub, with everything that can go wrong
- `tests/creator.gd`: the creator's own checks (`-- rules`, `-- library` and so on for one part)
- `tests/classes.gd`: takes close-ups of all twelve classes fighting
- `tests/builds.gd`: pictures of imported builds and their attacks
- `tests/techniques.gd`: pictures of the techniques
- `tests/monsters.gd`: pictures of the monsters
- `tests/sea.gd`: pictures of the yards, what swims and a sub at work. `tools/sea.py` builds their models
- `tests/night.gd`: pictures of the lights by day and at night
- `tests/balance.gd`: which armies beat which waves, and how the classes compare
- `tests/tune_rune.gd`: the Runeforged against other armies of the same price, and rockets against archers
- `tests/bench.gd`: times a 120 unit battle

Tests that need a window can run out of sight: `python tools/hidden.py 100 godot --path . --windowed --resolution 1600x720 -s tests/shots.gd -- folder`

## Releases and updates

`bash tools/release.sh 0.18` builds the APK, the Windows EXE, `data.pck` and `update.json`. `bash tools/release.sh 0.18 publish "Title"`
puts them on GitHub with the text in `build/notes.md`. It needs the Godot 4.8 export templates for Android and Windows and Android SDK build-tools 36.1.0.

When the game starts, it reads `update.json` of the newest full release (not a pre-release). If that is newer, it downloads
`data.pck` (all scripts and pictures), checks it and starts it, on Android and Windows alike, with nothing to install. An update that fails to start twice
is dropped again. The APK or EXE itself only has to be replaced when `SHELL` in `scripts/boot.gd` goes up, for instance for another Godot version;
the game then points to the download page.
