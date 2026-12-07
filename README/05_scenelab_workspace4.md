# 🧠 Workspace 4 — SceneLab (Text-Only Narrative & Story Logic)

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Pages, Affinity Sync & Publish](04_pages_affinity_and_publish.md) · **Next:** [Architecture & Verification →](06_architecture_and_verification.md)

---

**SceneLab** lives in **Workspace 4** (**Settings `⌘,` → Change Workspace → Workspace 4**). It is a **text-only, 100% local offline brainstorming and story-logic system** with zero image dependencies and zero external AI APIs, persisted cleanly in isolated SQLite tables (`sl_*`).

---

## Navigation Inside Workspace 4

| Shortcut | Tab | Role |
| :--- | :--- | :--- |
| `⌘1` | **Projects** | Create, rename, duplicate, archive, search, sort, import (`.json`/`.md`/`.txt`), or load **8 Starter Templates** + **Factory Example**. |
| `⌘2` | **Premise Roulette** | **Engine 01** — Zero-input or keyword-seeded starting premise generator with slot locks & rerolls. |
| `⌘3` | **Structure Builder** | **Engine 02** — Fragment analyzer, 24-mode branching engine, Scene Skeletons (`3/5/7/9`), and 8-step Causal Sequence Chain builder. |
| `⌘4` | **Outline** | Ordered text outline with 6 organization modes (`Chronological`, `Conflict-Based`, `Goal-Oriented`, `Three-Act`, `Episodic`, `Custom`) + **Send to Story Board…** bridge. |
| `⌘5` | **Element Pools** | Curated Factory Pack + General Pools editor (weights, favorites, exclusions, custom entries, JSON import/export). |
| `⌘6` | **Characters** | Optional flexible character profiles + 1-click *Character Reaction* expansion. |
| `⌘7` | **World & Rules** | Settings, locations, and constraints + 1-click *Environmental Reaction* expansion. |
| `⌘8` | **Motifs** | Recurring motifs and mechanisms + 1-click *Motif / Mechanism* expansion. |
| `⌘9` | **Story Logic** | **Relationships & Logic Checker** \| **Continuity State** \| **History & Favorites**. |

---

## Engine 01: Premise Roulette (`SLPremiseRouletteEngine`)

- **Zero-Input & Keyword Generation**: Roll complete starting premises with no input at all or seed with keywords/constraints. Every roll carries a reproducible `SplitMix64` seed (`SLSeededRNG`).
- **14 Generation Modes & 12 Output Formats**: Includes *Random Everything*, *Character First*, *Situation First*, *Conflict First*, *Genre Collision*, *World/Setting First*, *Object/Mechanism First*, *Relationship First*, *Goal First*, *Absurdity*, *Dark*, *Romance*, *Adult Themes*, and *Custom*; formats from *One-Line Premise* and *Short Paragraph* to *Contradiction Premise* and *Goal/Obstacle Setup*.
- **11 Editable Presets & 13 Controls**: Tune *Absurdity, Coherence, Novelty, Complexity, Conflict, Darkness, Romance, Randomness, Length, Results Count (1–10)*, **Factory Pack** toggle, and explicit **Adult Themes** toggle.
- **Component Locks & Single-Slot Rerolls**: Lock any combination of slots (`Character`, `Location`, `Goal`, `Conflict`, `Mechanism`, `Twist`, `Genre`, `Tone`) while rerolling individual unlocked slots.
- **7 Quick Refinements**: *Remix*, *Make It Weirder*, *Make More Coherent*, *Increase Conflict*, *Simplify*, *Add a Twist*, *Change Genre*.
- **Direct Transfer**: Star, save, reject, copy, export (`.md` / `.txt` / `.json`), click **New Project**, or **Send to Structure Builder →**.

---

## Engine 02: Structure Builder (`SceneLabEngine`)

- **Immutable Original Input (`SLInputAnalyzer`)**: Preserves verbatim prose unless explicitly unlocked (`Edit Original`), extracts structured entities and starter relationships, and flags ambiguities or missing goals/conflicts.
- **18 Element Types & 28 Relationship Types**: Supports Character, Setting, Location, Scene, Event, Object, Mechanism, Activity, Goal, Conflict, Motif, Relationship, Concept, Condition, Consequence, Sequence, Constraint, and Custom linked via causal, spatial, dependency, and tension edges.
- **24 Development Modes & 14 Presets**: Draws from local rules, association patterns, and active Element Pools while suppressing previously rejected ideas (`status == .rejected`) and penalizing duplicates/history repeats.
- **Card Refiner (`SLCardRefiner`)**: Per-suggestion actions (*Simplify*, *Make Stranger*, *More Logical*, *Change Location*, *Change Character*, *Copy*).
- **Scene Skeleton Expander (`SLSceneSkeletonEngine`)**: Generates configurable **3 / 5 / 7 / 9-Beat** skeletons (*Entry → Objective → Initial Action → Trigger → Reaction → Complication → Decision → Result → Exit*) and sends them directly to **Outline**.
- **8-Step Causal Sequence Chain Builder (`SLSequenceChainEngine`)**: Builds ordered chains (*Input → Context → Trigger → Development → Conflict → Decision → Consequence → Next Development*) with 1-click **+ Transition** and **+ Ending**.

---

## Shared Element Pools, Continuity & Story Logic

- **Built-in Factory Setting Pack (`SLBuiltInPools`)**: All **37 Factory Locations** (*Cable Room*, *Tube Facility*, *Breeding Facility*, *Egg Room*, *Genetics Lab*, *Maintenance Tunnels*, etc.), **14 Machinery Categories**, **15 Cable/Tentacle Mechanisms**, **15 Tube & Pump Systems**, **15 Breeding/Incubation** entries, plus **21 Character Roles**, **25 Events**, **10 Conflicts**, **23 Obstacles**, **17 Discoveries**, **19 Objects**, and **20 Goals**.
- **Logic Checker & Continuity Snapshot (`SLLogicChecker`)**: Tracks Character Locations/Goals/Knowledge, Object Locations, Open Conflicts, and Outline Timeline, alongside dismissible non-mandatory observations (`Missing Transition`, `Broken Dependency`, `Missing Motivation`, `Unused Idea`, `Unconnected Motif`, `Setting Rule Observation`).
