# 🖨️ Pages, Affinity Sync & Publish

> **Part of OmniVaultX Documentation**  
> [⬅️ Return to Overview](../README.md) · **Prev:** [Story, Story Board & Templates](03_story_board_and_templates.md) · **Next:** [Workspace 4 — SceneLab →](05_scenelab_workspace4.md)

---

## 1. Pages (`⌘5`)

### Status Ledger (`FinishStudioView`)
- Displays an ordered sequence ledger of every page placed across your story chapters.
- Track both **Art Status** (`Open`, `Rework`, `Upscaling`, `Finished ✓`) and per-page **Speech Bubbles** (`is_speech_bubble_done`) side by side with page previews, notes, placement metadata, and chapter filtering.
- Speech bubble and finished counts roll up directly into the **Publication Planner**.

### Affinity Sync (`⌘R`)
- **One-Click Chapter Sync (`AffinitySyncEngine`)**: Mirrors Story chapters and ordered pages into numbered folders using space-saving **APFS hardlinks**, cleaning up stale files safely.
- **Two-Way Detached Sync (`VaultStore+ExternalSync`)**: Detects external edits and detached atomic saves made in Affinity Photo/Designer/Publisher (or your configured external editor) and pulls changes back without losing embedded OmniVaultX metadata.

---

## 2. Publish (`⌘6`)

### Overview — Publication Planner & T-14 Freeze Gate (`PublishPlannerEngine`)
- Set per-project **Planned Publication Date** (`+30d` / `+60d` / `+90d`), **Target Pages Override**, and per-project velocity overrides.
- **5-Stage Remaining Effort Model**: Calculates estimated workdays across:
  1. Missing Art
  2. Unfinished Art
  3. Speech Bubbles & Affinity Layout
  4. Cover & Proofreading
  5. Print Upload Buffer + configurable **Contingency %**
- Maps estimates onto selectable working weekdays (`Mon–Sun`).
- Tracks **Chapter Milestones** (`Lettered ✓` auto-detected from up-to-date Chapter PDFs or toggled manually with `letteredPagesOverride`), a **Pace & Bottleneck Advisor**, a **Launch Readiness Checklist**, and soft **T-14 Freeze** warnings visible in Workspace 1, Workspace 2, and Workspace 3.

### Cover & Print Specs (`PublishCoverSpecsView`)
- Built-in trim & bleed presets (`mm` and `in`) and paper stock calipers (`IngramSpark`, `KDP`, `Mixam`, custom).
- Live **Spine Width & Full-Wrap Cover Calculator** displaying dimensions in `mm`, `in`, and `px @ 300 DPI`.
- Inspects Front Cover, Back Cover, and Full-Wrap assets/PDFs for DPI and exact dimension compliance, plus live **ISBN-13 checksum** validation.

### Pre-Flight & Merge (`PublishExportEngine`)
- Link Chapter Affinity project files (`.afpub` / `.afdesign` / `.afphoto`) and exported Chapter PDFs.
- Flags missing artwork, unlettered chapters, or outdated PDFs prior to export.
- Strict PDF validation and **Final PDF/X-1a Merge** with selectable system or custom CMYK ICC profiles (`python3` + `PyPDF2` / `gs` Ghostscript integration).

### Manifest
- Displays complete volume production telemetry and maintains an automatic **Export History** log (`publish_export_history`) for every merged release PDF.
