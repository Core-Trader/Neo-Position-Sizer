# Test terminals

CoreTrader builds and tests Neo Position Sizer in the MT5 terminals below. Each one is a normal (not portable) installation, so its `MQL5` folder is in the terminal's data folder under `%APPDATA%\MetaQuotes\Terminal\<id>`, not in `C:\Program Files`. In MT5, **File → Open Data Folder** opens it. Each data folder's `origin.txt` names the installation it belongs to.

| Terminal | Installation | Data folder (`%APPDATA%\MetaQuotes\Terminal\…`) | Account | What may run there |
|---|---|---|---|---|
| FTMO Global Markets | `C:\Program Files\FTMO Global Markets MT5 Terminal` | `81a933a9afc5de3c23b15cab19c63850` | 10k swing challenge | Strategy Tester only |
| OANDA TMS | `C:\Program Files\OANDA TMS MT5 Terminal` | `47AEB69EDDAD4D73097816C71FB25856` | Demo | Strategy Tester, test scripts and demo trades (the designated demo account only) |
| RoboForex | `C:\Program Files\RoboForex MT5 Terminal` | `5FFA568149E88FCD5B44D926DCFEAA79` | Real | Strategy Tester only |
| Switch Markets | `C:\Program Files\Switch Markets MT5 Terminal` | `6908CF3171366758C292CDB50C418625` | Real | Strategy Tester only |

Live charts, Telegram signals and Telegram trading are tested only on the OANDA demo terminal. On the other three, attach Neo only inside the Strategy Tester: never on a live chart, never with Telegram turned on.

## Deploy and compile

For each terminal:

1. Copy `MQL5/Experts/NeoPositionSizer/` from this repository to `<data folder>\MQL5\Experts\NeoPositionSizer`.
2. Compile with that terminal's own MetaEditor:

   ```powershell
   & "<installation>\MetaEditor64.exe" /compile:"<data folder>\MQL5\Experts\NeoPositionSizer\NeoPositionSizer.mq5" /inc:"<data folder>\MQL5" /log
   ```

   The log (`NeoPositionSizer.log`, next to the source) must end with `0 errors, 0 warnings`.
3. On the OANDA demo terminal only, also copy `MQL5/Scripts/PositionSizer*Tests.mq5` to `<data folder>\MQL5\Scripts` and compile them the same way.

The Telegram token file belongs in the OANDA data folder: `<data folder>\MQL5\Files\NeoPositionSizer\telegram_token.txt` (not the EA's own `MQL5\Experts\NeoPositionSizer` folder) (see the [user manual](user-manual.md#receive-signals-from-telegram-optional)). Never put it in the other terminals or in this repository.
