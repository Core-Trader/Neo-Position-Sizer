# Neo Position Sizer Dashboard Signal Entry Implementation Plan

> **For agentic workers:** Execute this plan inline, task by task, using test-first changes and verifying each result. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the top-right signal paste overlay with an expandable signal entry area in the Neo Position Sizer dashboard.

**Architecture:** Keep the upstream Position Sizer source under `MQL5/Experts/Position Sizer` and place the complete CoreTrader version under `MQL5/Experts/Neo Position Sizer`. Add the toggle, paste field, Submit button, and status label as controls owned by Neo's existing panel. Reuse the parser, symbol resolver, chart-switch warning, suggested-order review, and field-loading function; do not introduce new trading behavior.

**Tech Stack:** MQL5, MetaTrader 5 standard dialog controls, existing MT5 script checks.

**Spec:** `docs/superpowers/specs/2026-12-05-dashboard-signal-entry-design.md`

## Global Constraints

- Keep this work in the Position Sizer repository; Core Signal EA is a separate project.
- Preserve the existing symbol-mismatch warning and ask before switching chart symbols.
- Reject ambiguous broker symbol matches.
- Submit loads signal values only after review; it must never place a trade.
- Preserve CoreTrader attribution and the existing EarnForex license/copyright notices.

## Review Focus

- Collapsed controls remain hidden while the toggle stays visible on the Main tab.
- Expanding adds the paste field and Submit control without overlapping sizing fields or chart edge.
- Switching away from and back to Main restores the toggle and the correct expanded/collapsed state.
- Invalid or ambiguous signals leave the current Entry, SL, and TP values unchanged.
- A signal symbol that differs from the chart names both symbols in a warning and asks before switching.

---

### Task 1: Separate Neo source tree and signal dashboard helpers

**Files:**
- Create: `MQL5/Experts/Neo Position Sizer/` as a complete self-contained MT5 EA source tree copied from the current CoreTrader-modified Position Sizer tree.
- Preserve: `MQL5/Experts/Position Sizer/` as the unmodified upstream source tree.
- Rename copied entry point to: `MQL5/Experts/Neo Position Sizer/Neo Position Sizer.mq5`
- Create: `MQL5/Experts/Neo Position Sizer/SignalDashboard.mqh`
- Modify: `MQL5/Scripts/PositionSizerSignalTests.mq5`
- Modify: `MQL5/Scripts/PositionSizerDashboardSignalTests.mq5`

**Interfaces:**
- Produces `PositionSizerSignalToggleCaption(const bool expanded)` returning `"Paste signal"` when collapsed and `"Hide signal"` when expanded.
- Produces `BuildPositionSizerChartMismatchPrompt(const string signal_symbol,const string chart_symbol)` naming both symbols and asking whether to switch.

- [x] **Step 1: Copy the complete current fork source into `MQL5/Experts/Neo Position Sizer/`**, including images, translations, upstream dependencies, and CoreTrader signal-intake files; rename the main EA source to `Neo Position Sizer.mq5`.
- [x] **Step 2: Restore tracked upstream files in `MQL5/Experts/Position Sizer/` from the repository base and remove only the CoreTrader-only intake files there.** Confirm the two source trees are separate and the original upstream tree has no diffs.
- [x] **Step 3: Point both signal test scripts at `MQL5/Experts/Neo Position Sizer/`** and confirm they compile against Neo's source.
- [x] **Step 4: Add failing assertions** for both toggle captions and mismatch text containing the signal and chart symbols.
- [x] **Step 5: Implement the two helpers** in `SignalDashboard.mqh` and include it from the Neo EA and its signal test script.
- [ ] **Step 6: Recompile and run the signal checks**; both signal test scripts compile with 0 errors and 0 warnings; runtime execution remains to be verified in MT5.

### Task 2: Expandable controls inside the dashboard

**Files:**
- Modify: `MQL5/Experts/Neo Position Sizer/Position Sizer.mqh`
- Modify: `MQL5/Experts/Neo Position Sizer/Neo Position Sizer.mq5`
- Test: MetaTrader 5 demo terminal, attached Neo Position Sizer dashboard

**Interfaces:**
- The panel owns a `Signal`/`Hide signal` toggle, a single-line signal edit, a `Submit` button, and a status label.
- Submit forwards the entered text to the existing `ApplyPositionSizerSignalText` path with source `paste`.

- [x] **Step 1: Add the dashboard toggle click handler** and confirm it changes only the display state.
- [x] **Step 2: Create and register the controls** in the Main tab; default the edit, Submit button, and status label to hidden.
- [x] **Step 3: Extend Main-tab visibility and panel sizing** so the collapsed dashboard stays compact and the expanded row appears above the URL/footer without overlap.
- [x] **Step 4: Replace the top-right chart overlay** with the dashboard Submit action; retain shared review, mismatch warning, and no-trade behavior.
- [x] **Step 5: Compile the full EA** with MetaEditor and resolve all compile errors. Portable MT5 build: 0 errors, 0 warnings.
- [ ] **Step 6: Install in the OANDA demo terminal and verify** collapsed/expanded/toggle-back, sample signal field loading, and mismatch warning/cancel. Confirm no positions or orders are created.

### Task 3: User-facing instructions

**Files:**
- Create or update: `docs/user-manual.md`

- [x] Explain how to open the dashboard Signal area, paste and Submit a signal, respond to a chart-symbol warning, and then review sizing before using the separate Trade button.
- [x] Re-read the instructions against the EA inputs and control names in source.

### Task 4: CoreTrader modification credits

**Files:**
- Modify: `README.md`
- Modify: modified Neo MQL5 source files whose headers/property text name EarnForex
- Modify: relevant signal-intake and dashboard design/plan documents that refer to EarnForex

- [x] Keep EarnForex copyright, license, author, and upstream links intact; add a nearby, clear **Modified by CoreTrader** credit to modified source headers.
- [x] Change the README badge label and SVG text to `#MadeInPortugal`, keeping the existing SVG file path and Portugal image link.
- [x] Identify the repo as Neo Position Sizer, modified by CoreTrader and based on EarnForex Position Sizer, in the README while keeping upstream references.
- [x] Add the same CoreTrader modification context to relevant project documents that mention EarnForex.
- [ ] Search modified source and relevant documents again and confirm each EarnForex reference that describes the project or its files is paired with the CoreTrader modification credit; legal copyright/license notices remain unchanged.
