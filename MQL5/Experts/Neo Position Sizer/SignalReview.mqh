#ifndef CORETRADER_SIGNAL_REVIEW_MQH
#define CORETRADER_SIGNAL_REVIEW_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: signal intake.

string SuggestedOrderName(const PositionSizerSuggestedOrder order,const bool buy)
  {
   if(order==SIGNAL_ORDER_INSTANT) return "Instant market order";
   if(order==SIGNAL_ORDER_STOP) return (buy ? "Buy Stop" : "Sell Stop");
   return (buy ? "Buy Limit" : "Sell Limit");
  }

string BuildPositionSizerReview(const PositionSizerSignal &signal,const string source,
                                const string resolved_symbol,const PositionSizerSuggestedOrder order,
                                const string reason)
  {
   string text=StringFormat("%s signal review (%s)\n%s %s @ %s\nSL: %s\n",
       source,(resolved_symbol==signal.symbol ? "exact symbol" : "broker symbol resolved"),
       (signal.buy ? "BUY":"SELL"),resolved_symbol,DoubleToString(signal.entry,8),
       DoubleToString(signal.stop_loss,8));
   for(int i=0;i<signal.target_count;i++)
      text+=StringFormat("TP%d: %s\n",i+1,DoubleToString(signal.targets[i],8));
   text+="Suggested order: "+SuggestedOrderName(order,signal.buy)+"\n"+reason+
         "\n\nSelect Yes to load these values into Neo Position Sizer. No trade will be sent.";
   return text;
  }

#endif
