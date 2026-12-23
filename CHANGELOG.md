# Changelog

## 0.14.0 (2026-12-23): tuned for fun

- **Field guide:** the tool panel shows what the selected tool should do to the real mineral. Fakes you have caught
  are added with their own readings, so clues can be compared instead of guessed at.
- **Proof reward:** a fake you tested before rejecting pays a reward, $10 to $35, growing with your streak.
- Market goals are now $350 / $750 / $1200 run profit (were $300 / $600 / $1000). Daily Dig target $400 (was $350).
- The end of a run says how much research is missing for the next tool.
- Simulation: two person-like bots, `newcomer` and `guide_reader`. 265 tests.

## 0.13.0 (2026-12-23): new look, 3D rocks, daily dig

- New look: a market stall that moves from morning to evening, paper cards, a cork auction board, a tool pegboard
  and a 3D title. Every screen restyled.
- Rocks are 3D and can be dragged around. Damage shows as chips, cracks and finally rubble.
- Every tool has its own animation; the clue and the damage appear when the tool lands.
- CERTIFY and REJECT stamp the rock before the reveal. New reveal, summary and market-change animations, more sounds.
- Pebble, a talking pebble, replaces the status line and teaches the basics in a player's first two runs.
- New: market twists (from market 2), customer orders, hot streaks with Double Down chips (from market 2),
  and the Daily Dig with a result you can copy and share.
- Keyboard: Space (sample / continue), 1-7 (tools), E (use), C (certify), X (reject), D (Double Down).
- 259 tests.

## 0.12.2 (2026-12-14): fairer hidden odds

- Fixed: the hidden odds were slightly off (up to ~6 points) when combining tools like the nail and hammer.
  Whether a test chips a specimen, and how badly, depends on the material; the engine now counts that.
- 237 tests.

## 0.12.1 (2026-12-14): one mastery path per tool (D18)

- Every tool now has a single Mastery path (5 levels) instead of 2-4 separate paths.
- Level 5 is the mastery ceiling: readings get steadier, but never perfectly reliable.
- Old saves: all research spent on the old upgrade paths is refunded (save format v4).
- Workshop shows "Mastered" and explains the ceiling. 233 tests.

## 0.12.0 (2026-12-14): Phase 12, balancing

- First market is easier: 30 allowance (was 20). Aimed at about a 50% first-market win for a new player.
- Auction lots are now mostly real and pay back on average. Buying time: $5, +$3 each (was $8, +$4).
- Perks retuned so each one helps: Greedy Hands 1.5x sales (penalty still 2x), Lucky Pebble 25%,
  Fake Enthusiast 6x scrap, Suspicious Eyes every 3rd specimen, Grandpa's Notebook 60%, Haggler 40% off.
- Safety First now halves how much damage a hit does (it used to make hits rarer, which hid clues).
- Simulation: time_buyer bot, `--set` and `--force` options. 232 tests.

## 0.11.0 (2026-12-14): Phase 11, UI and presentation

- Shared cozy theme, drawn tool icons, placeholder sound effects with an on/off switch.
- Animations: specimen drop, rolling cash counter, profit bar, reveal pop, perk cards, market transition.
- New Collection & records screen. RUN COMPLETE / RUN OVER endings.
- New perk: Friendly Organiser (buying allowance costs half). 231 tests.

## 0.10.1 (2026-12-14): tool durability and buying time (D16, D17)

- Tools cost nothing per use; each use wears 1 durability. Buy copies with cash (or Savings in the Workshop);
  copies stack and carry over between runs. Tools work while you're in debt.
- Buy +1 allowance during a market for $8, +$4 more each time.
- Mastery and Demolition Discount now act on wear. Save format v3 (old saves get starter copies). 224 tests.

## 0.10.0 (2026-12-14): Phase 10, perks

- After each cleared market (except the last), choose 1 of 3 perks for the rest of the run.
- 9 perks: the GDD's Lucky Pebble, Suspicious Eyes, Safety First, Fake Enthusiast, Grandpa's Notebook,
  Greedy Hands, plus Haggler, Demolition Discount and the legendary Research Grant.
- Rarity-weighted offers, downsides shown on the card, active perks shown in the market.
- Sim bots pick perks (`--perk <id>`). 216 tests.

## 0.9.0 (2026-12-14): Phase 9, tool mastery with research (D15)

- Tool upgrades are now tool mastery, paid with research points (4, 6, 9, 14, 20 per level).
- The Workshop opens any time, also in the middle of a market; new levels apply to the next test.
- Unlock the Magnifying Glass (30), UV Flashlight (40) and Fridge Magnet (60) with research; each has its own mastery tree.
- Money is for specimens only; Savings are still banked but no longer spent.
- Simulation campaigns spend research; report shows Research/run. 201 tests.

## 0.8.1 (2026-12-13): run-profit milestones (D14)

- Flea Market run targets are now run-profit milestones ($300 / $600 / $1000 total), approved by Sam.
- HUD shows "Run profit $X / $milestone"; stage start and summary say how much is still missing.
- `RunSession.run_profit()`, `stage_goal()`, `uses_milestones()`. Simulator gains `--per-stage`.
- 193 tests.

## 0.8.0 (2026-12-13): Phase 8, market loop, auctions, simulation

- 3-stage Flea Market run with cash carried between markets and per-market targets.
- Auction board: claimed specimen, seller note, price; buying costs cash and 2 allowance.
- Close market early; stage and run summaries; Savings banked at the end of the run.
- Headless simulation with 8 bot players and upgrade campaigns. 20 new tests (192 total).

## 0.7.0 (2026-12-13): Phase 7, tool upgrade trees

- Each starting tool has its own upgrade tree (3-4 attributes, up to 5 levels, milestones).
- Upgrades make readings more reliable (less noise, more detailed clues), gentler, cheaper or faster.
- Savings: market profit is banked for the Workshop; new Workshop screen.
- Save format v2 with automatic migration. 28 new tests (172 total).

## 0.6.0 (2026-12-13): Phase 6, damage

- Destructive tools can damage specimens; condition lowers sale and scrap value; condition 0 destroys.
- Screwdriver coating and hammer fracture readings now appear when a test damages the specimen.
- D13: real and fake take the same damage (approved), so damage amount is not a giveaway.
- Damage shown in the market screen, reveal and summary. 13 new tests (144 total).

## 0.5.0 (2026-12-13): Phase 5, vertical slice

- First playable loop: main menu, one Flea Market with free samples, tool tests, CERTIFY / REJECT, reveal, summary.
- `RunSession` command API with signals; `MarketSummary`; `ToolView`; GameManager app states.
- Profile saved at market end; market-completion research bonuses applied.
- 17 new tests (131 total), including a full UI playthrough.

## 0.4.0 (2026-12-13): Phase 4, classification & payouts + design changes U1–U6
- Approved design changes U1–U6 recorded (tool upgrade trees, Savings, 100% false-certification penalty, new
  phase order). Flea Market penalty now 100%.
- ClassificationService, RevealResult, payouts / scrap / penalties through the ledger.
- Reputation, research points, material discoveries, collection.
- Progression rules and reveal lines as data.
- Debug scene can certify / reject. 114 tests.

## 0.3.0 (2026-12-13): Phase 3, examination & evidence
- RunState, Ledger, EconomyService.pay_cost.
- ExaminationService with ownership, cash, allowance, state and repeat-test rules.
- EvidenceEngine: real-property observations → qualitative clues; derived likelihoods; hidden posterior over
  materials; correlated-evidence rule per evidence group.
- SpecimenView shows clues and tools used. Validator rejects clues naming a material.
- Debug scene can examine specimens. 99 tests.

## 0.2.0 (2026-12-13): Phase 2, specimen generation
- `SpecimenGenerator`: weighted free/auction pools, run-wide unique ids, separate random streams.
- Hidden REAL/FAKE and material priors derived from pool weights.
- `SpecimenFactory.create` can roll with a supplied random stream.
- Debug scene generates real Flea Market samples and auction lots with a visible run seed.
- 75 tests.

## 0.1.0 (2026-12-09): Phase 1, foundation
- Project skeleton, autoloads, enums, seeded RNG streams.
- Data-driven definitions + validator; starter content (12 specimens, 7 tools, Flea Market).
- Specimen instance / factory / public view with hidden-data separation.
- Permanent profile with versioned JSON saves, backup and recovery.
- Developer debug scene.
- GUT 9.7.0 test suite (56 tests).
