# 🏗️ Architecture & Core Verification

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Workspace 4 — SceneLab](05_scenelab_workspace4.md) · **Next:** [Build, Settings & Shortcuts →](07_build_settings_and_shortcuts.md)

---

## Repository & Module Map

```text
OmniVaultX/
├── Package.swift                  # SwiftPM manifest (macOS 14+, zero external packages)
├── AppIcon.icns                   # Packaged macOS application icon
├── LICENSE                        # GNU GPL v3.0 license
├── README.md                      # Root documentation hub
├── README/                        # Modular documentation guides (01–07)
├── Resources/                     # Banner artwork (banner.jpg), icons, mascot imagery
├── Templates/                     # Bundled JSON Story Templates
├── scripts/
│   └── build_app.sh               # Release/debug SwiftPM builder & .app packager
└── Sources/
    ├── OmniVaultXApp.swift        # App entry, --verify CLI runner & global menus
    ├── ContentView.swift          # Root shell routing Workspaces 1–4 + modals/toasts
    ├── Core/
    │   ├── Database/              # SQLiteDatabase WAL wrapper, VaultRepository, Workspace2/3 & SceneLab schemas, Backups
    │   ├── Export/                # AffinitySyncEngine, PublishExportEngine, PublishPlannerEngine & Models
    │   ├── Integrity/             # SHA-256, dHash, PNG iTXt / JPEG IPTC, BatchImportEngine, SmartAutoTagger
    │   ├── Models/                # Vault, Story, StoryBoard, Quota, Template, Analytics & Taxonomy (614 tags)
    │   ├── SceneLab/              # Engine 01 (Roulette), Engine 02 (Structure/Skeleton/Chain), Element Pools, Logic
    │   ├── Thumbnail/             # File-signature disk JPEG ThumbnailCache
    │   ├── Utilities/             # OmniFormatters & shared helpers
    │   ├── Verification/          # CoreVerifier CLI suite (36 automated integration checks)
    │   ├── Workspace2/            # W2 models & 7-block PromptBuilder
    │   └── Workspace3/            # Option A guardrails, diagnostics & blueprint models
    ├── Shell/                     # Left rail, top header strip, titlebar pill, Quick Jump, Right Inspector
    ├── State/                     # NavigationState, VaultStore (+ extensions), Workspace2Store, Workspace3Store, SceneLabStore
    ├── Theme/                     # Obsidian/Crimson glass palette (`#100D10`–`#F04455`) & vector `OmniIcon`
    └── Views/                     # SwiftUI Studios, StoryBoardView, SceneLab/, Workspace2/, Workspace3/, Settings
```

---

## SQLite Persistence & Safety Design

- **WAL Mode + Savepoint Transactions (`SQLiteDatabase`)**: Configured with `PRAGMA journal_mode = WAL`, `foreign_keys = ON`, `busy_timeout = 5000`, recursive locking, and nested transaction savepoints.
- **Rolling Backups & Live Restore (`DatabaseBackupEngine`)**: Supports automatic 10-minute and hourly rolling backups into your chosen backup folder, one-click restore, `VACUUM` optimization, and disk thumbnail cache management.
- **Isolated Table Namespaces**:
  - **Core**: `projects`, `characters`, `tags`, `assets`, `story_chapters`, `story_beats`, `story_placements`, `story_scratchpad_ideas`, `character_tag_quotas`, `story_quotas`, `project_story_motifs`, `project_publish_plans`, `publish_export_history`, `production_activity_log`.
  - **Workspace 2 (`w2_*`)**: `w2_project_config`, `w2_character_profiles`, `w2_sections`, `w2_chapters`, `w2_pages`, `w2_page_candidates`, `w2_qc_issues`, etc.
  - **Workspace 3 (`w3_*`)**: `w3_*` Option A guardrails & beat candidates.
  - **Workspace 4 (`sl_*`)**: `sl_projects`, `sl_elements`, `sl_relationships`, `sl_dismissed_issues`, `sl_pool_items`, `sl_premise_records`, `sl_generation_records`.

---

## Automated Verification Suite (`--verify`)

Running `.build/release/OmniVaultX --verify` executes **36 end-to-end tests** against temporary isolated databases and sample PNG/JPEG/PDF artifacts:

- **1–6**: SQLite CRUD, 14-category taxonomy (614 unique / 616 canonical entries), PNG `iTXt` & JPEG IPTC metadata preservation, 3-layer deduplication, slugification, tag exclusivity.
- **7–14**: Story templates, conflict-aware placement, APFS hardlink Affinity sync & two-way detached-save pull-back, ThumbnailCache invalidation, Smart Auto-Tagger, two-pass Batch Rename, metadata repair.
- **15–22**: Finish status, strict Chapter PDF validation & PDF/X-1a merge, per-project isolation, Story Overview analytics, rolling backups & live restore, Story Doctor audits, Vault Overview analytics, non-destructive template append/replace.
- **23–28**: Character Tag Quotas, Template v1.1 cast validation/disambiguation & customTags, Objects & Props taxonomy, Thumbnail Cache clear & SQLite `VACUUM`, Publication Planner / Cover Spine Specs, Batch Import Engine (subfolders, parallel analysis, in-batch dedup, cancel).
- **29–33**: SQLite savepoints & busy timeout hardening, Pages Status Ledger (speech bubbles & planner roll-up), Workspace 2 Phase 1, Workspace 3 Option A, Strict OmniVaultX Metadata Auto-Routing.
- **34–36**: `Story Board` CRUD & `Loose Ideas` scratchpad promotion, Workspace 4 `SceneLab` core pipeline (`sl_*`, input preservation, 14 modes, rejection suppression, logic checker, export/import), and Engine 01 (`Premise Roulette` locks/rerolls/refinements) + Factory Pools + 24 Structure modes + Scene Skeletons + 8-step Sequence Chain.
