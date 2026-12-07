![OmniVaultX](Resources/banner.jpg)

# OmniVaultX

**AI Comic Production Studio, Asset Vault & Offline Narrative Brainstorming System for macOS**

**OmniVaultX** is a native **macOS 14+ (Sonoma)** SwiftUI application built to manage the full lifecycle of comic, manga, and graphic novel production — from text-only premise brainstorming (**SceneLab**) and fast keyboard **Triage** to lossless metadata-embedded **Vault** curation, **Story Board** planning, **Affinity Sync**, print **Cover & Spine Specs**, **Publication Planning**, and **PDF/X-1a Merge**. It runs completely offline with zero third-party Swift package dependencies on a local **SQLite3 WAL** database.

---

## 📚 Documentation Index

All detailed specifications and workflows are organized into modular guides inside [README/](README/):

| Guide | Topics Covered | Link |
| :--- | :--- | :--- |
| **01. Overview & Workspaces** | Architecture goals and the 4 Workspaces (`Studio + Guardrails`, `W2 Blueprint`, `W3 Option-A Lab`, `W4 SceneLab`). | [🧭 Read Guide](README/01_overview_and_workspaces.md) |
| **02. Triage, Vault & Characters** | Speed triage, batch import & strict OmniVaultX auto-routing, 3-layer deduplication, 614-tag taxonomy & character quotas. | [🗂️ Read Guide](README/02_triage_vault_and_characters.md) |
| **03. Story, Story Board & Templates** | Story Overview, Story Doctor, Chapters & Beats, image-free `Story Board` + `Loose Ideas` scratchpad & `v1.1.0` JSON templates. | [📖 Read Guide](README/03_story_board_and_templates.md) |
| **04. Pages, Affinity Sync & Publish** | Ordered Status Ledger, APFS hardlink Affinity Sync (`⌘R`), 5-stage Planner & T-14 Freeze, Print Specs & PDF/X-1a Merge. | [🖨️ Read Guide](README/04_pages_affinity_and_publish.md) |
| **05. Workspace 4 — SceneLab** | Text-only Engine 01 (`Premise Roulette`), Engine 02 (`Structure Builder`), editable Factory/General Element Pools & Story Logic. | [🧠 Read Guide](README/05_scenelab_workspace4.md) |
| **06. Architecture & Verification** | Repository directory map, SQLite WAL & isolated `w2_*` / `w3_*` / `sl_*` schemas, rolling backups & all 36 `CoreVerifier` suites. | [🏗️ Read Guide](README/06_architecture_and_verification.md) |
| **07. Build, Settings & Shortcuts** | macOS requirements, release packaging, CLI `--verify`, all 7 Settings tabs, keyboard shortcuts & license. | [⚡ Read Guide](README/07_build_settings_and_shortcuts.md) |

---

## ⚡ Quickstart (Build, Verify & Launch)

```bash
# 1. Build the release bundle (with AppIcon.icns and Resources)
./scripts/build_app.sh release

# 2. Run all 36 automated core verification checks
.build/release/OmniVaultX --verify

# 3. Launch OmniVaultX
open OmniVaultX.app
```

Expected verification tail:

```text
=== All 36 OmniVaultX Core Verification Checks Passed ===
```

*For full build prerequisites, optional PDF/X-1a dependencies, and keyboard shortcuts, see [Build, Settings, Shortcuts & License](README/07_build_settings_and_shortcuts.md).*

---

## 📄 License

Copyright © 2026 Daniel Wieser.

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License v3.0** as published by the Free Software Foundation. See [LICENSE](LICENSE) for complete details.
