[![Stand With Ukraine](https://raw.githubusercontent.com/vshymanskyy/StandWithUkraine/main/badges/StandWithUkraine.svg)](https://github.com/vshymanskyy/StandWithUkraine/blob/main/docs/README.md)
[![#MadeInPortugal](README%20Images/StandWithPortugal.svg)](https://commons.wikimedia.org/wiki/File:Flag_of_Portugal.svg)
# Neo Position Sizer

**Neo Position Sizer is a CoreTrader fork of the [Position Sizer](https://github.com/EarnForex/PositionSizer) expert advisor by [EarnForex.com](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).** The current release, **Neo 1.1**, is based on Position Sizer **3.17** for MetaTrader 5 and adds trade-signal intake from the clipboard and Telegram, plus optional trading from Telegram.

This is an independent fork. It is not affiliated with or supported by EarnForex. Please report Neo issues [here](https://github.com/Core-Trader/Neo-Position-Sizer/issues), not to the upstream project.

![Position Sizer example with ATR settings](README%20Images/Position%20Sizer%20Example%20with%20ATR%20Settings.png)

## What Neo adds

Everything in Position Sizer 3.17 works as before: position size from your risk, account size and currency, symbol, commission and other settings, plus margin, portfolio risk and profit, swaps, and trading from the panel. Neo adds:

- **Paste a signal from the clipboard.** Copy a signal such as `BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683`, select **Paste from clipboard**, review it, and Neo fills Entry, Stop Loss and up to the panel's number of Take Profits. Multi-line signals are fine. The format is `DIRECTION SYMBOL @ ENTRY | SL: PRICE | TP: PRICE1, PRICE2, ...` with one to five comma-separated TPs; see [Signal format](docs/user-manual.md#signal-format) for exactly what is accepted.
- **Symbol and order checks.** Neo matches the broker's symbol name (for example `USDJPY.pro`) only when the match is unique, offers to switch the chart when the signal is for another symbol, and suggests Instant, Limit or Stop from the live quote.
- **Receive signals from Telegram (optional).** Send a signal to your own private bot and Neo loads it. Only your allowlisted private chat is accepted.
- **Sizing replies in Telegram.** Neo replies with the order, SL, TPs, risk in % and money, and position size. Reply `risk 0.5`, `lots 0.2` or `status` to change or refresh it. Neo warns when the size is too small to place every TP.
- **Trade from Telegram (optional, off by default).** With `AllowTelegramTrading` on, the reply carries **Trade** and **Reset** buttons (Reset puts the panel back to start-up values), with a **Confirm** step if the panel asks for confirmation. Trades go through the panel's own trade code and limits, and Neo reports the tickets placed. Only the newest message's buttons work, and a tap places nothing if the panel changed since the message was sent. The panel's **Trade** button keeps working either way.

Loading a signal only fills the panel. A trade is placed only when you select **Trade** on the panel or tap **Trade** in Telegram.

## Get started

1. Copy `MQL5/Experts/NeoPositionSizer/` into your terminal's `MQL5\Experts` folder (**File → Open Data Folder** in MT5).
2. Open `NeoPositionSizer.mq5` in MetaEditor and compile it.
3. Attach **Neo Position Sizer** to a chart, preferably on a demo account first.

The [user manual](docs/user-manual.md) covers installation, clipboard paste, creating the Telegram bot, finding your chat ID, trading from Telegram, and troubleshooting.

Neo targets MetaTrader 5. The MT4 sources in `MQL4/` are the unchanged upstream version.

## Repository layout

| Path | Contents |
|---|---|
| `MQL5/Experts/NeoPositionSizer/` | Neo Position Sizer: the upstream 3.17 source with small CoreTrader hooks, plus Neo's own `NeoSignalBridge.mqh` and `Signal*.mqh` files. |
| `MQL5/Experts/Position Sizer/`, `MQL4/` | The upstream Position Sizer source, kept unchanged for reference and for merging upstream updates. |
| `MQL5/Scripts/PositionSizer*Tests.mq5` | Test scripts for the signal and Telegram features. Run them on a chart; the Experts log shows `passed` and `failed` counts. |
| `docs/user-manual.md` | The Neo user manual. |
| `docs/test-terminals.md` | The MT5 terminals CoreTrader tests in, where each one's data folder is, what may run there, and how to deploy and compile. |
| `CHANGELOG.md` | Neo releases and what changed. |
| `RELEASING.md` | How to publish a Neo release, including the naming rules for tags and downloads (the compiled EA is always `NeoPositionSizer.ex5`). |
| `.github/workflows/release-assets.yml` | Checks every published release against those naming rules. |

## Keeping up with upstream

Neo keeps the upstream source in its own folders, and keeps its own code in separate files, so upstream releases can be merged cleanly.

**Where Neo's code lives**

- **Neo-only files**, carried over unchanged: `NeoSignalBridge.mqh` (connects the features to the panel: signal loading, Telegram replies, Telegram trading) and the six `Signal*.mqh` files.
- **Small hooks in upstream files**, re-applied by hand after an upgrade. Each is marked with "Neo Position Sizer" or "CoreTrader" in a comment:
  - `NeoPositionSizer.mq5` (upstream `Position Sizer.mq5`, renamed):
    - the credit header, version lines and description;
    - the `ApplyPositionSizerSignalText` declaration and the `Signal*.mqh` includes around the upstream includes;
    - `ShowAdditionalSLLabel` and `ShowAdditionalTPLabel` set to `true`;
    - the **Neo Position Sizer: Telegram signals** input group at the end of the inputs;
    - `#include "NeoSignalBridge.mqh"` after the global variables;
    - the panel caption, in two places;
    - `NeoTelegramInit()` after the timer is set in `OnInit()`;
    - `NeoReapplyChartSwitchSignal()` at the end of `OnInit()`;
    - `NeoTelegramDeinit()` after `EventKillTimer()` in `OnDeinit()`;
    - `PollPositionSizerTelegramIfDue()` at the start of `OnTimer()`.
  - `Position Sizer.mqh`: the credit header, the **Paste from clipboard** button and its layout, the signal status line, and the `SetRiskPercentFromTelegram` / `SetPositionSizeFromTelegram` setters.
  - `Defines.mqh`: the credit header, and image paths pointing at the Neo folder.

**Upgrade checklist**

1. Fetch and merge the new upstream release:

   ```text
   git remote add upstream https://github.com/EarnForex/PositionSizer.git
   git fetch upstream
   git merge upstream/master
   ```

   This updates `MQL5/Experts/Position Sizer/` and `MQL4/`.
2. Compare the old and new upstream `MQL5/Experts/Position Sizer/` folders to see what changed.
3. Copy upstream files that Neo does not change straight into `MQL5/Experts/NeoPositionSizer/` (everything except `Position Sizer.mq5`, `Position Sizer.mqh` and `Defines.mqh`).
4. For those three files, start from the new upstream version and re-apply the hooks listed above. Upstream `Position Sizer.mq5` becomes `NeoPositionSizer.mq5`.
5. If upstream renamed or reworked anything Neo uses, update `NeoSignalBridge.mqh`. It uses the chart lines (`EntryLine`, `StopLossLine`, `TakeProfitLine`), the `sets` fields for levels and risk, `DoTrade()` and `sets.AskForConfirmation`, `OutputRiskMoney`, `OutputPositionSize` and `ArrayPositionSize`.
6. Update the upstream version in the credit lines, `UPSTREAM_POSITION_SIZER_VERSION`, NOTICE and this README, and add a CHANGELOG entry.
7. Compile `NeoPositionSizer.mq5` and both test scripts with 0 errors and 0 warnings.
8. Run `PositionSizerSignalTests` and `PositionSizerDashboardSignalTests` on a chart, and check that the Experts log shows `failed=0`.
9. On a demo account, paste a signal, then send one through Telegram, and try `risk 0.5`, **Trade** and **Reset**.

Make Neo-only changes in Neo's own files, never in the upstream folders.

## Credits and license

Position Sizer is © EarnForex.com and is licensed under the [Apache License 2.0](LICENSE.md). Neo Position Sizer keeps that license. CoreTrader's changes are also released under Apache 2.0, and modified files carry a notice saying so. See [NOTICE](NOTICE) for details.

The original Position Sizer description and documentation are at [EarnForex](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).

Contributions to Neo are welcome through issues and pull requests on this repository.
