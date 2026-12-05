[![Stand With Ukraine](https://raw.githubusercontent.com/vshymanskyy/StandWithUkraine/main/badges/StandWithUkraine.svg)](https://github.com/vshymanskyy/StandWithUkraine/blob/main/docs/README.md)
[![#MadeInPortugal](README%20Images/StandWithPortugal.svg)](https://commons.wikimedia.org/wiki/File:Flag_of_Portugal.svg)
# Neo Position Sizer

Neo Position Sizer is modified by CoreTrader and based on the Position Sizer expert advisor by EarnForex.com.

## Source folders

- `MQL5/Experts/Neo Position Sizer/` contains the complete CoreTrader version, including its main EA file, supporting source files, images, translations, and signal intake features. Open `Neo Position Sizer.mq5` in MetaEditor to build this version.
- `MQL5/Experts/Position Sizer/` contains the separate upstream Position Sizer source.

Keep Neo changes in the Neo Position Sizer folder so the two versions remain distinct.

For setup instructions, see the [Neo Position Sizer user manual](docs/user-manual.md).

Neo Position Sizer automatically calculates position size based on risk tolerance, account size and currency, trading symbol, commission, and other settings.

It is a feature-rich expert advisor designed to work with many instruments and to help with position sizing, margin, portfolio risk and profit, swaps, and other calculations.

![Position Sizer example with ATR settings](README%20Images/Position%20Sizer%20Example%20with%20ATR%20Settings.png)

Neo Position Sizer can prepare a trade plan using a pasted signal or, when enabled, a private Telegram bot. Signal intake only fills the dashboard fields. It never places a trade automatically.

The upstream Position Sizer description and installation guidance are available at [EarnForex](https://www.earnforex.com/metatrader-expert-advisors/Position-Sizer/).

All sorts of contributions are welcome!
