[![Stand With Ukraine](https://raw.githubusercontent.com/vshymanskyy/StandWithUkraine/main/badges/StandWithUkraine.svg)](https://github.com/vshymanskyy/StandWithUkraine/blob/main/docs/README.md)
[![#MadeInPortugal](README%20Images/StandWithPortugal.svg)](https://commons.wikimedia.org/wiki/File:Flag_of_Portugal.svg)
# Neo Position Sizer

**Neo Position Sizer is a CoreTrader fork of the [Position Sizer](https://github.com/EarnForex/PositionSizer) expert advisor by [EarnForex.com](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).** The current release, **Neo 1.0**, is based on Position Sizer **3.17** for MetaTrader 5 and adds trade-signal intake from the clipboard and Telegram, plus optional trading from Telegram.

This is an independent fork. It is not affiliated with or supported by EarnForex. Please report Neo issues [here](https://github.com/Core-Trader/Neo-Position-Sizer/issues), not to the upstream project.

![Position Sizer example with ATR settings](README%20Images/Position%20Sizer%20Example%20with%20ATR%20Settings.png)

## What Neo adds

Everything in Position Sizer 3.17 works as before: position size from your risk, account size and currency, symbol, commission and other settings, plus margin, portfolio risk and profit, swaps, and trading from the panel. Neo adds:

- **Paste a signal from the clipboard.** Copy a signal such as `BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683`, select **Paste from clipboard**, review it, and Neo fills Entry, Stop Loss and up to the panel's number of Take Profits. Multi-line signals are fine.
- **Symbol and order checks.** Neo matches the broker's symbol name (for example `USDJPY.pro`) only when the match is unique, offers to switch the chart when the signal is for another symbol, and suggests Instant, Limit or Stop from the live quote.
- **Receive signals from Telegram (optional).** Send a signal to your own private bot and Neo loads it. Only your allowlisted private chat is accepted.
- **Sizing replies in Telegram.** Neo replies with the order, SL, TPs, risk in % and money, and position size. Reply `risk 0.5`, `lots 0.2` or `status` to change or refresh it. Neo warns when the size is too small to place every TP.
- **Trade from Telegram (optional, off by default).** With `AllowTelegramTrading` on, the reply carries **Trade** and **Cancel** buttons, with a **Confirm** step if the panel asks for confirmation. Trades go through the panel's own trade code and limits, and Neo reports the tickets placed. Only the newest message's buttons work, and a tap places nothing if the panel changed since the message was sent. The panel's **Trade** button keeps working either way.

Loading a signal only fills the panel. A trade is placed only when you select **Trade** on the panel or tap **Trade** in Telegram.

## Get started

1. Copy `MQL5/Experts/Neo Position Sizer/` into your terminal's `MQL5\Experts` folder (**File → Open Data Folder** in MT5).
2. Open `Neo Position Sizer.mq5` in MetaEditor and compile it.
3. Attach **Neo Position Sizer** to a chart, preferably on a demo account first.

The [user manual](docs/user-manual.md) covers installation, clipboard paste, creating the Telegram bot, finding your chat ID, trading from Telegram, and troubleshooting.

Neo targets MetaTrader 5. The MT4 sources in `MQL4/` are the unchanged upstream version.

## Repository layout

| Path | Contents |
|---|---|
| `MQL5/Experts/Neo Position Sizer/` | Neo Position Sizer: the upstream 3.17 source with CoreTrader's changes and the new `Signal*.mqh` files. |
| `MQL5/Experts/Position Sizer/`, `MQL4/` | The upstream Position Sizer source, kept unchanged for reference and for merging upstream updates. |
| `MQL5/Scripts/PositionSizer*Tests.mq5` | Test scripts for the signal and Telegram features. Run them on a chart; the Experts log shows `passed` and `failed` counts. |
| `docs/user-manual.md` | The Neo user manual. |
| `CHANGELOG.md` | Neo releases and what changed. |

## Keeping up with upstream

Neo keeps the upstream source in its own folders so upstream releases can be merged cleanly:

```text
git remote add upstream https://github.com/EarnForex/PositionSizer.git
git fetch upstream
git merge upstream/master
```

Then carry the relevant upstream changes into `MQL5/Experts/Neo Position Sizer/`, rebuild, and run the test scripts. Make Neo-only changes in the Neo folder, never in the upstream folders.

## Credits and license

Position Sizer is © EarnForex.com and is licensed under the [Apache License 2.0](LICENSE.md). Neo Position Sizer keeps that license. CoreTrader's changes are also released under Apache 2.0, and modified files carry a notice saying so. See [NOTICE](NOTICE) for details.

The original Position Sizer description and documentation are at [EarnForex](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).

Contributions to Neo are welcome through issues and pull requests on this repository.
