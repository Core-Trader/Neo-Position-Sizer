# Position Sizer Signal Intake Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add safe paste and Telegram signal intake to Neo Position Sizer, modified by CoreTrader and based on EarnForex Position Sizer, and update its manual and README visuals.

**Architecture:** A shared signal model/parser resolves symbols and recommends an order type from the live quote. Paste and an opt-in Telegram poller feed a shared review state; only the existing Position Sizer controls and trade button can proceed to an order.

**Tech Stack:** MQL5 Expert Advisor, MetaTrader chart controls, Telegram Bot HTTP `getUpdates`, Markdown, SVG/PNG assets.

**Spec:** `docs/superpowers/specs/2026-12-04-signal-intake-design.md`

## Global Constraints

- `EnableTelegramSignals` defaults to `false`; when false, no Telegram requests occur.
- Store the Telegram token only in terminal-local `MQL5/Files/PositionSizer/telegram_token.txt`.
- Never log or display the Telegram token or accept non-allowlisted/group chat messages.
- Never place, modify, or approve a trade from signal intake; the existing Trade control remains the final user action.
- Reject malformed or ambiguous signals without mutating existing Position Sizer settings.
- Preserve EarnForex attribution and Apache-2.0 licensing; label the fork as modified by CoreTrader.
- Credit all new commits and repo documentation to CoreTrader; do not name an AI tool as editor.
- Use `Neo Position Sizer` in user-facing project and terminal labels; keep the version numeric as `3.18`.
- Do not modify Core Signal EA.

## Review Focus

- Invalid or partial text must not overwrite live settings; manually inspect parser failure paths.
- A broker suffix with multiple candidates must fail closed; manually inspect exact/unique/ambiguous resolution paths.
- Chart symbol changes reinitialize the EA; ensure a confirmed draft is recovered once and stale drafts expire.
- Telegram polling must be inert when disabled and bounded by a short request timeout when enabled.
- Restarted polling must not replay old updates or create more than one staged signal.

---

### Task 1: Signal model, parser, and order recommendation

**Files:**
- Create: `MQL5/Experts/Position Sizer/SignalInput.mqh`
- Modify: `MQL5/Experts/Position Sizer/Position Sizer.mq5` to include the new module and set version `3.18`

**Interfaces:**
- Produces `TradeSignal` with direction, raw symbol, entry, stop loss, up to five target prices, and source.
- Produces `ParseTradeSignal(text, signal, error)` and `RecommendSignalEntryType(signal, symbol, tick, reason)`.
- Produces exact/unique-suffix `ResolveSignalSymbol(raw_symbol, resolved_symbol, ambiguous)`.

- [ ] Implement a pure parser for the documented grammar, decimal prices, and one through five comma-separated TPs. Trim whitespace, normalize BUY/SELL and LONG/SHORT aliases, and reject missing fields, extra targets, duplicate levels, non-positive values, and wrong side ordering.
- [ ] Recommend Instant at the executable quote within one trade tick; otherwise map BUY above Ask to Pending Stop, BUY below Ask to Pending Limit, SELL above Bid to Pending Limit, and SELL below Bid to Pending Stop.
- [ ] Resolve exact symbol first, then a unique broker suffix/prefix match; report no-match and ambiguous-match distinctly.
- [ ] Keep all parser/recommendation code independent from UI controls and HTTP.

### Task 2: Signal draft and Position Sizer review UI

**Files:**
- Modify: `MQL5/Experts/Position Sizer/Position Sizer.mqh`
- Modify: `MQL5/Experts/Position Sizer/Position Sizer.mq5`
- Create: `MQL5/Experts/Position Sizer/SignalReview.mqh`

**Interfaces:**
- Consumes `TradeSignal` from Task 1.
- Produces a pending review state populated only after valid parse and explicit Apply.

- [ ] Add a compact signal input control and Load action using existing chart-control patterns; expose the suggested direction/order type and a short reason.
- [ ] Show source, resolved symbol, entry, SL, all TPs, and existing sizing/risk/margin calculations before the existing trade action.
- [ ] For mismatched symbols, ask before chart switch; carry the draft across chart reinitialization exactly once. If `TradeSymbol` is set to a different symbol, reject with an explanation.
- [ ] Ensure invalid signals and later incoming messages cannot silently overwrite a draft or any existing settings.

### Task 3: Explicitly enabled Telegram adapter

**Files:**
- Create: `MQL5/Experts/Position Sizer/SignalTelegram.mqh`
- Modify: `MQL5/Experts/Position Sizer/Position Sizer.mq5`

**Interfaces:**
- Consumes Telegram text and emits `TradeSignal` into the same staged review path from Task 2.
- Inputs: `EnableTelegramSignals=false`, allowlisted private chat ID, polling interval, and token path fixed to the terminal-local path.

- [ ] Read token only when Telegram is enabled, polling a private allowlisted chat with short bounded HTTP requests; never expose token or request URL in logs/UI.
- [ ] Parse response fields safely, persist update offset after handling an update, ignore groups/non-text/untrusted chats, and do not replay already-seen updates after restart.
- [ ] When disabled, prove by code inspection that neither startup nor timer events perform Telegram I/O.
- [ ] Stage accepted messages for the existing review UI only; never call the trade path from Telegram handlers.

### Task 4: Manual, README, and visuals

**Files:**
- Create: `docs/user-manual.md`
- Create: `docs/updating-from-upstream.md`
- Modify: `README.md`
- Create: `CHANGELOG.md`
- Create: `README Images/Position Sizer Signal Paste.png`
- Create: `README Images/Position Sizer Telegram Review.png`

- [ ] Document build/install, Telegram WebRequest permission, opt-in setting, token file, chat allowlist, separate bot-token requirement, paste grammar, symbol prompt, suggested order types, and the final Trade action in plain language.
- [ ] Keep Stand With Ukraine and add Stand With Portugal immediately below it with the Portuguese flag image linked to its Wikimedia Commons source.
- [ ] Replace the inherited upstream screenshot reference with the two new captures, using demo/test data only and excluding account identifiers/tokens.
- [ ] Add a concise README line stating Neo Position Sizer is modified by CoreTrader and based on EarnForex Position Sizer; retain all upstream author and license notices.
- [ ] Add a `3.18` changelog entry and a short guide for bringing `EarnForex/PositionSizer` updates into the CoreTrader fork.

### Task 5: Integration review and release preparation

**Files:**
- Review all files changed above.

- [ ] Inspect the final diff for accidental edits to MQL4/upstream business logic and for preserved license notices.
- [ ] Compile the MT5 EA with MetaEditor if available and report the exact result; do not claim broker/demo validation unless performed.
- [ ] Confirm the local Neo Position Sizer fork branch `codex/telegram-signal-intake` tracks the CoreTrader fork and `upstream` points to EarnForex.
- [ ] Publish only the feature branch to the CoreTrader fork; do not alter the upstream repository or merge into the default branch.
