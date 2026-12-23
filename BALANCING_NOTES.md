# Balancing notes

All values live in `resources/`. Phase 12 (2026-12-14) did the first tuning pass with the headless simulation; see "Phase 12" below.

## v0.14 tuning (2026-12-23)

Found by playing rocks through the real screen from the clues alone:

1. Nothing told the player what a real mineral should do, so clues could not be judged.
2. Catching a fake, the point of the game, paid $3-$8.
3. A player making nearly every call right could still fail market 1 on a run of fakes.

Person-like bots do not see the odds: `newcomer` goes by gut feeling, `guide_reader` compares clues with the guide.
Both do 2 random tests per rock. Stage 1 / 2 / 3 cleared, 400-500 runs:

| Bot | v0.13 | v0.14 |
|---|---|---|
| newcomer | 57 / 42 / 31 | 67 / 51 / 40 |
| guide_reader | 69 / 61 / 49 (guide, old values) | 82 / 75 / 67 |
| hasty | 74 / 65 / 58 | 81 / 71 / 68 |
| careful | 67 / 57 / 49 | 79 / 69 / 64 |
| guesser (never tests) | 32 / 18 / 11 | 24 / 10 / 5 |

- Testing now clearly beats guessing. Bots play more evenly than people, so expect lower numbers from real players.
- If it is too easy, 400 / 850 / 1350 gave newcomer 57 / 40 / 28 and guide_reader 74 / 62 / 50.
- Daily Dig, target $400: newcomer 66, guide_reader 79, hasty 79.
- Bots cannot tell whether it is fun. That still needs people.

## v0.13 additions (2026-12-23)

1000 runs per bot, stage 1 / 2 / 3 cleared:

| Bot | v0.12.2 | v0.13.0 |
|---|---|---|
| guesser | 31 / 15 / 7 | 35 / 21 / 12 |
| hasty | 72 / 59 / 44 | 73 / 66 / 60 |
| careful | 62 / 45 / 26 | 64 / 54 / 46 |
| time_buyer | 62 / 45 / 26 | 63 / 54 / 45 |
| thorough | 12 / 2 / 0 | 14 / 6 / 2 |
| auction_lover | 9 / 2 / 1 | 11 / 5 / 4 |
| destroyer | 55 / 35 / 19 | 57 / 47 / 35 |

- Market 1 is about where it was. **Markets 2 and 3 are easier**, mostly because of Double Down chips
  (twists and orders are close to neutral). To undo: raise the $600 / $1000 milestones, or `streak_per_chip`.
- A first version with a chip per 4 calls from market 1 was too strong (hasty 83 / 78 / 72) and was cut back.
- Daily Dig, target $350, 800 runs: guesser 31, hasty 75, careful 67, thorough 14.
- Not measured: how the additions feel to a person. Needs a playtest.

## Phase 12 balancing (2026-12-14, v0.12.0)

Target from Sam: a new player clears the first market about half the time. The bots know the exact odds of every
clue, so a bot at 60-70% should feel like roughly 50% for a person.

**Before** (allowance 20): careful bot cleared stage 1 in 23%, hasty 55%. Auctions lost $8-$29 per lot.

| Change | Why |
|---|---|
| Allowance 20 → 30 | Running out of time was the main reason markets failed (25: careful 40%; 30: careful 58%). |
| Auction pool ~2/3 real | Pool was 40% real, so a lot was a coin flip at a premium price. Now +$10-$23 per lot. |
| Buy time $5, +$3 each | Bot that buys time does the same as one that doesn't: a safety valve, not a strategy. |
| Perks retuned | See table. |

**After** (400 runs each, stage 1 / 2 / 3 cleared):

| Bot | Result | Note |
|---|---|---|
| guesser (no tests) | 31 / 16 / 7 | guessing is not enough |
| hasty (1 test) | 71 / 57 / 41 | best plain strategy |
| careful (2 tests) | 59 / 45 / 25 | |
| time_buyer | 60 / 46 / 25 | |
| thorough (4 tests) | 11 / 2 / 0 | testing everything runs out of time |
| auction_lover | 9 / 1 / 0 | spends time on lots before samples |

**Perks, forced pick, careful bot** (baseline 59 / 41 / 19 before the retune; stages 2/3 shown):
Greedy Hands 51/34 (was 55/45, dominant), Fake Enthusiast 52/29, Lucky Pebble 45/26, Research Grant 44/26,
Suspicious Eyes 45/25, Safety First 45/25 (was 15 at stage 3: worse than no perk), Grandpa's Notebook 41/23,
Haggler 38/19 (the careful bot rarely bids; better for auction players). Every perk now helps.

**Mastery climb** (careful bot, 30 players x 8 runs, research spread over tools): stage 1 clears 50% → 87%,
full run 33% → 77%, damage loss $112 → $61 per run. Upgrades are now clearly felt.

**Still open:** one test beats two for bots (time is precious); damage costs ~$150 per run for careful play;
human playtest needed to confirm the ~50% feel.

## One mastery path (D18, v0.12.1)

Sam chose one path per tool plus a mastery ceiling. Campaign, careful bot, 40 players x 10 runs: stage 1 clears
53% (run 1) → 68% (run 3) → 85% (run 4) and then holds around 80-85%; full run 30% → about 70%. The plateau from about
run 8 is the ceiling at work. A full set of 4 starter masteries costs about 500 research, roughly 8-10 runs.

**Fixed in 0.12.2 (was a known issue):** the hidden odds drifted up to ~6 points for some tool pairs (nail +
hammer). Cause: whether a destructive test chips the specimen depends on the material (fragility), and
damage-gated readings only appear after a chip, so "it chipped / it didn't" was evidence the engine ignored. The
engine now weighs every damage roll (hit or miss) and, on a hit, the condition lost (or destruction) against each
material's severity. Pooled over 6 seeds x 4,000 specimens per tool set, every bucket is within ~2 points; the
calibration test is back at 0.05. Bots got slightly better because chips are now informative: first market
cleared careful 65% (was 59%), hasty 73% (was 71%), guesser 31%, thorough 14%.

## Sam's design questions: options (Phase 12; Q1 answered by D18)

Current paths per tool: nail 3, screwdriver 4, blade 4, hammer 4, magnifier 3, UV 3, magnet 2.

**1. How many upgrade paths per tool?** Recommended: **3 for every tool**, always the same kinds so they are easy
to read: *Accuracy* (steadier, more reliable readings), *Care* (less damage / less wear) and one *Signature*
path unique to that tool (e.g. loupe reads coatings, hammer soft landing). Alternatives: 2 paths (accuracy + care)
or keep 2-4 as now.

**2. Why buy new tools if mastered tools are good enough?** Recommended mix:
- *Mastery ceiling:* each tool's accuracy path stops at a noise floor, so a maxed nail is good but never certain.
- *New fakes need new tools:* later markets bring fakes that starter tools cannot tell apart (e.g. resin that
  matches hardness, magnetic fakes), so a new tool opens a new market. This also gives the magnet a job.
- *Safe tools:* magnifier/UV/magnet never damage, so they save the ~$150 per run lost to damage.

## From the GDD (unchanged)
- Flea Market: $100 starting cash, 20 allowance (30 since Phase 12), $300 target, free sample 1 allowance, auction 2 allowance.
- False-certification penalty: GDD said 25%; **changed to 100% (U4)**, see probe below.
- Tools (price / test cost / allowance / damage chance): screwdriver 0/2/1/35%, hammer 25/3/1/50%, nail 15/1/1/20%, blade 35/3/1/30%, magnifier 100/2/1/0%, UV flashlight 180/5/1/0%, magnet 120/3/1/0%.

## Added in Phase 1 (my placeholders)
- Damage severities (real / fake): screwdriver .20/.50, nail .10/.30, hammer .35/.70, blade .15/.40.
- Specimen values $70–$150, ±15% per instance; fake scrap $3–$8.
- Flea free pool weights: real 70 / fake 70 (50/50 prior). Auction pool doubles UNCOMMON weights.
- Auction price factor 0.6–1.1× claimed value, 3 lots. Free sample cap 10.
- Reputation: +1 correct, −3 false certification, −1 false rejection.
- Measurement noise: screwdriver hardness sd 0.5, nail sd 0.8, hammer heft (density) sd 0.4.

## Intended ambiguities (by design)
- Quartz vs painted glass vs resin under the magnifier: overlapping CRYSTALLINE/GLASSY texture weights.
- Obsidian vs painted glass under the hammer: both fracture conchoidally.
- Pyrite vs painted stone: hardness separates them fairly well (an intentionally easier early pair); the blade paint check also helps.

## Evidence engine (Phase 3)
- Likelihoods are computed from material data + tool resolution/noise, so tuning a tool's `noise_sd`,
  `resolution` or clue bins automatically changes how informative it is.
- Within an evidence group, the tool with the higher expected information under the market prior wins
  (Flea: screwdriver > nail for hardness).
- `test_no_single_early_tool_solves_every_specimen` fails if a content change lets one Gen 1-2 tool remove all doubt.
- `test_hidden_probability_is_calibrated_against_generation` fails if the engine and the generator disagree.

## Economy probe (2026-12-13, Phase 3 engine, no damage, 1,000 Flea runs per row, Gen-1 tools, Bayes-optimal decisions)

| Rules | Bot | Median profit | Clears $300 |
|---|---|---|---|
| 25% penalty | never examine, certify all | $699 | 93% |
| 25% penalty | 1 test | $438 | 82% |
| 100% penalty | never examine | $45 | 0% |
| 100% penalty | 1 test | $294 | 48% |
| 100% penalty | 2 tests | $193 | 27% |
| 100% penalty, tests use no allowance | up to 3 tests | $672 | 91% |

Takeaways: 25% penalty breaks the core loop; allowance per test is the main bottleneck, so "speed" upgrades
(allowance saver) are the main progression lever. Targets are in the economy proposal (§5).

## Damage (Phase 6, 2026-12-13)

- D13 (approved by Sam 2026-12-13): real and fake specimens take the SAME damage severity. With the GDD's
  separate severities (fake 2-2.5x real) the condition lost by one damaging hit identified the specimen
  96-100% of the time, which made clues pointless. With equal severity it is ~53% (coin flip).
  Fakes still become easier to spot through damage-gated clues (screwdriver coating, hammer fracture).
- Damage chance = tool probability x material fragility. Severity = tool severity x material
  severity_multiplier x (1 +/- 0.3 random spread). Condition 0 = destroyed (classify only, sells for $0).
- Rates on Flea free samples, first use: nail 20%, blade 31%, screwdriver 35%, hammer 51% damaged.
  A single blow never destroys with shipped data; repeated hammering can.

Probe (600 Flea runs per row, Gen-1 tools, highest-information tool first, call at P(real) > 0.5, leave at target):

| Damage | Tests per specimen | Median profit | Clears $300 | Avg sale value lost to damage |
|---|---|---|---|---|
| off | 1 | $304 | 54% | $0 |
| on | 1 | $307 | 56% | $27 |
| off | 2 | $204 | 29% | $0 |
| on | 2 | $182 | 19% | $65 |

Damage barely matters at one test (the damage-gated clues pay for themselves) and hurts heavier testing.
Without upgrades the slice is still tough; tool upgrade trees (Phase 7) and the Phase 12 pass are where
the 60-75% first-market clear target gets tuned.

## Tool durability (D16, 2026-12-14)

500 fresh-profile runs per bot (stage clears 1 / 2 / 3): hasty 55 / 38 / 19 (was 50 / 33 / 16 with per-use cash),
careful 27 / 11 / 3 (was 19 / 8 / 3), thorough 2 / 0 / 0, destroyer 19 / 6 / 1. Removing per-use cash helps
testers a little. Bots never buy allowance yet, so its price ($8 + $4 per buy) is untested: Phase 12.

## Perks (Phase 10, 2026-12-14)

600 runs per row, the bot always takes the named perk when offered (else the first offered). Stage clears 1 / 2 / 3:

| Perk | hasty | careful |
|---|---|---|
| first offered (baseline) | 50 / 33 / 16 | 19 / 8 / 3 |
| Greedy Hands | 50 / 34 / 19 | 19 / 9 / 4 |
| Fake Enthusiast | 50 / 34 / 18 | 19 / 8 / 3 |
| Safety First | 50 / 31 / 15 | 19 / 7 / 2 |
| Research Grant | 50 / 33 / 16 | 19 / 8 / 3 |
| Haggler | 50 / 33 / 16 | 19 / 8 / 2 |
| Demolition Discount | 50 / 33 / 16 | 19 / 8 / 3 |

- Perks are too weak to change outcomes (±3 points). Research Grant does nothing for bots because free samples
  (10 per market), not allowance, run out first. Haggler doesn't help because auctions still lose money.
  Fix in Phase 12 together with the sample limit and auction pricing.

## Sam's notes for Phase 12 (2026-12-14; options written up above)

1. Four or five upgrade paths per tool feels like too many. How many paths each tool gets is still to be decided.
2. Design question: if mastered tools are good enough, why buy new tools? We need a reason to move on to new
   tools (e.g. new markets whose fakes only a new tool can catch, mastery caps, tools tied to specimen types).

## Tool mastery with research (Phase 9, 2026-12-14)

Campaign, 150 players x 10 runs, research spent on the cheapest mastery level or unlock between runs:

| Bot | Run 1: stage 1 / full run, correct | Run 10: stage 1 / full run, correct | Research/run (run 1 -> later) |
|---|---|---|---|
| careful | 19% / 1%, 85% | 41% / 4%, 88% | 37 -> 17-21 |
| hasty | 49% / 13%, 81% | 51% / 15%, 81% | 59 -> 25-28 |

- Mastery now gives careful play a visible climb (stage 1 doubles in 10 runs). Hasty play barely improves and certifies
  more fakes (6% -> 7-10%) once it has cheaper/faster tests: same finding as Phase 8, for Phase 12.
- One-test call accuracy at the Flea Market: screwdriver 83%, hammer 82%, blade 82%, nail 77%, UV 63%,
  magnifier 62%, magnet 54%. With the screwdriver: + hammer 92%, + magnifier 85%, + UV 84%, + magnet 83% (no gain).
  **The magnet adds nothing at the Flea Market**; it needs a market with iron minerals or a price change (Phase 12).

## Simulation report (Phase 8, 2026-12-13)

Real game code, 2,000 Flea Market runs per bot, fresh profile (Gen-1 tools, no upgrades). Stage columns are
the share of ALL runs that cleared that stage. Reproduce with `scripts_dev/simulate.ps1 --runs 2000`
(flea_run now uses run-profit milestones; add `--per-stage` to simulate the old per-stage targets).

### As built: per-stage targets $300 / $600 / $1000

| Bot | Stage 1 / 2 / 3 cleared | Full run | Median run profit | Specimens/run | Correct | Fake certified | Real rejected | Tests/specimen | Value lost to damage/run | Auctions/run | Net per auction | Savings/run |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| guesser | 0% / 0% / 0% | 0% | $-63 | 12.1 | 50% | 0% | 50% | 0.00 | $0 | 2 | $-35 | $2 |
| hasty | 48% / 1% / 0% | 0% | $278 | 13.3 | 80% | 5% | 15% | 0.88 | $40 | 0 | $-51 | $369 |
| careful | 19% / 0% / 0% | 0% | $168 | 8.3 | 85% | 2% | 12% | 1.74 | $65 | 0 | $0 | $206 |
| thorough | 1% / 0% / 0% | 0% | $66 | 4.3 | 89% | 2% | 9% | 3.64 | $70 | 0 | $0 | $82 |
| destroyer | 12% / 0% / 0% | 0% | $163 | 8.7 | 81% | 3% | 16% | 1.48 | $78 | 0 | $-37 | $179 |
| gentle | 9% / 0% / 0% | 0% | $147 | 8.6 | 76% | 2% | 22% | 1.47 | $69 | 0 | $0 | $162 |
| free_only | 48% / 1% / 0% | 0% | $278 | 13.3 | 80% | 5% | 15% | 0.88 | $40 | 0 | $0 | $369 |
| auction_lover | 17% / 0% / 0% | 0% | $68 | 10.8 | 73% | 5% | 22% | 0.71 | $42 | 3 | $-14 | $138 |

### Alternative: run-profit milestones (`cumulative_targets = true`)

| Bot | Stage 1 / 2 / 3 cleared | Full run | Median run profit | Specimens/run | Correct | Fake certified | Real rejected | Tests/specimen | Value lost to damage/run | Auctions/run | Net per auction | Savings/run |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| guesser | 0% / 0% / 0% | 0% | $-63 | 12.1 | 50% | 0% | 50% | 0.00 | $0 | 2 | $-35 | $2 |
| hasty | 48% / 28% / 9% | 9% | $278 | 14.6 | 80% | 5% | 15% | 0.90 | $45 | 0 | $-51 | $412 |
| careful | 19% / 5% / 1% | 1% | $168 | 8.5 | 86% | 2% | 12% | 1.75 | $67 | 0 | $0 | $211 |
| thorough | 1% / 0% / 0% | 0% | $66 | 4.3 | 89% | 2% | 9% | 3.64 | $70 | 0 | $0 | $82 |
| destroyer | 12% / 2% / 0% | 0% | $163 | 8.9 | 81% | 3% | 16% | 1.48 | $80 | 0 | $-37 | $181 |
| gentle | 9% / 2% / 0% | 0% | $147 | 8.7 | 76% | 2% | 22% | 1.48 | $69 | 0 | $0 | $163 |
| free_only | 48% / 28% / 9% | 9% | $278 | 14.6 | 80% | 5% | 15% | 0.90 | $45 | 0 | $0 | $412 |

Upgrade campaign (300 players × 6 runs, hasty bot, Savings spent on the cheapest level after each run):
per-stage targets: stage 1 49% → 55%, full run 0% throughout. Milestones: stage 1 49% → 56%, full run 13% → 20%.

### Findings (for Phase 12)

1. **Stage targets**: per stage, $1000 from one Flea Market is out of reach even with perfect knowledge
   (10 free samples + a few auctions can't add up). Resolved: Sam approved run-profit milestones (D14, v0.8.1). With milestones (1000 runs, fresh profile): hasty 50% / 29% / 10%, careful 19% / 6% / 1%.
2. **Stage 1 is on target**: a good fresh player clears $300 about 48% of the time (goal 45–60%); the guesser
   never does (goal < 10%). Skill matters.
3. **Testing more is worse today**: careful (19%) and thorough (1%) lose to hasty (48%) because every test costs
   the same allowance as a new specimen. Upgrades' allowance savers are meant to fix this, but the campaign shows
   upgrades move stage 1 only from 49% to 55% in 6 runs (goal ≥ 85% after ~5). Upgrade prices or effects need
   a pass.
4. **Gentler upgrades can hurt**: lower damage chance also means fewer damage-only clues (paint, fracture);
   after the first cheap upgrades the hasty bot certifies more fakes (5% → 8%). Peek milestones offset this
   only at level 5.
5. **Auctions lose money** (−$14 to −$51 per lot): ~50% of lots are fakes and prices are 30–70% of the claim,
   so even good identification barely breaks even. Needs richer lots (rare specimens) or cheaper prices.
