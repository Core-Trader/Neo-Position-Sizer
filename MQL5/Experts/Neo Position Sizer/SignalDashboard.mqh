#ifndef CORETRADER_SIGNAL_DASHBOARD_MQH
#define CORETRADER_SIGNAL_DASHBOARD_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: dashboard signal controls.

string PositionSizerSignalToggleCaption(const bool expanded)
  {
   return expanded ? "Hide signal" : "Paste signal";
  }

string BuildPositionSizerChartMismatchPrompt(const string signal_symbol,const string chart_symbol)
  {
   return StringFormat("Warning: this signal is for %s, but Neo Position Sizer is loaded on %s. Would you like to switch this chart to %s?",
                       signal_symbol,chart_symbol,signal_symbol);
  }

#endif
