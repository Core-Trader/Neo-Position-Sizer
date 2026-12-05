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

Telegram intake is off by default. To enable it, first create a Telegram bot and start a private chat with it. In MT5, allow `https://api.telegram.org` under **Tools → Options → Expert Advisors → Allow WebRequest for listed URL**.

1. In the terminal’s data folder, create `MQL5\Files\PositionSizer` if it does not exist.
2. Create `telegram_token.txt` in that folder and put only the bot token on one line. Keep this file private and out of GitHub.
3. In the Neo Position Sizer inputs, set `EnableTelegramSignals` to `true`, `TelegramAllowedChatId` to your numeric private chat ID, and `TelegramPollSeconds` to a value from 2 to 10 seconds.
4. Restart Neo Position Sizer. Telegram signals go through the same symbol checks, order suggestion, review, and field-loading flow as pasted signals.

Telegram does not approve or place trades. You must still review the values and use the separate **Trade** button yourself.

## If something goes wrong

- **Telegram token error:** Check the token file path and ensure it contains only the bot token.
- **No Telegram signal arrives:** Check `EnableTelegramSignals`, the private chat ID, WebRequest permission, and the Experts log.
- **Symbol not found or ambiguous:** Check the broker’s Market Watch symbol names. Neo only accepts a unique broker match.
- **Values did not load:** Read the status under the signal area. A rejected or cancelled signal leaves your current fields unchanged.
- **Clipboard paste asks for DLL imports:** press F7, open **Dependencies**, tick **Allow DLL imports**, and paste again.
- **Chart switch was cancelled:** Put the matching symbol on the chart and paste the signal again.

Use a demo account while learning the workflow. Signal review and position-size calculation do not guarantee that a broker will accept an order or fill it at the shown price.
