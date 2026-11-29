# Cave Dive: from a slow 5-minute swim to a 2-minute arcade run

Feedback from the user: too much glow in the end scene, the dive itself is boring, too slow (should be
**2-3 minutes max**), no boost, you can go through the walls, and it needs a lot more ADHD-style VFX and SFX.

## What the code does today (why it feels that way)

Files: `shared/CaveDive.luau` (course + movement), `server/CaveDiveService.luau` (server run),
`client/CaveDiveView.luau` (input, HUD, camera), `client/CaveDiveScene.luau` (the tunnel, built on the client).

| Complaint | Cause in the code |
|---|---|
| Boring | You swim at a flat 17 studs/s down 16 identical wall rooms. The only decision is "steer into the gap", and a miss only costs 12 s of oxygen. Nothing to pick up, no speed change, no score. |
| Too slow | `SECTIONS 16 x SECTION_LENGTH 145 = 2320` studs at `SWIM_SPEED 17` = 136 s of dead cruising, plus entry and reveal. The 300 s of oxygen never matters (you can take 12 hits and still finish), so there is no pressure. |
| No boost | There is no speed control at all. The server moves you at a fixed rate. |
| Through the walls | The gap check is a single test when `along` reaches the section (`CaveDiveService.update`). The wall "plug" tiles (`opening()` in the scene) are `CanCollide = false` visuals, and the server never stops you, so you fly straight through the stone and lose 12 s. The 4-stud tile grid also leaves holes at the edge of the tunnel. |
| Too much glow at the end | The end scene stacks: a Neon egg model, an `eggGlow` PointLight at **Brightness 3.5, Range 26** that sits about 3 studs in front of the camera, the diver light (Range 31), the lantern lights (Range 28 each), and the `ColorCorrection` tint. No Bloom effect is created in `src/`, so the glow is most likely the lights plus Neon surfaces (I have not yet looked at the reveal frame in Studio, or checked whether Studio's Lighting has a Bloom saved in the place file). |
| Little VFX/SFX | One bubble emitter on the tank, a Splash at the start, Hit on a miss, Win at the egg. No speed feel, no pickups, no combo, no music change. |

## The new design: "Cave Rush"

A 2-minute arcade run: fast, readable, one big "yes!" every few seconds. Think Subway Surfers in an
underwater tunnel. You always finish at the egg unless you run out of oxygen.

### Pace and length (the 2-3 minute rule)

- Course: **12 sections x 200 studs = 2,400 studs** (was 16 x 145). Fewer, bigger, more varied sections.
- Cruise speed **22 studs/s** (was 17). A clean cruise is about **109 s**. Boosts shave it down.
- **Oxygen = the real clock: 150 s** (was 300 and meaningless). A run lasts about 1:30-2:20; the hard cap is 2:30
  plus a 6 s reveal. Hits cost 5 s of oxygen *and* a short stall, so mistakes cost both time and speed.
- Air bubbles on the route give **+4 s** back, so a good player always finishes.
- Entry shortened to about 1 s, plus a 3-2-1-GO countdown (the speed and music kick in on GO).
- Numbers live in `Config`/`CaveDive.luau` so they can be tuned in one place after playtesting.

### Solid walls (no more clipping)

- Walls become **real obstacles**, not a check at one point. The server treats each wall as a plane: if you reach it
  outside the gap, `along` stops at the wall (you bonk and slide), speed drops to 0, and you must steer into the gap
  to continue. You cannot pass through stone.
- A hit gives: camera shake, red screen-edge flash, a "CLONK" SFX, a rock-dust burst, -5 s oxygen, and your combo resets.
- The wall plug is rebuilt as a **full solid disc** with a smooth round hole (no grid holes at the rim). The tunnel
  clamp already keeps you inside the radius; it gets a soft "bumper" feel (slide along the wall, small spark).
- The glowing ring on the gap edge stays (it is the readable target) and pulses as you get close.

### Boost and pickups (the "one more try" loop)

- **Boost meter:** fills from collecting gems and from passing through gaps *cleanly* (the center of the gap = "PERFECT").
- **BOOST button / Space / shift / gamepad trigger:** spends the meter for **3 s at 1.8x speed**. The server owns
  the meter and the speed; the client predicts it.
- **Speed rings:** neon rings in the tunnel; fly through one for an instant free 1.5 s boost and a pitch-up whoosh.
- **Gem trails:** curved lines of gems (follow the arc) that pay coins/pearls at the end and feed the meter. Each
  consecutive gem plays a higher note (the coin-ladder trick).
- **Air bubbles:** +4 s oxygen, rise from the floor, easy to spot.
- **Combo:** clean gaps and gem chains build a **x2 / x3 / x4 combo** that multiplies gem payouts. A hit resets it.
- **Variety (3 hazard types, each theme mixes them):**
  1. gap wall (today's one, now solid)
  2. moving jelly / eel beams that sweep side to side, with a timing window to pass
  3. a falling rock barrage in a row of lanes, with a short warning flash
- **Final sprint:** the last 20% locks into an automatic boost with a different music layer, then the egg chamber.
- **Rewards:** the rare egg is always paid. **Performance stars (1-3)** use oxygen left and hits: 2 stars adds pearls,
  3 stars adds a spell card and a better chance at a higher rarity egg. Rolled and paid by the server.

### Controls (mobile first)

- **Drag anywhere to steer** (a floating thumb stick) instead of 4 small arrow buttons, plus one large **BOOST**
  button on the right. Keyboard: WASD/arrows + Space. Gamepad: left stick + right trigger.
- Steering gets velocity and a little smoothing; the diver rolls and pitches with it.
- All new HUD is kept away from the top panel and the Leave button; checked at phone size (see UI rule).

### The end scene (fix the glow)

- Egg PointLight **3.5 -> 0.9**, range **26 -> 12**, and it fades in over 0.6 s instead of popping on.
- Remove the diver light and the lantern lights during the reveal; the tunnel dims to a calm deep blue.
- Check how bright the egg model itself is (`MonsterModels.buildEgg(..., true)`); if it uses Neon, switch it to a softer emissive plus a rim particle so it does not white out.
- Keep the **short flash** (0.15 s) and the particle shockwave for the "yes" moment, then settle. A gentle slow
  spin, confetti, and the species name. No full-screen bloom.
- Check in Studio with screenshots at the reveal frame (PC and phone) before calling it done.

## VFX (more, and ADHD-friendly)

All client-side, with a **particle budget** (cap counts; fewer on phones via `PerfView.mobile`).

- **Speed lines:** streak particles flying past the camera; density and length scale with speed (huge on boost).
- **FOV kick:** 76 -> 92 on boost, ease back; a slight radial blur feel from the streaks.
- **Camera shake** on hit and on theme change; a slow subtle sway while swimming.
- **Edge flashes:** red on hit, gold on perfect, cyan on a ring.
- **Floating text popups:** `+PERFECT`, `COMBO x3`, `+4 s`, `BOOST!`, with a bounce and fade.
- **Pickup bursts:** sparkle + a small ring where a gem or bubble is collected; the HUD gem counter punches.
- **Life in the tunnel:** schools of glowing fish that scatter, plankton, drifting bubbles, light shafts (cheap beams).
- **Theme change banners** every 3 sections ("KELP FOREST", "CORAL CAVES", "CRYSTAL DEPTHS", "WRECK GRAVEYARD") with a
  colour shift in the ColorCorrection and a whoosh.
- **Progress pops:** "HALFWAY!", "FINAL SPRINT!", with a rumble.
- **Finish:** shockwave ring, confetti, species reveal, score card with stars counting up.

## SFX and music (ElevenLabs, per the asset-tool rule)

Existing slots reused: `Splash`, `Hit`, `Win`, `ZoneChime`, `Coin`. New slots to generate and add to `Config.SOUNDS`:

| Slot | Used for |
|---|---|
| `DiveBoost` | boost start whoosh (with a rising pitch ramp) |
| `DiveRing` | passing a speed ring |
| `DiveGem` | gem pickup (played with a rising pitch per consecutive gem) |
| `DiveAir` | air bubble pickup |
| `DivePerfect` | clean gap, perfect chime |
| `DiveCombo` | combo level up |
| `DiveBonk` | wall hit (stone thud + zap) |
| `DiveCount` / `DiveGo` | 3-2-1 beeps and GO |
| `DiveTheme` | theme change swoosh |
| `DiveSprint` | final sprint riser |
| `DiveMusic` | fast, driving loop (about 140 bpm, about 2:30) that replaces the calm music for the dive; ducks the normal music |

The music speeds up (or gains a layer) in the final sprint.

## Build order

| Step | What | Size |
|---|---|---|
| 1 | **Fix and tune:** solid walls on the server, new length/speed/oxygen numbers, end-scene glow cut | small, do first |
| 2 | **Boost:** meter, button, server speed state, FOV kick, speed lines | medium |
| 3 | **Pickups and combo:** gems, air bubbles, rings, popups, HUD counters, scoring and stars | medium |
| 4 | **Hazard variety:** beams and rock barrage, with fair warning, 3 per theme mix | medium |
| 5 | **Juice pass:** shake, flashes, theme banners, tunnel life, finish celebration | medium |
| 6 | **Audio:** generate and wire the SFX and the dive music, the pitch ladder, the music duck | medium |
| 7 | **Controls:** drag-steer, mobile layout and overlap check, gamepad | small |
| 8 | **Test and tune:** time budget, mobile performance and phone-size screenshots, cooldown (10 min -> about 5 min) | small |

Steps 1-3 alone should already fix "boring, slow, no boost, through the walls". Do those first, then playtest.

## Server and safety notes

- Position, boost meter, pickups, oxygen and rewards stay **server-authoritative** (the client only predicts).
  Pickups are validated by `along` and offset on the server, so the client cannot claim gems it did not touch.
- The server throttles input packets already (45 ms); keep that and add a boost request that the server checks
  against the meter.
- Analytics: add completion time, stars, hits, boost uses, and where players quit (percent along) to see what to tune.
- Hook `MissionService.record(player, "dive", 1)` so the dive can be a daily-quest goal.

## Measure and tune

- Simulate a run in Studio (a script that plays the course at perfect, average and bad skill) and confirm
  the **run time is 1:30-2:30** for all three.
- Phone check: particle count, light count (the dive scene adds point lights), 60 fps target, and no UI overlap at
  375x812 and tablet size.
- Compare the average playtime and dive completions in Analytics a few days after shipping.
