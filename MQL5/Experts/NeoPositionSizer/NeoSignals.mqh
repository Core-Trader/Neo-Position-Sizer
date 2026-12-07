#ifndef CORETRADER_NEO_SIGNALS_MQH
#define CORETRADER_NEO_SIGNALS_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.
// Neo's signal and Telegram code that does not depend on the panel. NeoPositionSizer.mq5 includes this
// file once, in Neo's block at the top, so a new upstream release merges around a single line.

bool ApplyPositionSizerSignalText(const string text,const string source); // Defined in NeoSignalBridge.mqh.

#include "SignalDashboard.mqh"
#include "SignalInput.mqh"
#include "SignalClipboard.mqh"
#include "SignalReview.mqh"
#include "SignalTelegram.mqh"

#endif
