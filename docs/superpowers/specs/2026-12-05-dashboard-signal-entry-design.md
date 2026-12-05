# Neo Position Sizer Dashboard Signal Entry

Date: 2026-12-05

## Goal

Make manual signal pasting feel like part of the Neo Position Sizer dashboard instead of a separate chart control in the top-right corner. Keep this change within the Position Sizer repository; Core Signal EA remains a separate project.

## User flow

The dashboard has a **Signal** button. When collapsed, the paste controls are hidden. Clicking the button expands a compact area on the dashboard with a single-line signal field, a **Review signal** button, and a short status message. Clicking the toggle again collapses the area. A signal already applied to the position-sizing controls is not cleared when the area is collapsed.

```text
┌ Neo Position Sizer ───────────────────┐
│ Main | Risk | Margin | Swaps | Trading│
│ [Signal ▾]                             │
│ Paste: BUY USDJPY @ ... | SL: ...     │
│ [Submit]  Paste a signal here.         │
│ Entry / SL / TP / sizing controls ... │
└───────────────────────────────────────┘
```

## Behavior

- The dashboard button only shows or hides the paste area; it does not submit or trade.
- **Submit** parses and validates the pasted signal, then loads its direction, entry, stop loss, and take-profit values into the matching Neo Position Sizer fields after the existing signal review is accepted.
- Resolve the exact broker symbol first, otherwise use a unique broker prefix/suffix match. Reject ambiguous matches. If the resolved signal symbol differs from the chart where the EA is loaded, show a clear warning naming both symbols and ask before switching the chart. Do not load signal values on mismatch unless the user confirms the chart switch and the signal is reviewed again on the resolved chart.
- The suggested order type and reason remain visible in the review. The existing Trade button remains a separate action; Submit never places a trade.
- Invalid input, a cancelled review, or a rejected symbol does not alter current sizing values.
- The same dashboard paste entry remains available whether Telegram intake is enabled or disabled. Telegram continues to use the same review path.
- Replace the floating top-right paste field and its separate status label so there is one manual paste entry point.
- Keep the panel readable in light and dark modes and ensure the expanded controls do not overlap sizing controls or the chart edge. Collapsing restores the normal dashboard layout.

## Implementation direction

Use the existing Position Sizer dashboard controls and event handling, placing the toggle and expandable signal controls within the panel rather than introducing a second window or a separate chart overlay. Reuse the parser and apply function; do not duplicate signal logic. Preserve current persisted trading settings when the panel is expanded or collapsed.

## Alternatives considered

1. **Expandable dashboard area (selected):** keeps entry, review, and sizing together while keeping the default panel compact.
2. Separate compact signal window: simpler to isolate, but adds another window and splits the flow.
3. Dashboard button focusing the top-right chart field: smallest change, but leaves the paste area outside the dashboard.

## Out of scope

No changes to Core Signal EA, Telegram transport or configuration, signal syntax, order suggestions, trade execution, or upstream Position Sizer behavior beyond the dashboard placement of manual signal entry.
