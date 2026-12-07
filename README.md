![pandemoNOIZium](doc/banner.png)

# pandemoNOIZium

v1.0 · a norns script by SPIKE the Percussionist · the NoiZ Temple · manipulate.net

A hellish world of sound toys. Walk the map of the underworld and go into its places: the **TOWER**, the **HARP**, the **PACHINKO** and the **FACTORY**.

Turn the norns 90° clockwise to play it, with K1 and E1 at the top right.

The screen is drawn in a portrait mode.

![the map, the TOWER, the HARP, the PACHINKO and the FACTORY](doc/screens.png)

## Install

In maiden, type:

```
;install https://github.com/SPIKE-the-Percussionist/pandemonoizium
```

Or copy the whole `pandemonoizium` folder into `dust/code/` on the norns. pandemoNOIZium has its own SuperCollider engine, so after installing (and after every update) run **SYSTEM > RESTART** once before you load it.

## The map

E1–E3 pick a place: each turn walks your imp one place along the path, and he stops at every place on the way. K3 goes in. While you're on the map you hear the underworld rumble.

## The Tower

The Prince of Hell juggles skulls on his balcony, and every skull is a bite of your sample. The skulls in the air are the loop. He drops one now and then, and it tumbles down the tower. The imps fork it, change it and flick it back up to him, or it falls into the pit, burns away bit by bit and is reborn clean at the top as a new bite of the sample.

| control | does |
|---|---|
| E1 | clumsiness: how often the Prince drops a skull |
| E2 | flick strength: how hard the imps flick skulls back up |
| E3 | burn time: how long skulls take to burn in the pit (turn right = longer) |
| K1 + E1 | throw height (= how long each catch rings) |
| K1 + E2 | mangle: how often an imp's fork changes a skull |
| K1 + E3 | catch speed |
| K2 | play / stop |
| K3 | toss in a skull (a random bite) |
| hold K3 | take a skull away (the newest one in the air: it falls and burns away for good) |
| K1 + K2 | back to the map (the tower's sound fades away) |
| K1 + K3 | burn the whole pit |

What the imps do: floor 2 left = an octave down, floor 2 right = a fifth up, floor 3 left = stutter, floor 3 right = chop shorter. The changes stay on the skull when it goes back to the Prince, so the loop mutates. The pit burns the changes away.

## Grid (128, portrait, USB top right)

![grid in the tower](doc/grid_tower.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to toss that skull in, press a lit one to take it away |
| 3–10 | the tower: press a row to make the imps there jab |
| 11–14 | faders: clumsiness, flick, mangle, burn time (SHIFT + a key = default) |
| 15 | gestures, hold (SHIFT + press latches): FUMBLE, STEADY, REV, INFERNO |
| 16 | SHIFT · PIT (hold 1 s: burn the pit) · MAP · PLAY |

On the map, press a place to walk there, and press it again to go in.

## Arc (4 rings, portrait)

![arc rings in all four places](doc/arc.png)

Rings count from the top. Each column is one place: the white names are what the rings do, the grey names what they do while you hold K1 or the grid's SHIFT. On the map, ring 1 walks your imp from place to place.

In the tower: throw height, flick, mangle, burn time (turn right = longer). Hold K1 or the grid's SHIFT for clumsiness, catch speed, reverb and max skulls.

## The Harp

A warped horror mass hangs over a harp and lets skulls go. They fall through 8 strings, and every string a skull hits plays its bite at that string's note: high at the top, an octave lower at the bottom. Springy strings bounce skulls, so notes repeat. The tuner imp climbs down to a string now and then and cranks it a semitone sharp or flat, the knife imp climbs to a string and slashes it (it twangs one last time and grows back a few seconds later), and the Flicker Imp on the lip swats some skulls back up. The rest fall into the mouth: they drop between the fangs, the jaws clamp and they shatter on the bottom teeth, then come back from the mass as new bites. **The bottom teeth are your 16 bites**: their heights are the sample's waveform, and they light up as they play.

| control | does |
|---|---|
| E1 | drop time: how long between skulls (up = longer: 0.25 s all the way down, 10 s all the way up) |
| E2 | bounce: how springy the strings are |
| E3 | bite ↔ string: the pitched bite itself, a ringing string the bite plucks, or a mix |
| K1 + E1 | root note |
| K1 + E2 | random bounce: how wildly skulls come off the strings |
| K1 + E3 | ring time |
| K2 | play / stop |
| K3 / hold K3 | add a skull / take one away |
| K1 + K2 | back to the map |
| K1 + K3 | feed the mouth: everything falling gets eaten |

Grid in the harp:

![grid in the harp](doc/grid_harp.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to drop that skull, press a lit one to take it away |
| 3–10 | the 8 strings, one row each: press to drop a skull onto that string at that spot (when you're at max skulls it plucks the string by hand) |
| 11–14 | faders: drop time, bounce, bite ↔ string, ring time (SHIFT + a key = default) |
| 15 | gestures, hold (SHIFT + press latches): SNAP (all strings cut), TUNE (all strings wander), STILL (no bounce), FEAST (the Flicker Imp stops guarding) |
| 16 | SHIFT · MOUTH (hold 1 s: feed the mouth) · MAP · PLAY |

Arc in the harp: drop time (up = longer), bounce, bite ↔ string, ring time. Hold K1 or SHIFT for scale (minor, phrygian, harm minor, hirajoshi, whole tone, diminished, chromatic), root, reverb and max skulls. PARAMS > harp also has scale, random bounce (sideways kicks, big springs back up, the odd string missed), skulls at start, knife twang (how loud a string's last pluck is when the knife imp cuts it: 65% is about a hard skull hit, 100% is louder, 0 is a silent cut) and flicker guard (how often the Flicker Imp swats). Every swat makes a tiny click of that skull's bite; turn it down or off with PARAMS > sound > bounce clicks (this also sets the tower's wall clicks).

## The Pachinko

Four caves in the rock drop skulls. Two imps on ledges catch them in bone chutes and fire them out onto the playfield, and you aim the chutes. Everything a skull hits changes its bite:

- **bone pins**: a tiny click, and a nudge up or down in pitch
- **Belial and Asmodeus** (the two sigils): a hard kick, and the bite turns round (plays backwards, until another sigil turns it back)
- **Buer** (the spinning wheel of goat legs): the skull rides the wheel round, stuttering, and gets flung off. Now and then one gets stuck on and goes round and round for seconds, stuttering faster as it spins (how often: PARAMS > pachinko > buer long rides)
- **the fire**: crushes the bit depth, a bit more every time (the skull goes dark and scorched)
- **the maw**: shut, skulls crack off its teeth. Hit it enough times (3 by default; the little lights under it count the hits) and it yawns open. Drop a skull in while it's open and the jaws snap shut on it: its bite loops while it chews, savagely: dropped lower, ground to grit and distorted, chopped up by the chomping jaws with a crunch on every bite (how savage: PARAMS > pachinko > maw savagery), then it's gone and comes back from the caves as a new bite. If nothing lands in it, it closes again after a while.
- **the five lava pits**: a skull sinks, its bite looping and fading to nothing as it goes under, and comes back from the caves as a new bite.

**The meddling imps**: two imps start parked on the ledges above the pits. Send one out and he wanders the playfield, swatting skulls about (with a little click: PARAMS > sound > bounce clicks). **The 16 little skulls along the top of the rock are your 16 bites**: they light up as they play.

| control | does |
|---|---|
| E1 | drop time: how long between skulls (up = longer: 0.25 s ... 10 s) |
| E2 | left imp's aim: steep down ... flat out toward the middle |
| E3 | right imp's aim |
| K1 + E1 | bounce: how lively the pins and walls are |
| K1 + E2 | meddle: how often a wandering imp swats a skull |
| K1 + E3 | sink time: how long a skull takes to go under in the lava |
| K2 | play / stop |
| K3 / hold K3 | add a skull / take one away |
| K1 + K2 | back to the map |
| K1 + K3 | send out an imp (hold: park both imps) |

Grid in the pachinko:

![grid in the pachinko](doc/grid_pachinko.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to drop that skull, press a lit one to take it away |
| 3–12 | the playfield: press anywhere and the next parked imp walks out and wanders round there. Wandering imps are the bright lights (skulls stay dim): press one to send him home. (Both out? The one that's been out longest goes to the new spot.) |
| 13 | drop time (SHIFT + a key = default) |
| 14 | keys 1–4: left aim, keys 5–8: right aim (both run steep at the edges, flat toward the middle) |
| 15 | far left / far right: the parking spots (lit = parked; tap = send him out / call him home). Middle: gestures, hold (SHIFT + press latches): QUAKE (the machine shakes, skulls jostle), HELLFIRE (everything crushes the bits), STILL (no randomness, the imps freeze) |
| 16 | SHIFT · MAW (hold 1 s: force the maw open) · MAP · PLAY |

Arc in the pachinko: drop time, left aim, right aim, bounce. Hold K1 or SHIFT for hits to open the maw, meddle, reverb and max skulls. PARAMS > pachinko also has skulls at start, sink time, how long the maw stays open, how long it chews, maw savagery and Buer long rides.

## The Factory

A horn at the top drops skulls onto four conveyor belts that zigzag down the screen. The belts step on the clock, so the factory grooves. One imp works each belt, and every skull plays its bite when he works on it, so where the skulls are on the belts makes the rhythm:

- **belt 1, scrubbing**: the bite comes out brighter and clean
- **belt 2, hammering**: knocked down 2 semitones each time
- **belt 3, sawing**: chopped shorter, splintered (2 hits, then 3, then 4 with each cut) and raspy (a buzzing sawtooth chop, rougher each cut)
- **belt 4, tar**: dark and muffled

At the end of belts 1–3 a **trapdoor** drops the skull down to the next belt for more work, or it goes on into that belt's monster. Skulls that go deeper get treated more:

- **the Echo creature** (belt 1): the bite echoes on in time, each echo a little darker
- **the Furnace Belly** (belt 2): the bite loops while it burns up inside, the distortion climbing
- **the Grinder** (belt 3): the bite is ground into a granular smear
- **the Regurgitator** (belt 4): spits the skull back up its pipe and out of the horn, changes and all, so it goes round again (or swallows it, and it comes back as a new bite)

**Jams**: now and then an imp slacks off (laziness) and skulls pile up behind him. When the pile reaches the jam size (4 by default), or a slacker has sat on his pile for a while, **the boss** comes down from his office and beats the imp back to work. The imp races through the whole pile in a burst, in time with the clock: 8ths for 2 skulls, 8th triplets for 3, 16ths for 4–5, 16th triplets for 6 or more. The pile then moves on together (through a trapdoor or not, all as one), and when it reaches a monster it's gobbled in another burst. A slow imp (low work speed) can cause jams too. **The 16 little skulls on the wall between the horn and the office are your 16 bites.**

| control | does |
|---|---|
| E1 | skull gap: belt ticks between the horn's skulls (GAP 1 ... GAP 16). Turn right for a bigger gap = fewer skulls |
| E2 | work speed: how fast the imps do their jobs |
| E3 | trapdoors: how likely a skull drops to the next belt rather than going into the monster |
| K1 + E1 | belt speed: 1/4 to 1/16, with triplets |
| K1 + E2 | laziness: how often an imp slacks off (less the harder they work: never at 100% work speed) |
| K1 + E3 | monster bite: how hard all four monsters hit |
| K2 | play / stop |
| K3 / hold K3 | add a skull / take one away |
| K1 + K2 | back to the map |
| K1 + K3 | call the boss down now |

Grid in the factory:

![grid in the factory](doc/grid_factory.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to add that skull, press a lit one to take it away |
| 3 | key 1: the horn (lit when skulls are waiting; press to drop the next one now). Key 8: the boss (blinks while he's out; press to call him) |
| 4, 6, 8, 10 | belts 1–4, in the direction they run, the monster at the end. The imp's station is the brighter key (blinks when he's slacking): press it to kick him, so a slacker gets back to work and a worker hurries. Press anywhere else on a belt to toss a skull onto it there |
| 5, 7, 9 | under the end of belts 1–3: the trapdoor key. Press to go round auto (medium) → locked open (bright) → locked shut (dim) |
| 11 | skull gap: left = GAP 1 (a skull every tick) ... right = GAP 16 (SHIFT + a key = default) |
| 12 | work speed |
| 13 | trapdoors |
| 14 | laziness |
| 15 | gestures, hold (SHIFT + press latches): STRIKE (all the imps stop and everything piles up; let go and every pile rushes on), OVERTIME (the imps work flat out, no slacking), NO FLOOR (every trapdoor drops: everything ends at the Regurgitator), FEED (every trapdoor shut: the Echo creature gets everything) |
| 16 | SHIFT · BOSS (call him down) · MAP · PLAY |

Arc in the factory: skull gap (turn right for a bigger gap), work speed, trapdoors, laziness. Hold K1 or SHIFT for jam size (the biggest pile lights up the ring), belt speed, reverb and max skulls. PARAMS > factory also has skulls at start, monster bite, and an amount for each monster: echo feedback, furnace drive, grind smear and spit back up (how often the Regurgitator sends a skull back round instead of swallowing it).

## Sample

With no file chosen, pandemoNOIZium builds its own 16-hit hell kit. Pick a file in PARAMS > sample. To go back to the hell kit, use PARAMS > sample > clear sample (hell kit). Slicing: equal (16 even bites), hits (found in the sound) or fixed (ms). Sample start / end chooses the part that gets sliced, and max bite length keeps long slices short.

## Sound

PARAMS > sound sets the levels for the whole script:

- **bite level**: every skull's bite (and harp plucks)
- **bounce clicks**: the tiny clicks when skulls hit the tower walls, when the Flicker Imp swats a skull in the harp, and when a meddling imp swats one in the pachinko (0 = no clicks)
- **burn level**: skulls burning in the tower's pit
- **reverb**, **reverb room**: the script's own reverb (the norns system reverb is switched off while pandemoNOIZium runs)
- **voices**: how many bites can sound at once (lower it if the norns struggles)
- **output level**: the whole script

## License

GPL-3.0. See [LICENSE](LICENSE).
