#property strict
#property script_show_inputs

#include "..\Experts\Neo Position Sizer\SignalInput.mqh"
#include "..\Experts\Neo Position Sizer\SignalReview.mqh"
#include "..\Experts\Neo Position Sizer\SignalTelegram.mqh"
#include "..\Experts\Neo Position Sizer\SignalDashboard.mqh"

int passed=0,failed=0;
void Check(const bool condition,const string name)
  { if(condition) { passed++; Print("PASS ",name); } else { failed++; Print("FAIL ",name); } }

void OnStart()
  {
   Check(PositionSizerSignalToggleCaption(false)=="Paste signal","collapsed toggle caption");
   Check(PositionSizerSignalToggleCaption(true)=="Hide signal","expanded toggle caption");
   string mismatch=BuildPositionSizerChartMismatchPrompt("USDJPY.pro","EURUSD.pro");
   Check(StringFind(mismatch,"USDJPY.pro")>=0 && StringFind(mismatch,"EURUSD.pro")>=0 &&
         StringFind(mismatch,"switch")>=0,"chart mismatch warning names both symbols and asks first");
   string example="BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.506, 159.683, 159.860, 160.036";
   PositionSizerSignal signal; string error="";
   bool parsed=ParsePositionSizerSignal(example,signal,error);
   Check(parsed && signal.buy && signal.symbol=="USDJPY" && signal.target_count==5 &&
         MathAbs(signal.entry-159.153)<0.0000001 && MathAbs(signal.stop_loss-157.916)<0.0000001 &&
         MathAbs(signal.targets[4]-160.036)<0.0000001,"sample with five targets parses");
   Check(!ParsePositionSizerSignal("BUY USDJPY | SL: 157.916 | TP: 159.330",signal,error),"missing entry rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 160.000 | TP: 159.330",signal,error),"wrong-side stop rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, 159.4, 159.5, 159.6, 159.7, 159.8",signal,error),"six targets rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, nope",signal,error),"malformed price rejected");
   parsed=ParsePositionSizerSignal("SELL USDJPY @ 159.153 | SL: 159.500 | TP: 158.900, 158.500",signal,error);
   Check(parsed && !signal.buy && signal.target_count==2,"SELL signal parses");
   string symbols[]={"EURUSD","USDJPY.pro","USDJPY.raw"}; string resolved=""; bool ambiguous=false;
   Check(!MatchPositionSizerSymbolCandidates("USDJPY",symbols,resolved,ambiguous) && ambiguous,
         "ambiguous broker suffixes rejected");
   string unique_symbols[]={"EURUSD","USDJPY.pro"};
   Check(MatchPositionSizerSymbolCandidates("USDJPY",unique_symbols,resolved,ambiguous) &&
         resolved=="USDJPY.pro" && !ambiguous,"unique suffix symbol resolved");
   Check(MatchPositionSizerSymbolCandidates("EURUSD",symbols,resolved,ambiguous) &&
         resolved=="EURUSD" && !ambiguous,"exact symbol preferred");
   string short_symbols[]={"USD"};
   Check(!MatchPositionSizerSymbolCandidates("USDJPY",short_symbols,resolved,ambiguous) && !ambiguous,
         "short candidate is not misclassified as a suffix match");
   MqlTick tick; ZeroMemory(tick); tick.ask=159.153; tick.bid=159.152;
   string reason=""; Check(RecommendPositionSizerEntryType(signal,tick,0.001,reason)==SIGNAL_ORDER_INSTANT,"entry near quote suggests instant");
   signal.buy=true; signal.entry=159.200;
   Check(RecommendPositionSizerEntryType(signal,tick,0.001,reason)==SIGNAL_ORDER_STOP && StringFind(reason,"Buy Stop")>=0,"BUY above Ask suggests stop");
   signal.entry=159.100;
   Check(RecommendPositionSizerEntryType(signal,tick,0.001,reason)==SIGNAL_ORDER_LIMIT && StringFind(reason,"Buy Limit")>=0,"BUY below Ask suggests limit");
   signal.buy=false; signal.entry=159.200;
   Check(RecommendPositionSizerEntryType(signal,tick,0.001,reason)==SIGNAL_ORDER_LIMIT && StringFind(reason,"Sell Limit")>=0,"SELL above Bid suggests limit");
   signal.entry=159.100;
   Check(RecommendPositionSizerEntryType(signal,tick,0.001,reason)==SIGNAL_ORDER_STOP && StringFind(reason,"Sell Stop")>=0,"SELL below Bid suggests stop");
   string decoded=""; int position=-1;
   Check(JsonStringAfter("{\"text\":\"BUY USDJPY\\nSL\\t1\"}","\"text\"",0,position,decoded) &&
         decoded=="BUY USDJPY\nSL\t1","Telegram JSON text escapes decoded");
   string review=BuildPositionSizerReview(signal,"Telegram","USDJPY.pro",SIGNAL_ORDER_STOP,"Suggested stop");
   Check(StringFind(review,"Telegram signal review")>=0 && StringFind(review,"TP2:")>=0 &&
         StringFind(review,"No trade will be sent")>=0,"review displays source, targets, and safe action");
   string copied="BUY USDJPY @ 159.153\r\nSL: 157.916\r\nTP: 159.330,\t159.506, 159.683, 159.860, 160.036\r\n";
   string normalized=NormalizePositionSizerSignalText(copied);
   Check(normalized=="BUY USDJPY @ 159.153 SL: 157.916 TP: 159.330, 159.506, 159.683, 159.860, 160.036",
         "copied line breaks and tabs become single spaces");
   string copied_piped="BUY USDJPY @ 159.153 |\nSL: 157.916 |\nTP: 159.330, 159.506, 159.683, 159.860, 160.036\n";
   parsed=ParsePositionSizerSignal(NormalizePositionSizerSignalText(copied_piped),signal,error);
   Check(parsed && signal.target_count==5 && MathAbs(signal.targets[4]-160.036)<0.0000001,
         "multi-line copied signal keeps all five targets");
   // Root-cause probe: a chart edit box cannot hold the full sample signal.
   string probe="PS_SignalLengthProbe";
   ObjectCreate(ChartID(),probe,OBJ_EDIT,0,0,0);
   ObjectSetString(ChartID(),probe,OBJPROP_TEXT,example);
   int kept=StringLen(ObjectGetString(ChartID(),probe,OBJPROP_TEXT));
   ObjectDelete(ChartID(),probe);
   PrintFormat("PROBE OBJ_EDIT kept %d of %d signal characters",kept,StringLen(example));
   PrintFormat("POSITION_SIZER_SIGNAL_TESTS passed=%d failed=%d",passed,failed);
  }
