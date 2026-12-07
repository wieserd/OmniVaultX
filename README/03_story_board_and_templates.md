# 📖 Story, Story Board & Templates

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Triage, Vault & Characters](02_triage_vault_and_characters.md) · **Next:** [Pages, Affinity Sync & Publish →](04_pages_affinity_and_publish.md)

---

The **Story (`⌘4`)** studio organizes four sub-tabs in order: **Overview | Chapters | Story Board | Templates**.

---

## 1. Story Overview

- **Screen-Time & Status Matrix**: Cross-chapter heatmap of Character × Chapter presence (`StoryOverviewModels`), including Lead vs. Co-Star counts and unassigned placements.
- **Lead vs. Co-Star Pairings**: Analyze recurring character pairings across chapters.
- **Story Quotas (`StoryQuotaEngine`)**: Track quotas strictly for artwork actually placed inside Story chapters/beats.
- **Open Gaps (`StoryGap`)**: Highlight chapters/beats short of target page counts and export missing render shot lists.
- **Story Doctor**: Structural and recurring motif audits (`project_story_motifs`) with dismissible findings (`story_audit_dismissals`).

---

## 2. Chapters

- Hierarchical **Chapters & Beats** workbench (`StoryStudioView`) with expandable chapter trees, beat target pages, placement sequence notes, drag/button reordering, and collapsible bottom **Vault Drawer** for fast placement.
- **Duplicate-Aware Conflict Resolution**: Placing an image already used elsewhere prompts cleanly to **Move Here**, **Reuse in Both**, or **Cancel**.
- **Soft Length Guardrails** (active in Workspace 1 and Workspace 3): Flags chapters exceeding standard/max page thresholds (`>12p` / `>16p`) without locking creative edits.
- **Workspace 3 Option A Tools**: Adds an inline beat mode strip (**Placed Pages | Candidates**) with **Character Consistency Lock** warnings and 1-click **Copy 7-Block Prompt**.

---

## 3. Story Board (Image-Free Story Builder)

Built for designing, restructuring, and outlining your narrative **before any artwork exists** (`StoryBoardView`, strictly English UI, available in both **Workspace 1** and **Workspace 3**):

- **Switchable `Board | Outline` Modes**:
  - **`Board` (Corkboard)**: Horizontal columns for real `StoryChapter`s (color swatch picker, editable title, purpose & dialogue ideas, target pages with live beat sum & 1-click `Sync`, soft length warning badge, `←`/`→` reorder) containing slim text-only beat cards (`↑`/`↓`, **Move…** to another chapter, **Chapters →** jump, inline note/page editor, quick `+ Beat`).
  - **`Outline`**: Calm vertical writing document with generous inline editors for chapter **Purpose / Arc Goal**, **Dialogue Ideas**, and per-beat **Scene Notes & Beat Summary**.
- **`Loose Ideas` Scratchpad (`story_scratchpad_ideas`)**: Toggleable sidebar for unplaced scene fragments, dialogue hooks, and estimated page counts; promote any card into any chapter beat in one click (`Promote to Chapter`).
- **Live Sync**: Mutates real `story_chapters` and `story_beats` directly so edits appear immediately in **Chapters**, **Overview**, **Pages**, **Publish**, and **Export Template JSON…**.

---

## 4. Templates (`v1.1.0`)

- Built-in and persistent Custom JSON templates using the `omnivault.story-template` schema.
- Supports **Required Cast** matching (with disambiguation sheets for ambiguous character matches), auto-created `customTags`, story-wide `storyQuotas`, and chapter `quotas`.
- Supports both **Append** (non-destructive) and **Replace** workflows, plus **Export Story as Template JSON…** to save your own outlined structure for reuse.
