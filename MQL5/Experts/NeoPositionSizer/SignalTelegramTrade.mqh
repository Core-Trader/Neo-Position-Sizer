#ifndef CORETRADER_SIGNAL_TELEGRAM_TRADE_MQH
#define CORETRADER_SIGNAL_TELEGRAM_TRADE_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.
// Telegram trade control: reply commands, summary text and button data.

#include "SignalInput.mqh"

enum TelegramCommand
  {
   TG_CMD_NONE,
   TG_CMD_RISK,
   TG_CMD_LOTS,
   TG_CMD_STATUS,
   TG_CMD_HELLO
  };

// "risk 0.5", "lots 0,2", "status", or "hello"/"hi"/"ping" (trailing ! ? . allowed), any case.
// Anything else is TG_CMD_NONE.
TelegramCommand ParseTelegramCommand(const string text,double &value)
  {
   value=0;
   string words[]; int count=StringSplit(NormalizePositionSizerSignalText(text),' ',words);
   if(count<1 || count>2) return TG_CMD_NONE;
   string word=words[0]; StringToLower(word);
   if(count==1)
     {
      if(word=="status") return TG_CMD_STATUS;
      string greeting=word;
      while(StringLen(greeting)>0)
        {
         ushort last=StringGetCharacter(greeting,StringLen(greeting)-1);
         if(last!='!' && last!='?' && last!='.') break;
         greeting=StringSubstr(greeting,0,StringLen(greeting)-1);
        }
      if(greeting=="hello" || greeting=="hi" || greeting=="ping") return TG_CMD_HELLO;
      return TG_CMD_NONE;
     }
   string number=words[1]; StringReplace(number,",",".");
   if(!SignalInputNumber(number,value)) { value=0; return TG_CMD_NONE; }
   if(word=="risk") return TG_CMD_RISK;
   if(word=="lots") return TG_CMD_LOTS;
   value=0; return TG_CMD_NONE;
  }

// True when text looks like an attempt at a signal, so it gets the specific format error;
// anything else (chat sent by mistake) gets TelegramNotUnderstoodText().
bool LooksLikeSignalAttempt(const string text)
  {
   string upper=NormalizePositionSizerSignalText(text); StringToUpper(upper);
   if(StringFind(upper,"|")>=0 || StringFind(upper,"@")>=0 || StringFind(upper,"SL:")>=0 || StringFind(upper,"TP:")>=0) return true;
   string words[]; if(StringSplit(upper,' ',words)<1) return false;
   return words[0]=="BUY" || words[0]=="SELL" || words[0]=="LONG" || words[0]=="SHORT";
  }

// Buttons under a sizing summary: Trade + Reset with Telegram trading on, Reset alone with it off.
void TelegramSummaryButtons(const bool trading_on,string &label1,string &action1,string &label2,string &action2)
  {
   if(trading_on) { label1="Trade"; action1="trade"; label2="Reset"; action2="reset"; }
   else           { label1="Reset"; action1="reset"; label2="";      action2=""; }
  }

// Reply to "hello": Neo is on, where it is attached, the live price and the trading switches.
string BuildNeoHelloText(const string version,const string broker,const string server,const bool demo,
                         const string symbol,const string timeframe,const int digits,const double bid,const double ask,
                         const double point,const string quote_time,const bool telegram_trading,const bool algo_trading)
  {
   int spread=(point>0 ? (int)MathRound((ask-bid)/point) : 0);
   string text="Neo Position Sizer "+version+" is on.\n";
   text+="Broker: "+broker+" ("+server+"), "+(demo ? "demo" : "real")+" account\n";
   text+="Chart: "+symbol+" "+timeframe+"\n";
   text+=StringFormat("Price: Bid %s / Ask %s (spread %d points), last quote %s\n",
                      DoubleToString(bid,digits),DoubleToString(ask,digits),spread,quote_time);
   text+="Telegram trading: "+(telegram_trading ? "on" : "off")+"\n";
   text+="Algo Trading in MT5: "+(algo_trading ? "on" : "off");
   return text;
  }

string TelegramResetDoneText()
  {
   return "Panel reset to start-up values. Orders and positions were not touched.";
  }

string TelegramNotUnderstoodText()
  {
   return "Not a signal or command. Send a signal such as BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330, "
          "or risk 0.5, lots 0.2, status or hello.";
  }

string TelegramJsonEscape(const string text)
  {
   string escaped=text;
   StringReplace(escaped,"\\","\\\\");
   StringReplace(escaped,"\"","\\\"");
   StringReplace(escaped,"\r","");
   StringReplace(escaped,"\n","\\n");
   return escaped;
  }

string BuildTelegramCallbackData(const string action,const long message_key)
  {
   return action+":"+IntegerToString(message_key);
  }

bool ParseTelegramCallbackData(const string data,string &action,long &message_key)
  {
   action=""; message_key=0;
   string parts[];
   if(StringSplit(data,':',parts)!=2 || parts[0]=="" || parts[1]=="") return false;
   for(int i=0;i<StringLen(parts[1]);i++)
     { ushort c=StringGetCharacter(parts[1],i); if(c<'0' || c>'9') return false; }
   action=parts[0]; message_key=StringToInteger(parts[1]);
   return true;
  }

// The trade code skips any TP whose share of the size is below the broker's minimum lot.
int CountPlaceableTPs(const double &sizes[],const int count,const double min_lot)
  {
   int placeable=0;
   for(int i=0;i<count && i<ArraySize(sizes);i++)
      if(sizes[i]>=min_lot-1e-9) placeable++;
   return placeable;
  }

string TelegramDroppedTPWarning(const int placeable,const int total)
  {
   if(placeable>=total) return "";
   if(placeable<=0) return "No TP can be placed at this size (below the broker's minimum lot). Raise the risk or lots.";
   return StringFormat("Only %d of %d TPs can be placed at this size (broker's minimum lot); the farthest are skipped. Raise the risk or lots to place them all.",
                       placeable,total);
  }

string BuildTelegramTradeSummary(const string symbol,const bool buy,const string order_name,const int digits,
                                 const double entry,const double stop_loss,const double &targets[],const int target_count,
                                 const double risk_percent,const double risk_money,const string currency,
                                 const double lots,const int lot_digits,const bool trading_enabled,const string warning="")
  {
   // "Buy Limit" -> "Limit", "Instant market order" -> "Instant", so the header reads "BUY Limit".
   string kind=order_name;
   if(StringFind(kind,"Instant")==0) kind="Instant";
   else if(StringFind(kind,"Buy ")==0) kind=StringSubstr(kind,4);
   else if(StringFind(kind,"Sell ")==0) kind=StringSubstr(kind,5);
   string text=StringFormat("%s %s %s @ %s\n",symbol,(buy ? "BUY" : "SELL"),kind,DoubleToString(entry,digits));
   text+="SL "+DoubleToString(stop_loss,digits)+" | ";
   if(target_count==1) text+="TP "+DoubleToString(targets[0],digits)+"\n";
   else if(target_count>1)
      text+=StringFormat("%d TPs (%s ... %s)\n",target_count,DoubleToString(targets[0],digits),
                         DoubleToString(targets[target_count-1],digits));
   else text+="no TP\n";
   text+="Risk "+DoubleToString(risk_percent,2)+"% = "+DoubleToString(risk_money,2)+" "+currency+"\n";
   text+="Position size "+DoubleToString(lots,lot_digits)+" lots\n";
   if(warning!="") text+=warning+"\n";
   text+="Reply \"risk 0.5\" or \"lots 0.2\" to change.";
   if(!trading_enabled) text+=" Place the trade from the panel.";
   return text;
  }

// What a Trade button was offered for. A tap only trades if the panel still matches it.
struct TelegramOfferSnapshot
  {
   string            symbol;
   bool              buy;
   int               entry_type;
   double            entry;
   double            stop_loss;
   int               tp_count;
   double            lots;
  };

bool TelegramPricesEqual(const double a,const double b)
  {
   return MathAbs(a-b)<=1e-9*MathMax(1.0,MathMax(MathAbs(a),MathAbs(b)));
  }

bool TelegramSnapshotsMatch(const TelegramOfferSnapshot &shown,const TelegramOfferSnapshot &now)
  {
   return shown.symbol==now.symbol && shown.buy==now.buy && shown.entry_type==now.entry_type &&
          shown.tp_count==now.tp_count && TelegramPricesEqual(shown.entry,now.entry) &&
          TelegramPricesEqual(shown.stop_loss,now.stop_loss) && TelegramPricesEqual(shown.lots,now.lots);
  }

// Compares this symbol's tickets and volumes before and after a trade. New tickets and added volume
// on an existing ticket (a netting account adds to its one position) both count as placed.
string TelegramTradeResultText(const ulong &before_t[],const double &before_v[],const ulong &after_t[],
                               const double &after_v[],const string symbol,const int lot_digits)
  {
   string list=""; int placed=0; double volume=0;
   for(int i=0;i<ArraySize(after_t);i++)
     {
      int old=-1;
      for(int j=0;j<ArraySize(before_t);j++) if(before_t[j]==after_t[i]) { old=j; break; }
      double added=(old<0 ? after_v[i] : after_v[i]-before_v[old]);
      if(added<=0 || TelegramPricesEqual(added,0)) continue;
      placed++; volume+=added;
      list+=(list=="" ? "" : ", ")+"#"+IntegerToString((long)after_t[i]);
      if(old>=0) list+=" (+"+DoubleToString(added,lot_digits)+" lots)";
     }
   if(placed==0)
      return "No order was placed. See the MT5 Experts log for the reason (trading limits, market closed, broker rejection).";
   return StringFormat("Placed %d order(s)/position(s) on %s, %s lots total: %s",placed,symbol,
                       DoubleToString(volume,lot_digits),list);
  }

#endif
