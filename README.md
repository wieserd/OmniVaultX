# OmniVaultX

**AI Comic Production Studio & Asset Vault for macOS**

OmniVaultX is a native macOS 14+ SwiftUI application built to organize AI-generated comic artwork from initial triage all the way through Affinity layout, print cover specification, production scheduling, and final PDF/X-1a merge — with zero third-party Swift package dependencies and a local WAL-backed SQLite database.

---

## Features Across 6 Production Studios + Settings

### 1. Triage (`⌘1`)
- **Filmstrip (`K` / `X` / `U`) & Batch Grid**: Fast keyboard-driven review to Keep, Reject, or leave images Undecided, plus multi-selection character and tag presets.
- **3-Layer Duplicate Recognition**: Detects duplicates across original file SHA-256, embedded OmniVault IDs, and pixel fingerprints / perceptual dHash.
- **Auto-Rename & Lossless Metadata Embedding**: Generates clean slugified filenames (including German umlaut transliteration) and embeds OmniVault IDs, Character links, and Tags into PNG `iTXt` and JPEG IPTC metadata while preserving existing AI prompts and seeds.

### 2. Vault (`⌘2`)
- **Vault Overview**: Project-scoped library health scoring, character art reserve tracking, perceptual duplicate clusters, model hit rates, and tag hygiene audits.
- **Asset Browser & Quick Look (`Space`)**: Filter by character, tag combinations, story usage, issue flags, AI model, or source tool; drag directly into external editors; run Smart Auto-Tagging and lossless collision-free Batch Rename.
- **14-Category Canonical Taxonomy**: **614 unique tags** (`616` canonical entries) across 14 categories including **Objects & Props**, **Camera Angle**, and **Format**, with single-select exclusivity vs. multi-select coexistence plus Custom Tags.

### 3. Characters (`⌘3`)
- **Overview (Character Quotas)**: Define per-character tag quotas in `+1` / `+5` / `+10` steps, track fulfillment across Vault assets or Lead-only framing, and inspect missing render shot lists.
- **Roster**: Per-project cast profiles (name, species, role, notes, portrait) with filtered asset galleries.

### 4. Story (`⌘4`)
- **Story Overview**: Cross-chapter **Screen-Time & Status** matrix, **Lead vs. Co-Star Pairings**, **Story Quotas** (strictly counting images placed in Story), **Open Gaps** shot list export, and **Story Doctor** structural/motif audits.
- **Chapters & Beats**: Hierarchical storyboard editor with beat target pages, placement notes, reorder controls, and move-vs-reuse conflict resolution.
- **Templates (`v1.1.0`)**: Built-in and persistent Custom JSON Story Templates (`omnivault.story-template`) supporting required cast matching (with disambiguation and interactive resolution), auto-created `customTags`, Story-wide `storyQuotas`, and per-chapter `quotas`.

### 5. Finish (`⌘5`)
- **Rework Workbench**: Track Story pages through `Open`, `Rework`, `Upscaling`, and `Finished ✓` stages with side-by-side metadata and chapter filtering.
- **Affinity Sync (`⌘R`)**: One-click numbered chapter folder sync via APFS hardlinks with two-way edit pull-back.

### 6. Publish (`⌘6`)
- **Overview (Publication Planner & Launch Cockpit)**:
  - Set per-project Planned Publication Dates (`+30d` / `+60d` / `+90d`), Target Page overrides, and Per-Project Schedule Overrides.
  - **5-Stage Effort Model**: Estimates workdays remaining across **Missing Art**, **Unfinished Art**, **Speech Bubbles & Affinity Layout**, **Cover & Proofreading**, and **Print Upload Buffer** plus **Contingency %** margin, mapped onto selectable working weekdays (`Mon–Sun`).
  - Tracks **Chapter Milestones** with automatic `Lettered ✓` detection from up-to-date Chapter PDFs or manual toggles / page steppers, paired with a **Pace & Bottleneck Advisor** and **Launch Readiness Checklist**.
- **Cover & Print Specs**: Trim & bleed presets (`mm` and `in`), printer/paper stock calipers (`IngramSpark`, `KDP`, `Mixam`, custom), live Spine & Full-Wrap Cover calculator (`mm`, `in`, and `px @ 300 DPI`), Front/Back/Full-Wrap DPI & PDF dimension inspection, and ISBN-13 checksum verification.
- **Pre-Flight & Merge**: Link chapter Affinity projects (`.afpub` / `.afdesign` / `.afphoto`) and exported Chapter PDFs, detect outdated PDFs, pick system or custom CMYK ICC profiles, and merge into final PDF/X-1a.
- **Manifest**: Full volume production telemetry and automatic **Export History** log for completed merges.

### 7. Settings (`⌘,`)
- **7 Searchable Tabs**: `Vault & Triage` · `Story` (including Sample `v1.1.0` JSON download/preview) · `Apps & Publish` · `Planner` · `Database` (rolling 10-min + hourly WAL-safe backups, live restore, `VACUUM`, Thumbnail Cache management) · `Shortcuts` · `About`.

---

## Requirements

- **macOS 14.0+** (Sonoma or newer)
- **Xcode / Swift 5.10+** Command Line Tools
- **Optional (for Chapter PDF Merge / PDF/X-1a)**: `python3` with `PyPDF2` and/or `gs` (Ghostscript) installed on `PATH`

---

## Build, Verify & Package

Clone the repository and build the release `.app` bundle:

```bash
git clone https://github.com/wieserd/OmniVaultX.git
cd OmniVaultX
./scripts/build_app.sh release
```

Run the automated 27-check core verification suite (SQLite persistence, metadata embedding, deduplication, template validation, quotas, publication planner math, print specs, and PDF merge):

```bash
.build/release/OmniVaultX --verify
```

Expected output ends with:

```text
=== All 27 OmniVaultX Core Verification Checks Passed ===
```

Launch the packaged app:

```bash
open OmniVaultX.app
```

---

## Project Structure

```text
OmniVaultX/
├── Package.swift
├── AppIcon.icns
├── Resources/              # App icons and mascot/UI imagery
├── Templates/              # Bundled JSON Story Templates
├── scripts/
│   └── build_app.sh        # SwiftPM release/debug build & .app packager
└── Sources/
    ├── OmniVaultXApp.swift
    ├── ContentView.swift
    ├── Core/
    │   ├── Database/       # SQLite3 WAL wrapper, schema & backups
    │   ├── Export/         # Affinity sync, PDF pre-flight/merge, Planner & Print Specs
    │   ├── Integrity/      # SHA-256, pixel hashes, PNG iTXt / JPEG IPTC, Auto-Tagger
    │   ├── Models/         # Vault, Story, Quota, Template, Analytics & Planner models
    │   ├── Thumbnail/      # Disk JPEG thumbnail cache & invalidation
    │   └── Verification/   # 27-check CoreVerifier CLI (--verify)
    ├── Shell/              # Icon rail, header strip, Quick Jump, Right Inspector
    ├── State/              # NavigationState & VaultStore
    ├── Theme/              # Obsidian/Crimson visual system & icons
    └── Views/              # SwiftUI workspaces for all 6 Studios + Settings
```

---

## License

Copyright © 2026 Daniel Wieser.

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License v3.0** as published by the Free Software Foundation. See [LICENSE](LICENSE) for the full license text.
