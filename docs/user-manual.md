# Neo Position Sizer user manual

Neo Position Sizer is the Position Sizer project modified by CoreTrader. It can load a trade signal from the clipboard or, if enabled, from a private Telegram chat. Loading a signal only fills the Position Sizer fields. It never places a trade by itself.

## Install Neo Position Sizer

1. In MT5, select **File → Open Data Folder**.
2. Open `MQL5\Experts` and copy the complete `Neo Position Sizer` folder there. Keep the folder name as shown so its images and other resources resolve correctly.
3. In MetaEditor, open `MQL5\Experts\Neo Position Sizer\Neo Position Sizer.mq5` and compile it.
4. In MT5, refresh **Navigator → Expert Advisors**, then attach **Neo Position Sizer** to a demo chart.

The upstream Position Sizer source is kept separately in `MQL5\Experts\Position Sizer`. Make manual Neo changes only in `MQL5\Experts\Neo Position Sizer`.

## Paste a signal

MT5 text boxes hold at most 63 characters, which is shorter than a full signal, so Neo reads the signal straight from the Windows clipboard. This needs DLL imports for Neo Position Sizer: press **F7** on the chart, open the **Dependencies** tab, tick **Allow DLL imports**, and select **OK**. Neo only uses the standard Windows clipboard functions.

On the dashboard’s **Main** tab:

1. Copy a signal in this format (from Telegram, a browser, or any text editor; line breaks are fine):

   ```text
   BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683, 159.860, 160.036
   ```

2. Select **Paste signal** to expand the signal area.
3. Select **Paste from clipboard**. Neo checks the prices and symbol, then suggests an order type using the current quote.
4. Read the review window. Select **Yes** to load the signal or **No** to leave the existing fields unchanged.
5. If the broker’s symbol name is different, such as `USDJPY.pro`, Neo uses it only when the match is unique. If the signal symbol does not match the chart, Neo names both symbols and asks whether to switch the chart. If you accept, wait for the chart to change; Neo will review the signal again.
6. Check the Entry, Stop Loss, Take Profit fields and sizing results. Use the existing **Trade** button only if you separately decide to place the trade.

If the symbol is missing or matches multiple broker symbols, Neo rejects it without changing the fields. If the live quote changes the suggested order type during review, paste the signal again to get a fresh review.

Select **Hide signal** to collapse the paste area.

## Receive signals from Telegram (optional)

Telegram intake is off by default. Signals from Telegram go through the same symbol checks, order suggestion, review, and field-loading flow as pasted signals.

1. **Create a bot.** In Telegram, message **@BotFather**, send `/newbot`, and follow the prompts. Copy the token it gives you (it looks like `123456789:AAE…`). Use a bot only for Neo Position Sizer: two programs reading the same bot take each other’s messages.
2. **Find your chat ID.** Open a private chat with your new bot, press **Start**, and send it any message, such as `hi`. Then paste this into your browser’s address bar, with your token straight after the word `bot` (no space):

   ```text
   https://api.telegram.org/botYOUR_TOKEN/getUpdates
   ```

   Find `"chat":{"id":` on the page; the number after it is your chat ID. Shortcut: message **@userinfobot** in Telegram, which replies with the same number.
3. **Allow Telegram in MT5.** Select **Tools → Options → Expert Advisors**, tick **Allow WebRequest for listed URL**, and add `https://api.telegram.org`.
4. **Save the token.** In MT5, select **File → Open Data Folder**, then open `MQL5\Files\PositionSizer` (Neo creates this folder the first time it runs). Create `telegram_token.txt` there containing only the token on one line, without the word `bot`. If Windows hides file extensions, make sure the file is not saved as `telegram_token.txt.txt`. Keep this file private and out of GitHub.
5. **Turn it on.** Press **F7** on the chart and open **Inputs**. The Telegram options are at the end, under **Neo Position Sizer: Telegram signals**. Set `EnableTelegramSignals` to `true`, `TelegramAllowedChatId` to your chat ID, and keep `TelegramPollSeconds` at 3 (2 to 10 is allowed). Select **OK**.
6. **Send a signal** to your bot in the private chat. Within a few seconds, Neo opens the review window.

If something is missing, Neo keeps running with Telegram switched off and shows an alert that says what to fix, including the full path for the token file.

Telegram only accepts messages from your private chat; groups and channels are ignored, so forward channel signals to your bot.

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

### Place trades from Telegram (optional)

By default, Telegram cannot place trades: you place them with the panel's **Trade** button. To also trade from Telegram, set `AllowTelegramTrading` to `true` in the same input group. The panel's **Trade** button keeps working either way.

With Telegram trading on:

- A Telegram signal loads straight into the panel, without the MT5 review window, and the sizing reply carries **Trade** and **Cancel** buttons.
- If the signal is for another symbol, Neo asks in Telegram, with **Switch chart** and **Cancel** buttons.
- **Trade** places the trade with the panel's current values. If **Ask for confirmation** is ticked on the panel's Trading tab, Neo first sends a final summary with **Confirm** and **Back** buttons.
- Neo then replies with the orders or positions it placed, or says that nothing was placed. In that case, the MT5 Experts log has the reason (trading limits, market closed, broker rejection).
- **Cancel** removes the buttons and places nothing. The signal's values stay on the panel, so you can still trade from the PC; the next signal replaces them. **Cancel** on a **Switch chart** question leaves the chart and panel unchanged.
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
- **Trade button answers "This signal is no longer active":** use the buttons on the newest message, or send `status` for a fresh one.
- **"No order was placed":** check the MT5 Experts log; common causes are the market being closed, Algo Trading being off, or a panel trading limit.
- **Symbol not found or ambiguous:** Check the broker’s Market Watch symbol names. Neo only accepts a unique broker match.
- **Values did not load:** Read the status under the signal area. A rejected or cancelled signal leaves your current fields unchanged.
- **Clipboard paste asks for DLL imports:** press F7, open **Dependencies**, tick **Allow DLL imports**, and paste again.
- **Chart switch was cancelled:** Put the matching symbol on the chart and paste the signal again.

Use a demo account while learning the workflow. Signal review and position-size calculation do not guarantee that a broker will accept an order or fill it at the shown price.
