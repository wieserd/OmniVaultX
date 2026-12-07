# 🧭 Overview & Workspaces

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Next:** [Triage, Vault & Characters →](02_triage_vault_and_characters.md)

---

## What Is OmniVaultX?

**OmniVaultX** is a native **macOS 14.0+ (Sonoma)** SwiftUI desktop application for comic, manga, and graphic novel production. It runs **100% offline** with **zero third-party Swift package dependencies**, backed by a local **SQLite3 WAL** database and lossless image metadata embedding.

Across one unified binary (`OmniVaultX.app`), you can switch between **four distinct workspaces** depending on the phase of production — from text-only premise brainstorming to asset triage, Affinity layout sync, print cover specifications, and final PDF/X-1a merge.

---

## The 4 Workspaces

Switch workspaces at any time under **Settings (`⌘,`) → Change Workspace**:

| Workspace | Name | Primary Purpose | Persistence |
| :--- | :--- | :--- | :--- |
| **Workspace 1** | **Classic Studio + Guardrails** | Full end-to-end comic production pipeline (`Triage`, `Vault`, `Characters`, `Story` including `Story Board`, `Pages`, `Publish`) enhanced with soft chapter-length warnings and **T-14 Freeze** gate alerts. | Core SQLite tables |
| **Workspace 2** | **AI-Manga Production Manager (Phase 1)** | Spread-scaffold production workspace (`Dashboard`, `Characters`, `Planner`, `Candidates`, `QC & Export`) with 7-block prompt assembly and non-destructive candidate iterations. | Isolated `w2_*` tables |
| **Workspace 3** | **Enhanced Studio Lab (Option A)** | Everything in Workspace 1 plus interactive Option A blueprint tools directly inside the Studio inspector: **7-Block Prompt Builder**, **Beat Candidates**, and **Character Consistency Lock**. | Core tables + `w3_*` tables |
| **Workspace 4** | **SceneLab (Text-Only Brainstorming)** | Distraction-free, 100% offline text brainstorming & story logic environment featuring **Engine 01 (`Premise Roulette`)**, **Engine 02 (`Structure Builder`)**, shared **Element Pools**, **Continuity State**, and **Send to Story Board…** transfer. | Isolated `sl_*` tables |

---

## Workspace Switching & Data Isolation

- **Per-Project Isolation (Workspaces 1–3)**: Assets, characters, duplicate detection scopes, chapter templates, managed folders, and publish plans stay strictly scoped per comic project.
- **Namespace Isolation**: Workspace 2 (`w2_*`), Workspace 3 (`w3_*`), and Workspace 4 (`sl_*`) store their workspace-specific tables alongside the core SQLite database with cascading cleanup, so experimenting in one workspace never corrupts your production Studio data.
- **Bridge Between Text & Art**: In Workspace 4 (`SceneLab`), once an outline is ready, click **Send to Story Board…** in `Outline` to turn sections and entries into real Chapters and Beats inside your active Workspace 1 / Workspace 3 project.
