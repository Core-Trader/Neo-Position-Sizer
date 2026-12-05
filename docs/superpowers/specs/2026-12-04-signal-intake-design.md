# Position Sizer Signal Intake Design

Date: 2026-12-04

## Intent

Extend the EarnForex Position Sizer, modified by CoreTrader and maintained separately as Neo Position Sizer, so the user can load a trade signal by pasting text or receiving it from a private Telegram bot. Neo Position Sizer analyzes the signal, displays the relevant options and sizing results, and waits for the user to apply it and use the existing trade action. Signal intake never places a trade by itself.

## Signal format

`BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683, 159.860, 160.036`

Parse direction, symbol, entry, stop loss, and one to five take-profit levels. Reject malformed, non-finite, zero, duplicate, or directionally invalid prices without changing the existing Position Sizer settings.

## Shared review flow

Manual paste and Telegram messages use one parser and the same review/apply path. The review shows the source, parsed values, broker-resolved symbol, suggested order type and reason, and Position Sizer's ordinary lot-size, risk, and margin results. Applying a reviewed signal fills the existing Position Sizer controls; its existing Trade button remains the last step. A second signal cannot replace a draft under review without an explicit user action.

Suggest an instant order when the entry is at the executable quote within one trade tick; for a buy use Ask, and for a sell use Bid. A buy entry above Ask suggests a pending Buy Stop; below Ask suggests a pending Buy Limit. A sell entry above Bid suggests a pending Sell Limit; below Bid suggests a pending Sell Stop. If quotes move and make the suggested pending order invalid before application, require a fresh review. The user can adjust the order type with existing Position Sizer controls.

Resolve the exact broker symbol first. Otherwise allow a unique normalized broker suffix/prefix match, such as `USDJPY` to `USDJPY.pro`; reject ambiguous matches. Ask before changing the chart symbol. If `TradeSymbol` overrides the chart, do not silently override it; reject a different signal symbol with a clear explanation.

## Telegram

Telegram intake is explicitly opt-in using `EnableTelegramSignals`, false by default. When disabled, the EA sends no Telegram requests and paste input remains available. When enabled, poll a private, allowlisted chat using a dedicated bot token, stored locally at `MQL5/Files/PositionSizer/telegram_token.txt`; never commit, display, or log the token. Use a short poll interval and timeout, persist the update offset to avoid replay, ignore groups and non-allowlisted messages, and stage each accepted message for the shared review flow. Use a separate bot token from Core Signal EA to avoid competing `getUpdates` pollers. Telegram cannot approve or execute trades.

## Project and release

Keep Neo Position Sizer independent from Core Signal EA and in its own `MQL5/Experts/Neo Position Sizer` folder. This is the EarnForex Position Sizer modified by CoreTrader. Preserve EarnForex copyright and Apache-2.0 notices. Credit all fork updates to CoreTrader; never identify an AI tool as the editor. Rename the project/repository to Neo Position Sizer and increment the CoreTrader fork version to 3.18. Keep custom parser and Telegram transport in separate files, with minimal integration points in the existing EA and UI.

## Documentation and README

Add a friendly `docs/user-manual.md` covering installation, WebRequest setup, the opt-in setting, local token and chat allowlist, paste and Telegram workflows, symbol confirmation, order suggestions, and demo use. Add `CHANGELOG.md` and an upstream-update guide so other users can build the CoreTrader-modified fork and merge future EarnForex updates. In the README, credit CoreTrader's modifications, retain the existing Stand With Ukraine badge, and add the `#MadeInPortugal` badge below it. Replace inherited Position Sizer screenshots with new captures of the signal workflow; capture only demo/test data and keep account identifiers and credentials out of the images.

## Alternatives considered

1. A shared parser and review path with manual paste and native Telegram polling (selected): one behavior, no relay dependency, and both requested intake sources.
2. A local Telegram relay that writes a file: less HTTP handling in the EA, but adds another service and delivery boundary.
3. Paste-only intake: smallest change, but does not provide the requested Telegram option.

## Boundaries

No Core Signal EA integration, relay/cloud execution, Telegram approval, account fan-out, automatic trading, or replacement of upstream attribution. Telegram remains off unless the user enables it.
