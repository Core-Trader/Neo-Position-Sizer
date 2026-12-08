#ifndef CORETRADER_SIGNAL_INPUT_MQH
#define CORETRADER_SIGNAL_INPUT_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: signal intake.

#define SIGNAL_INPUT_MAX_TARGETS 5

struct PositionSizerSignal
  {
   bool buy;
   string symbol;
   double entry;
   double stop_loss;
   int target_count;
   double targets[SIGNAL_INPUT_MAX_TARGETS];
  };

enum PositionSizerSuggestedOrder
  {
   SIGNAL_ORDER_INSTANT,
   SIGNAL_ORDER_LIMIT,
   SIGNAL_ORDER_STOP
  };

// Copied signals (e.g. from Telegram) often span several lines; fold them into one.
string NormalizePositionSizerSignalText(const string source)
  {
   string text=source;
   StringReplace(text,"\r"," "); StringReplace(text,"\n"," "); StringReplace(text,"\t"," ");
   while(StringReplace(text,"  "," ")>0);
   StringTrimLeft(text); StringTrimRight(text);
   return text;
  }

bool SignalInputNumber(const string source,double &value)
  {
   string text=source; StringTrimLeft(text); StringTrimRight(text);
   if(text=="") return false;
   int dots=0,digits=0;
   for(int i=0;i<StringLen(text);i++)
     {
      ushort c=StringGetCharacter(text,i);
      if(c=='.') { dots++; if(dots>1) return false; continue; }
      if(c<'0' || c>'9') return false;
      digits++;
     }
   if(digits==0) return false;
   value=StringToDouble(text);
   return MathIsValidNumber(value) && value>0;
  }

bool ParsePositionSizerSignal(const string source,PositionSizerSignal &signal,string &error)
  {
   ZeroMemory(signal); error="";
   string sections[]; int section_count=StringSplit(source,'|',sections);
   if(section_count!=3) { error="Format: BUY SYMBOL @ entry | SL: price | TP: price, price..."; return false; }
   string head=sections[0]; StringTrimLeft(head); StringTrimRight(head);
   StringReplace(head,"@"," @ ");
   string parts[]; ushort space=' '; int part_count=StringSplit(head,space,parts);
   string tokens[]; ArrayResize(tokens,0);
   for(int i=0;i<part_count;i++)
     { string token=parts[i]; StringTrimLeft(token); StringTrimRight(token); if(token!="") { int n=ArraySize(tokens); ArrayResize(tokens,n+1); tokens[n]=token; } }
   if(ArraySize(tokens)!=4 || tokens[2]!="@") { error="Include direction, symbol, and entry as: BUY SYMBOL @ price."; return false; }
   string side=tokens[0]; StringToUpper(side);
   if(side=="BUY" || side=="LONG") signal.buy=true;
   else if(side=="SELL" || side=="SHORT") signal.buy=false;
   else { error="Direction must be BUY, SELL, LONG, or SHORT."; return false; }
   signal.symbol=tokens[1];
   if(signal.symbol=="" || !SignalInputNumber(tokens[3],signal.entry)) { error="Enter a valid positive entry price."; return false; }
   string sl=sections[1]; StringTrimLeft(sl); StringTrimRight(sl); StringToUpper(sl);
   if(StringFind(sl,"SL:")!=0) { error="The second field must be SL: price."; return false; }
   sl=StringSubstr(sl,3);
   if(!SignalInputNumber(sl,signal.stop_loss)) { error="Enter a valid positive stop-loss price."; return false; }
   string tp=sections[2]; StringTrimLeft(tp); StringTrimRight(tp); StringToUpper(tp);
   if(StringFind(tp,"TP:")!=0) { error="The third field must be TP: followed by target prices."; return false; }
   tp=StringSubstr(tp,3); string targets[]; int count=StringSplit(tp,',',targets);
   if(count<1 || count>SIGNAL_INPUT_MAX_TARGETS) { error="Provide between one and five take-profit prices."; return false; }
   signal.target_count=count;
   for(int i=0;i<count;i++)
     {
      if(!SignalInputNumber(targets[i],signal.targets[i])) { error="Every take-profit must be a positive price."; return false; }
      if(i>0 && ((signal.buy && signal.targets[i]<=signal.targets[i-1]) || (!signal.buy && signal.targets[i]>=signal.targets[i-1])))
        { error="Take-profit prices must increase for BUY and decrease for SELL."; return false; }
     }
   if(signal.buy && (signal.stop_loss>=signal.entry || signal.targets[0]<=signal.entry))
     { error="For BUY, the stop must be below entry and every target above entry."; return false; }
   if(!signal.buy && (signal.stop_loss<=signal.entry || signal.targets[0]>=signal.entry))
     { error="For SELL, the stop must be above entry and every target below entry."; return false; }
   return true;
  }

bool MatchPositionSizerSymbolCandidates(const string requested,const string &symbols[],string &resolved,bool &ambiguous)
  {
   resolved=""; ambiguous=false;
   string needle=requested; StringToUpper(needle);
   for(int i=0;i<ArraySize(symbols);i++)
     {
      string name=symbols[i]; string normalized=name; StringToUpper(normalized);
      if(normalized==needle) { resolved=name; return true; }
     }
   string candidate=""; int matches=0; int needle_length=StringLen(needle);
   for(int i=0;i<ArraySize(symbols);i++)
     {
      string name=symbols[i]; string normalized=name; StringToUpper(normalized);
      int name_length=StringLen(normalized);
      bool prefix=(name_length>needle_length && StringSubstr(normalized,0,needle_length)==needle);
      bool suffix=(name_length>needle_length && StringSubstr(normalized,name_length-needle_length)==needle);
      if(prefix || suffix) { candidate=name; matches++; }
     }
   if(matches==1) { resolved=candidate; return true; }
   ambiguous=(matches>1); return false;
  }

bool ResolvePositionSizerSignalSymbol(const string requested,string &resolved,bool &ambiguous)
  {
   resolved=""; ambiguous=false;
   if(SymbolSelect(requested,true)) { resolved=requested; return true; }
   int total=SymbolsTotal(false); string symbols[]; ArrayResize(symbols,total);
   for(int i=0;i<total;i++) symbols[i]=SymbolName(i,false);
   if(!MatchPositionSizerSymbolCandidates(requested,symbols,resolved,ambiguous)) return false;
   if(SymbolSelect(resolved,true)) return true;
   resolved=""; return false;
  }

PositionSizerSuggestedOrder RecommendPositionSizerEntryType(const PositionSizerSignal &signal,const MqlTick &tick,
                                                              const double tick_size,string &reason)
  {
   double quote=(signal.buy ? tick.ask:tick.bid);
   if(quote<=0 || signal.entry<=0) { reason="No usable live quote; review the entry manually."; return SIGNAL_ORDER_LIMIT; }
   // Decimal prices such as 159.153 - 159.152 can land a few binary
   // floating-point units above one tick. Keep the one-tick boundary inclusive.
   double near_quote_tolerance=MathMax(tick_size,0.00000001)+1e-12*MathMax(1.0,MathAbs(quote));
   if(MathAbs(signal.entry-quote)<=near_quote_tolerance)
     { reason="The signal entry is within one trade tick of the executable quote."; return SIGNAL_ORDER_INSTANT; }
   if(signal.buy)
     {
      if(signal.entry>tick.ask) { reason="BUY entry is above Ask, so a Buy Stop is suggested."; return SIGNAL_ORDER_STOP; }
      reason="BUY entry is below Ask, so a Buy Limit is suggested."; return SIGNAL_ORDER_LIMIT;
     }
   if(signal.entry>tick.bid) { reason="SELL entry is above Bid, so a Sell Limit is suggested."; return SIGNAL_ORDER_LIMIT; }
   reason="SELL entry is below Bid, so a Sell Stop is suggested."; return SIGNAL_ORDER_STOP;
  }

// "" when a pending entry is far enough from the executable quote (Ask for BUY, Bid for SELL).
// Closer than the broker's stops level, the order would be rejected; within two spreads, it may
// trigger almost at once. Either way a market order is suggested instead.
string PendingEntryCloseWarning(const bool buy,const double entry,const double bid,const double ask,
                                const double point,const long stops_level)
  {
   double quote=(buy ? ask : bid);
   if(point<=0 || quote<=0 || bid<=0 || ask<=0 || entry<=0) return "";
   int distance=(int)MathRound(MathAbs(entry-quote)/point);
   int spread=(int)MathRound((ask-bid)/point);
   string suggestion=" A market order (Instant) is suggested instead.";
   if(stops_level>0 && distance<stops_level)
      return StringFormat("Entry is %d points from the price, but this broker needs at least %d points for a pending order, so it would be rejected.",
                          distance,(int)stops_level)+suggestion;
   if(spread>0 && distance<=2*spread)
      return StringFormat("Entry is only %d points from the price (spread %d), so a pending order may trigger almost immediately.",
                          distance,spread)+suggestion;
   return "";
  }

// The order suggestion, with a pending entry that is very close to the price turned into a market order.
PositionSizerSuggestedOrder SuggestOrderWithCloseCheck(const PositionSizerSignal &signal,const MqlTick &tick,
                                                       const double tick_size,const double point,const long stops_level,
                                                       string &reason)
  {
   PositionSizerSuggestedOrder order=RecommendPositionSizerEntryType(signal,tick,tick_size,reason);
   if(order==SIGNAL_ORDER_INSTANT) return order;
   string warning=PendingEntryCloseWarning(signal.buy,signal.entry,tick.bid,tick.ask,point,stops_level);
   if(warning=="") return order;
   reason=warning;
   return SIGNAL_ORDER_INSTANT;
  }

// The chart-switch draft: the source on line 1, the signal on the following lines. FILE_TXT splits
// lines at "\r\n", so both are written that way and the signal's own line breaks survive.
bool WriteSignalDraft(const string path,const string source,const string text)
  {
   FolderCreate("PositionSizer");
   int handle=FileOpen(path,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE) return false;
   string body=text; StringReplace(body,"\r\n","\n"); StringReplace(body,"\n","\r\n");
   uint bytes=FileWriteString(handle,source+"\r\n"+body); FileFlush(handle); FileClose(handle);
   return bytes>0;
  }

string ReadSignalDraft(const string path,string &source)
  {
   source="";
   int handle=FileOpen(path,FILE_READ|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE) return "";
   source=FileReadString(handle);
   string text="";
   for(int line=0;!FileIsEnding(handle);line++) text+=(line==0 ? "" : "\n")+FileReadString(handle);
   FileClose(handle);
   return text;
  }

#endif
