# Fish and Merge Sea Animals: the redo

Decided with the user (2026-12-13):
- Catch monsters by firing a **net cannon** from your ship's bow into one shared sea lane where monsters leap out of the water. A hit nets the monster and it reels onto your ship.
- **Battles and fusing stay.** Caught monsters live in ship nests, fight waves for coins and fuse like now.
- **No eggs, no rods** (winch, Deep Rod, Abyss Rod, hatching, egg pedestals all go).
- **One fixed ship per player** (no raft to Flagship stages). 6 ships side by side at the pier, bows facing the lane.
- **UI: the cake game kit, recoloured for the sea** (blues, teals, sand, coral).
- **Island extras scrapped for now:** Cave Rush, crates, missions, lighthouse, digging, minigames, old vendors.
- Island keeps only 4 vendors: **UPGRADES** (cannon), **RANK UP**, **QUESTS**, **SELL**, plus **leaderboards**.
- Rarity set reused: 1-6 stars (Common to Divine), Golden and Rainbow variants, elements.

## Change (user, 2026-12-13): no ships, cliff plots with water pens
- **The ships go.** Like the cake game's bakery plots: 6 plots side by side on a sea cliff, facing the lane below.
- **Each plot has a pen filled with water**; your monsters swim in it (replaces the ship nests).
- **The cliff edge is your cannon spot.** You carry a **mini cannon holstered on your back**; walk to your cliff edge and it comes off your back and animates into the big net cannon, then you aim and fire into the lane as now.
- Not decided yet (defaults until the user says): the mini cannon is only carried (fires only at the cliff); battles keep one arena per plot behind the cliffs; fusing happens in the pen.

## The lane and biomes
The lane runs straight out from the bows. It is split into bands, nearest first, reusing the old fishing zones:
Sunny Shallows, Kelp Forest, Coral Reef, Shipwreck Graveyard, Glimmer Lagoon, Frost Kelp, Thunder Reef, Ghost Fleet, Lava Vents, Crystal Caves, Storm Deep, Ember Trench, Midnight Zone, Maw's Doorstep.
- Each band has its own water colour, props and species pool (by element), and rarer star odds the further out it is.
- **Rank** sets the furthest band your cannon can reach (like the cake game's rank cap on biomes).
- **Cannon upgrades** (coins): Range power inside the rank cap, Reload speed, Net size (hit radius), Net Luck (star odds).
- Monsters are server-spawned on a shared seeded timeline, so every player sees the same leaps. First net to land claims it; the server checks range, reload and the hit.

## Stages (check in with the user after each)
1. **Data and Config.** BIOMES (lane bands), CANNON upgrades, RANKS, QUEST_POOL, leaderboard stores. Remove egg and rod config. DataService migration: keep monsters, coins and nests; turn held eggs into coins; drop ship stage.
2. **UI kit port** from `G:\Projects\CODES\1game`: UI, Icons, Juice, Layout, Glyphs, InputMode, Gamepad (client), Fonts, Format (shared), plus UI_TEX, UI_ICONS, UI_ICON_ALIAS, STUD_TEXTURE, VFX, SOUNDS. Recolour `UI.Colors`, menu body and title colours.
3. **World.** Clean island, pier, 6 ships in a line (one fixed hull with nests and a bow cannon), the lane with its bands, 4 vendor stalls, leaderboards. Each ship's battle arena moves astern so the lane stays clear.
4. **Net cannon.** Server: LaneService (spawns, claims, rolls species/stars/variant from band + luck). Client: man the bow cannon, aim (mouse, touch drag, gamepad stick), power or range arc, FIRE, net flight, reel-in, reveal card, monster lands in a nest.
   - **Cool cannons (user, 2026-12-13):** Blender-built cannon models in tiers; the cannon on your bow changes look as you upgrade it (tier from total upgrade levels). Each tier has its own firing SFX (ElevenLabs) plus muzzle smoke and recoil.
   - **Slow-mo luck dice like the cake game:** on a good shot the net slows down mid-air, the camera eases in and your luck dice roll up on screen (port the cake game's dice from 1game `Feast` and Config "Dice and roll maths"), then time speeds back up and the net lands. The dice feed the star roll.
5. **HUD and menus in the kit.** Wallet, NEXT band progress bar, side menu (STORE, MONSTERS, INDEX, QUESTS, SETTINGS), big action button (GO TO CANNON / FIRE! / BATTLE), store, inventory, upgrades, rank up, quests, sell.
6. **Retention and polish.** Daily, invite, offline coins, codes, sounds, juice, reveal moments, admin panel.

Files mostly replaced: Hud, Menus, UI, WorldBuilder (island part), FarmService (egg and rod parts), CrateService, CaveDive*, Lighthouse*, Mission*, MiniGame*, Dig*, FishingDive*, Travel, VendorMarks.
New: LaneService (server), NetCannon and LaneView (client), QuestService, RankService (or ShopService handlers).
