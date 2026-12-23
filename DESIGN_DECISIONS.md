# Design decisions

Where the GDD (v1.0) was ambiguous or contradictory. Approved by Sam on 2026-12-09.

## Gameplay decisions (D1–D12)

| # | Decision |
|---|---|
| D1 | All four Gen-1 tools (screwdriver, hammer, nail, blade) are owned at the start. Their GDD purchase prices stay in data, unused. |
| D2 | Permanent tools are bought with cash. *(Replaced by D15: tools are unlocked with research.)* |
| D3 | Cash carries across the markets of a run. The run starts with the first market's `starting_cash` ($100). Market profit resets each market. |
| D4 | Reaching the profit target unlocks **Leave Market**; it does not end the market. Success is judged at exit (leaving, or allowance spent). |
| D5 | MVP run = 3 stages of Flea Market data with targets $300 / $600 / $1,000 (configurable). Clearing stage 3 = full run. |
| D6 | Reputation is permanent (profile), floored at 0. The run tracks only its delta. |
| D7 | One specimen on the table at a time; it must be classified before the next is acquired. |
| D8 | Classification immediately reveals and settles (CLASSIFIED → SOLD at once). No separate Sell action in MVP. |
| D9 | The same tool cannot be repeated on the same specimen unless the specimen changed (new damage). A better tool on the same property replaces the weaker reading. |
| D10 | Markets have `free_sample_limit` (Flea: 10). |
| D11 | Penalties can push cash below 0 (debt). Spending requires enough cash. |
| D12 | Destroyed specimens (condition 0) can always be classified but cannot be examined. |

## Approved design changes U1–U6 (Sam, 2026-12-13)

Full proposal: "Rock or Fake: Tool Upgrade Trees & Economy Proposal" doc.

| # | Change |
|---|---|
| U1 | Every tool has its **own** upgrade tree: 3–4 tool-specific attributes, 5 levels each, some levels are milestones that add abilities (new reading, peek without damage, finer clues). Built in Phase 7. |
| U2 | "Faster" = chance that a test uses no allowance, plus cheaper tests (the game has no clock). |
| U3 | *(Replaced by D15 for upgrades and tools.)* Upgrades and tools are paid with cash. Cash left at the end of a run (won or lost) is kept as **Savings** for the Workshop. Replaces D2's "cash does not carry between runs". |
| U4 | False-certification penalty raised from 25% to **100%** of the fake's claimed value (configurable per market). A simulation on the real engine showed 25% makes blind "certify everything" the best strategy. |
| U5 | Tool trees replace the GDD's Equipment Engineering research branch. |
| U6 | New phase order: 4 classification, 5 vertical slice, 6 damage, 7 tool trees, 8 market loop + simulation, 9 new tools & research, 10 perks, 11 full UI, 12 balancing. |

GDD sections superseded: §6 (add tool trees), §6.6, §9.2 / §10.2 (penalty), §13.3, §19 (save tool levels + Savings), §20, §22.

## Approved design change D13 (Sam, 2026-12-13)

| # | Decision |
|---|---|
| D13 | Real and fake specimens lose the same condition when damaged (GDD §6.3 had separate real/fake severity). Reason: condition is visible, and with different severities one damaging hit identified the specimen 96-100% of the time. Fakes still get easier to spot through damage-gated clues. Severity varies ±30% per hit and by material. |

## Phase 7 implementation notes on U1-U3 (2026-12-13, reported to Sam)

| # | Note |
|---|---|
| P7-1 | Savings bank the market's **profit** (when positive), not all cash left. The market hands out $100 starting cash every run, so banking leftover cash would let a player farm $100 by starting and abandoning runs. Debt never reduces Savings. |
| P7-2 | Screwdriver Fine Tip has 3 levels and blade Trained Eye 1 level (their value is the milestone). |
| P7-3 | Finer hardness bins were placed where they change decisions (e.g. one bin isolates calcite-hard specimens from the softer fakes). |
| P7-4 | Trees for unlockable tools come with tool purchasing (Phase 9). |

## Phase 8 implementation notes (2026-12-13)

| # | Note |
|---|---|
| P8-1 | "Close market" can end a stage early with an empty table; below the target it fails the run. Without it a player with no free samples left could be stuck facing only lots they don't want. |
| P8-2 | Auction price = the lot's claimed (rolled) value × a market range (Flea: 0.3–0.7). Reals and fakes use the same rule. Seller notes ignore identity (flavour). |
| P8-3 | Savings bank the run's total profit when the run ends (P7-1 extended to multi-stage runs). |
| P8-4 | Stage targets as approved (per stage: $300 / $600 / $1000) cannot be reached in stages 2-3 (simulation, even with perfect knowledge). Resolved by D14. |
| D14 | **Approved by Sam 2026-12-13.** The Flea Market run's targets are run-profit milestones: reach $300 total run profit by the end of market 1, $600 by the end of market 2, $1000 by the end of market 3 (`flea_run.tres` `cumulative_targets = true`). The HUD shows run profit against the milestone. Per-stage targets remain supported by the data for other runs. |

## Approved design change D15 (Sam, 2026-12-14): tool mastery with research

Sam: "use research points to upgrade tools, it's like mastery of the tool", "tool upgrades available during the market runs too, the player can update their tools anytime", "money will be for rocks and rock packages; how and where money can be used is decided later".

| # | Decision |
|---|---|
| D15 | Each tool's upgrade tree is **tool mastery**, bought with **research points**, not money. New tools (magnifier, UV flashlight, magnet) are also unlocked with research. The Workshop opens from the main menu **and in the middle of a market**; a level bought mid-market applies to the very next test. Money (run cash) is for specimens: auction lots now, rock packages later. |

Implementation notes (my choices, tunable data, reported to Sam):

- Research prices: level L costs 4 x 1.5^(L-1) (4, 6, 9, 14, 20; 53 for 5 levels). One-level milestones: Trained Eye 12, Jeweller's Loupe 12. Unlocks: magnifier 30, UV flashlight 40, magnet 60. Research income is about 40-60 in a first run (discoveries) and 15-28 per run afterwards.
- New mastery trees: magnifier (Jeweller's Loupe: a non-damaging surface-coating reading; Steady Focus; Pocket Lens), UV flashlight (Quick Flick, Rechargeable Batteries, Spare Bulbs), magnet (Quick Swipe, Bulk Pack). These tools read exact categories (no noise), so their "reliability" upgrade is a new reading rather than less wobble.
- Savings are still banked from positive run profit and saved, but nothing spends them yet (money uses are to be designed). The Workshop no longer shows them.
- The GDD's other research branches (Scientific Knowledge, Business Development, Questionable Techniques) are not built; research is spent on mastery and unlocks only, until Sam decides otherwise.
- `ToolDefinition.purchase_price` became `research_cost`; the unused `required_research` field was removed.

## Approved design change D16-D17 (Sam, 2026-12-14): tool durability, buying time

Sam: "when player is in debt he can't use the tools... instead of it costing money to use how about cost to buy the tools and each use reduces its durability. you can buy same tool again"; "add functionality to buy allowance too... you are paying for the time at market". Proposal approved as posted.

| # | Decision |
|---|---|
| D16 | Using a tool costs no cash: each use costs 1 durability (and allowance as before), so tools work in debt. Copies are bought with run cash during a market or with Savings in the Workshop between runs; copies stack (uses add up) and the stock carries over between runs. Research still unlocks a tool type and buys mastery, which applies to every copy. New profiles (and older saves) get one copy of each starter tool. Prices / uses per copy: nail $6/8, screwdriver $15/10, hammer $25/12, blade $18/8, magnifier $20/20, UV $45/15, magnet $25/30. Mastery "free test" chances became "a use doesn't wear the tool"; "cheaper tests" became "+uses per copy". Demolition Discount: destructive tools never wear out (+30% damage chance). Tool purchases are a market cost. You can't buy while in debt. |
| D17 | During a market, 1 extra allowance can be bought with cash: $8, then $4 more for each further purchase in the same market (data: `allowance_price_base`, `allowance_price_step`). A market only ends by itself when no specimen can be had even after buying time. |

## Phase 10 implementation notes (2026-12-14, reported to Sam)

| # | Note |
|---|---|
| P10-1 | The GDD's six perks are built as written. "Grandpa's Notebook" ("previously encountered materials become easier to identify") is read as: readings are 40% steadier on a specimen whose LOOK you already classified earlier this run. Using the public look (not the hidden material) keeps it from leaking identity. |
| P10-2 | "Suspicious Eyes" free clue = one reading from a random owned tool that needs no damage; costs nothing, never damages, never blocks that tool. |
| P10-3 | Three extra perks for the GDD §12.3 builds that had none: Haggler (Auctioneer, uncommon: lots 25% cheaper), Demolition Discount (Destroyer, uncommon: destructive tests free but 30% more damage), Research Grant (legendary: +5 allowance per market). |
| P10-5 | Sam asked for an allowance perk (2026-12-14): Friendly Organiser (common) halves the price of buying allowance. |
| P10-4 | Rarity weights 60 / 25 / 12 / 3. Perks don't stack (an active perk is never offered again). A choice is required before the next market. |

## Phase 12 balancing (2026-12-14, Sam: "lets balance everything and see", target ~50% first market)

| # | Change |
|---|---|
| P12-1 | Data only: Flea allowance 30; auction pool ~2/3 real; allowance price $5 +$3; perk values (Greedy Hands sale 1.5x, penalty still 2x; Lucky Pebble 25%; Fake Enthusiast 6x scrap; Suspicious Eyes every 3rd specimen; Grandpa's Notebook 60%; Haggler 40% off). |
| P12-2 | **Mechanic change, flagged to Sam:** Safety First halved the *chance* of damage in the GDD, but damage often comes with a clue, so fewer hits meant fewer clues and the perk made bots *worse*. It now halves damage *severity* (same chance to hit, same for real and fake per D13). Easy to revert. |

## Approved design change D18 (Sam, 2026-12-14): one mastery path per tool, mastery ceiling

| # | Decision |
|---|---|
| D18 | Each tool has **one** upgrade path, "<Tool> Mastery", 5 levels (research 8/13/20/33/52, 126 total). Each level improves several things at once (steadier readings first; plus less damage, faster tests or less wear, by tool), with milestones at level 2-5 (finer readouts, new readings, damage-free peeks). Level 5 is the **mastery ceiling**: noisy readings stop at half their base noise, so a mastered tool is good but never certain. Old saves (v3) get all research spent on the old paths refunded; save format v4. "New fakes that only new tools can catch" was NOT approved; not built. |

## Engine fix (2026-12-14, Sam: "you can fix it")

| # | Change |
|---|---|
| E1 | The posterior now includes every damage roll: P(hit or miss | material) from tool chance x fragility, and on a hit the density of the condition lost (or P(destroyed)) from base severity x material severity multiplier x (1 +/- variance). No gameplay data changed; this only makes the hidden odds honest about what the player can already see. |

## v0.13 additions (2026-12-23, Sam: "if you feel anything is needed to make it a hit add them")

Added by Claude on that go-ahead and reported to Sam. No earlier rule was changed or removed. Each one can be switched off in data.

| # | Addition | Switch |
|---|---|---|
| V13-1 | **Market twists.** From market 2 each market has one twist with an upside and a catch (6 so far). They reuse perk effects, so the hidden odds stay honest. Never the same twist twice in a row. | `RunDefinition.twist_from_stage` |
| V13-2 | **Customer orders.** One customer per market wants a look in a given condition; certifying a real one pays a bonus once. The order names a public look only and never hints at what is real. Large orders (from market 2) want undamaged rocks: a reason to own gentle tools. | `RunDefinition.customer_orders` |
| V13-3 | **Hot streak and Double Down.** 5 right calls in a row earn a chip (max 2, from market 2). A chip doubles the sale, or the fine, of one CERTIFY. | `RunDefinition.chips_from_stage`, `ProgressionRules` |
| V13-4 | **Daily Dig.** One market, same seed for everyone (UTC day), starter tools, one scored try that counts from the start. Played on a scratch profile: only the daily records are kept. | `daily_run.tres` |

## v0.14 tuning (2026-12-23, Sam: "tune it so people will like playing it")

| # | Change | Where |
|---|---|---|
| V14-1 | **Field guide.** Shows a tool's usual readings for the real mineral of a look, and for imitations only once caught. Built from look + profile, never from the specimen on the table. | `FieldGuide` |
| V14-2 | **Proof reward.** A correct reject after at least one test pays $10, +$5 per earlier right call in the streak, max $35. An untested reject still pays scrap only. | `ProgressionRules.proof_reward*` |
| V14-3 | **D14 milestones raised** from 300 / 600 / 1000 to 350 / 750 / 1200 to make up for V14-1 and V14-2. | `flea_run.tres` |

## Technical decisions

- **State machine:** `GENERATED → LISTED (auction only) → AVAILABLE ⇄ EXAMINING → CLASSIFIED → SOLD`. "Destroyed" is derived from `condition == 0`, not a state. Transitions are enforced in `SpecimenInstance.transition_to`.
- **Material vs specimen:** hidden physics and identity live in `MaterialDefinition`; `SpecimenDefinition.get_identity()` derives from it, so identity can never be set independently.
- **Appearance:** a public `AppearanceDefinition` is shared by real specimens and their imitations. Pre-reveal names and sprites come only from it (fixes the sprite leak in the GDD's examples).
- **Property specs:** properties are rolled once per instance (fixed / numeric range / bool / weighted category), e.g. fluorescence "VARIABLE".
- **Prior:** derived from market generation weights, not hard-coded. Flea Market content is authored at ~50/50.
- **condition / damage_level:** only `condition` is stored; `damage_level()` = 1 − condition.
- **Fake base_value** = the value it is being passed off as. False-certification penalty = rate × the instance's rolled value, independent of condition.
- **Damage** = tool base profile × material `fragility` / `severity_multiplier`.
- **Damage-gated evidence:** `ToolMeasurement.requires_damage` properties are observed only when the test damages the specimen.
- **Hidden data access:** only through `SpecimenInstance.hidden_*` methods. UI gets `SpecimenView`. Grep for `hidden_` to audit.
- **RNG:** one run seed, independent named streams (generation, auction, damage, observation, perks, events).
- **Saves:** JSON (not `.tres`, which can carry scripts), versioned, field-by-field validation, temp-file + backup writes, newer-version saves never overwritten.
- **Autoloads:** only `Content`, `SaveManager`, `GameManager`. Per-run systems are RefCounted services so tests and the simulation can create many isolated runs.
- **Rock art:** `RockMesh` builds the 3D shape from the public look, visual variant and condition only, so real specimens and imitations are identical on screen.
- **Animations never hold up rules:** commands settle at once; the UI only delays what is shown.
