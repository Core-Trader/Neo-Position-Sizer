# Neo Position Sizer user manual

Neo Position Sizer is the Position Sizer project modified by CoreTrader. It can load a trade signal from the clipboard or, if enabled, from a private Telegram chat. Loading a signal only fills the Position Sizer fields. It never places a trade by itself: you place it with the panel's **Trade** button or, if you turn on Telegram trading, with the **Trade** button in Telegram.

## Install Neo Position Sizer

1. In MT5, select **File → Open Data Folder**.
2. Open `MQL5\Experts` and copy the complete `NeoPositionSizer` folder there. Keep the folder name exactly as shown (no spaces) so its images and other resources resolve correctly.
3. In MetaEditor, open `MQL5\Experts\NeoPositionSizer\NeoPositionSizer.mq5` and compile it.
4. In MT5, refresh **Navigator → Expert Advisors**, then attach **Neo Position Sizer** to a demo chart.

The upstream Position Sizer source is kept separately in `MQL5\Experts\Position Sizer`. Make manual Neo changes only in `MQL5\Experts\NeoPositionSizer`.

## Signal format

Pasted and Telegram signals use the same format: three parts separated by `|`.

```text
DIRECTION SYMBOL @ ENTRY | SL: PRICE | TP: PRICE1, PRICE2, ...
```

Example:

```text
BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683, 159.860, 160.036
```

| Part | What is accepted |
|---|---|
| `DIRECTION` | `BUY` or `LONG`, `SELL` or `SHORT`, in any case. |
| `SYMBOL` | The symbol as your broker names it, or a shorter form such as `USDJPY` when it matches exactly one broker symbol (for example `USDJPY.pro`). |
| `@ ENTRY` | `@`, then the entry price. Spaces around `@` are optional. |
| `SL: PRICE` | `SL:`, then the stop-loss price. |
| `TP: PRICE1, PRICE2, ...` | `TP:`, then **one to five** take-profit prices **separated by commas**. Spaces after the commas are optional; spaces alone do not separate prices. |

**Prices:** positive numbers, with a dot as the decimal point (`159.153`). No commas inside a price, thousands separators, currency signs or units.

**Price order:**
- For **BUY**: SL below the entry; every TP above the entry, each higher than the one before.
- For **SELL**: SL above the entry; every TP below the entry, each lower than the one before.

**Layout:** line breaks and extra spaces are fine, so a signal copied over several lines still works. Upper or lower case is fine for `BUY`, `SL:` and `TP:`.

More examples that work:

```text
sell EURUSD@1.0850 | sl: 1.0900 | tp: 1.0800
LONG XAUUSD @ 2350.50 | SL: 2340.00 | TP: 2360.00,2370.00
```

These are rejected, and Neo says why without changing the panel:

| Signal | Why it is rejected |
|---|---|
| `BUY USDJPY 159.153 \| SL: 157.916 \| TP: 159.330` | No `@` before the entry. |
| `BUY USDJPY @ 159.153 \| TP: 159.330 \| SL: 157.916` | SL and TP are in the wrong order. |
| `BUY USDJPY @ 159.153 \| SL: 157.916 \| TP: 159.330 159.506` | The TPs are not separated by commas. |
| `BUY USDJPY @ 159.153 \| SL: 160.000 \| TP: 159.330` | For a BUY, the SL must be below the entry. |
| `BUY USDJPY @ 159,153 \| SL: 157,916 \| TP: 159,330` | Commas are used as decimal points. |
| A signal with six or more TPs | At most five TPs are allowed. |

## Paste a signal

MT5 text boxes hold at most 63 characters, which is shorter than a full signal, so Neo reads the signal straight from the Windows clipboard. This needs DLL imports for Neo Position Sizer: press **F7** on the chart, open the **Dependencies** tab, tick **Allow DLL imports**, and select **OK**. Neo only uses the standard Windows clipboard functions.

The **Main** tab has a small **Paste from clipboard** button below the position size, with a status line under it that shows the result of the last paste. A long message, such as a rejection that repeats the expected format, wraps onto a second line; hover over the status line to see the whole message. The button is the only signal control on the panel; there is no box to type a signal into.

1. Copy a signal in the [signal format](#signal-format) (from Telegram, a browser, or any text editor; line breaks are fine):

   ```text
   BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683, 159.860, 160.036
   ```

2. Select **Paste from clipboard**. Neo checks the prices and symbol, then suggests an order type using the current quote (see [Order type suggestion](#order-type-suggestion)).
3. Read the review window. Select **Yes** to load the signal or **No** to leave the existing fields unchanged.
4. If the broker’s symbol name is different, such as `USDJPY.pro`, Neo uses it only when the match is unique. If the signal symbol does not match the chart, Neo names both symbols and asks whether to switch the chart. If you accept, wait for the chart to change; Neo will review the signal again.
5. Check the Entry, Stop Loss, Take Profit fields and sizing results. Use the existing **Trade** button only if you separately decide to place the trade.

If the symbol is missing or matches multiple broker symbols, Neo rejects it without changing the fields. If the live quote changes the suggested order type during review, paste the signal again to get a fresh review.

### Order type suggestion

Neo compares the signal's entry with the live price (Ask for BUY, Bid for SELL):

- Within one price step of it: **Instant** (market order).
- BUY above Ask: **Buy Stop**; BUY below Ask: **Buy Limit**. SELL above Bid: **Sell Limit**; SELL below Bid: **Sell Stop**.
- **Very close to the price:** if a pending entry is closer than the broker's minimum distance for pending orders (the order would be rejected), or within twice the current spread (it would trigger almost at once), Neo suggests **Instant** instead and says why, for example "Entry is only 3 points from the price (spread 2), so a pending order may trigger almost immediately. A market order (Instant) is suggested instead." The same line appears in the Telegram summary.

A market order fills at the live price, not the signal's entry, and does not wait for the signal's condition (for example a breakout above a Buy Stop). The position size is recalculated for the new stop-loss distance, so the risk stays as set. If you prefer the pending order, select **No** in the review, or with Telegram trading on, change the order type on the panel before tapping **Trade**. When the market is closed, the spread is often wide, so more entries count as close; review signals again once it opens.

## Receive signals from Telegram (optional)

Telegram intake is off by default. Signals from Telegram go through the same symbol checks, order suggestion, review, and field-loading flow as pasted signals.

1. **Create a bot** and copy its token (see [Create your Telegram bot](#create-your-telegram-bot)).
2. **Find your chat ID** (see [Find your chat ID](#find-your-chat-id)).
3. **Allow Telegram in MT5.** Select **Tools → Options → Expert Advisors**, tick **Allow WebRequest for listed URL**, and add `https://api.telegram.org`.
4. **Save the token.** In MT5, select **File → Open Data Folder**, then open `MQL5\Files\NeoPositionSizer` (Neo creates this folder the first time it runs with Telegram on). This is not the EA's own `MQL5\Experts\NeoPositionSizer` folder: MT5 only lets Neo read files under `MQL5\Files`. Create `telegram_token.txt` there containing only the token on one line, without the word `bot`. If Windows hides file extensions, make sure the file is not saved as `telegram_token.txt.txt`. Keep this file private and out of GitHub.
5. **Turn it on.** Press **F7** on the chart and open **Inputs**. The Telegram options are at the end, under **Neo Position Sizer: Telegram signals**. Set `EnableTelegramSignals` to `true`, `TelegramAllowedChatId` to your chat ID, and keep `TelegramPollSeconds` at 3 (2 to 10 is allowed) and `TelegramMaxMessageAgeSeconds` at 120 (see [Old and mistaken messages](#old-and-mistaken-messages)). Select **OK**.
6. **Send a signal** to your bot in the private chat. Within a few seconds, Neo opens the review window (or, with Telegram trading on, replies with the sizing and buttons).

If something is missing, Neo keeps running with Telegram switched off and shows an alert that says what to fix, including the full path for the token file.

Telegram only accepts messages from your private chat; groups and channels are ignored, so forward channel signals to your bot.

Only one chart reads the bot at a time. If Telegram is turned on for Neo on a second chart, that chart says "Telegram is already active on another chart" and works as a normal position sizer. When the first chart closes or Neo is removed from it, reattach Neo (or change any input) on the other chart to take over Telegram.

### Old and mistaken messages

- **Old messages are ignored.** Telegram keeps messages for up to a day, so signals and commands sent while Neo was off (PC asleep, terminal closed, EA removed) would otherwise arrive late. Neo ignores any typed message older than `TelegramMaxMessageAgeSeconds` (120 seconds by default; 0 turns the check off), then replies once, for example "Ignored 3 old message(s), the oldest sent at 2026.12.06 08:12 … Send a signal or command again if it is still valid." The age uses your PC's clock, so keep it set automatically. Button taps on old messages are already refused ("This signal is no longer active").
- **Text that isn't a signal or command** (for example "ok" or "thanks") gets a short reply: "Not a signal or command…". The panel is not changed.
- **Text that looks like a signal but has a mistake** (for example a missing `@` or TPs without commas) gets a reply saying what is wrong. The panel is not changed. See [Signal format](#signal-format).

### Create your Telegram bot

A bot is a Telegram account that a program, here Neo, reads and writes through. You create it once, on your phone or computer.

1. In Telegram, tap the search bar and search for **@BotFather**. Pick the one with the blue verified tick.
2. Open it and tap **Start**.
3. Send `/newbot`.
4. BotFather asks for a **name**. This is what you see in the chat list; anything works, for example `Neo Signals`.
5. BotFather asks for a **username**. It must be unique and end in `bot`, for example `neo_signals_1234_bot`. If it is taken, try another.
6. BotFather replies with a message containing your **token**, a line like `123456789:AAEabc…xyz`. Copy all of it (it is long; copy it in full, without spaces).

Keep the token private: anyone who has it can read and send messages as your bot. If it ever leaks, send `/revoke` to @BotFather, pick the bot, and save the new token in `telegram_token.txt`.

Use this bot only for Neo Position Sizer. Two programs reading the same bot take each other’s messages.

### Find your chat ID

The chat ID is the number of your private chat with the bot. Neo only accepts messages and button taps from this chat. Use either method.

**Quick method: @userinfobot**

1. In Telegram, search for **@userinfobot**, open it and tap **Start**.
2. It replies with your details. The number after **Id** is your chat ID (for example `987654321`).

**Browser method: getUpdates**

1. In Telegram, open your new bot (search for its username), tap **Start**, and send it any message, such as `hi`.
2. On your computer, paste this into your browser’s address bar. Replace `YOUR_TOKEN` with your token, keeping the word `bot` directly in front of it with no space:

   ```text
   https://api.telegram.org/botYOUR_TOKEN/getUpdates
   ```

   For example: `https://api.telegram.org/bot123456789:AAEabc…xyz/getUpdates`.
3. Press **Enter**. The page shows text. Find `"chat":{"id":`; the number right after it is your chat ID. Copy only the digits.

If the page shows `"result":[]`, send the bot another message and refresh. This method only works while Neo’s Telegram option is off; once Neo is running, it reads the messages first, so use @userinfobot instead. If the page says `Unauthorized` or `Not Found`, the token in the address is wrong or `bot` is missing in front of it.

Your chat ID is a plain number for a private chat. A number starting with `-` belongs to a group or channel, which Neo ignores.

### Sizing replies

After a Telegram signal loads, Neo replies with the sizing it calculated, for example:

```text
USDJPY BUY Limit @ 159.153
SL 157.916 | 5 TPs (159.330 ... 160.036)
Risk 1.00% = 499.99 EUR
Position size 0.26 lots
```

If the position size is too small to split across all TPs (each part must reach the broker's minimum lot), the summary adds a line such as "Only 3 of 5 TPs can be placed at this size". The trade then places only the nearest TPs, with the full calculated size. Raise the risk or lots if you want every TP.

You can reply to change it. Neo updates the panel exactly as if you typed into its fields, then replies with the new numbers:

- `risk 0.5` sets the risk to 0.5%.
- `lots 0.2` sets the position size to 0.2 lots.
- `status` sends the current sizing again.
- `hello` (or `hi`, `ping`) checks that Neo is on and where it is attached. It changes nothing. The account number is left out on purpose. For example:

  ```text
  Neo Position Sizer 1.1 is on.
  Broker: OANDA TMS (OANDATMS-MT5), demo account
  Chart: USDJPY.pro H4
  Price: Bid 159.150 / Ask 159.152 (spread 2 points), last quote 2026.12.07 07:10 server time
  Telegram trading: off
  Algo Trading in MT5: on
  ```

  No reply means Neo is not reading Telegram (terminal closed, PC asleep, EA removed, or Telegram off). When the market is closed, the price is the last quote; check its time. A `hello` sent while Neo was off is ignored like any old message, so it never answers late.

Each sizing reply carries a **Reset** button (next to **Trade** when Telegram trading is on). **Reset** puts Entry, Stop Loss, the Take Profits and the stop-limit price back to the values Neo starts with, as if it had just been attached. Neo then replies "Panel reset to start-up values. Orders and positions were not touched." It does not change your inputs (chat ID and the other Telegram settings), the token file, the risk, or any other panel setting, and it never closes or changes orders or positions.

### Place trades from Telegram (optional)

By default, Telegram cannot place trades: you place them with the panel's **Trade** button. To also trade from Telegram, set `AllowTelegramTrading` to `true` in the same input group. The panel's **Trade** button keeps working either way.

With Telegram trading on:

- A Telegram signal loads straight into the panel, without the MT5 review window, and the sizing reply carries **Trade** and **Reset** buttons.
- If the signal is for another symbol, Neo asks in Telegram, with **Switch chart** and **Cancel** buttons.
- **Trade** places the trade with the panel's current values. If **Ask for confirmation** is ticked on the panel's Trading tab, Neo first sends a final summary with **Confirm** and **Back** buttons.
- Neo then replies with the orders or positions it placed, or says that nothing was placed. In that case, the MT5 Experts log has the reason (trading limits, market closed, broker rejection).
- **Reset** places nothing and clears the signal from the panel (see [Sizing replies](#sizing-replies)). If you don't tap anything, the signal's values stay on the panel, so you can still trade from the PC; the next signal replaces them. **Back** on the Confirm step places nothing and leaves the values on the panel. **Cancel** on a **Switch chart** question leaves the chart and panel unchanged.
- If the panel's symbol, direction, order type, entry, stop loss, number of TPs or position size changed after the message was sent, **Trade** places nothing. Neo says so and sends a fresh summary with new buttons. For instant orders, the entry and position size follow the live price, as with the panel's own **Trade** button.
- On a netting account, a trade that adds to your existing position is reported as placed, with the added lots.
- Only the newest message's buttons work. Buttons on older messages, or from before Neo restarted, answer "This signal is no longer active".
- Typed replies never place trades; only the buttons do.
- The panel's trading limits (maximum risk, position size, number of trades, margin, and so on) apply to Telegram trades too.

**Security:** with Telegram trading on, anyone who controls your allowlisted Telegram account can place trades on this MT5 account. Protect Telegram with a passcode and two-step verification, and keep `telegram_token.txt` private.

## If something goes wrong

- **“Telegram signals are off” alert:** Follow the alert. It names the missing chat ID or poll setting, or the exact path where `telegram_token.txt` must be saved.
- **The getUpdates page shows `"result":[]`:** Press **Start** in the bot chat and send a new message, then refresh. If it stays empty, another program (or Neo with Telegram on) is already reading the bot’s messages; use @userinfobot instead.
- **The getUpdates page shows `Unauthorized` or `Not Found`:** The token in the address is wrong. Keep `bot` directly before the token.
- **No Telegram signal arrives:** Check `EnableTelegramSignals`, the private chat ID, WebRequest permission, and the Experts log. If the bot ever had a webhook, open `https://api.telegram.org/botYOUR_TOKEN/deleteWebhook` once.
- **"Ignored N old message(s)":** those messages were sent more than `TelegramMaxMessageAgeSeconds` before Neo read them. Send them again if they are still valid. If it happens for messages you just sent, check that your PC's clock is set automatically.
- **"Telegram is already active on another chart":** another chart is reading the bot. Turn Telegram off there, or use that chart.
- **Trade button answers "This signal is no longer active":** use the buttons on the newest message, or send `status` for a fresh one.
- **"No order was placed":** check the MT5 Experts log; common causes are the market being closed, Algo Trading being off, or a panel trading limit.
- **Symbol not found or ambiguous:** Check the broker’s Market Watch symbol names. Neo only accepts a unique broker match.
- **Values did not load:** Read the status under the signal area. A rejected or cancelled signal leaves your current fields unchanged.
- **Clipboard paste asks for DLL imports:** press F7, open **Dependencies**, tick **Allow DLL imports**, and paste again.
- **Chart switch was cancelled:** Put the matching symbol on the chart and paste the signal again.

Use a demo account while learning the workflow. Signal review and position-size calculation do not guarantee that a broker will accept an order or fill it at the shown price.
