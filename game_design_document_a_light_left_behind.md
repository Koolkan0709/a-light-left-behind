# Game Design Document — A Light Left Behind (Part 1)

## 1. Project Overview & Pillars
- **Part 1 Title (V1):** *A Light Left Behind*
- **Part 2 Title (Prequel):** *The Arcane Elixir*
- **Series / Franchise Prefix:** TBD *(keeping the two titles separate for now)*
- **Genre:** 2D Side-View Action-Platformer **Mini-Vania**
- **Perspective:** 2D Side-Scroller
- **Art Style:** Pixel Art *(prototype phase: colored rectangles first)*
- **Player Mode:** Single-Player
- **Target Platform:** PC / Laptop (initial release on itch.io)
- **Target Scope:** 1–3 months for a tight, playable 6–8 room experience
- **Core Vibe:** Dark, tragic, atmospheric (*Hollow Knight*–style tight movement & combat feel)

## 2. Tech Stack
- **Engine:** Godot 4.8 (GDScript recommended)
- **Version Control:** Git + GitHub / GitHub Desktop
- **Art (Phase 2, after prototype):** Pixelorama (free) or Aseprite ($19.99)
- **Audio (Phase 2, after prototype):** Audacity + free Foley/SFX packs; Waveform Free / LMMS / Bosca Ceoil Blue (TBD based on final mood)

## 3. Story & World Concept

### Part 1 — *A Light Left Behind* (Primary Game / V1): The Rescue
- Set years after the prequel events.
- The **younger brother** journeys into the sealed complex to rescue his older brother, believing he is imprisoned behind a monstrous guardian.
- Aware of the monster's dark power, the younger brother obtains a **counter-item** specifically to survive and fight against it.
- Along the way, he discovers and wields **weapons originally owned by the older brother** (the prequel hero).
- After a desperate fight, he defeats the monster—which has been silent and completely unrecognizable after years under the dark power's control.
- **No explicit reveal in Part 1:** The twist is held back for Part 2 (*The Arcane Elixir*). Part 1 still lands with bittersweet closure on its own (believing he was too late or something went terribly wrong) while planting subtle foreshadowing clues (stuttering suppression, familiar weapons, lingering absence).

### Part 2 — *The Arcane Elixir* (Prequel): The Fall & The Grand Reveal
- The **older brother** fights through everyone in his path on a desperate quest to save a loved one by obtaining a powerful item.
- To survive, he accepts a dark power as an upgrade—making him relentless and unstoppable.
- He reaches the item heavily wounded but determined, only to realize:
  1. The dark power had subtly taken control of him.
  2. He killed innocent people along the way.
  3. Obtaining the item would allow the power to dominate all life on Earth in a super-controlled dystopian world.
- He attempts to end his own life to stop it *(exact method/scene TBD)*, but the dark power refuses to let him die.
- Unable to destroy himself, he seals himself away from the world. Over the years, the dark power takes the front seat, strips away his voice, and twists him beyond recognition.
- **The Grand Reveal (Heartbreaking Ending):** *The Arcane Elixir* connects straight back into *A Light Left Behind*, revealing that the monster the younger brother killed **was the older brother all along**.

### Narrative Open Questions (TBD)
- [ ] **Franchise prefix (optional):** Keep *A Light Left Behind* and *The Arcane Elixir* completely separate, or introduce a shared `ABC:` prefix later?
- [ ] **Part 1 ending beat:** What happens right after the boss dies so *A Light Left Behind* feels satisfying without spoiling the Part 2 twist?
- [ ] **The brother's counter-item:** What is it, where does he find it, and what does it look like when it cracks?
- [ ] **World specifics:** Name/nature of the loved one, what *The Arcane Elixir* specifically refers to (the cure, the dark upgrade, or the world-control item), the dark power, and what the "innocent lives" were (guards, villagers, monks, etc.).
- [ ] **Self-destruction attempt (Part 2):** How he tries to end his vessel and how the dark power stops him (e.g., regenerating, locking his limbs, hijacking control).
- [ ] **Setting aesthetic:** What the sealed complex looks like (ruined fortress, sunken sanctum, decaying lab-temple, etc.).

## 4. Core Player Actions & Progression

### Base Controls (Available from Start)
1. **Move** — Left/right horizontal movement with tight acceleration and stop.
2. **Jump** — Variable jump height (tap for short hop, hold for full jump) + coyote time.
3. **Crouch** — Lowers hitbox (duck under attacks/low ceilings; can pair with stealth/drop-through platforms later if needed).
4. **Light Attack** — Fast melee strike, low commitment, quick recovery.
5. **Heavy Attack** — Slower, high-damage melee strike with stronger knockback (good for staggering or breaking armored foes/cracked barriers).

### Unlockable Abilities & Gear (Mini-Vania Progression Gates)
6. **Roll (Unlockable)** — Grounded dodge with brief invincibility frames (*i-frames*) to slip *through* attacks and under low hazards.
7. **Second Jump / Double Jump (Unlockable)** — Reaches high ledges and vertical shafts.
8. **Dash (Unlockable)** — Fast horizontal burst (including mid-air) to cross wide chasms.
9. **Inherited Weapons (Pickup)** — Weapons originally owned by the older brother (prequel hero).
10. **Dark-Power Counter-Item (Pickup)** — Item the younger brother acquires specifically to withstand/fight the monster's dark power.

### Ability Scope Notes
- *Keep Roll and Dash distinct:* Roll = grounded *i-frame* dodge through danger; Dash = fast mid-air horizontal gap-closer.
- *Prototype first:* Build **Move, Jump, Crouch, Light Attack, Heavy Attack** with colored rectangles before coding unlockables.
- *Optional Hollow Knight–style addition (Stretch):* Downward aerial slash ("pogo") off enemies/spikes.

## 5. World, Enemies & Boss Design

### Target Map Size (V1)
- 6–8 interconnected rooms looping around 1–2 locked paths (gated by Dash or Double Jump), plus tucked-away rooms for the inherited weapon(s) and counter-item.

### Regular Enemies (To Fill In)
- **Enemy 1 (TBD):** Ground patroller / basic melee
- **Enemy 2 (TBD):** Mobile chaser or jumper
- **Enemy 3 (TBD):** Ranged or heavy/shielded enemy *(teaches Light vs. Heavy Attack or Roll)*

### Final Boss — "The Guardian" (Secretly the Older Brother)
- **Appearance & Voice:** Silent and completely unrecognizable—years of containment let the dark power take the front seat and lock his voice away.
- **Standard Attacks:** 2–3 readable, telegraphed attacks.
- **FPS / Stutter Suppression Mechanic:** As the fight goes on, the boss deliberately loses animation FPS and slows his swings—showing the older brother fighting from the inside to suppress attacks and create openings.
- **Signature Untelegraphed Attack ("True Potential" Surge — LOCKED):**
  - Triggers **once** as a scripted beat at ~50% boss HP.
  - **Framerate contrast:** The boss abruptly snaps out of his choppy stutter to full, razor-smooth FPS for one instant, **zero-wind-up / untelegraphed** strike—then crashes straight back down into heavy stuttering as the older brother forces it back under control.
  - **Scripted 1-HP / Counter-Item Break:** Cracks/shatters the younger brother's counter-item, knocks the player back, and caps damage so the player survives at **1 HP** instead of dying.
  - *Design payoff:* Shows the dark power's terrifying raw potential, gives the counter-item a direct story payoff, feels fair rather than cheap, and keeps the player on edge for the rest of the fight.

## 6. Hard Development Rules (Anti-Burnout)
- **Greybox first:** Use plain colored rectangles until core movement, combat, and the boss room are playable start-to-finish.
- **No scope creep in V1:** Keep Part 2 (*The Arcane Elixir*) scenes, extra biomes, and lore encyclopedias in a separate note instead of building them now.
- **Commit often:** Back up working milestones to Git every session.

## 7. Immediate Milestones
- [x] **Step 1:** Locked direction — **Part 1** (*A Light Left Behind*) Mini-Vania (younger brother's rescue, reveal held for Part 2 *The Arcane Elixir*) + scripted 1-HP counter-item break.
- [x] **Step 2:** Install Godot 4.8 and Git (+ GitHub Desktop).
- [ ] **Step 3:** Create project folder, add this `GDD.md`, initialize Git repo with Godot `.gitignore`, configure pixel-art base resolution + nearest-neighbor filter.
- [ ] **Step 4:** Complete one short beginner Godot 2D walkthrough (scenes, nodes, scripts, signals, `delta`).
- [ ] **Step 5:** Build the "Moving Box" prototype (Move, Jump + coyote time, Crouch, Light/Heavy attack hitboxes vs. dummy box).