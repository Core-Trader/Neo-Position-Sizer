# Neo Position Sizer: Claude instructions

Neo Position Sizer is CoreTrader's fork of EarnForex Position Sizer (Apache 2.0) for MetaTrader 5. It adds trade signals from the clipboard and Telegram, and optional trading from Telegram. `README.md` describes the layout. Releases follow `RELEASING.md`.

## Role
Act as a senior MQL5 engineer and risk manager. Correct first, then robust. Every order path must handle rejections, requotes, missing data and broker limits.

## Keep Neo a patch on upstream
- Upstream files keep upstream's code and names (`Position Sizer.mqh`, `Defines.mqh`; `NeoPositionSizer.mq5` is upstream `Position Sizer.mq5`). Neo's changes there are small hooks, marked "Neo Position Sizer" or "CoreTrader" in a comment.
- Put new logic in Neo's own files (`NeoSignals.mqh`, `NeoSignalBridge.mqh`, `Signal*.mqh`). Code that does not need the panel goes in a `Signal*.mqh` file, so the test scripts can include it.
- When you add, change or remove a hook, update `tools/neo-hooks.psd1` in the same commit.
- `MQL5/Experts/Position Sizer/` and `MQL4/` are upstream's reference copies. Never edit them.

## Terminals and safety
`docs/test-terminals.md` lists the four MT5 terminals, their data folders and what may run in each.
- **OANDA TMS (demo)** is the only terminal for live charts, Telegram signals and Telegram demo trades.
- **RoboForex and Switch Markets (real money)** and **FTMO (challenge account)** are for the Strategy Tester only. Never attach Neo to their charts, and never turn on Telegram there.
- Never place, modify or close orders on the user's accounts.
- Ask the user before you close or launch a terminal. A yes covers that one occasion: if the terminal is reopened, ask again. A run from the command line (`/config:`) needs the terminal closed.
- Never commit, print or copy `telegram_token.txt`. It lives only in OANDA's `MQL5\Files\NeoPositionSizer`.

## Build and test
Do not report work as done until all of these pass:
1. **Deploy** by copying `MQL5/Experts/NeoPositionSizer/` into the terminal's `MQL5\Experts\NeoPositionSizer`. On OANDA, also copy `MQL5/Scripts/PositionSizer*Tests.mq5` into `MQL5\Scripts`.
2. **Compile** `NeoPositionSizer.mq5`, `NeoSelfTest.mq5` and both test scripts with that terminal's MetaEditor. Each needs 0 errors and 0 warnings. The command is in `docs/test-terminals.md`.
3. **Self-test** with `NeoSelfTest` in the Strategy Tester. The Journal must show `NEO_SELF_TEST passed=N failed=0`, where N matches the count in `README.md`. On OANDA the symbols have a `.pro` suffix (`EURUSD.pro`).
4. **Hooks:** `pwsh -NoProfile -File tools/Test-NeoHooks.ps1`.
5. **Upstream tools:** `pwsh -NoProfile -File tools/tests/NeoUpstream.Tests.ps1`. This test clones the committed `HEAD`, so commit first, or a changed `neo-hooks.psd1` fails it against old code.
6. **Panel and drawing changes:** the user checks the panel on the OANDA demo chart. Tests that measure the way the code measures cannot catch a measuring bug. This PC runs at 125 % display scaling (DPI 120).

When a test count changes, update it in `README.md`, `docs/test-terminals.md` and `CHANGELOG.md`.

## Coding notes
- Panel controls (`Move`, `Left`, `Top`) use **chart** coordinates. Column offsets such as `first_column_start` are relative to the panel, so add the panel's `Left()`, or keep the control's own `Left()`.
- `TextGetSize` already returns screen pixels at the screen DPI. Never multiply its result by `m_DPIScale`.
- An MT5 edit box holds at most 63 characters, which is why signals are read from the clipboard.
- Check every trade and data call. Normalize prices to the tick size, and volumes to the volume step.
- Files are UTF-8 with CRLF line endings. Edit with the Edit or Write tool. Git Bash `sed -i` strips every CR on this machine; if you used it, restore CRLF, and check with `file` before you commit.

## Git and GitHub
- Work on a branch, and merge to `master` only through a pull request. When the `master` folder has uncommitted changes of the user's, leave them alone and work in a separate git worktree.
- The repo has an `upstream` remote (EarnForex), so always give `gh` `--repo Core-Trader/Neo-Position-Sizer`. Without it, `gh pr create` targets EarnForex.
- Credit commits, tags and release notes to CoreTrader: `git -c user.name=CoreTrader -c user.email=333476105+Core-Trader@users.noreply.github.com commit ...`.
- Record user-visible changes in `CHANGELOG.md` under **Unreleased**, and in `docs/user-manual.md`.
