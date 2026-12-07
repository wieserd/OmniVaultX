# 🗂️ Triage, Vault & Characters

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Overview & Workspaces](01_overview_and_workspaces.md) · **Next:** [Story, Story Board & Templates →](03_story_board_and_templates.md)

---

## 1. Triage (`⌘1`)

Fast keyboard-first intake before images enter your permanent project Vault:

- **Filmstrip (`K` / `X` / `U`) & Batch Grid**: Review artwork rapidly to **Keep (`K`)**, **Reject (`X`)**, or mark **Undecided (`U`)**; step through images with Arrow keys (`←` / `→`).
- **Batch Import Engine (`BatchImportEngine`)**:
  - Supports **Include Subfolders** toggle, parallel multi-threaded image analysis, live progress overlay, cancellation, and **in-batch deduplication**.
  - Apply character links and multi-tag presets across entire batches before committing to Vault.
- **Strict OmniVaultX Metadata Auto-Routing**:
  - Toggleable in **Settings → Vault & Triage** (`Auto-Route OmniVaultX Images to Vault`, enabled by default).
  - Scans incoming PNG/JPEG files strictly for genuine `OmniVaultX` metadata markers (ignoring tags written by external tools).
  - Previously curated OmniVaultX images route straight into **Vault** with 1:1 Character/Tag restoration (auto-creating missing Characters/Tags when needed) and skip already-present Vault duplicates, while fresh artwork stays in **Triage**.
- **3-Layer Duplicate Recognition**:
  1. Original file **SHA-256** hash
  2. Embedded **OmniVaultX Asset ID**
  3. **Pixel fingerprint / perceptual dHash**
- **Auto-Rename & Lossless Metadata Embedding**: Generates clean slugified filenames (including German umlaut transliteration) and embeds Asset IDs, Character links, and Tags into PNG `iTXt` chunks and JPEG IPTC/EXIF while preserving original AI generation prompts and seeds.

---

## 2. Vault (`⌘2`)

- **Overview (`VaultOverviewEngine`)**: Project-scoped library health score, character art reserve tracking, visual duplicate clusters (with dismiss support), tag hygiene checks (cleanup/merge), and AI model hit-rate telemetry.
- **Assets Browser & Quick Look (`Space`)**: Filter by primary/secondary character, tag combinations, story usage (`All` / `Used` / `Unused`), quick issues, AI model, or source tool. Includes **Smart Auto-Tagging (`SmartAutoTagger`)**, lossless two-pass collision-free **Batch Rename**, direct drag-and-drop into Affinity or external editors, and file replacement.
- **14-Category Canonical Taxonomy (`TagTaxonomy`)**:
  - **614 unique tags** (`616` canonical entries) across 14 structured categories including **Objects & Props**, **Camera Angle**, and **Format**.
  - Enforces single-select mutual exclusivity where appropriate vs. multi-select coexistence (such as Objects & Props), plus project **Custom Tags**.

---

## 3. Characters (`⌘3`)

- **Overview (Character Quotas — `CharacterQuotaEngine`)**:
  - Define per-character tag quotas in `+1`, `+5`, or `+10` step increments (`characterQuotaStepIncrement`).
  - Switch scope between **All Vault Assets** and **In Story**, toggle **Lead-Only** framing, hide/show category mini-tabs dynamically, copy missing render **Shot Lists**, or export Markdown quota reports.
- **Roster**: Manage per-project cast profiles (name, species, role, notes, portrait) with filtered Vault asset galleries and cast assignment controls.
