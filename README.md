# Rock or Fake

An absurd rock-appraisal roguelite built in **Godot 4.7** (developed and tested on 4.7.2) with typed GDScript.

Current milestone: **tuned for fun: field guide, proof rewards, new goals** (v0.14.0). Before that: **new look, 3D rocks, market twists, customer orders, Double Down and the Daily Dig** (v0.13.0). Before that: **one mastery path per tool** (v0.12.1) and fairer hidden odds (v0.12.2). Before that, **Phase 12, balancing** (30 allowance, auctions that pay back, cheaper time, retuned perks; see BALANCING_NOTES.md). Phase 11: **UI and presentation** (theme, sounds, icons, animations, Collection screen). Phase 10: **perks.** After each cleared market you pick 1 of 3 perks for the rest of the run. Earlier: **Phase 9, tool mastery with research.** Open the Workshop any time (even mid-market) to spend research points on tool mastery or to unlock the magnifier, UV flashlight and magnet. You can play one Flea Market from the main menu: take free samples, test them, CERTIFY or REJECT, and try to reach the profit target. A run is 3 markets with run-profit milestones of $350, $750 and $1200.

## Running

1. Open `project.godot` in Godot 4.7.x.
2. Press Play (F5). The main menu opens. **Open the stall** starts the 3-market Flea Market run:
   - "Get free sample" (costs allowance), pick a tool card then "Use tool" to read a clue,
   - risky tools (red %) can damage the specimen: it sells for less, but damage can also expose what's inside,
   - or buy a lot on the auction board (cash + 2 allowance; the seller's claim may be a lie),
   - CERTIFY (it's a real rock) or REJECT (it's fake); a wrong CERTIFY costs the full claimed value,
   - reach the target to unlock "Pack up and bank it"; the market also ends when allowance or free samples run out,
   - the market's profit is banked as **Savings**. Spend it in the **Workshop** (main menu or end of market)
     on each tool's own upgrades: steadier, more detailed readings, gentler, cheaper or faster tests.
   - keyboard: Space (sample / continue), 1-7 (tools), E (use), C (certify), X (reject), D (Double Down).
3. **Daily Dig** is one market with the same rocks for everyone and one scored try a day.
4. In debug builds the menu also has **Developer debug scene** (Esc returns). It shows:
   - boot status (engine, content validation errors, save warnings),
   - Flea Market generation: free samples and auction lots from the real weighted pools, with a reproducible run seed,
   - examination: test the specimen with your tools on a $100 / 20-allowance test run and read the clues,
   - CERTIFY / REJECT with a reveal, payout and rewards (uses a scratch copy of your profile),
   - every specimen definition, with a button that creates an instance and shows its **public** view
     (tick "Reveal hidden data" to see identity/material; the toggle only exists in debug builds),
   - the permanent profile, with Save / Load / Reset and a debug "+5 research" button.

## Balance simulation

Plays thousands of seeded runs with bot players through the real game code (never touches your save):

```
$env:GODOT = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"; .\scripts_dev\simulate.ps1 --runs 2000
.\scripts_dev\simulate.ps1 --campaign 6 --players 300 --bots hasty   # pacing with upgrades
```

## Tests

GUT 9.7.0 is vendored in `addons/gut`. Run everything headless:

```
# Windows (PowerShell), using the *console* Godot executable
$env:GODOT = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"; .\scripts_dev\run_tests.ps1
# Linux / macOS
GODOT=/path/to/godot ./scripts_dev/run_tests.sh
```

Or open the GUT panel in the editor (bottom dock) and press Run All.

## Layout

```
scripts/core         enums, seeded RNG streams, ActionResult
scripts/data         definition Resources (property, material, appearance, specimen, tool, market) + ContentRegistry
scripts/specimen     SpecimenInstance (hidden state), SpecimenFactory, SpecimenGenerator, SpecimenView (public snapshot)
scripts/examination  ExaminationService, EvidenceEngine, EvidenceState, Observation, Clue, ExaminationRecord
scripts/classification ClassificationService, RevealResult
scripts/economy      Ledger, LedgerEntry, EconomyService
scripts/market       RunState, CallMark
scripts/events       MarketTwist, CustomerDefinition / CustomerOrder, DailyDig
scripts/ui           UiTheme, RockMesh (3D rock shapes), Sfx (generated sounds)
shaders/             cartoon rock and ink outline
scripts/progression  PlayerProfile (permanent progress)
scripts/save         SaveCodec (versioned JSON), ProfileStore (safe file I/O)
scripts/autoload     Content, SaveManager, GameManager
scenes/              Main, menu, market, Workshop, Collection, shared ui/ parts + developer DebugScene
resources/           all game content as .tres (edit in the Inspector)
tests/               GUT unit tests + code-built fixtures
```

See `IMPLEMENTATION_PLAN.md` for what is done and what is next, and `DESIGN_DECISIONS.md` for every rule that was decided where the GDD was ambiguous.

## Adding content

Create a new `.tres` in the right `resources/` folder from the matching script class. The **file name must equal the `id`**. On start (and in `test_shipped_content`) the validator checks references, ranges, clue coverage, clue wording, and that every appearance is shared by at least one real and one fake specimen.
