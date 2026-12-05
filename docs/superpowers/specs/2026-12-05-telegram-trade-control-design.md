# Neo Position Sizer Telegram Trade Control Design

Date: 2026-12-05

Neo Position Sizer is modified by CoreTrader, based on EarnForex Position Sizer 3.17.

## Intent

Let the user manage a signal from their phone or desk through the existing private Telegram bot. When a signal arrives, Neo replies with the sizing it calculated (risk %, risk in money, position size). The user can adjust risk or lots with a short reply, then place the trade with a button. Trading from Telegram is opt-in. With it off, Telegram delivers signals and receives the summary, but can never place trades.

This deliberately relaxes one boundary of the 2026-12-04 signal-intake design ("Telegram cannot approve or execute trades"), but only when the user turns the new setting on.

## Goals

- Reply to every Telegram signal with a summary: symbol, direction, order type, entry, SL, TP count, risk %, risk in account currency, position size.
- Let the user change risk (`risk 0.5`) or position size (`lots 0.2`) by text reply. Neo applies the change to the panel and replies with the updated summary.
- Let the user place the trade from Telegram with an inline **Trade** button, through the panel's existing trading code and limits.
- Report the outcome back to Telegram: the orders or positions placed, or that nothing was placed.
- Keep the panel's **Trade** button working as today, at all times.

## Non-goals

- No trading from typed text. A trade always needs a button tap.
- No managing open trades (move SL, close, partial close) from Telegram.
- No group or channel control. Only the allowlisted private chat.
- No Telegram control of the other panel settings (order type, TP shares, commission, and so on).
- No relay service, second bot, or cloud component.

## Anti-goals (failure even if it works)

- A trade placed without an explicit tap in the allowlisted chat.
- A tap on an old message trading a signal other than the latest one.
- Neo freezing on an MT5 popup while the user is away, so Telegram stops responding.
- Bypassing the panel's own trading limits.
- Showing or logging the bot token.

## Settings

Add one input to the existing group at the end of the inputs, "Neo Position Sizer: Telegram signals":

- `AllowTelegramTrading` (bool, default `false`): "Allow placing trades from Telegram (PC Trade button keeps working)."

It only has an effect when `EnableTelegramSignals` is on and Telegram setup succeeded.

## Behavior

### Telegram trading off (default)

Signals still open the MT5 review popup, as today. After the user accepts it and the values load, Neo replies in Telegram with the same summary as below, **without** Trade buttons. The `risk`, `lots` and `status` commands work too, because they only change the panel. Nothing can be traded from Telegram. (My call: the user first asked for the summary on its own, before trading.)

### Telegram trading on

1. **Signal arrives.** Parse it and resolve the symbol as today. **There is no MT5 review popup.** If parsing or symbol resolution fails, reply with the same error text the status line shows, and change nothing.
2. **Chart symbol mismatch.** Instead of the MT5 prompt, reply naming both symbols with buttons **[Switch chart] [Cancel]**. **Switch chart** uses the existing draft-file plus `ChartSetSymbolPeriod` flow. After the reload, the signal is applied again with source Telegram, which sends a fresh summary. The draft must therefore remember its source (Telegram or clipboard), not hard-code "paste".
3. **Load.** Load the values with the existing `LoadPositionSizerSignalLevels()`, then refresh the calculation.
4. **Summary reply**, with buttons **[Trade] [Cancel]**:

   ```text
   USDJPY BUY Limit @ 159.153
   SL 157.916 · 5 TPs (159.330 … 160.036)
   Risk 1.00% = 499.99 EUR
   Position size 0.26 lots
   Reply "risk 0.5" or "lots 0.2" to change.
   ```

   The values come from the panel after recalculation: `sets.Risk` (the risk % input), `OutputRiskMoney`, `OutputPositionSize`, the account currency, and the order type the panel will actually use (Instant, or the Buy/Sell Limit/Stop suggestion for Pending).
5. **Text commands** from the allowed chat. Matching is case-insensitive and accepts `,` as the decimal separator.
   - `risk <number>`: same effect as typing the number into the panel's Risk % input field (the `OnEndEditEdtRiskPIn` path). Reply with the updated summary and fresh buttons.
   - `lots <number>`: same effect as typing into the panel's Position size field (the `OnEndEditEdtPosSize` path). Reply with the updated summary and fresh buttons.
   - `status`: reply with the current summary and buttons.
   - Anything else is treated as a signal and goes through the parser. Its rejection text is returned as today.
   - The newest summary message becomes the only one whose buttons work.
6. **Trade tap.**
   - If the panel's *Ask for confirmation* setting (`sets.AskForConfirmation`, Trading tab) is on, reply with a final summary taken from the panel at that moment, with buttons **[Confirm] [Back]**. **Confirm** trades; **Back** removes the buttons.
   - If it is off, the tap trades immediately.
   - To trade, call the existing `DoTrade()` with `sets.AskForConfirmation` temporarily set to `false` (and restored afterwards), because Telegram has already confirmed and the MT5 box would freeze Neo.
7. **Result reply.** Before `DoTrade()`, record the set of order and position tickets for the trading symbol (and magic number, as the panel uses). Afterwards, report the new tickets:
   - With new tickets: "Placed 5 Buy Limit orders, 0.26 lots total: #123, #124, …"
   - With none: "No order was placed. See the MT5 Experts log for the reason (trading limits, market closed, broker rejection)."
8. **Cancel tap.** Remove the buttons from that message and reply "Cancelled". The panel is not changed.
9. **Stale taps.** Each summary and confirmation message is tracked by its Telegram `message_id`. A tap on any message other than the latest active one gets a short answer ("This signal is no longer active") and does nothing. After an EA restart, every old button is stale.

Every tap is acknowledged with `answerCallbackQuery`, so the phone stops showing its loading spinner.

### Panel

The Trade button and every panel control work as today. Changes made at the PC are reflected in the next summary or confirmation, because the trade always uses the panel's current values.

## Security

- Accept text and button taps only from the allowlisted private chat. For a button tap, check both `callback_query.from.id` and `callback_query.message.chat.id` against `TelegramAllowedChatId`, and require the chat type to be private.
- The panel's existing trading limits (max risk, max position size, max trades, max margin, and so on) apply unchanged, because trading goes through `DoTrade()`.
- The token stays in `telegram_token.txt` and is never printed or included in replies.

## Telegram API

Use `WebRequest` against `https://api.telegram.org`, which the user has already allowed:

- `getUpdates` (existing). The parser must split each update into **message** updates (text from the allowed private chat) and **callback_query** updates (button taps). A callback's embedded `message.text` is Neo's own message and must never be treated as a signal. Process updates one at a time and advance the stored offset past each one handled, as today.
- `sendMessage` with `reply_markup.inline_keyboard`, sent as a JSON POST (`Content-Type: application/json`). Escape the text for JSON.
- `editMessageReplyMarkup` to remove buttons after Cancel, Back, a stale or used tap, or a new summary.
- `answerCallbackQuery` for every tap.
- Callback data names the action and the message it belongs to, for example `trade`, `confirm`, `back`, `cancel`, `switch`, and is checked against the latest active `message_id`.

Neo must stay responsive. There are no new MessageBox calls on the Telegram trading path, and each request keeps the existing 4-second timeout.

## Approaches

1. **Extend the existing in-EA Telegram polling (selected).** Same bot, chat and poller, adding `sendMessage`, inline keyboards and callback handling. Nothing new to install, one process, and it reuses the allowlist and token file.
2. **A local relay process talking to Telegram and writing commands to files.** Simpler HTTP handling, but a second program to run, and the original design already rejected it.
3. **A separate trading bot.** Isolates the two roles, but splits one flow across two chats with no security gain over the allowlist.

## Code placement

Keep the fork's changes isolated, for clean upstream merges:

- The new Telegram send, keyboard and callback code goes in `SignalTelegram.mqh`, or a new `SignalTelegramTrade.mqh`.
- Integration goes in `Neo Position Sizer.mq5`: the signal-apply branch, the poll handler, the new input, and the trade bridge (ticket snapshot plus a `DoTrade()` call with confirmation suppressed).
- `Position Sizer Trading.mqh` (upstream `DoTrade`) stays unmodified. If the risk or lots edit handlers are not public, add the smallest public wrapper in `Position Sizer.mqh`.
- Unit-testable pieces (command parsing, summary text, callback data parsing, JSON escaping) go in the test script `MQL5/Scripts/PositionSizerSignalTests.mq5`.
- Credits: "Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17". No other attribution.

## Documentation

Update `docs/user-manual.md`:

- the new setting;
- the Telegram trading flow (summary, `risk` / `lots` / `status`, Trade and Confirm, results, stale messages);
- that the panel's trading limits apply;
- the security note: whoever controls the allowlisted Telegram account can trade, so keep Telegram secured.

## Left to the builder

- Exact wording of replies, within the examples above.
- How a summary lists 1 TP versus several.
- Whether `editMessageReplyMarkup` failures (for example, a message too old) are silently ignored. Suggested: ignore and log once.
- Internal structure of the update parser, as long as the message and callback separation holds.
