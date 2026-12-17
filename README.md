![pandemoNOIZium](doc/banner.png)

# pandemoNOIZium

v2.0.1 · a norns script by SPIKE the Percussionist · the NoiZ Temple · manipulate.net

A hellish world of sound toys. Walk the map of the underworld and go into its places: the **TOWER**, the **HARP**, the **PACHINKO** and the **FACTORY**, and down below them, in THE DEAD LANDS, the **BONEYARD**, the **RACEWAY**, the **DATA PIT** and the **DUNGEON**.

Turn the norns 90° clockwise to play it, with K1 and E1 at the top right.

The screen is drawn in a portrait mode.

![the map, the TOWER, the HARP, the PACHINKO and the FACTORY](doc/screens.png)

![THE DEAD LANDS: the map, the BONEYARD, the RACEWAY, the DATA PIT and the DUNGEON](doc/screens_deadlands.png)

## Install

In maiden, type:

```
;install https://github.com/SPIKE-the-Percussionist/pandemonoizium
```

Or copy the whole `pandemonoizium` folder into `dust/code/` on the norns. pandemoNOIZium has its own SuperCollider engine, so after installing (and after every update) run **SYSTEM > RESTART** once before you load it.

## The map

E1–E3 pick a place: each turn walks your imp one place along the path, and he stops at every place on the way. K3 goes in. While you're on the map you hear the underworld rumble.

The map has two areas. Past the FACTORY the path goes down into the fog bank (the blinking arrow) and comes out at the top of **THE DEAD LANDS**: craggy wastes, ruins and bone piles, with the **BONEYARD**, the **RACEWAY**, the **DATA PIT** and, at the bottom, the **DUNGEON**. Every place sits under clouds that part when your imp gets there. The map shows whichever area your imp is in. On the grid, press anywhere on the dim row where the arrow is (near the bottom of the caves, near the top of the Dead Lands) and the imp walks all the way to the other area. The two middle keys of the bottom row (4 and 5) jump straight to the caves or the Dead Lands.

## The bites

Every place shares the same 16 bites: short slices of one sound. With no file chosen, pandemoNOIZium builds its own 16-hit hell kit, or you can load your own sample in PARAMS > sample. See [Sample](#sample) near the end for how it's cut up and what length works best.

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

Grid in the tower:

![grid in the tower](doc/grid_tower.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to toss that skull in, press a lit one to take it away |
| 3–10 | the tower: press a row to make the imps there jab |
| 11–14 | faders: clumsiness, flick, mangle, burn time (SHIFT + a key = default) |
| 15 | gestures, hold (SHIFT + press latches): FUMBLE, STEADY, REV, INFERNO |
| 16 | SHIFT · PIT (hold 1 s: burn the pit) · MAP · PLAY |

Arc in the tower: throw height, flick, mangle, burn time (turn right = longer). Hold K1 or the grid's SHIFT for clumsiness, catch speed, reverb and max skulls. On the rings: the skulls being juggled fly round ring 1, rings 2 and 3 flash when an imp strikes a skull and when a skull changes, and fire flickers round ring 4 while skulls burn in the pit.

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

Arc in the harp: drop time (up = longer), bounce, bite ↔ string, ring time. Hold K1 or SHIFT for scale (minor, phrygian, harm minor, hirajoshi, whole tone, diminished, chromatic), root, reverb and max skulls. On the rings: a dot creeps round ring 1 to the next drop, ring 2 flashes when a string is hit, and ring 4 glows after every pluck. PARAMS > HARP also has scale, random bounce (sideways kicks, big springs back up, the odd string missed), skulls at start, knife twang (how loud a string's last pluck is when the knife imp cuts it: 65% is about a hard skull hit, 100% is louder, 0 is a silent cut) and flicker guard (how often the Flicker Imp swats). Every swat makes a tiny click of that skull's bite; turn it down or off with PARAMS > sound > bounce clicks (this also sets the tower's wall clicks).

## The Pachinko

Four caves in the rock drop skulls. Two imps on ledges catch them in bone chutes and fire them out onto the playfield, and you aim the chutes. Everything a skull hits changes its bite:

- **bone pins**: a tiny click, and a nudge up or down in pitch
- **Belial and Asmodeus** (the two sigils): a hard kick, and the bite turns round (plays backwards, until another sigil turns it back)
- **Buer** (the spinning wheel of goat legs): the skull rides the wheel round, stuttering, and gets flung off. Now and then one gets stuck on and goes round and round for seconds, stuttering faster as it spins (how often: PARAMS > PACHINKO > buer long rides)
- **the fire**: crushes the bit depth, a bit more every time (the skull goes dark and scorched)
- **the maw**: shut, skulls crack off its teeth. Hit it enough times (3 by default; the little lights under it count the hits) and it yawns open. Drop a skull in while it's open and the jaws snap shut on it: its bite loops while it chews, savagely: dropped lower, ground to grit and distorted, chopped up by the chomping jaws with a crunch on every bite (how savage: PARAMS > PACHINKO > maw savagery), then it's gone and comes back from the caves as a new bite. If nothing lands in it, it closes again after a while.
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

Arc in the pachinko: drop time, left aim, right aim, bounce. Hold K1 or SHIFT for hits to open the maw, meddle, reverb and max skulls. On the rings: a dot creeps round ring 1 to the next drop, rings 2 and 3 are pointers that swing like the chutes, and ring 4 flashes when a skull hits one of the sigils. With K1 or SHIFT held, ring 1 counts the hits on the maw. PARAMS > PACHINKO also has skulls at start, sink time, how long the maw stays open, how long it chews, maw savagery and Buer long rides.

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

Arc in the factory: skull gap (turn right for a bigger gap), work speed, trapdoors, laziness. Hold K1 or SHIFT for jam size (the biggest pile lights up the ring), belt speed, reverb and max skulls. On the rings: ring 1 flashes when the horn lets a skull go, ring 2 when the imps work, ring 3 when a trapdoor drops and ring 4 when an imp slacks off. PARAMS > FACTORY also has skulls at start, monster bite, and an amount for each monster: echo feedback, furnace drive, grind smear and spit back up (how often the Regurgitator sends a skull back round instead of swallowing it).

## The Boneyard

A stubby ball cannon in the corner fires skulls up off the top of the screen, and they rain down on the graveyard. Aim the cannon to drop skulls onto different areas. Spread scatters the skulls round the aim marker.

What a skull hits decides what you hear:

- **the ground**: the bite, plain, and a puff of dirt. The skull hops up and tumbles on down the screen. At the bottom, it's gone (or hops again, if **bounce** is turned up)
- **something solid**: a headstone rings (big stones ring low, small ones high), the tall obelisk tolls like a deep bell, the dead tree knocks, the little far headstones ping, the cannon clangs. The skull ricochets and tumbles on down the screen, bouncing off whatever else is in its way. Falling skulls hit the tree and the headstones they pass, so most shots turn into a chain of bounces. Aim right at an undead or the hand and the skull drops past the stones behind it. Aim up into the sky and the skull tumbles down through everything from the top
- **an undead**: two of them wander the yard. A hit drags the bite down an octave, growling and distorted, and smears it into a long groan, and the undead crumbles to a pile of bones that fades. A new one wanders in from off screen later
- **the hand**: now and then a hand reaches up out of a grave. If a skull lands in it, the skull shakes harder and harder (crush time, 1 beat to 4 bars), then blows to pieces, and the hand goes back into the ground. Meanwhile the **graveyard quake**: the cannon stops, the yard shakes, the stones rock, and the sound stutters in time, tighter and tighter (1/8, 1/16, 1/32)

Imps move the graves around: on the grid, press a grave, then press where it should go, and an imp comes out of the skull pit and drags it there. The grave you picked has a white outline until he puts it down. All ten can be moved, the little ones at the back too. A grave can stand anywhere among the dead tree's branches, but never on top of them: aim one at a branch and the imp sets it down at the nearest clear spot. Moving the graves changes which skulls ring stones.

| control | does |
|---|---|
| E1 | fire rate (or, when the cannon fires on the clock, the division: 1 bar to 1/16) |
| E2 | aim: far / near |
| E3 | aim: left / right |
| K1 + E1 | crush time (1 beat to 4 bars) |
| K1 + E2 | spread |
| K1 + E3 | the hand: never, rare, sometimes, often |
| K2 | play / stop |
| K3 / hold K3 | add a skull / take one away |
| K1 + K2 | back to the map |
| K1 + K3 | an imp drags the nearest grave to the aim marker |

Grid in the boneyard:

![grid in the boneyard](doc/grid_boneyard.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to add that skull, press a lit one to take it away |
| 3–14 | the yard. Press to aim there. Only the graves are lit (dim, flashing when a skull hits one), so the grid stays easy to read. Press a grave (it lights up full on the grid and gets a white outline on the screen), then press where it goes, and an imp drags it there (press it again to cancel and aim at it instead). SHIFT + a grave aims at it |
| 15 | key 1: FIRE a skull now. Key 8: call THE HAND up |
| 16 | SHIFT · MAP · PLAY |

Arc in the boneyard: fire rate (or division), aim far/near, aim left/right, spread. Hold K1 or SHIFT for crush time, undead respawn, reverb and max skulls. On the rings: a dot creeps round ring 1 to the next shot (on the clock, the picked division flashes when the cannon fires), and rings 2 and 3 are pointers showing the aim. With K1 or SHIFT held, a dot creeps round ring 1 while the hand crushes a skull.

PARAMS > BONEYARD also has: **bounce** (how springy the skulls are and how many things they hit before they drop: 0 is one hit, up to 11), skulls at start, cannon fires (free or on the clock), **fire while crushing** (off by default: the hand stops the cannon. Turn it on to keep firing through the quake), **quake** (off: no shaking and no stutter, the skull just shakes and blows up), **sound** (**ringing**, or **sample + effects**: no strings, what a skull hits changes your sample instead. Headstones pitch it by their size, the obelisk plays it low and slow, the far headstones an octave up, the cannon crunches it), the hand, and undead respawn time.

The quake stutter is new in the engine, so after updating run **SYSTEM > RESTART** once.

## The Raceway

Seen from above: a road scrolls down the screen, and three imp cars race up it. Skulls lie on the road, and a car that runs one over crunches it, and that crunch is the sound. Each car does something different to the bite:

- **the CRUSHER** (a heavy bone plow): crushes it, bitcrushed and a little lower
- **the COFFIN** (a toe-pincher, driven foot first): chops it into a stutter
- **the CAULDRON** (a pot on wheels): bends its pitch up or down

The road is a loop: one lap is 1 to 16 bars (lap length). Skulls come round again every **skull repeat** (1, 2, 4, 8 or 16 bars, or every lap), counted on the road itself, so the pattern holds even on odd lap lengths. On the clock (the default) the road is locked to the tempo and every crunch lands on a 1/16; there's a start line once a lap and a marker every bar. Free, the road just runs at road speed.

Skulls **wear down**: every crunch cracks one a bit more and the next crunch is quieter (with skull life 4: 100, 75, 50, 25 %), then it crumbles to dust. With **new skulls** set to imps toss them in (the default), imps keep the road topped up to max skulls. The road is the stereo field: a crunch plays where it happens, left to right.

The imps steer themselves (imp steering: how restless). Now and then they overtake each other, and with **aggression** turned up one goes on a rampage: it surges forward and rams another car aside, with sparks and a clank. Obstacles turn up on the road too: a **tar pool** slows a car and smears its crunches, a **pothole** slams it sideways and its next crunches skip backwards, and a dead **branch** across the road rattles it (the first car over snaps the branch in two).

| control | does |
|---|---|
| E1 | pick a car (it gets a white outline) |
| E2 | nudge the picked car left / right |
| E3 | skull repeat (1 bar ... 16 bars, every lap) |
| K1 + E1 | road speed (when the road runs free) |
| K1 + E2 | imp steering |
| K1 + E3 | lap length (bars) |
| K2 | play / stop |
| K3 / hold K3 | add a skull / take one away |
| K1 + K2 | back to the map |
| K1 + K3 | road runs free / on the clock |

Grid in the raceway:

![grid in the raceway](doc/grid_raceway.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: press to add that skull, press a lit one to take it away |
| 3–14 | the road: 8 columns = the 8 lanes. A car is two lit keys: press it to pick it. Skulls stay dim: press one to take it away. Press anywhere else on the road to drop a skull there |
| 16 | SHIFT · MAP · PLAY |

Arc in the raceway: rings 1–3 are the three cars (CRUSHER, COFFIN, CAULDRON): turn one to nudge that car, and its pointer shows where it is across the road. Ring 4 is road speed when the road runs free, and lap length on the clock (it shows where you are in the lap). Hold K1 or SHIFT for skull repeat, imp steering, reverb and max skulls.

PARAMS > RACEWAY also has: max skulls, skulls at start, road runs (free / on the clock), skull life (how many crunches a skull takes), new skulls (you feed them / imps toss them in), aggression, obstacles (how often: from about one every 2 minutes at 1% to one every few seconds at 100%) and stereo width.

## The Data Pit

An imp computer room, seen from above: light panels, tape drives, two oscilloscopes, a line printer, an operator console, a card reader and a blinker cabinet. It plays **bite-beat**, a play on bytebeat: on every step of the clock a little formula, shown under the title, gives a number from 0 to 255, and that number picks where in your sample the bite is read from (0 is a rest). So the pattern comes straight out of the formula, on the clock. The light panels show the real bits of the last steps, and one scope draws the formula's stepped wave.

Pick from six formulas. Each has a number or two in it. The imps walk to the machines and work them, and when one finishes a job he may nudge one of the formula's numbers; the change lands on the next bar and the formula flashes. **Busyness** is how often and how fast they work.

An imp starting on a machine may also set off that machine's **effect** (how often and how strong: effects; 0 = plain bite-beat). Each lands on the beat:

- **tape drive**: a tape stop, 2 beats: the pitch dives and spins back up, and that drive's reels slow and stop with it
- **oscilloscope**: a filter sweep down and back up over everything, 2 beats, its wave stretching flat on the screen
- **line printer**: bitcrushed, chattering bites for a bar, while the paper feeds out
- **operator console**: a beat-repeat stutter for a beat
- **card reader**: the bites play backwards for a bar, while the cards shuffle
- **blinker cabinet**: echoes on the eighths for a bar, its lights running faster and faster

If a formula goes quiet for more than a bar (some sit on zeros for a long time after a reboot or a switch), the machines fall back to a plain count, a slow sweep through the sample, until the formula plays again.

| control | does |
|---|---|
| E1 | formula |
| E2 | step: 1/4, 1/4T, 1/8, 1/8T, 1/16, 1/16T, 1/32, 1/32T |
| E3 | imp busyness |
| K1 + E1 | the formula's 1st number |
| K1 + E2 | the formula's 2nd number |
| K1 + E3 | effects |
| K2 | play / stop |
| K3 | send an imp to work now |
| hold K3 | the formula's numbers back as they were |
| K1 + K2 | back to the map |
| K1 + K3 | reboot (back to the start of the formula) |

Grid in the data pit:

![grid in the data pit](doc/grid_datapit.png)

| rows | what |
|---|---|
| 1–12 | the bits of the last 12 steps as they played: 8 columns = bits 7 ... 0, the step now bright at the bottom |
| 14 | hold a key: that bit is forced ON on every step |
| 15 | hold a key: that bit is forced OFF (OFF wins). SHIFT + a key on row 14 or 15 latches it (press again with SHIFT to let go). Forced bits light the panels too, and all bits off is silence |
| 16 | SHIFT · MAP · PLAY |

Arc in the data pit: formula, step, imp busyness, effects. Hold K1 or SHIFT to fine-tune the formula's 1st and 2nd numbers, and for reverb and stereo width. On the rings: rings 1 and 2 have a dot for each formula and each step, the picked one bright. Turning a number by hand keeps the imps off it for 2 bars.

PARAMS > DATA PIT also has stereo width, reboot (t back to 0) and formula numbers back.

The filter sweep is new in the engine, so after updating run **SYSTEM > RESTART** once.

## The Dungeon

An imp adventurer, with a sword and a shield, works his way down through an 8-bit dungeon on his own, and you set how wild it gets. It runs free (no clock). Everything he meets plays a bite: every creature carries one of your bites, and every fight, chest and trap plays it its own way.

He goes down through corridors (floors joined by ladders, with jump gaps and spike strips), stairwells 1 to 3 screens long, the shaft (ledges zigzagging down), the hall (seen from above, between pillars), the rope bridge (its planks snap and fall behind him, each a bite sinking in pitch) and the ossuary (walls of skulls that chatter as he passes, a chord spelled out top to bottom). The room number is in the top right.

- **small creatures**: the rat (a squeak), the bat (a flutter), the spider (a slow wobble as it drops on its thread), the slime (a muffled squelch) and the zombie (the BONEYARD's groan). Every kill ends with a short low thump
- **big ones**: in the hall he may meet the FACTORY's **Echo creature** (its bite echoes on) or the **Grinder** (ground into a smear). He always fights them, and they hit back hard. Killing one drops a **heart** or a turkey leg
- **chests**: a turkey leg (energy), gold and gems (a sparkle), a potion (a few seconds of speed and double hits), a key, or a **mimic** that bites back. A key opens the grate of a vault in a corridor wall, with a better chest inside
- **hearts**: each adds one more energy pip, from 5 up to 8, for this dungeon
- **fire bowls**: the shrines, under the chaos sigil. Lighting one for the first time gives +2 energy. If he's slain, he respawns at the last fire bowl he passed
- **danger**: spikes and creatures cost him energy (the heart and pips in the top line). At zero he burns down like a skull in the pachinko's lava and rises again at the last fire bowl he passed (PARAMS > DUNGEON > respawn). He keeps what he found. Die 3 times in the same room and that room gets easier

At the bottom of every dungeon is the **Lich's throne room**. The Lich throws spells at him (fire bolts, ice stars and dark rings), raises zombies out of cracks in the floor, and hitting it only drives it back. To finish it, he has to smash its soul jar off the pedestal: the glass shatters, the soul escapes and the Lich dissolves in a long burn-down. Then a new dungeon is built.

| control | does |
|---|---|
| E1 | imp speed |
| E2 | creatures: how many |
| E3 | danger: how often things hit him, tougher creatures, more spikes and mimics, faster Lich spells |
| K1 + E1 | treasure: how many chests |
| K1 + E2 | big creatures: how often one turns up in the hall |
| K1 + E3 | dungeon size: small, medium, large, huge (12, 20, 32 or 48 screens) |
| K2 | play / stop |
| K3 | drop a random creature into the room |
| hold K3 | take one away (the last one you dropped first) |
| K1 + K2 | back to the map |
| K1 + K3 | build a new dungeon |

Grid in the dungeon:

![grid in the dungeon](doc/grid_dungeon.png)

| rows | what |
|---|---|
| 1–2 | the 16 bites: lit while a creature in the room carries that bite. Press one to drop in a creature carrying it, press a lit one to take it away |
| 3–14 | the room. It stays dark but for a flash where something lands: press to drop the picked creature there (it falls to the floor below). SHIFT + press clears the creatures there |
| 15 | keys 1–5 pick the creature to drop: rat, bat, spider, slime, zombie (the picked one is lit) |
| 16 | SHIFT · MAP · PLAY |

Arc in the dungeon: imp speed (with the imp's energy shown at the bottom of the ring), creatures, danger, effects. Hold K1 or SHIFT for treasure, big creatures, reverb and dungeon size.

PARAMS > DUNGEON also has: **respawn** (last fire bowl, this room or the start), **effects** (how strong the creatures' sound effects are: the echo, the smear, the chewing), stereo width, and build a new dungeon.

## Grid and arc

Every place has its own grid and arc layout, listed in its section above. This is what they all share.

**Grid** (128, portrait, USB top right). On the map, press a place to walk there, and press it again to go in. In the places, rows 1–2 are usually your 16 bites and row 16 holds SHIFT, MAP and PLAY. SHIFT + a fader key sets that fader back to its default.

**Arc** (4 rings, portrait). Rings count from the top. On the map, ring 1 walks your imp from place to place. Ring 1 has a dot for each place, bright where your imp is. In the places, a ring that fills up shows how far a setting is turned, and a ring of separate dots is a list to pick from, the picked one bright. The max skulls ring has 16 dots: bright for the skulls in play, dim up to the max. Many rings also flash or move with what's happening in the place: each place's section says how. In each picture below, a column is one place: the white names are what the rings do, the grey names what they do while you hold K1 or the grid's SHIFT.

![arc rings in the four places of the caves](doc/arc.png)

![arc rings in the four places of the Dead Lands](doc/arc_deadlands.png)

## PARAMS

The first page has what every place shares: the **sample** settings and the **sound** settings. Below them, each place has its own sub page (K3 opens it, K2 goes back): **TOWER**, **HARP**, **PACHINKO**, **FACTORY**, **BONEYARD**, **RACEWAY**, **DUNGEON** and **DATA PIT**. The last one, **SETUP**, has where the script starts (start at), fade time, underworld rumble, voices, and the grid, arc and screen settings.

## Sample

Every place shares the same 16 **bites**: short slices of one sound. With no file chosen, pandemoNOIZium builds its own 16-hit **hell kit** (a quarter second each: booms, snaps, clangs, clicks, bells, buzzes and hiss, the second eight a retuned copy of the first eight).

**Your own sample.** Pick any file from `dust/audio` in PARAMS > sample (anything norns can play: wav, aiff, flac). Long files are fine but take a moment to load. Only the **left channel** is used, so a stereo file plays as mono. When it's loaded, the script cuts the sound into 16 bites, and every skull, creature and crunch in every place plays one of them. The bite strips (the tower's skulls, the harp's teeth, the little skulls in the pachinko and the factory, rows 1–2 on the grid) show how loud each bite is.

How the sound is cut, in PARAMS > sample:

- **sample start / end**: which part of the file gets cut up (the rest is left out)
- **slicing**:
  - **equal** (the default): 16 even bites across that part. Good for loops, speech, anything
  - **hits**: the engine listens for hits (drums, plucks, anything with a clear attack) and starts a bite on each. More than 16 hits: it picks 16 spread across them. Fewer: it goes round them again, so some bites repeat. Fewer than 2: it falls back to equal
  - **fixed**: every bite is **fixed bite** long (20–2000 ms, default 250), laid end to end from the start and wrapping round if they run past the end
- **max bite length** (default 500 ms): cuts any bite longer than this short. Turn it up for long, droning bites from a long file

**Suggested sample length:** For the most variety, use something **2 to 10 seconds** long. With equal slicing that gives 16 bites of about an eighth of a second to half a second each, all different. Past about 8 seconds the bites are longer than max bite length, so each one is just the start of its slice: that's fine, but turn max bite length up if you want more of each. For hits slicing, use something with at least 16 clear hits, like a bar or two of busy drums.

Under about a third of a second, the bites can't all be different: every bite is at least 20 ms long, so on a short sound they overlap and sound alike. On a sound shorter than about 20 ms, the last bites run past the end of the file and are mostly silent. Fixed slicing on a short sound repeats only a few bites. A single short hit still works, but you hear the same few sounds over and over. On a long file, use sample start / end to pick the part you want.

Changing any of these settings re-cuts the bites straight away, while it plays. **reborn skulls** (PARAMS > sound) decides whether a skull that's burned, eaten or crushed comes back as a new bite or keeps the same one.

To go back to the hell kit, use PARAMS > sample > clear sample (hell kit).

## Sound

PARAMS > sound is for the whole script:

- **output level**: the whole script
- **bite level**: every skull's bite (and harp plucks)
- **bounce clicks**: the tiny clicks when skulls hit the tower walls, when the Flicker Imp swats a skull in the harp, and when a meddling imp swats one in the pachinko (0 = no clicks)
- **reverb**, **reverb room**: the script's own reverb (the norns system reverb is switched off while pandemoNOIZium runs)
- **reborn skulls**: whether a skull comes back with a new bite or the same one

Elsewhere: **burn level** (skulls burning in the tower's pit) is in PARAMS > TOWER, and **voices** (how many bites can sound at once: lower it if the norns struggles) is in PARAMS > SETUP.

## License

GPL-3.0. See [LICENSE](LICENSE).
