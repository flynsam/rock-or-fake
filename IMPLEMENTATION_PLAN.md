# Implementation plan & status

Full architecture: see the approved "Rock or Fake: Architecture & Phase Plan" doc and `DESIGN_DECISIONS.md`.

| Phase | Scope | Status |
|---|---|---|
| 1 | Foundation | **Done** (2026-12-09) |
| 2 | Specimen generation | **Done** (2026-12-13) |
| 3 | Examination & evidence engine | **Done** (2026-12-13) |
| 4 | Classification, reveal, payouts (100% penalty), reputation, research points | **Done** (2026-12-13) |
| 5 | **Vertical slice** (minimal playable UI) | **Done** (2026-12-13) |
| 6 | Damage system | **Done** (2026-12-13) |
| 7 | **Tool upgrade trees** (U1–U3), EffectiveTool, Savings, Workshop | **Done** (2026-12-13) |
| 8 | Market loop, 3 stages, auctions, market summary + simulation harness & bots | **Done** (2026-12-13) |
| 9 | Tool mastery with research (D15), Workshop mid-market, unlocking new tools | **Done** (2026-12-14) |
| 10 | Perks (GDD §12): offers after a cleared market, 9 perks | **Done** (2026-12-14) |
| 11 | Full UI & presentation (theme, sounds, icons, animations, Collection) | **Done** (2026-12-14) |
| 12 | Balancing pass (first market ~50% for a new player) | **Done** (2026-12-14) |
| 12b | One mastery path per tool with a mastery ceiling (D18) | **Done** (2026-12-14) |
| 13 | New look and animations, twists, orders, Double Down, Daily Dig (v0.13.0) | **Done** (2026-12-23), waiting for Sam's playtest |
| 14 | Next steps after Sam's playtest | Waiting on Sam |

Phase order changed on 2026-12-13 (U6).

## Phase 12: what changed (balancing, v0.12.0)

All changes are data values except one new perk effect kind. Evidence: `BALANCING_NOTES.md`, "Phase 12".

- Flea Market allowance 20 → **30** (time was the bottleneck; at 20 a careful player cleared stage 1 only 23%).
- Auction pool now about 2/3 real (reals weight 3, fakes 1, uncommon doubled), so lots pay back on average.
- Buying allowance: $5, then +$3 each (was $8, +$4).
- Perks retuned so every perk helps and none dominates. Safety First now halves damage *severity*
  (new `PerkEffect.Kind.DAMAGE_SEVERITY_MULTIPLIER`) instead of cutting damage chance (see P12-2).
- Sim: `time_buyer` bot, `--set field=val`, `--force` for perk testing.

## Phase 12: not done (needs Sam)

- Number of upgrade paths per tool: decided, one (D18, v0.12.1). A stronger reason to buy new tools (e.g. fakes only new tools catch) is still open.
- "More testing is worse" is still true for bots (one test beats two). Worth a look after a human playtest.
- Damage still costs a careful player about $150 of value per run.

## Phase 11: what is implemented (GDD §16)

- `UiTheme`: one cozy wood-and-paper theme for every screen (buttons, panels, tabs, progress bar).
- `Sfx`: placeholder sounds synthesised in code (drop, scrape, crack, coin, fine, fanfare, fail, perk, click);
  "Sound: on/off" in the main menu, saved as `settings.master_volume`.
- `ToolIcon`: a drawn icon for every tool on its card (dimmed when locked or worn out).
- Market animations: specimen drops and bounces onto the table, cash counter rolls and flashes green/red,
  profit bar slides, reveal pops in, perk cards pop in, a fade card between markets, RUN COMPLETE / RUN OVER titles.
- Collection screen (main menu): materials discovered (undiscovered stay "???"), specimens identified, tool rack
  (uses, mastery, locked tools), records.
- Perk "Friendly Organiser" (common): buying allowance costs half (Sam's request).
- Tests: `tests/unit/test_presentation.gd`.

## Phase 11: deliberately NOT implemented yet

- Final art, real audio files, music, fonts. The GDD's bottom navigation bar is covered by the main menu
  (Workshop, Collection) and the in-market Workshop button instead of a persistent bar.

## Design change D16-D17 (2026-12-14, v0.10.1)

- `ToolDefinition.copy_price` / `uses_per_copy` replace `test_cost`. `PlayerProfile.tool_stock` (save v3, with
  migration) holds uses left; `RunState.track_durability` + shared stock; `ExaminationService` wears tools
  (`worn_out` error) instead of charging cash. `RunSession.buy_tool_copy`, `buy_allowance`, `allowance_price`;
  `WorkshopService.buy_copy_with_savings`. Ledger types TOOL_PURCHASE and ALLOWANCE_PURCHASE.
- UI: uses left on tool cards, "Buy a copy" in the tool panel, "+1 allowance ($X)" in the top bar,
  Savings copies in the Workshop. Bots buy a copy when their best tool is worn out (they never buy time).

## Phase 10: what is implemented (GDD §12)

- Data: `PerkDefinition` (id, name, description, downside, rarity, playstyle, effects) and `PerkEffect`
  (10 effect kinds); 9 perks in `resources/perks/`. `PerkModifiers` combines a run's perks; `PerkDeck` draws
  offers (3 distinct, none already active, rarity weights 60/25/12/3) from the PERKS random stream.
- Flow: a cleared market that is not the last offers 3 perks; `RunSession.choose_perk` keeps one for the run;
  `start_next_stage` refuses until one is chosen (`perk_not_chosen`). Failed or final markets offer nothing.
- Effects: sale / lucky double / scrap / penalty multipliers (ClassificationService), damage chance and
  destructive test cost (applied to the EffectiveTool, so tool cards show them), a free clue on every 5th
  specimen (no cost, no damage, never blocks a tool), steadier readings on looks already classified this run,
  cheaper auction lots, extra allowance per market.
- UI: perk cards on the market summary (Next market is disabled until you pick), active perks line under the
  table, free-clue and lucky-sale messages, perks listed in the run summary.
- Simulation: bots take a preferred perk (`--perk <id>`) or the first offered.
- Tests: `tests/unit/test_perks.gd` (15) plus updated market-loop and UI tests.

## Phase 10: deliberately NOT implemented yet

- Perk art, animations and sounds (Phase 11). Balancing of perk strength (Phase 12, see BALANCING_NOTES.md).

## Phase 9: what is implemented (D15)

- `WorkshopService` spends **research points**: `buy` (mastery level), `can_unlock` / `unlock` / `locked_tool_ids`
  (new tools). Errors: `insufficient_research`, `already_owned`, `reputation_too_low`.
- `RunSession.buy_upgrade` / `unlock_tool` / `workshop()` and signal `tools_changed`: purchases made during a run
  update the run's tools at once (next test uses the new level; an unlocked tool is usable immediately).
- Workshop screen: research balance, "New tools" unlock buttons, opens on top of the market from a top-bar
  Workshop button and from the end-of-market summary ("Back to market" returns to the same table).
- Mastery trees for the magnifier, UV flashlight and magnet; research prices for every tree (see D15).
- Simulation: campaigns spend research on mastery and unlocks (`--policy spread|focus:<tool>|none`);
  the table reports Research/run.
- Tests: `tests/unit/test_mastery.gd` plus updated Workshop, content and UI tests.

## Phase 9: deliberately NOT implemented yet

- Research branches other than tool mastery (Knowledge, Business, Questionable Techniques): waiting for Sam.
- Anything that spends money outside auctions (rock packages, shop): to be designed with Sam.
- Savings are banked but have no use yet.

## Phase 8: what is implemented

- `RunDefinition` / `StageDefinition` (data): the Flea Market run = 3 stages, targets $300 / $600 / $1000 (D5).
  Cash carries between stages (D3); allowance, free samples, auction board and the stage ledger reset.
  Reaching a stage's target unlocks Leave (D4); a stage with no way left to get a specimen ends by itself
  (cleared if the target is met, otherwise the run fails). `cumulative_targets` switch; the Flea run uses run-profit milestones (D14, approved, v0.8.1).
- `RunSession` drives the whole run: `buy_lot`, `close_market` (end early; below target it fails the run, so a
  player is never stuck with only lots they don't want), `start_next_stage`, signals `stage_started`,
  `auction_board_changed`, `run_ended`. Stage summaries count only their own stage; `RunSummary` covers the run.
- Auctions (GDD §8.2, MVP): 3 lots per stage from the auction pool, each with a preview, the seller's claim
  (always the real specimen of that look, for reals and fakes alike), a seller note picked WITHOUT looking at
  identity, and a price = claimed value × 0.3–0.7. Buying costs the price and 2 allowance; the lot is replaced.
  `AuctionLotView` is player-safe. Auctions use their own random stream, so they never change free samples.
- Savings now bank the RUN's profit at run end (sum of stage profits; never the starting cash).
  Research bonuses per cleared stage; best stage and runs completed recorded.
- Headless simulation (GDD §22): `SimRunner`, `SimStats`, 8 bots (guesser, hasty, careful, thorough,
  destroyer, gentle, free_only, auction_lover) and upgrade campaigns. Bots play only through RunSession and
  decide from the Bayesian odds of the clues they saw (never the hidden truth). Run with
  `scripts_dev/simulate.ps1` / `.sh` (2,000 runs take about 2 minutes). Report: `BALANCING_NOTES.md`.
- UI: stage name and number in the top bar, auction board column, "Close market" with a confirm step,
  stage summary with "Next market", run summary with Savings and auction results. Main menu starts the 3-stage run.
- 20 new tests (192 total): stage flow, cash carry, allowance reset, failure ends the run, full run and Savings,
  per-stage counts, auction costs / rules / prices / claims / safe views, determinism, closing early,
  cumulative targets, simulation reproducibility.

## Phase 8: deliberately NOT implemented yet

- Spending run cash between stages (shop) and buying new tools: Phase 9. Perk choice after a stage: Phase 10.
- Auction balance: in the simulation auctions lose money on average (claimed value × 0.3–0.7 with ~50% fakes).
  They need richer lots (rare specimens) or cheaper prices: Phase 12 / content.
- Seller notes are flavour only (identity-independent). Notes that carry evidence would need to be modelled
  by the evidence engine first.
- The claimed values of some fakes differ from the real thing (e.g. bottle-glass "quartz" is listed at $150 vs
  $120), so a pricey lot can be a hint. Intended as a learnable tell; revisit in Phase 12.

## Phase 7: what is implemented

- Data: `ToolAttribute` (levels, cost = base × 1.65^(level−1)) and `UpgradeEffect` (shared effect kinds:
  allowance saver, free test chance, cost reduction, noise reduction, damage chance / severity reduction,
  peek, finer readout, new reading). Each tool's tree lives on its `ToolDefinition.upgrades`.
- Trees for the four starting tools (names, numbers and milestones from the approved proposal):
  - Screwdriver: Steady Grip (−15% hardness noise/level, L5 5 hardness clues), Fine Tip (3 levels, L3 4 clues),
    Light Touch (−12% damage chance/level, L5 30% peek), Quick Hands (+10% allowance saver/level).
  - Nail: Sharpened Point (−20% noise/level, L3 a third hardness clue), Pocketful of Nails (+20% free test/level),
    Quick Jab (+12% allowance saver/level).
  - Hammer: Balanced Head (−15% heft noise/level, L3 5 heft clues), Controlled Swing (−10% damage chance/level,
    L5 35% chip test), Soft Landing (−15% severity/level), Fast Swing (+8% allowance saver/level).
  - Blade: Thin Shavings, Steady Hand, Quick Scrape, Trained Eye (1 level: new reading, texture under the scrape).
- `EffectiveTool`: a tool's real stats for the run (definition + owned levels). Examination, damage and the
  evidence engine use it. Reliability upgrades create new measurements with less noise / more clue bins,
  and the engine derives honest likelihoods from them, so upgraded readings are more reliable AND the hidden
  odds stay calibrated (tested).
- Upgrade rolls (allowance saver, free test, peek) use their own random stream (`upgrades`), so they never
  shift clues or damage.
- Savings: a market's profit (if positive) is banked when it ends, won or lost. `WorkshopService` buys levels.
  Levels are a snapshot at run start; purchases apply from the next run.
- Save format v2 (savings, tool_levels) with automatic v1 → v2 migration and validation of bad entries.
- UI: Workshop screen (main menu and end-of-market summary), ★ level on tool cards, upgrade effects in the tool
  details, messages when a test was free / used no allowance / peeked, Savings in the summary and menu.
- 28 new tests (172 total). Key ones: misread rate falls with each level (nail, screwdriver, hammer); one-test
  call accuracy rises (screwdriver 83% → 87%, nail 77% → 82%); calibration holds with every tool maxed; no maxed
  tool removes all doubt; chance effects match their odds; Workshop rules; save migration.

## Phase 7: deliberately NOT implemented yet

- Trees for magnifying glass, UV flashlight and magnet: they can't be bought until Phase 9, so their trees are
  designed and added with tool purchasing. (Magnet "weak vs strong" also needs a magnetism-strength property.)
- Spending run cash between markets (needs the multi-market run, Phase 8). Today the Workshop spends Savings.
- Upgrade prices are the proposal's starting numbers; tuning is Phase 12 with the simulation (Phase 8).

## Phase 6: what is implemented

- `DamageSystem` (RefCounted, own DAMAGE random stream): chance = tool probability × material fragility;
  severity = tool severity × material severity_multiplier × (1 ± `severity_variance`, default 0.3).
  Real and fake use the same severity (D13). Non-destructive tools never roll.
- Damage is rolled before readings. Damage-gated readings now work: the screwdriver's coating check and the
  hammer's fracture reading appear only on a use that damaged the specimen.
- Condition 0 = destroyed: can't be examined, can still be classified, sells / scraps for $0.
  Damage changes condition only, never identity or material.
- The repeat rule now matters: a tool is usable again after ANOTHER tool damaged the specimen.
- `DamageEvent` (player-safe) in the examine result; `RunSession.specimen_damaged` signal.
- Bookkeeping: damaged / destroyed counts and sale value lost on real specimens, shown on the reveal and in
  the market summary (computed at classification, so nothing hidden leaks early).
- UI: condition % with a word (Pristine, Scuffed, Chipped, Cracked, Badly damaged, Destroyed), damage
  chance on tool cards, a shake and message on damage, cracks / shards on the specimen art.
- 13 new tests (144 total), including the GDD damage tests and a check that condition lost does not
  predict identity.

## Phase 6: deliberately NOT implemented yet

- Perk "reduce destructive damage by 30%" and Destroyer bonuses (Phase 10); tool upgrades that lower damage
  (Phase 7).
- Damage animations beyond a shake (Phase 11).

## Phase 5: what is implemented

- **Playable**: Main menu → New run → one Flea Market → summary → Play again / Main menu.
- `RunSession` (RefCounted): the single command API the UI uses (`acquire_free_sample`, `examine`, `classify`,
  `leave_market`) plus signals (cash, allowance, profit, specimen acquired, examination completed, classified,
  target reached, market ended). The UI never touches services or hidden data directly.
- Market rules for the slice: free samples cost allowance; reaching the target unlocks Leave (D4); the market ends
  automatically when nothing is on the table and either allowance can't pay for another sample or the free-sample
  cap (10) is reached. A specimen already on the table can always be classified, even at 0 allowance.
- `MarketSummary`: profit, target, success, reason, correct / false counts, research and reputation earned.
  On success: market-completion research (+15, +10 if profit ≥ 150% of target), best stage recorded.
- `ToolView`: player-safe tool card data (name, costs, usable now, why not).
- `GameManager` app states (BOOTING / MENU / IN_MARKET); the profile is **saved when a market ends**.
- Market screen: top bar (cash, allowance, profit vs target), specimen art, clue cards, tool cards
  (select, then "Use tool"), CERTIFY / REJECT, reveal overlay, end-of-market summary.
- Debug scene is still reachable from the main menu in debug builds only (Esc returns).
- 17 new tests (131 total): session rules, auto-end paths, zero-allowance decision, determinism by seed,
  a full scripted playthrough, save at market end, and a UI smoke test that plays a market through MarketScreen.

## Phase 5: deliberately NOT implemented yet

- ~~Damage~~ done in Phase 6.
- Tool upgrades, Savings, Workshop (Phase 7). Leftover cash is not kept between runs yet.
- Auctions, stages 2–3, multi-market run (Phase 8). The slice is one Flea Market.
- Buying tools, research spending, perks (Phases 9–10). Art, audio and polish are placeholders-free but minimal
  (shapes and text), full UI comes in Phase 11.

## Phase 4: what is implemented

- `ClassificationService`: CERTIFY / REJECT, immediate reveal and settlement (CLASSIFIED → SOLD, D8).
  Real + ROCK → sale = value × condition; fake + FAKE → scrap × condition; fake + ROCK → penalty = market rate
  (100%, U4) × claimed value, may create debt (D11); real + FAKE → $0.
- `EconomyService.pay_out` / `apply_penalty`; every cash change is in the ledger, market profit = ledger.
- Reputation from market data (+1 / −3 / −1), floored at 0 (D6). Research: +1 correct, +10 rare (correct),
  +5 first discovery of a material (on any reveal, once per material ever). Collection counts correct IDs.
  Permanent rewards are written to the profile immediately, so they survive a failed run.
- `RevealResult`: the only object that carries identity to the UI, created only after the decision.
- Data: `rules/progression_rules.tres` (GDD research values), `rules/reveal_lines.tres` (funny lines per outcome).
- Debug scene: CERTIFY / REJECT with reveal, using a scratch copy of the profile (your real save is untouched).
- 15 new tests (114 total).

## Phase 4: deliberately NOT implemented yet

- Market-completion research bonuses (+15, +10, +40) need the market loop (Phase 8); values are in data already.
- Saving at checkpoints (run end / workshop) comes with the market loop. Classification only updates the profile
  object.

## Phase 3: what is implemented

- `RunState` (cash, allowance, owned-tool snapshot, ledger, test count) and `Ledger`/`LedgerEntry`;
  profit is always computed from the ledger.
- `EconomyService.pay_cost`: every cost goes through it and lands in the ledger; spending needs enough cash (D11).
- `ExaminationService`: checks tool exists and is owned, specimen is on the table and not destroyed, the repeat rule
  (same tool blocked until the specimen changes, D9), cash and allowance. Then it charges, records an
  `ExaminationRecord` and returns only player-safe data (clues, costs). A failed check changes nothing.
- `EvidenceEngine`:
  - observations come from the specimen's rolled hidden properties through the tool's resolution and noise
    (observation random stream), then mapped to a qualitative clue bin;
  - likelihoods P(clue | material, tool) are derived from the material data and the tool's resolution/noise
    (no hand-written probability tables);
  - posterior over candidate materials from the market prior → hidden P(REAL);
  - correlated evidence: per evidence group only the most informative measurement counts (expected information
    under the prior, which never depends on the outcome), so nail + screwdriver count once and the better one wins.
- Each specimen gets its prior from the pool it was generated from. `SpecimenView` now carries clue texts and the
  list of tools used; it never carries probabilities or raw readings.
- Validator also rejects clue text that names a material.
- Debug scene: examine the current specimen with any owned tool on a $100 / 20-allowance test run, see clues,
  cash, allowance and ledger profit; with the developer toggle, see hidden P(REAL) and top candidate materials.
- 24 new tests (99 total), including: costs/ledger, every tool's properties, results match real properties,
  invalid uses rejected with no side effects, repeat rule, ordered history, safe payloads, likelihoods are
  distributions and match simulation, exact Bayes check, correlated tests not double counted, and a
  **calibration test**: across 6,000 generated specimens, specimens rated ~p% real really are real ~p% of the time.
  Another test proves no Gen 1-2 tool removes all doubt.

## Phase 3: deliberately NOT implemented yet

- Damage rolls (Phase 6). Measurements that need damage (screwdriver coating check, hammer fracture) are never
  observed until then; both tools still give their always-on reading (hardness, heft).
- Classification payouts, reveal and rewards (Phase 4). Market/run flow and signals on a RunSession (Phase 5/7).
- Tool cards for real UI (Phase 5).

## Phase 2: what is implemented

- `SpecimenGenerator` (one per run): weighted picks from a market's `free_pool` / `auction_pool`
  (effective weight = specimen `generation_weight` × pool entry `weight`), instances created through the run's single
  `SpecimenFactory` so ids are unique across the whole run.
- Free samples use the GENERATION random stream, auction lots the AUCTION stream: auctions never change which free
  samples appear, and a seed reproduces a run exactly.
- Free samples come out GENERATED, auction lots LISTED (identity and exact value still hidden).
- Hidden priors derived from the same weights: `identity_prior()` (P(REAL)), `material_prior()` (start belief for the
  Phase 3 evidence engine), `definition_probabilities()`.
- Debug scene: "Generate free sample", "Generate auction lot" and "New run seed" use the real generator.
- 19 new tests (75 total): frequencies vs weights, rarity bias at auction, market weight changes, zero/empty pools,
  prior vs observed frequency, determinism, stream independence, unique ids, valid rolls, identity unchanged by
  classification, and that the public view gives no way to tell real from fake for any appearance.

## Phase 2: deliberately NOT implemented yet

- Auction prices, seller descriptions/claimed material, lot refreshing (Phase 7). Lots are only generated.
- Market modifiers that change weights (e.g. Tourist Market "fakes look more realistic"): later, data-driven.
- Acquisition bookkeeping (cost, allowance) is the market loop's job (Phase 7).

## Phase 1: deliberately NOT implemented yet

- ~~Weighted generation from market pools~~ done in Phase 2.
- Any examination, clue generation or probability engine (Phase 3). Tool resources are validated data only.
- Money, ledger, reveal, rewards (Phase 4). `record_classification` only stores the decision and changes state.
- Damage rolls (Phase 6). `reduce_condition` exists and is tested; nothing calls it in gameplay yet.
- Market loop, auctions, run structure, shop, perks, research tree, real UI, audio, simulation.
- `GameManager` has no run flow yet.

## Known issues / notes

- Exports must exclude `tests/*` and `addons/gut/*` (to set up when an export preset is created).
- Debug scene is developer-only (main menu button in debug builds).
