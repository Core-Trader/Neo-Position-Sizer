#property strict
#property script_show_inputs

#include "..\Experts\NeoPositionSizer\SignalInput.mqh"
#include "..\Experts\NeoPositionSizer\SignalReview.mqh"
#include "..\Experts\NeoPositionSizer\SignalTelegram.mqh"
#include "..\Experts\NeoPositionSizer\SignalDashboard.mqh"
#include "..\Experts\NeoPositionSizer\SignalTelegramTrade.mqh"

int passed=0,failed=0;
void Check(const bool condition,const string name)
  { if(condition) { passed++; Print("PASS ",name); } else { failed++; Print("FAIL ",name); } }

void OnStart()
  {
   string mismatch=BuildPositionSizerChartMismatchPrompt("USDJPY.pro","EURUSD.pro");
   Check(StringFind(mismatch,"USDJPY.pro")>=0 && StringFind(mismatch,"EURUSD.pro")>=0 &&
         StringFind(mismatch,"switch")>=0,"chart mismatch warning names both symbols and asks first");
   // The status line wraps to a second line that fits the panel, instead of running past its edge.
   string font="Trebuchet MS"; int width=300; string line1="",line2="";
   SplitPositionSizerStatus("Signal loaded.",font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0,width,line1,line2);
   Check(line1=="Signal loaded." && line2=="","short status stays on one line");
   string rejected="Format: BUY SYMBOL @ entry | SL: price | TP: price, price... (a long status, as a rejection with a reason)";
   SplitPositionSizerStatus(rejected,font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0,width,line1,line2);
   Check(line2!="" && line1+" "+line2==rejected && PositionSizerTextWidth(line1,font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0)<=width &&
         PositionSizerTextWidth(line2,font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0)<=width,"long status wraps between words, both lines fit, nothing lost");
   SplitPositionSizerStatus(mismatch+" "+mismatch+" "+mismatch,font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0,width,line1,line2);
   Check(StringSubstr(line2,StringLen(line2)-3)=="..." && PositionSizerTextWidth(line2,font,NEO_SIGNAL_STATUS_FONT_SIZE,1.0)<=width,
         "status longer than two lines ends in ... and fits");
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
   double v=0;
   Check(ParseTelegramCommand("risk 0.5",v)==TG_CMD_RISK && MathAbs(v-0.5)<1e-9,"risk command");
   Check(ParseTelegramCommand("RISK 0,5",v)==TG_CMD_RISK && MathAbs(v-0.5)<1e-9,"risk decimal comma and case");
   Check(ParseTelegramCommand("lots 0.2",v)==TG_CMD_LOTS && MathAbs(v-0.2)<1e-9,"lots command");
   Check(ParseTelegramCommand("status",v)==TG_CMD_STATUS,"status command");
   Check(ParseTelegramCommand("risk 0",v)==TG_CMD_NONE && ParseTelegramCommand("lots -1",v)==TG_CMD_NONE,"non-positive values rejected");
   Check(ParseTelegramCommand(example,v)==TG_CMD_NONE,"signal is not a command");
   Check(TelegramJsonEscape("a\"b\\c\nd")=="a\\\"b\\\\c\\nd","json escape");
   string act=""; long key=0;
   Check(ParseTelegramCallbackData(BuildTelegramCallbackData("trade",42),act,key) && act=="trade" && key==42,"callback data round trip");
   Check(!ParseTelegramCallbackData("garbage",act,key),"bad callback data rejected");
   double tps[]={159.330,159.506,159.683,159.860,160.036};
   string summary=BuildTelegramTradeSummary("USDJPY",true,"Buy Limit",3,159.153,157.916,tps,5,1.0,499.99,"EUR",0.26,2,true);
   Check(StringFind(summary,"USDJPY BUY Limit @ 159.153")>=0 && StringFind(summary,"5 TPs")>=0 &&
         StringFind(summary,"Risk 1.00% = 499.99 EUR")>=0 && StringFind(summary,"0.26 lots")>=0,"summary shows sizing");
   // Dropped TPs: parts below the broker's minimum lot are skipped by the trade code.
   double split[]={0.01,0.01,0.01,0,0};
   Check(CountPlaceableTPs(split,5,0.01)==3,"three of five TPs are placeable");
   Check(TelegramDroppedTPWarning(5,5)=="","no warning when all TPs fit");
   string dropped=TelegramDroppedTPWarning(3,5);
   Check(StringFind(dropped,"Only 3 of 5 TPs")>=0,"warning names placeable and total TPs");
   Check(StringFind(TelegramDroppedTPWarning(0,5),"No TP")>=0,"warning when no TP fits");
   string warned=BuildTelegramTradeSummary("USDJPY",true,"Buy Limit",3,159.153,157.916,tps,5,1.0,499.99,"EUR",0.03,2,true,dropped);
   Check(StringFind(warned,dropped)>StringFind(warned,"0.03 lots") && StringFind(warned,dropped)<StringFind(warned,"Reply"),
         "warning sits between the size and the reply hint");
   TelegramUpdate u; long next=0;
   string txt="{\"ok\":true,\"result\":[{\"update_id\":10,\"message\":{\"message_id\":5,\"from\":{\"id\":77},\"chat\":{\"id\":77,\"type\":\"private\"},\"text\":\"risk 0.5\"}}]}";
   Check(ParseTelegramUpdate(txt,77,u,next) && u.kind==TG_UPDATE_TEXT && u.text=="risk 0.5" && next==11,"text update parsed");
   string cb="{\"ok\":true,\"result\":[{\"update_id\":11,\"callback_query\":{\"id\":\"abc\",\"from\":{\"id\":77},\"message\":{\"message_id\":9,\"chat\":{\"id\":77,\"type\":\"private\"},\"text\":\"BUY USDJPY @ 1 | SL: 0.5 | TP: 2\"},\"data\":\"trade:9\"}}]}";
   Check(ParseTelegramUpdate(cb,77,u,next) && u.kind==TG_UPDATE_CALLBACK && u.callback_id=="abc" &&
         u.callback_data=="trade:9" && u.message_id==9 && u.text=="","callback text not treated as message");
   string cb_other="{\"ok\":true,\"result\":[{\"update_id\":12,\"callback_query\":{\"id\":\"x\",\"from\":{\"id\":55},\"message\":{\"message_id\":9,\"chat\":{\"id\":77,\"type\":\"private\"}},\"data\":\"trade:9\"}}]}";
   Check(ParseTelegramUpdate(cb_other,77,u,next) && u.kind==TG_UPDATE_NONE && next==13,"callback from other user ignored");
   string group="{\"ok\":true,\"result\":[{\"update_id\":13,\"message\":{\"message_id\":6,\"chat\":{\"id\":77,\"type\":\"group\"},\"text\":\"status\"}}]}";
   Check(ParseTelegramUpdate(group,77,u,next) && u.kind==TG_UPDATE_NONE,"group message ignored");
   Check(!ParseTelegramUpdate("{\"ok\":true,\"result\":[]}",77,u,next),"empty result");
   Check(StringFind(TelegramKeyboard("Trade","trade:9","Cancel","cancel:9"),"\"callback_data\":\"trade:9\"")>=0,"keyboard json");
   // Review fix 1: a swipe-reply carries the quoted message's text first; the user's own text must win.
   string reply="{\"ok\":true,\"result\":[{\"update_id\":20,\"message\":{\"message_id\":30,\"from\":{\"id\":77},\"chat\":{\"id\":77,\"type\":\"private\"},\"date\":1,"
                "\"reply_to_message\":{\"message_id\":29,\"chat\":{\"id\":77,\"type\":\"private\"},\"text\":\"BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330\"},"
                "\"quote\":{\"text\":\"Risk 1.00%\",\"position\":0},\"text\":\"risk 0.5\"}}]}";
   Check(ParseTelegramUpdate(reply,77,u,next) && u.kind==TG_UPDATE_TEXT && u.text=="risk 0.5","reply uses the typed text, not the quoted one");
   string tricky="{\"ok\":true,\"result\":[{\"update_id\":21,\"message\":{\"message_id\":31,\"chat\":{\"id\":77,\"type\":\"private\"},"
                 "\"reply_to_message\":{\"text\":\"a } \\\"text\\\": x {\"},\"text\":\"status\"}}]}";
   Check(ParseTelegramUpdate(tricky,77,u,next) && u.text=="status","braces and quotes inside quoted text are skipped");
   // Review fix 2: a Trade tap must not trade values that differ from what the message showed.
   TelegramOfferSnapshot shown={"USDJPY",true,1,159.153,157.916,5,0.26};
   TelegramOfferSnapshot same=shown, moved=shown, other=shown, resized=shown;
   moved.entry=159.200; other.symbol="EURUSD"; resized.lots=0.30;
   Check(TelegramSnapshotsMatch(shown,same),"unchanged panel matches the offer");
   Check(!TelegramSnapshotsMatch(shown,moved) && !TelegramSnapshotsMatch(shown,other) && !TelegramSnapshotsMatch(shown,resized),
         "changed entry, symbol or size does not match");
   // Review fix 3: added volume on an existing (netting) position counts as placed.
   ulong bt[]={5}; double bv[]={0.10}; ulong at[]={5}; double av[]={0.36};
   string netting=TelegramTradeResultText(bt,bv,at,av,"USDJPY",2);
   Check(StringFind(netting,"0.26")>=0 && StringFind(netting,"No order")<0,"netting volume increase reported as placed");
   ulong at2[]={5,8}; double av2[]={0.10,0.26};
   string fresh=TelegramTradeResultText(bt,bv,at2,av2,"USDJPY",2);
   Check(StringFind(fresh,"#8")>=0 && StringFind(fresh,"0.26")>=0,"new ticket reported");
   ulong none_t[]={5}; double none_v[]={0.10};
   Check(StringFind(TelegramTradeResultText(bt,bv,none_t,none_v,"USDJPY",2),"No order was placed")==0,"nothing placed reported");
   // Review fix 4: the chart-switch draft keeps both the source and the signal.
   string draft_source="";
   Check(WriteSignalDraft(NeoFilesFolder+"\\test_draft.txt","Telegram",example) &&
         ReadSignalDraft(NeoFilesFolder+"\\test_draft.txt",draft_source)==example && draft_source=="Telegram","draft round trip");
   FileDelete(NeoFilesFolder+"\\test_draft.txt");
   // A repeating Telegram error is reported once, and recovery once.
   string last_error="";
   Check(TelegramErrorIsNew("allow WebRequest",last_error) && last_error=="allow WebRequest","first error is reported");
   Check(!TelegramErrorIsNew("allow WebRequest",last_error),"the same error is not reported again");
   Check(TelegramErrorIsNew("token rejected",last_error),"a different error is reported");
   Check(TelegramConnectionRestored(last_error) && last_error=="","recovery is reported once and clears the error");
   Check(!TelegramConnectionRestored(last_error),"no recovery message without an earlier error");
   // A pending entry very close to the price is warned about and a market order is suggested instead.
   string near_stops=PendingEntryCloseWarning(true,159.157,159.150,159.152,0.001,10);
   Check(StringFind(near_stops,"5 points")>=0 && StringFind(near_stops,"at least 10 points")>=0 &&
         StringFind(near_stops,"rejected")>=0,"pending entry inside the broker's stops level is flagged as rejected");
   Check(StringFind(near_stops,"market order (Instant) is suggested instead")>=0,"close entry suggests a market order");
   Check(PendingEntryCloseWarning(true,159.202,159.150,159.152,0.001,10)=="","pending entry beyond the stops level has no warning");
   string near_spread=PendingEntryCloseWarning(false,159.147,159.150,159.152,0.001,0);
   Check(StringFind(near_spread,"3 points")>=0 && StringFind(near_spread,"almost immediately")>=0 &&
         StringFind(near_spread,"market order (Instant) is suggested instead")>=0,"pending entry within two spreads may trigger at once");
   Check(PendingEntryCloseWarning(false,159.100,159.150,159.152,0.001,0)=="","far pending entry has no warning");
   MqlTick close_tick; ZeroMemory(close_tick); close_tick.bid=159.150; close_tick.ask=159.152;
   PositionSizerSignal close_signal; ZeroMemory(close_signal); close_signal.buy=true; close_signal.entry=159.157;
   string close_reason="";
   Check(SuggestOrderWithCloseCheck(close_signal,close_tick,0.001,0.001,10,close_reason)==SIGNAL_ORDER_INSTANT &&
         StringFind(close_reason,"suggested instead")>=0,"close BUY Stop entry becomes a market order with the reason");
   close_signal.entry=159.202;
   Check(SuggestOrderWithCloseCheck(close_signal,close_tick,0.001,0.001,10,close_reason)==SIGNAL_ORDER_STOP &&
         StringFind(close_reason,"Buy Stop")>=0,"far BUY Stop entry stays a Buy Stop");
   // "hello", "hi" or "ping" asks Neo whether it is on and where it is attached.
   double hv=0;
   Check(ParseTelegramCommand("hello",hv)==TG_CMD_HELLO && ParseTelegramCommand("Hi",hv)==TG_CMD_HELLO &&
         ParseTelegramCommand("PING",hv)==TG_CMD_HELLO && ParseTelegramCommand("hello!",hv)==TG_CMD_HELLO,"hello, hi and ping are commands");
   Check(ParseTelegramCommand("hello there",hv)==TG_CMD_NONE,"longer greetings are not commands");
   string hello=BuildNeoHelloText("1.0","OANDA TMS","OANDATMS-MT5",true,"USDJPY.pro","H4",3,159.150,159.152,0.001,
                                  "2026.12.07 07:10",false,true);
   Check(StringFind(hello,"Neo Position Sizer 1.0 is on.")==0,"hello reply says Neo is on");
   Check(StringFind(hello,"Broker: OANDA TMS (OANDATMS-MT5), demo account")>0,"hello reply names broker, server and account type");
   Check(StringFind(hello,"Chart: USDJPY.pro H4")>0,"hello reply names the chart");
   Check(StringFind(hello,"Price: Bid 159.150 / Ask 159.152 (spread 2 points), last quote 2026.12.07 07:10")>0,"hello reply gives the live price");
   Check(StringFind(hello,"Telegram trading: off")>0 && StringFind(hello,"Algo Trading in MT5: on")>0,"hello reply gives trading switches");
   Check(StringFind(BuildNeoHelloText("1.0","X","Y",false,"EURUSD","M15",5,1.1,1.1001,0.00001,"t",true,false),"real account")>0,
         "hello reply marks a real account");
   // Neo's own files live in MQL5\Files\NeoPositionSizer.
   Check(NeoFilesFolder=="NeoPositionSizer","Neo files folder name");
   Check(TelegramTokenPath=="NeoPositionSizer\\telegram_token.txt" && TelegramOffsetPath=="NeoPositionSizer\\telegram_offset.txt",
         "token and offset files are in the Neo folder");
   string move=TelegramTokenMoveText("C:\\Data\\MQL5\\Files\\PositionSizer\\telegram_token.txt","C:\\Data\\MQL5\\Files\\NeoPositionSizer");
   Check(StringFind(move,"Move telegram_token.txt")==0 && StringFind(move,"\\PositionSizer\\telegram_token.txt")>0 &&
         StringFind(move,"\\NeoPositionSizer")>0,"token in the old folder gets a move message naming both folders");
   // The user manual's "Signal format" examples.
   Check(ParsePositionSizerSignal("sell EURUSD@1.0850 | sl: 1.0900 | tp: 1.0800",signal,error) && !signal.buy && signal.target_count==1,
         "manual: lowercase sell without spaces around @");
   Check(ParsePositionSizerSignal("LONG XAUUSD @ 2350.50 | SL: 2340.00 | TP: 2360.00,2370.00",signal,error) && signal.buy && signal.target_count==2,
         "manual: LONG with TPs separated by a bare comma");
   Check(!ParsePositionSizerSignal("BUY USDJPY 159.153 | SL: 157.916 | TP: 159.330",signal,error),"manual: missing @ rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | TP: 159.330 | SL: 157.916",signal,error),"manual: TP before SL rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.330 159.506",signal,error),"manual: space-separated TPs rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 160.000 | TP: 159.330",signal,error),"manual: BUY with SL above entry rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159,153 | SL: 157,916 | TP: 159,330",signal,error),"manual: comma decimals rejected");
   Check(!ParsePositionSizerSignal("BUY USDJPY @ 159.153 | SL: 157.916 | TP: 159.2, 159.3, 159.4, 159.5, 159.6, 159.7",signal,error),
         "manual: six TPs rejected");
   // Safeguard: messages older than the age limit are ignored.
   string dated="{\"ok\":true,\"result\":[{\"update_id\":40,\"message\":{\"message_id\":50,\"from\":{\"id\":77},\"chat\":{\"id\":77,\"type\":\"private\"},"
                "\"reply_to_message\":{\"message_id\":49,\"date\":500,\"text\":\"old\"},\"date\":1000,\"text\":\"status\"}}]}";
   Check(ParseTelegramUpdate(dated,77,u,next) && u.date==1000,"message date read from the message itself, not the quoted one");
   Check(!TelegramMessageIsStale(1000,1100,120),"100 s old message is fresh");
   Check(TelegramMessageIsStale(1000,1121,120),"121 s old message is stale");
   Check(!TelegramMessageIsStale(1000,999999,0),"age limit 0 turns the check off");
   Check(!TelegramMessageIsStale(0,1121,120),"a message without a date is not treated as stale");
   string ignored=TelegramIgnoredMessagesText(3,"08:12");
   Check(StringFind(ignored,"Ignored 3")==0 && StringFind(ignored,"08:12")>0,"ignored summary names count and oldest time");
   // Safeguard: only one chart reads the bot.
   string lock="NeoTest.TelegramLock"; GlobalVariableDel(lock);
   double mine=TelegramChartToken(ChartID()), other_chart=12345;
   Check(ClaimTelegramLock(lock,mine),"first chart claims Telegram");
   Check(ClaimTelegramLock(lock,mine),"the owner can claim again after a reload");
   Check(!ClaimTelegramLock(lock,other_chart),"second chart is refused while the first chart is open");
   ReleaseTelegramLock(lock,other_chart); Check(GlobalVariableCheck(lock),"another chart cannot release the lock");
   ReleaseTelegramLock(lock,mine); Check(!GlobalVariableCheck(lock),"the owner releases the lock");
   GlobalVariableSet(lock,777); Check(ClaimTelegramLock(lock,mine),"a lock left by a closed chart is taken over");
   GlobalVariableDel(lock);
   // Safeguard: chat text that is not a signal gets a short reply.
   Check(!LooksLikeSignalAttempt("hi") && !LooksLikeSignalAttempt("thanks, talk later"),"chat text is not a signal attempt");
   Check(LooksLikeSignalAttempt("BUY USDJPY 159.153 | SL: 157.916 | TP: 159.330") && LooksLikeSignalAttempt("sell eurusd @ 1.08"),
         "malformed signals still count as signal attempts");
   Check(StringFind(TelegramNotUnderstoodText(),"Not a signal or command")==0,"short reply for non-signal text");
   // Summary buttons: Trade + Reset with Telegram trading on, Reset alone with it off.
   string l1="",a1="",l2="",a2="";
   TelegramSummaryButtons(true,l1,a1,l2,a2);
   Check(l1=="Trade" && a1=="trade" && l2=="Reset" && a2=="reset","trading on offers Trade and Reset");
   TelegramSummaryButtons(false,l1,a1,l2,a2);
   Check(l1=="Reset" && a1=="reset" && l2=="" && a2=="","trading off offers Reset only");
   Check(TelegramKeyboard("Reset","reset:7","","")=="[[{\"text\":\"Reset\",\"callback_data\":\"reset:7\"}]]",
         "one-button keyboard json");
   Check(TelegramResetDoneText()=="Panel reset to start-up values. Orders and positions were not touched.","reset reply text");
   // Root-cause probe: a chart edit box cannot hold the full sample signal.
   string probe="PS_SignalLengthProbe";
   ObjectCreate(ChartID(),probe,OBJ_EDIT,0,0,0);
   ObjectSetString(ChartID(),probe,OBJPROP_TEXT,example);
   int kept=StringLen(ObjectGetString(ChartID(),probe,OBJPROP_TEXT));
   ObjectDelete(ChartID(),probe);
   PrintFormat("PROBE OBJ_EDIT kept %d of %d signal characters",kept,StringLen(example));
   PrintFormat("POSITION_SIZER_SIGNAL_TESTS passed=%d failed=%d",passed,failed);
  }
