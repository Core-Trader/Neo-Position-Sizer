# Telegram Trade Control Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Neo replies to Telegram signals with its sizing, accepts `risk` / `lots` / `status` replies, and, when `AllowTelegramTrading` is on, places the trade from an inline **Trade** button through the panel's existing `DoTrade()`.

**Architecture:** Extend the existing in-EA Telegram poller. Pure, testable helpers (command parsing, update parsing, summary text, JSON escaping, callback data) live in a new `SignalTelegramTrade.mqh`. Integration code lives in `Neo Position Sizer.mq5`. Upstream `Position Sizer Trading.mqh` is not modified.

**Tech Stack:** MQL5 (MT5), the Telegram Bot API via `WebRequest`, MetaEditor CLI builds in the portable terminal `C:\OANDA TMS MT5 Terminal`.

**Spec:** `docs/superpowers/specs/2026-12-05-telegram-trade-control-design.md`

## Global Constraints

- New input `AllowTelegramTrading` (bool, default `false`), last in the group "Neo Position Sizer: Telegram signals", comment: `Allow placing trades from Telegram (PC Trade button keeps working).`
- Accept only the allowlisted private chat: `TelegramAllowedChatId`, chat type `private`. For callbacks, check both `from.id` and `message.chat.id`.
- No new `MessageBox` on the Telegram path when `AllowTelegramTrading` is on. A trade needs a button tap; text never trades.
- The bot token is never printed or sent in replies.
- Credits in new files: `// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.` No other attribution anywhere (code, commits, PR).
- Do not modify `MQL4/`, `MQL5/Experts/Position Sizer/`, or `Position Sizer Trading.mqh`.
- Commits are authored `CoreTrader <333476105+Core-Trader@users.noreply.github.com>`, with no trailers.
- Build: `C:\Users\vasco\AppData\Local\Temp\claude\s\569330804417\scratchpad\build.ps1`. Expected: `Result: 0 errors, 0 warnings` for the EA and both scripts.

## Review Focus

- A button tap's update contains Neo's own message `text`. It must never be parsed as a signal or command (Task 2 test `callback text not treated as message`).
- A tap from another chat or user on a forwarded or shared message is ignored (Task 2 test `callback from other user ignored`).
- A tap on an older summary after `risk 0.5` produced a newer one is refused (Task 4 verification: stale tap).
- Decimal comma and mixed case: `RISK 0,5` works; `risk 0` and `lots -1` are rejected without changing the panel (Task 1 tests).
- A trade tap while the market is closed or limits block it replies "No order was placed…" rather than staying silent (Task 4 verification).

---

### Task 1: Pure helpers: commands, summary text, JSON escaping, callback data

**Files:**
- Create: `MQL5/Experts/Neo Position Sizer/SignalTelegramTrade.mqh`
- Test: `MQL5/Scripts/PositionSizerSignalTests.mq5` (add `#include "..\Experts\Neo Position Sizer\SignalTelegramTrade.mqh"`)

**Interfaces (Produces):**
- `enum TelegramCommand { TG_CMD_NONE, TG_CMD_RISK, TG_CMD_LOTS, TG_CMD_STATUS };`
- `TelegramCommand ParseTelegramCommand(const string text, double &value)`. A single word (`risk`/`lots`/`status`, any case), then one positive number for risk and lots. Accepts `,` as the decimal separator. Returns `TG_CMD_NONE` for anything else (including `risk 0` and `lots -1`).
- `string TelegramJsonEscape(const string text)`. Escapes `"` `\` and newline (`\n`).
- `string BuildTelegramCallbackData(const string action, const long message_key)` returns `action:key`.
- `bool ParseTelegramCallbackData(const string data, string &action, long &message_key)`
- `string BuildTelegramTradeSummary(const string symbol, const bool buy, const string order_name, const int digits, const double entry, const double stop_loss, const double &targets[], const int target_count, const double risk_percent, const double risk_money, const string currency, const double lots, const int lot_digits, const bool trading_enabled)`. Format as in the spec. The last line is `Reply "risk 0.5" or "lots 0.2" to change.`

- [ ] **Step 1: Write the failing tests** in `OnStart()` before the final `PrintFormat`:

```mql5
double v=0;
Check(ParseTelegramCommand("risk 0.5",v)==TG_CMD_RISK && MathAbs(v-0.5)<1e-9,"risk command");
Check(ParseTelegramCommand("RISK 0,5",v)==TG_CMD_RISK && MathAbs(v-0.5)<1e-9,"risk decimal comma and case");
Check(ParseTelegramCommand("lots 0.2",v)==TG_CMD_LOTS && MathAbs(v-0.2)<1e-9,"lots command");
Check(ParseTelegramCommand("status",v)==TG_CMD_STATUS,"status command");
Check(ParseTelegramCommand("risk 0",v)==TG_CMD_NONE && ParseTelegramCommand("lots -1",v)==TG_CMD_NONE,"non-positive values rejected");
Check(ParseTelegramCommand("BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330",v)==TG_CMD_NONE,"signal is not a command");
Check(TelegramJsonEscape("a\"b\\c\nd")=="a\\\"b\\\\c\\nd","json escape");
string act=""; long key=0;
Check(ParseTelegramCallbackData(BuildTelegramCallbackData("trade",42),act,key) && act=="trade" && key==42,"callback data round trip");
Check(!ParseTelegramCallbackData("garbage",act,key),"bad callback data rejected");
double tps[]={159.330,159.506,159.683,159.860,160.036};
string summary=BuildTelegramTradeSummary("USDJPY",true,"Buy Limit",3,159.153,157.916,tps,5,1.0,499.99,"EUR",0.26,2,true);
Check(StringFind(summary,"USDJPY BUY Limit @ 159.153")>=0 && StringFind(summary,"5 TPs")>=0 &&
      StringFind(summary,"Risk 1.00% = 499.99 EUR")>=0 && StringFind(summary,"0.26 lots")>=0,"summary shows sizing");
```

- [ ] **Step 2: Build. Expected:** compile errors for the undeclared helpers.
- [ ] **Step 3: Implement the helpers** in `SignalTelegramTrade.mqh` (include guard `CORETRADER_SIGNAL_TELEGRAM_TRADE_MQH`). The order name in the header line drops the duplicated direction: `"Buy Limit"` becomes `BUY Limit`, and `"Instant market order"` becomes `BUY Instant`.
- [ ] **Step 4: Build. Expected:** 0 errors. In MT5, run `PositionSizerSignalTests` and expect `failed=0`.
- [ ] **Step 5: Commit** `feat: add Telegram command and summary helpers`.

### Task 2: Telegram transport: update parsing, send, edit, answer

**Files:**
- Modify: `MQL5/Experts/Neo Position Sizer/SignalTelegram.mqh` (replace the single-message result of `PollPositionSizerTelegram`)
- Test: `MQL5/Scripts/PositionSizerSignalTests.mq5`

**Interfaces:**
- Consumes: `JsonIntegerAfter`, `JsonStringAfter` (existing), `TelegramJsonEscape` (Task 1).
- Produces:
  - `enum TelegramUpdateKind { TG_UPDATE_NONE, TG_UPDATE_TEXT, TG_UPDATE_CALLBACK };`
  - `struct TelegramUpdate { TelegramUpdateKind kind; long update_id; string text; string callback_id; string callback_data; long message_id; };`
  - `bool ParseTelegramUpdate(const string json, const long allowed_chat, TelegramUpdate &update, long &next_offset)`. This is pure. It takes the first update in `json`. `next_offset` is that update's id + 1. `kind` is `TG_UPDATE_NONE` when the update is not from the allowed private chat or has no text or data. It returns `false` only when the JSON has no `update_id`.
    - A text update is a `"message"` object.
    - A callback update is a `"callback_query"` object: `callback_id` from its `"id"`, `callback_data` from `"data"`, and `message_id` from its `"message"`. Allowed only when `from.id == allowed_chat` and `message.chat.id == allowed_chat`. Its `message.text` is ignored.
  - `bool PollPositionSizerTelegram(const string token, const long allowed_chat, const long offset, TelegramUpdate &update, long &next_offset, string &error)`. It requests `getUpdates?offset=…&limit=1&timeout=0` and returns one update via `ParseTelegramUpdate`. Its error messages are unchanged.
  - `long SendTelegramMessage(const string token, const long chat, const string text, const string keyboard_json, string &error)`. POSTs JSON to `sendMessage`; `keyboard_json` is `""` (no markup) or an `inline_keyboard` array. It returns the new `message_id`, or 0 on failure.
  - `string TelegramKeyboard(const string label1, const string data1, const string label2, const string data2)` returns `[[{"text":..,"callback_data":..},{..}]]`.
  - `void ClearTelegramButtons(const string token, const long chat, const long message_id)`: `editMessageReplyMarkup` with an empty keyboard; failures are ignored.
  - `void AnswerTelegramCallback(const string token, const string callback_id, const string text)`.

- [ ] **Step 1: Write the failing tests** with fixture JSON strings:

```mql5
TelegramUpdate u; long next=0;
string txt="{\"ok\":true,\"result\":[{\"update_id\":10,\"message\":{\"message_id\":5,\"from\":{\"id\":77},\"chat\":{\"id\":77,\"type\":\"private\"},\"text\":\"risk 0.5\"}}]}";
Check(ParseTelegramUpdate(txt,77,u,next) && u.kind==TG_UPDATE_TEXT && u.text=="risk 0.5" && next==11,"text update parsed");
string cb="{\"ok\":true,\"result\":[{\"update_id\":11,\"callback_query\":{\"id\":\"abc\",\"from\":{\"id\":77},\"message\":{\"message_id\":9,\"chat\":{\"id\":77,\"type\":\"private\"},\"text\":\"BUY USDJPY @ 1 | SL: 0.5 | TP: 2\"},\"data\":\"trade:9\"}}]}";
Check(ParseTelegramUpdate(cb,77,u,next) && u.kind==TG_UPDATE_CALLBACK && u.callback_id=="abc" &&
      u.callback_data=="trade:9" && u.message_id==9 && u.text=="","callback text not treated as message");
string cb_other="{\"ok\":true,\"result\":[{\"update_id\":12,\"callback_query\":{\"id\":\"x\",\"from\":{\"id\":55},\"message\":{\"message_id\":9,\"chat\":{\"id\":77,\"type\":\"private\"}},\"data\":\"trade:9\"}}]}";
Check(ParseTelegramUpdate(cb_other,77,u,next) && u.kind==TG_UPDATE_NONE && next==13,"callback from other user ignored");
string group="{\"ok\":true,\"result\":[{\"update_id\":13,\"message\":{\"message_id\":6,\"chat\":{\"id\":77,\"type\":\"group\"},\"text\":\"status\"}}]}";
Check(ParseTelegramUpdate(group,77,u,next) && u.kind==TG_UPDATE_NONE,"group message ignored");
Check(!ParseTelegramUpdate("{\"ok\":true,\"result\":[]}",77,u,next),"empty result");
Check(StringFind(TelegramKeyboard("Trade","trade:9","Cancel","cancel:9"),"\"callback_data\":\"trade:9\"")>=0,"keyboard json");
```

- [ ] **Step 2: Build. Expected:** compile errors for the undeclared names.
- [ ] **Step 3: Implement** the parser and the transport functions. Use `WebRequest("POST", url, "Content-Type: application/json\r\n", 4000, body, result, headers)`, with the body from `StringToCharArray(json, body, 0, WHOLE_ARRAY, CP_UTF8)` with the trailing null removed. Read `message_id` from the `sendMessage` response with `JsonIntegerAfter(response, "\"message_id\"", …)`.
- [ ] **Step 4: Build. Expected:** 0 errors. Run the tests and expect `failed=0`.
- [ ] **Step 5: Commit** `feat: parse Telegram button taps and send inline keyboards`.

### Task 3: Panel wrappers for risk and lots

**Files:**
- Modify: `MQL5/Experts/Neo Position Sizer/Position Sizer.mqh` (public section near `SetSignalStatus`)

**Interfaces (Produces):**
- `void SetRiskPercentFromTelegram(const double risk)`. Sets `m_EdtRiskPIn` text to `DoubleToString(risk, 2)`, then calls `OnEndEditEdtRiskPIn()`.
- `void SetPositionSizeFromTelegram(const double lots)`. Sets `m_EdtPosSize` text to `DoubleToString(lots, 8)`, then calls `OnEndEditEdtPosSize()`.

- [ ] **Step 1: Add both public methods** (bodies are 2 lines each; they reuse the private handlers so behavior matches typing into the fields).
- [ ] **Step 2: Build. Expected:** 0 errors.
- [ ] **Step 3: Commit** `feat: expose panel risk and lots setters for Telegram`.

### Task 4: EA integration

**Files:**
- Modify: `MQL5/Experts/Neo Position Sizer/Neo Position Sizer.mq5`

**Interfaces:**
- Consumes: everything from Tasks 1–3, plus the existing `LoadPositionSizerSignalLevels`, `ApplyPositionSizerSignalText`, `SaveChartSwitchSignal` / `LoadChartSwitchSignal`, `RecommendPositionSizerEntryType`, `SuggestedOrderName`, `DoTrade()`, `sets`, `OutputRiskMoney`, `OutputPositionSize`, `AccountCurrency`, `LotStep_digits`.
- Produces (globals): `long TelegramActiveMessageId=0;` (the only message whose buttons work) and `bool TelegramAwaitingConfirm=false;`.

- [ ] **Step 1: Add the input** `AllowTelegramTrading` after `TelegramPollSeconds` (Global Constraints wording).
- [ ] **Step 2: Make the chart-switch draft remember its source.** `SaveChartSwitchSignal(text, source)` writes the source on line 1 and the text on line 2. `LoadChartSwitchSignal(string &source)` returns the text. Re-apply it with the saved source.
- [ ] **Step 3: Branch `ApplyPositionSizerSignalText` on `source=="Telegram" && AllowTelegramTrading`.**
  - Rejections reply with the same text via `SendTelegramMessage` as well as the status line.
  - A symbol mismatch replies with `BuildPositionSizerChartMismatchPrompt` plus buttons `Switch chart` / `Cancel` (`switch:<id>` / `cancel:<id>`), stores the signal text for the switch, and returns.
  - Otherwise there is no review popup and no quote re-check: call `LoadPositionSizerSignalLevels`, then `SendTelegramSummary()`.
  - For every other source, or with trading off, keep today's popup flow. After values load from a Telegram source, call `SendTelegramSummary()` without buttons.
- [ ] **Step 4: Add `void SendTelegramSummary()`.** It builds the summary from the panel:
  - `sets.TradeDirection`, `sets.EntryLevel`, `sets.StopLossLevel`, `sets.TP[]` / `sets.TakeProfitsNumber`, `sets.Risk`, `OutputRiskMoney`, `AccountCurrency`, `OutputPositionSize`, `_Digits`, `LotStep_digits`.
  - The order name: for Instant, `SuggestedOrderName(SIGNAL_ORDER_INSTANT, buy)`; for Pending, from `RecommendPositionSizerEntryType` with the current tick.
  - Clear the previous active message's buttons, send the summary with `Trade` / `Cancel` buttons when `AllowTelegramTrading` (no keyboard otherwise), and store the returned id in `TelegramActiveMessageId`. Set `TelegramAwaitingConfirm=false`.
- [ ] **Step 5: Rework `PollPositionSizerTelegramIfDue()` to dispatch `TelegramUpdate`.**
  - For `TG_UPDATE_TEXT`: `ParseTelegramCommand`. Risk or lots call the Task 3 setter, then `ExtDialog.RefreshValues()`, then `SendTelegramSummary()`. Status calls `SendTelegramSummary()`. `TG_CMD_NONE` calls `ApplyPositionSizerSignalText(text, "Telegram")`.
  - For `TG_UPDATE_CALLBACK`: always `AnswerTelegramCallback`. Parse the data. If `key != TelegramActiveMessageId` or the message id differs, answer "This signal is no longer active", clear that message's buttons, and stop. Then:
    - `trade`: if trading is off, ignore. If `sets.AskForConfirmation`, send a confirmation (summary plus buttons `Confirm` / `Back`), make it the active message, and set `TelegramAwaitingConfirm=true`. Otherwise run `TelegramPlaceTrade()`.
    - `confirm`: only if `TelegramAwaitingConfirm`, run `TelegramPlaceTrade()`.
    - `back` / `cancel`: clear buttons, reply "Cancelled", and set `TelegramActiveMessageId=0`.
    - `switch`: run the existing switch flow with the stored text and source `"Telegram"`.
  - Advance and save the offset after each update, whatever its kind.
- [ ] **Step 6: Add `void TelegramPlaceTrade()`.**
  - Clear the active buttons and set `TelegramActiveMessageId=0`.
  - Snapshot the order and position tickets for `SymbolForTrading`, from `OrdersTotal`/`OrderGetTicket` and `PositionsTotal`/`PositionGetTicket`.
  - Run `bool saved=sets.AskForConfirmation; sets.AskForConfirmation=false; DoTrade(); sets.AskForConfirmation=saved;`
  - Diff the tickets. Reply `Placed N order(s)/position(s), X lots total: #t1, #t2…` (summing the volume of the new ones), or `No order was placed. See the MT5 Experts log for the reason (trading limits, market closed, broker rejection).`
- [ ] **Step 7: Build. Expected:** 0 errors, 0 warnings.
- [ ] **Step 8: Verify on the demo terminal**, with `AllowTelegramTrading=true` and Ask for confirmation on. Each check needs a person on the phone and the panel visible:
  1. Send the sample signal. Expect the summary with buttons and no MT5 popup.
  2. Send `risk 0.5`. Expect a new summary showing 0.50%, with the panel's Risk % field matching.
  3. Tap **Trade** on the *old* summary. Expect "no longer active".
  4. Tap **Trade** on the new one, then **Confirm**. Expect a result reply with tickets (on the weekend: "No order was placed…").
  5. Tap **Cancel** on a fresh summary. Expect "Cancelled", with the panel unchanged.
  6. Set `AllowTelegramTrading=false`, then send the signal. Expect the MT5 popup, then a summary without buttons.
- [ ] **Step 9: Commit** `feat: control Telegram signals and trades from the chat`.

### Task 5: Manual and PR

**Files:**
- Modify: `docs/user-manual.md` (Telegram section, plus the troubleshooting entries named in the spec's Documentation section)

- [ ] **Step 1: Document** the setting, the flow (summary, `risk` / `lots` / `status`, Trade/Confirm/Cancel, results, stale messages), that the panel's limits apply, and the security note (whoever controls the allowlisted Telegram account can trade).
- [ ] **Step 2: Commit** `docs: explain Telegram trade control`, push `claude/telegram-trade-control`, and open a PR against `claude/codebase-analysis-4f3fef` (PR #1's branch) so its diff shows only this feature. No AI attribution in the body.
