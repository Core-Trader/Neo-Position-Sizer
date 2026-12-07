# Releasing Neo Position Sizer

Rules for every Neo release on GitHub. The **Release asset names** check (`.github/workflows/release-assets.yml`) enforces the file-name rule on each published release.

## Naming

| Item | Rule | Example |
|---|---|---|
| Version | Neo's own number, `MAJOR.MINOR` or `MAJOR.MINOR.PATCH`. Never reuse an upstream Position Sizer number. | `1.0`, `1.0.1` |
| Tag | `neo-v` + version, on a commit of `master`. | `neo-v1.0` |
| Release title | `Neo Position Sizer` + version. | `Neo Position Sizer 1.0` |
| Downloads (release assets) | Letters, digits, `.`, `_` and `-` only: no spaces or other characters, which GitHub rewrites. The compiled EA is always `NeoPositionSizer.ex5`. | `NeoPositionSizer.ex5` |

The same rule applies to Neo's own folders and files in the repository: no spaces (`MQL5/Experts/NeoPositionSizer/NeoPositionSizer.mq5`, `NeoSignalBridge.mqh`, `SignalInput.mqh`). Files copied from upstream Position Sizer keep upstream's names (such as `Position Sizer.mqh` and `Position Sizer Trading.mqh`), so upstream updates merge cleanly.

## Steps

1. On `master`, set the version in `NeoPositionSizer.mq5`:
   - `VERSION` as MT5's numeric version (`1.00`, `1.01`, …);
   - `NEO_VERSION_NAME` (`1.0`, `1.0.1`, …);
   - the version in `#property description`.
2. Add the release to `CHANGELOG.md`, and update the version in `README.md`.
3. Compile `NeoPositionSizer.mq5`, `NeoSelfTest.mq5` and both test scripts with 0 errors and 0 warnings. Run both test scripts on a chart and check that the Experts log shows `failed=0`. Run `NeoSelfTest` in the Strategy Tester and check that the Journal shows `NEO_SELF_TEST ... failed=0`, and run `pwsh tools/Test-NeoHooks.ps1`.
4. Test on a demo account: paste a signal, send one through Telegram, and try `risk 0.5`, **Trade** and **Reset**.
5. Merge to `master` through a pull request.
6. Take the compiled `NeoPositionSizer.ex5` from your terminal's `MQL5\Experts\NeoPositionSizer` folder. It already has the right name. Build it from exactly the `master` commit you are tagging.
7. Create the release:

   ```text
   gh release create neo-v1.0.1 NeoPositionSizer.ex5 --target master --title "Neo Position Sizer 1.0.1" --notes-file notes.md --latest
   ```

   Base the notes on the CHANGELOG entry. Include the install steps and the credit to EarnForex Position Sizer (Apache 2.0).
8. Check that the **Release asset names** workflow passed on the repository's **Actions** tab. If it failed, rename the asset (`gh api -X PATCH repos/Core-Trader/Neo-Position-Sizer/releases/assets/ASSET_ID -f name=NeoPositionSizer.ex5`) and re-run the check.

Credit all commits, tags and release notes to CoreTrader.
