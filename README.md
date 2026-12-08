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
| `MQL5/Experts/NeoPositionSizer/` | Neo Position Sizer: the upstream 3.17 source with small CoreTrader hooks, plus Neo's own `NeoSignals.mqh`, `NeoSignalBridge.mqh` and `Signal*.mqh` files, and the panel self-test `NeoSelfTest.mq5`. |
| `MQL5/Experts/Position Sizer/`, `MQL4/` | The upstream Position Sizer source, kept unchanged for reference and for merging upstream updates. |
| `MQL5/Scripts/PositionSizer*Tests.mq5` | Test scripts for the signal and Telegram features. Run them on a chart; the Experts log shows `passed` and `failed` counts. |
| `docs/user-manual.md` | The Neo user manual. |
| `docs/test-terminals.md` | The MT5 terminals CoreTrader tests in, where each one's data folder is, what may run there, and how to deploy and compile. |
| `CHANGELOG.md` | Neo releases and what changed. |
| `RELEASING.md` | How to publish a Neo release, including the naming rules for tags and downloads (the compiled EA is always `NeoPositionSizer.ex5`). |
| `.github/workflows/release-assets.yml` | Checks every published release against those naming rules. |
| `tools/` | `Update-Upstream.ps1` moves Neo onto a new upstream release; `Test-NeoHooks.ps1` checks that every Neo hook listed in `neo-hooks.psd1` is in place; `tests/` tests both. |
| `.github/workflows/neo-checks.yml` | Runs the hook check and the tool tests on every pull request. |
| `.github/workflows/upstream-watch.yml` | Checks daily for a new EarnForex release and fails while Neo is behind. |

## Keeping up with upstream

Neo is applied to upstream Position Sizer as a patch: upstream's files stay as upstream wrote them, apart from a few marked hooks, and everything else Neo does lives in its own files. A new upstream release is taken in with one command, which carries Neo's hooks over, checks each one, and stops instead of guessing if anything clashes.

**Where Neo's code lives**

- **Neo's own files**, carried over as they are:
  - `NeoSignals.mqh`: includes the `Signal*.mqh` files (signal parsing, review, clipboard, Telegram), which do not depend on the panel.
  - `NeoSignalBridge.mqh`: connects those features to the panel (signal loading, Telegram replies, Telegram trading).
  - `NeoSelfTest.mq5` and `NeoSelfTest.mqh`: the panel self-test (below).
- **Hooks in three upstream files**, each marked "Neo Position Sizer" or "CoreTrader" in a comment. [`tools/neo-hooks.psd1`](tools/neo-hooks.psd1) lists every one, with the function it must be in:
  - `NeoPositionSizer.mq5` (upstream `Position Sizer.mq5`, renamed):
    - the credit header;
    - one block after `#define VERSION`: Neo's version names, the description and `#include "NeoSignals.mqh"`;
    - the SL, TP and entry labels on by default;
    - the **Neo Position Sizer: Telegram signals** input group, and `#include "NeoSignalBridge.mqh"`;
    - the panel caption;
    - one call each in `OnInit()`, `OnDeinit()` and `OnTimer()`.
  - `Position Sizer.mqh`: the credit header, one block in the class (signal controls, status line, Telegram risk and lots setters), and the **Paste from clipboard** button's events, layout and handlers.
  - `Defines.mqh`: the credit header, and image paths pointing at the Neo folder.
- **`VERSION` stays Neo's.** Upstream changes its `#define VERSION` line in every release; the update keeps Neo's line (a "pin" in `neo-hooks.psd1`) and records upstream's version in `UPSTREAM_POSITION_SIZER_VERSION` instead.

**Updating to a new upstream release**

The **Upstream watch** check (`.github/workflows/upstream-watch.yml`) runs daily and fails, so GitHub emails you, when EarnForex publishes a release Neo is not on yet. Then:

1. Preview, without changing anything:

   ```text
   pwsh tools/Update-Upstream.ps1 -DryRun
   ```

   It lists each Neo file the update would change and says whether it applies cleanly.
2. Apply it:

   ```text
   pwsh tools/Update-Upstream.ps1 -Tag 3.18
   ```

   On a new branch, `upstream-3.18`, it:
   - merges the release, which updates `MQL4/` and `MQL5/Experts/Position Sizer/`;
   - applies what upstream changed between the two releases to each file in `MQL5/Experts/NeoPositionSizer/` with a three-way merge, so Neo's hooks stay in place;
   - updates the upstream version in the credit lines, `UPSTREAM_POSITION_SIZER_VERSION`, NOTICE and this README;
   - checks every hook and that no conflict marker is left;
   - commits only if all of that is clean. Nothing is pushed.

   If a change cannot be merged, it stops, commits nothing, and lists the files. Fix each one (look for `<<<<<<<`), run `pwsh tools/Test-NeoHooks.ps1`, then commit.
3. If upstream renamed or reworked something Neo uses, the compiler or the self-test will say so; fix it in `NeoSignalBridge.mqh`.
4. Compile `NeoPositionSizer.mq5`, `NeoSelfTest.mq5` and both test scripts with 0 errors and 0 warnings.
5. Run `PositionSizerSignalTests` and `PositionSizerDashboardSignalTests` on a chart; the Experts log must show `failed=0`.
6. Run the panel self-test: in the Strategy Tester, choose **NeoPositionSizer\NeoSelfTest**, any symbol and a few days. The Journal must show `NEO_SELF_TEST passed=29 failed=0`. It loads a signal into the real panel and checks the levels, chart lines, order type, position size and its split across TPs, the Telegram summary, the `risk` and `lots` commands, **Reset**, `hello`, and the **Paste from clipboard** button's place on the panel, and that a long status message wraps inside it. It places no trades and keeps Telegram off. It only runs in the Strategy Tester.
7. On a demo account, paste a signal, send one through Telegram, and try `risk 0.5`, **Trade** and **Reset**.
8. Add a CHANGELOG entry, push the branch and open a pull request. The **Neo checks** workflow checks the hooks and the update tools again.

Make Neo-only changes in Neo's own files, never in the upstream folders. When you add a hook to an upstream file, add it to `tools/neo-hooks.psd1`, and keep it next to a line upstream rarely changes: a hook directly beside a line upstream edits is what makes an update stop for a hand merge.

## Credits and license

Position Sizer is © EarnForex.com and is licensed under the [Apache License 2.0](LICENSE.md). Neo Position Sizer keeps that license. CoreTrader's changes are also released under Apache 2.0, and modified files carry a notice saying so. See [NOTICE](NOTICE) for details.

The original Position Sizer description and documentation are at [EarnForex](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).

Contributions to Neo are welcome through issues and pull requests on this repository.
