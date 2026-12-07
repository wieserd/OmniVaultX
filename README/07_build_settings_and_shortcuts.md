# ⚡ Build, Settings, Shortcuts & License

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Architecture & Verification](06_architecture_and_verification.md)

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

Run the automated **36-check core verification suite**:

```bash
.build/release/OmniVaultX --verify
```

Expected output ends with:

```text
=== All 36 OmniVaultX Core Verification Checks Passed ===
```

Launch the packaged application:

```bash
open OmniVaultX.app
```

---

## Settings (`⌘,`) — 7 Searchable Tabs

1. **Vault & Triage**: Switch active Workspace (`Workspace 1`–`4`), configure Managed Vault folder, Triage keep/reject file actions, Auto-Rename, Lossless Metadata Embedding, Include Subfolders, **Auto-Route OmniVaultX Images to Vault**, and Vault audit thresholds.
2. **Story**: Built-in & Custom `v1.1.0` JSON Story Templates (`omnivault.story-template`), sample template preview/download, Story Doctor thresholds, zoom sizes, and quota step increments (`+1` / `+5` / `+10`).
3. **Apps & Publish**: External editor executable (Affinity), Affinity export root, Copy Imported Chapter PDFs option, and default Publish CMYK ICC profiles.
4. **Planner**: Publication Planner stage velocities, working weekdays (`Mon–Sun`), buffers, risk thresholds, and print unit display (`mm` / `in`).
5. **Database**: Rolling 10-minute + hourly backups, live restore, SQLite `VACUUM` optimization, and disk Thumbnail Cache clear/stats.
6. **Shortcuts**: Complete interactive shortcut reference.
7. **About**: Version and application metadata.

---

## Keyboard Shortcuts

### Studio Mode (Workspaces 1 & 3)
| Shortcut | Action |
| :--- | :--- |
| `⌘1` – `⌘6` | Switch between `Triage`, `Vault`, `Characters`, `Story`, `Pages`, and `Publish` |
| `⌘,` | Open **Settings** |
| `⌘K` | Open **Quick Jump** overlay |
| `⌘\` | Toggle Right **Inspector** |
| `⌘0` | Toggle Mascot **Standby** overlay |
| `⌘R` | Refresh external Affinity / editor edits |
| `K` / `X` / `U` | In Triage: **Keep**, **Reject**, or mark **Undecided** and advance |
| `←` / `→` | Step through Filmstrip items in Triage |
| `Space` | Toggle Quick Look overlay for focused Vault asset |
| `Esc` | Close active modal, Quick Look, dropdown, or Quick Jump |

### Workspace 4 (`SceneLab`)
| Shortcut | Action |
| :--- | :--- |
| `⌘1` | **Projects** |
| `⌘2` | **Premise Roulette** (Engine 01) |
| `⌘3` | **Structure Builder** (Engine 02) |
| `⌘4` | **Outline** |
| `⌘5` | **Element Pools** |
| `⌘6` | **Characters** |
| `⌘7` | **World & Rules** |
| `⌘8` | **Motifs** |
| `⌘9` | **Story Logic / Continuity / History** |
| `⌘\` | Toggle Element Inspector |
| `⌘,` | Open OmniVaultX Settings (Workspace Switcher) |

---

## License

Copyright © 2026 Daniel Wieser.

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License v3.0** as published by the Free Software Foundation. See [LICENSE](../LICENSE) for the full license text.
