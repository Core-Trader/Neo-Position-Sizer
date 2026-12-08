# Changelog

Neo Position Sizer releases by CoreTrader. For changes in the upstream Position Sizer, see [EarnForex/PositionSizer](https://github.com/EarnForex/PositionSizer).

## Unreleased

### Added
- `tools/Update-Upstream.ps1` moves Neo onto a new EarnForex Position Sizer release in one step. It merges the release, carries every Neo hook over with a three-way merge, updates the upstream version Neo names, checks every hook, and commits only if all of that is clean. `-DryRun` previews it. `tools/neo-hooks.psd1` lists the hooks, and `tools/Test-NeoHooks.ps1` checks them.
- Panel self-test `NeoSelfTest.mq5` for the Strategy Tester. It loads a signal into the real panel and checks the levels, chart lines, order type, position size and its split across TPs, the Telegram summary, the `risk` and `lots` commands, **Reset** and `hello`. It places no trades.
- **Neo checks** workflow: checks the hooks and the update tools on every pull request. **Upstream watch** workflow: fails daily while a newer EarnForex release is out.

### Changed
- Neo's hooks in upstream files are grouped so upstream releases merge without conflicts: one block after `#define VERSION` in `NeoPositionSizer.mq5` (the new `NeoSignals.mqh` holds the signal includes), and one block in the panel class in `Position Sizer.mqh`. Neo behaves the same.
- **Paste from clipboard** is now the only signal control on the panel: the **Paste signal** / **Hide signal** button is gone, and the clipboard button and its status line are always shown on the Main tab. The button is smaller, and it stays inside the panel wherever the panel is placed on the chart (it could appear outside it before). A status message too long for one line, such as a rejected signal with the expected format, wraps onto a second line instead of running past the panel edge; hover over it to see the whole message. The status line uses a slightly smaller font, and a rejected signal shows only the reason, such as `Use: BUY SYMB @ entry | SL: price | TP: Price1, Price2, ...`, which fits on one line; Telegram replies still start with "Signal rejected:". The panel self-test checks the button, the wrapping and that the format hint fits on one line (29 checks).

## Neo 1.1 (2026-12-07)

### Added
- Telegram messages older than `TelegramMaxMessageAgeSeconds` (new input, default 120 seconds; 0 = off) are ignored, so signals and commands sent while Neo was off never act late. Neo replies once with how many it ignored and when the oldest was sent.
- Only one chart reads the Telegram bot at a time; a second chart says so and works as a normal position sizer.
- Telegram text that is neither a signal nor a command gets a short "Not a signal or command" reply.
- **Reset** button on every Telegram sizing reply: puts Entry, Stop Loss, Take Profits and the stop-limit price back to start-up values. Inputs, the token file, risk and other panel settings are kept; orders and positions are not touched.
- `hello` (or `hi`, `ping`) in Telegram: Neo replies that it is on, with the broker, server and account type (demo or real), the chart's symbol and timeframe, the live Bid/Ask with the last quote time, and whether Telegram trading and MT5 Algo Trading are on.
- A signal whose pending entry is very close to the price (closer than the broker's stops level, or within twice the spread) is suggested as a market order (Instant) instead, with a line saying why in the review and the Telegram summary. A pending entry set on the panel that is that close gets the same warning in the summary.

### Changed
- With Telegram trading on, the sizing reply's buttons are **Trade** and **Reset** (Reset replaces Cancel). With trading off, the reply carries **Reset** alone. Confirm/Back and Switch chart/Cancel are unchanged.
- Neo's folder and main file no longer contain spaces: `MQL5/Experts/NeoPositionSizer/NeoPositionSizer.mq5`, which compiles straight to `NeoPositionSizer.ex5`. After updating, remove the old `MQL5\Experts\Neo Position Sizer` folder and attach Neo to your charts again. Panel settings are kept.
- A Telegram connection problem (such as WebRequest not allowed or a rejected token) now shows one alert and one log line instead of a log line every few seconds, and the log says when the connection is restored.
- Neo's own files moved from `MQL5\Files\PositionSizer` to `MQL5\Files\NeoPositionSizer`. Move `telegram_token.txt` there after updating; if it is still in the old folder, Neo's alert says to move it. The old folder can then be deleted.

## Neo 1.0 (based on Position Sizer 3.17)

### Added
- **Paste from clipboard** on the panel's Main tab: reads a full signal (any length, multi-line) from the Windows clipboard, reviews it, and loads Entry, Stop Loss and Take Profits by moving the chart lines. Needs **Allow DLL imports** for the EA.
- Signal checks: unique broker-symbol matching (for example `USDJPY.pro`), an offer to switch the chart for another symbol, and an Instant/Limit/Stop suggestion from the live quote.
- **Telegram signals** (input group "Neo Position Sizer: Telegram signals"): `EnableTelegramSignals`, `TelegramAllowedChatId`, `TelegramPollSeconds`. Only the allowlisted private chat is accepted; the bot token is read from `MQL5\Files\PositionSizer\telegram_token.txt`.
- Telegram sizing replies with order, SL, TPs, risk in % and money, and position size; `risk`, `lots` and `status` replies; a warning when the size cannot cover every TP.
- **Trading from Telegram** (`AllowTelegramTrading`, off by default): Trade/Cancel buttons, a Confirm step when the panel asks for confirmation, Switch chart/Cancel for other symbols, and a reply listing the tickets placed. Only the newest message's buttons work, and a tap places nothing if the panel changed since the message.
- User manual (`docs/user-manual.md`) and test scripts for the new features.

### Changed
- If the Telegram setup is incomplete, Neo keeps running with Telegram off and shows an alert explaining what to fix, instead of removing itself from the chart.
- Telegram is polled on every timer event, including when the market is closed.
- Neo's name, version and upstream credit appear in the EA description and in the changed source files.
