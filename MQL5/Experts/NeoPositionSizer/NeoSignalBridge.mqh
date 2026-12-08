#ifndef CORETRADER_NEO_SIGNAL_BRIDGE_MQH
#define CORETRADER_NEO_SIGNAL_BRIDGE_MQH

#ifdef NEO_SELF_TEST
void NeoRunSelfTest(); // NeoSelfTest.mqh, included at the end of this file.
#endif

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.
// Connects the signal and Telegram features to the Position Sizer panel. The main .mq5 file
// only includes this file and calls NeoTelegramInit(), NeoReapplyChartSwitchSignal(),
// NeoTelegramDeinit() and PollPositionSizerTelegramIfDue(), so upstream updates stay easy to merge.
// It relies on the main file's inputs (EnableTelegramSignals, TelegramAllowedChatId,
// TelegramPollSeconds, AllowTelegramTrading, TelegramMaxMessageAgeSeconds) and globals (ExtDialog, SymbolForTrading).

string TelegramLockName="NeoPositionSizer.TelegramChart"; // Terminal global variable: the chart reading the bot.
int TelegramIgnoredCount=0;      // Stale messages skipped since the last report.
long TelegramIgnoredOldest=0;    // Send time (UTC) of the oldest one.
string TelegramLastError="";     // Last poll error reported, so a lasting one is reported once.
bool PositionSizerTelegramActive=false;
long PositionSizerTelegramOffset=0;
ulong NextPositionSizerTelegramPoll=0; // GetTickCount64() milliseconds: keeps running when the market is closed, unlike TimeCurrent().
string PositionSizerTelegramToken="";
// Telegram trade control: only the latest message's buttons work.
long TelegramActiveMessageId=0;       // Telegram message carrying the live buttons.
long TelegramActiveKey=0;             // Key embedded in that message's callback data.
long TelegramNextKey=(long)GetTickCount64(); // Fresh keys after a restart, so old buttons are stale.
bool TelegramAwaitingConfirm=false;
string TelegramPendingSwitchText="", TelegramPendingSwitchSymbol="";
TelegramOfferSnapshot TelegramShownSnapshot; // What the live Trade/Confirm buttons were offered for.
bool TelegramShownHasSnapshot=false;

// The panel values a Trade tap would use. An instant order follows the live price, as the panel's
// own Trade button does, so its entry and price-derived size are not compared.
void TelegramCurrentSnapshot(TelegramOfferSnapshot &snapshot)
{
    bool instant=(sets.EntryType==Instant);
    snapshot.symbol=SymbolForTrading;
    snapshot.buy=(sets.TradeDirection==Long);
    snapshot.entry_type=(int)sets.EntryType;
    snapshot.entry=(instant ? 0 : sets.EntryLevel);
    snapshot.stop_loss=(sets.SLDistanceInPoints ? (double)sets.StopLoss : sets.StopLossLevel);
    snapshot.tp_count=(sets.TakeProfitLevel>0 ? MathMax(1,sets.TakeProfitsNumber) : 0);
    snapshot.lots=(instant ? 0 : OutputPositionSize);
}

// Forgets the live buttons without a web call (used when the EA unloads or reloads).
void TelegramForgetActiveButtons()
{
    TelegramActiveMessageId=0; TelegramActiveKey=0; TelegramAwaitingConfirm=false; TelegramShownHasSnapshot=false;
    TelegramPendingSwitchText=""; TelegramPendingSwitchSymbol="";
}

bool TelegramTradingOn()
{
    return PositionSizerTelegramActive && AllowTelegramTrading;
}

long TelegramReply(const string text,const string keyboard_json="")
{
    if(!PositionSizerTelegramActive) return 0;
    string error="";
    long message_id=SendTelegramMessage(PositionSizerTelegramToken,TelegramAllowedChatId,text,keyboard_json,error);
    if(message_id==0) Print("Telegram reply failed: ",error);
    return message_id;
}

void TelegramClearActiveButtons()
{
    if(TelegramActiveMessageId>0) ClearTelegramButtons(PositionSizerTelegramToken,TelegramAllowedChatId,TelegramActiveMessageId);
    TelegramActiveMessageId=0; TelegramActiveKey=0; TelegramAwaitingConfirm=false; TelegramShownHasSnapshot=false;
}

// Sends text with one or two buttons (label2 "" = one) and makes it the only message whose buttons work. A trade offer
// remembers the panel values it showed, so a later tap cannot trade different ones.
void TelegramOffer(const string text,const string label1,const string action1,const string label2,const string action2,
                   const bool trade_offer=false)
{
    TelegramClearActiveButtons();
    long key=++TelegramNextKey;
    long message_id=TelegramReply(text,TelegramKeyboard(label1,BuildTelegramCallbackData(action1,key),label2,
                                                         (label2=="" ? "" : BuildTelegramCallbackData(action2,key))));
    if(message_id<=0) return;
    TelegramActiveMessageId=message_id; TelegramActiveKey=key;
    TelegramShownHasSnapshot=trade_offer;
    if(trade_offer) TelegramCurrentSnapshot(TelegramShownSnapshot);
}

// A rejected signal reports to the status line and, for Telegram signals, back to the chat.
void SignalRejected(const string message,const string source)
{
    SetPositionSizerSignalStatus(message,true);
    if(source=="Telegram") TelegramReply(message);
}

void SetPositionSizerSignalStatus(const string message,const bool error=false)
{
    if(CheckPointer(ExtDialog)==POINTER_INVALID) { Print(message); return; }
    ExtDialog.SetSignalStatus(message,error);
    ChartRedraw();
}

// The draft keeps the source on line 1 and the signal on line 2, so a Telegram signal is re-applied as Telegram.
void SaveChartSwitchSignal(const string text,const string source)
{
    if(!WriteSignalDraft(NeoFilesFolder+"\\signal_switch_draft.txt",source,text))
        SetPositionSizerSignalStatus("Could not save signal for chart switch.",true);
}

string LoadChartSwitchSignal(string &source)
{
    string text=ReadSignalDraft(NeoFilesFolder+"\\signal_switch_draft.txt",source);
    FileDelete(NeoFilesFolder+"\\signal_switch_draft.txt");
    return text;
}

bool SwitchChartForSignal(const string text,const string source,const string resolved)
{
    SaveChartSwitchSignal(text,source);
    if(!ChartSetSymbolPeriod(ChartID(),resolved,PERIOD_CURRENT))
      { FileDelete(NeoFilesFolder+"\\signal_switch_draft.txt"); SignalRejected("MT5 could not switch the chart symbol.",source); return false; }
    SetPositionSizerSignalStatus("Chart changing to "+resolved+". The signal will be reviewed again after the chart loads.");
    if(source=="Telegram") TelegramReply("Switching the chart to "+resolved+"...");
    return true;
}

// Order type the panel will use, as named in reviews: Instant, or the Limit/Stop the entry implies.
string TelegramOrderName(const bool buy)
{
    if(sets.EntryType==Instant) return SuggestedOrderName(SIGNAL_ORDER_INSTANT,buy);
    if(sets.EntryType==StopLimit) return (buy ? "Buy Stop Limit" : "Sell Stop Limit");
    PositionSizerSignal signal; ZeroMemory(signal); signal.buy=buy; signal.entry=sets.EntryLevel;
    MqlTick tick; string reason="";
    if(!SymbolInfoTick(SymbolForTrading,tick)) return (buy ? "Buy Pending" : "Sell Pending");
    return SuggestedOrderName(RecommendPositionSizerEntryType(signal,tick,SymbolInfoDouble(SymbolForTrading,SYMBOL_TRADE_TICK_SIZE),reason),buy);
}

string TelegramPanelSummary(const string note="")
{
    bool buy=(sets.TradeDirection==Long);
    int count=(sets.TakeProfitLevel>0 ? MathMax(1,sets.TakeProfitsNumber) : 0);
    double targets[]; ArrayResize(targets,MathMax(count,1));
    for(int i=0;i<count;i++) targets[i]=(i==0 ? sets.TakeProfitLevel : (i<ArraySize(sets.TP) ? sets.TP[i] : 0));
    // ArrayPositionSize holds the per-TP split the panel's Trade code will use.
    string warning=(count>1 ? TelegramDroppedTPWarning(CountPlaceableTPs(ArrayPositionSize,sets.TakeProfitsNumber,MinLot),
                                                       sets.TakeProfitsNumber) : "");
    // A pending entry set on the panel that is very close to the live price.
    MqlTick tick;
    if(sets.EntryType==Pending && SymbolInfoTick(SymbolForTrading,tick))
    {
        string close=PendingEntryCloseWarning(buy,sets.EntryLevel,tick.bid,tick.ask,SymbolInfoDouble(SymbolForTrading,SYMBOL_POINT),
                                              SymbolInfoInteger(SymbolForTrading,SYMBOL_TRADE_STOPS_LEVEL));
        if(close!="") warning+=(warning=="" ? "" : "\n")+close;
    }
    if(note!="") warning+=(warning=="" ? "" : "\n")+note;
    return BuildTelegramTradeSummary(SymbolForTrading,buy,TelegramOrderName(buy),_Digits,sets.EntryLevel,sets.StopLossLevel,
                                     targets,count,sets.Risk,OutputRiskMoney,AccountCurrency,OutputPositionSize,LotStep_digits,
                                     TelegramTradingOn(),warning);
}

// Replies with the panel's current sizing, with Trade + Reset buttons (Telegram trading on) or Reset alone.
// note: an extra line, such as why a signal's pending entry was loaded as a market order.
void SendTelegramSummary(const string note="")
{
    if(!PositionSizerTelegramActive) return;
    string label1="",action1="",label2="",action2="";
    TelegramSummaryButtons(TelegramTradingOn(),label1,action1,label2,action2);
    TelegramOffer(TelegramPanelSummary(note),label1,action1,label2,action2,TelegramTradingOn());
}

// The order suggestion for a signal, from the live quote, the broker's stops level and the spread.
// close_note is set when a very close pending entry was turned into a market order.
PositionSizerSuggestedOrder NeoSuggestOrder(const PositionSizerSignal &signal,const MqlTick &tick,const double tick_size,
                                            string &reason,string &close_note)
{
    string plain_reason="";
    PositionSizerSuggestedOrder plain=RecommendPositionSizerEntryType(signal,tick,tick_size,plain_reason);
    PositionSizerSuggestedOrder order=SuggestOrderWithCloseCheck(signal,tick,tick_size,SymbolInfoDouble(SymbolForTrading,SYMBOL_POINT),
                                                                 SymbolInfoInteger(SymbolForTrading,SYMBOL_TRADE_STOPS_LEVEL),reason);
    close_note=(order!=plain ? reason : "");
    return order;
}

// Puts Entry, SL, TPs and the stop-limit price back to start-up values, as upstream's hard reset on a
// symbol change does. Inputs, risk, the token file and other panel settings are not touched.
void NeoResetPanelLevels()
{
    sets.EntryLevel=0; sets.StopLossLevel=0; sets.StopLoss=0;
    sets.TakeProfitLevel=0; sets.TakeProfit=0;
    for(int i=0;i<ArraySize(sets.TP);i++) sets.TP[i]=0;
    sets.StopPriceLevel=0; sets.StopLimit=0;
    sets.ATRMultiplierSL=0; sets.ATRMultiplierTP=0; // As for a loaded signal: recomputed from the new lines.
    Initialization(); // Fills the defaults and moves (or removes) the chart lines, which the panel re-reads.
    ExtDialog.RefreshValues(); ExtDialog.MoveAndResize(); ChartRedraw();
}

// The panel re-reads Entry, SL and TP from the chart lines on every recalculation
// (CalculateSettingsBasedOnLines), so a signal is loaded by moving those lines,
// exactly as a manual edit of the fields does.
void LoadPositionSizerSignalLevels(const PositionSizerSignal &signal,const PositionSizerSuggestedOrder order)
{
    for(int i=0;i<10 && sets.TakeProfitsNumber<signal.target_count;i++) ExtDialog.OnClickBtnTakeProfitsNumberAdd();
    for(int i=0;i<10 && sets.TakeProfitsNumber>signal.target_count;i++) ExtDialog.OnClickBtnTakeProfitsNumberRemove();
    ENTRY_TYPE wanted=(order==SIGNAL_ORDER_INSTANT ? Instant:Pending);
    for(int i=0;i<3 && sets.EntryType!=wanted;i++) ExtDialog.OnClickBtnOrderType(); // Same path as the Order type button.

    sets.TradeDirection=(signal.buy ? Long:Short);
    sets.ATRMultiplierSL=0; sets.ATRMultiplierTP=0; // Recomputed from the new lines when ATR options are shown.
    sets.EntryLevel=signal.entry; sets.StopLossLevel=signal.stop_loss; sets.TakeProfitLevel=signal.targets[0];
    sets.StopLoss=(int)MathRound(MathAbs(signal.entry-signal.stop_loss)/_Point);
    sets.TakeProfit=(int)MathRound(MathAbs(signal.targets[0]-signal.entry)/_Point);
    if(ArraySize(sets.TP)<signal.target_count) ArrayResize(sets.TP,signal.target_count);
    for(int i=0;i<signal.target_count;i++) sets.TP[i]=signal.targets[i];

    ObjectSetDouble(ChartID(),ObjectPrefix+"EntryLine",OBJPROP_PRICE,signal.entry);
    ObjectSetDouble(ChartID(),ObjectPrefix+"StopLossLine",OBJPROP_PRICE,signal.stop_loss);
    ObjectSetDouble(ChartID(),ObjectPrefix+"TakeProfitLine",OBJPROP_PRICE,signal.targets[0]);
    for(int i=1;i<signal.target_count;i++)
    {
        ObjectSetDouble(ChartID(),ObjectPrefix+"TakeProfitLine"+IntegerToString(i),OBJPROP_PRICE,signal.targets[i]);
        // In points mode the additional TPs are read back from their edit boxes.
        if(sets.TPDistanceInPoints && i-1<ArraySize(ExtDialog.AdditionalTPEdits))
            ExtDialog.AdditionalTPEdits[i-1].Text(IntegerToString((int)MathRound(MathAbs(signal.targets[i]-signal.entry)/_Point)));
    }
    ExtDialog.RefreshValues(); ExtDialog.MoveAndResize(); ChartRedraw();
}

bool ApplyPositionSizerSignalText(const string text,const string source)
{
    // With Telegram trading on, a Telegram signal is reviewed in the chat: no MT5 popup may freeze the EA.
    bool chat_review=(source=="Telegram" && TelegramTradingOn());
    PositionSizerSignal signal; string error="";
    if(!ParsePositionSizerSignal(text,signal,error))
      {
        // The panel shows only the reason (red); a Telegram reply also says the signal was rejected.
        SetPositionSizerSignalStatus(error,true);
        if(source=="Telegram") TelegramReply("Signal rejected: "+error);
        return false;
      }
    string resolved=""; bool ambiguous=false;
    if(!ResolvePositionSizerSignalSymbol(signal.symbol,resolved,ambiguous))
      { SignalRejected((ambiguous ? "Signal symbol is ambiguous at this broker.":"Signal symbol was not found in Market Watch."),source); return false; }
    if(TradeSymbol!="" && resolved!=TradeSymbol)
      { SignalRejected("TradeSymbol is set to "+TradeSymbol+"; this signal resolves to "+resolved+". No values were changed.",source); return false; }
    if(resolved!=_Symbol)
      {
       string prompt=BuildPositionSizerChartMismatchPrompt(resolved,_Symbol);
       if(chat_review)
         {
          TelegramPendingSwitchText=text; TelegramPendingSwitchSymbol=resolved;
          TelegramOffer(prompt,"Switch chart","switch","Cancel","cancel");
          SetPositionSizerSignalStatus("Telegram signal is for "+resolved+"; waiting for Switch chart in Telegram.");
          return false;
         }
       if(MessageBox(prompt,"Neo Position Sizer",MB_YESNO|MB_ICONQUESTION)!=IDYES)
         { SetPositionSizerSignalStatus("Chart switch cancelled. No values were changed."); return false; }
       SwitchChartForSignal(text,source,resolved);
       return false;
      }
    MqlTick tick; if(!SymbolInfoTick(SymbolForTrading,tick)) { SignalRejected("Could not read the live quote; no values were changed.",source); return false; }
    double tick_size=SymbolInfoDouble(SymbolForTrading,SYMBOL_TRADE_TICK_SIZE); string reason="", close_note="";
    PositionSizerSuggestedOrder order=NeoSuggestOrder(signal,tick,tick_size,reason,close_note);
    if(chat_review)
      {
       LoadPositionSizerSignalLevels(signal,order);
       SetPositionSizerSignalStatus("Signal values loaded from Telegram. Trade from Telegram or with the panel's Trade button.");
       SendTelegramSummary(close_note);
       return true;
      }
    string review=BuildPositionSizerReview(signal,source,resolved,order,reason);
    if(MessageBox(review,"Neo Position Sizer — review",MB_YESNO|MB_ICONQUESTION)!=IDYES)
      { SetPositionSizerSignalStatus("Signal review cancelled. Existing settings were kept."); return false; }
    MqlTick latest; string latest_reason="", latest_note="";
    if(!SymbolInfoTick(SymbolForTrading,latest)) { SetPositionSizerSignalStatus("Live quote is no longer available. Review the signal again.",true); return false; }
    PositionSizerSuggestedOrder latest_order=NeoSuggestOrder(signal,latest,tick_size,latest_reason,latest_note);
    if(latest_order!=order)
      { SetPositionSizerSignalStatus("The quote changed the suggested order type. Submit the signal again for a fresh review.",true); return false; }
    LoadPositionSizerSignalLevels(signal,order);
    SetPositionSizerSignalStatus("Signal values loaded from "+source+". Review the sizing results, then use the existing Trade button only when ready.");
    if(source=="Telegram") SendTelegramSummary(close_note);
    return true;
}

// Called from OnInit(). A Telegram setup problem only switches Telegram off; the position sizer keeps running.
void NeoTelegramInit()
{
    PositionSizerTelegramActive=false;
    PositionSizerTelegramToken="";
    PositionSizerTelegramOffset=0;
#ifdef NEO_SELF_TEST
    return; // The self-test never reads or writes Telegram.
#endif
    if (EnableTelegramSignals)
    {
        string telegram_error="";
        if (TelegramAllowedChatId == 0)
            telegram_error="Set TelegramAllowedChatId to your private chat ID (a number).";
        else if (TelegramPollSeconds < 2 || TelegramPollSeconds > 10)
            telegram_error="Set TelegramPollSeconds to a value from 2 to 10.";
        else if (TelegramMaxMessageAgeSeconds < 0)
            telegram_error="Set TelegramMaxMessageAgeSeconds to 0 (off) or more.";
        else if (!ClaimTelegramLock(TelegramLockName,TelegramChartToken(ChartID())))
            telegram_error="Telegram is already active on another chart; this chart works as a normal position sizer.";
        else if (ReadPositionSizerTelegramToken(PositionSizerTelegramToken,telegram_error))
        {
            PositionSizerTelegramActive=true;
            PositionSizerTelegramOffset=LoadPositionSizerTelegramOffset();
            NextPositionSizerTelegramPoll=GetTickCount64()+2000;
            TelegramIgnoredCount=0; TelegramIgnoredOldest=0; TelegramLastError="";
            SetPositionSizerSignalStatus("Telegram signals are on. Send a signal to your bot.");
        }
        if (!PositionSizerTelegramActive)
        {
            ReleaseTelegramLock(TelegramLockName,TelegramChartToken(ChartID())); // Only if this chart claimed it.
            PositionSizerTelegramToken="";
            SetPositionSizerSignalStatus("Telegram is off: "+telegram_error,true);
            Alert("Neo Position Sizer: Telegram signals are off. "+telegram_error);
        }
    }
}

// Called at the end of OnInit(): re-applies a signal saved before a chart switch.
void NeoReapplyChartSwitchSignal()
{
#ifdef NEO_SELF_TEST
    NeoRunSelfTest(); // NeoSelfTest.mq5 only: the panel self-test runs here, once the panel is ready.
    return;
#endif
    string switched_source="";
    string switched_signal=LoadChartSwitchSignal(switched_source);
    if (switched_signal!="") ApplyPositionSizerSignalText(switched_signal,(switched_source=="" ? "clipboard" : switched_source));
}

// Called from OnDeinit().
void NeoTelegramDeinit()
{
    PositionSizerTelegramToken="";
    TelegramForgetActiveButtons(); // Globals survive a chart or input change; old buttons must not act on the new chart.
    ReleaseTelegramLock(TelegramLockName,TelegramChartToken(ChartID())); // Lets another chart take over Telegram.
}

void AddTicketVolume(ulong &tickets[],double &volumes[],const ulong ticket,const double volume)
{
    int n=ArraySize(tickets); ArrayResize(tickets,n+1); ArrayResize(volumes,n+1);
    tickets[n]=ticket; volumes[n]=volume;
}

// This symbol's orders and positions with their volumes. Not filtered by magic number: a netting
// position keeps the magic number of the deal that opened it.
void CollectSymbolTickets(ulong &tickets[],double &volumes[])
{
    ArrayResize(tickets,0); ArrayResize(volumes,0);
    for(int i=OrdersTotal()-1;i>=0;i--)
    {
        ulong ticket=OrderGetTicket(i);
        if(ticket>0 && OrderGetString(ORDER_SYMBOL)==SymbolForTrading) AddTicketVolume(tickets,volumes,ticket,OrderGetDouble(ORDER_VOLUME_CURRENT));
    }
    for(int i=PositionsTotal()-1;i>=0;i--)
    {
        ulong ticket=PositionGetTicket(i);
        if(ticket>0 && PositionGetString(POSITION_SYMBOL)==SymbolForTrading) AddTicketVolume(tickets,volumes,ticket,PositionGetDouble(POSITION_VOLUME));
    }
}

// Trades with the panel's current values through the panel's own DoTrade() and limits, then reports the result.
void TelegramPlaceTrade()
{
    TelegramClearActiveButtons();
    ulong before_t[]; double before_v[]; CollectSymbolTickets(before_t,before_v);
    bool ask=sets.AskForConfirmation;
    sets.AskForConfirmation=false; // Already confirmed in Telegram; the MT5 box would freeze the EA.
    DoTrade();
    sets.AskForConfirmation=ask;
    ulong after_t[]; double after_v[]; CollectSymbolTickets(after_t,after_v);
    TelegramReply(TelegramTradeResultText(before_t,before_v,after_t,after_v,SymbolForTrading,LotStep_digits));
    ChartRedraw();
}

void TelegramHandleCallback(const TelegramUpdate &update)
{
    string action=""; long key=0;
    if(!ParseTelegramCallbackData(update.callback_data,action,key) || key!=TelegramActiveKey ||
       update.message_id!=TelegramActiveMessageId || TelegramActiveMessageId==0)
    {
        AnswerTelegramCallback(PositionSizerTelegramToken,update.callback_id,"This signal is no longer active.");
        ClearTelegramButtons(PositionSizerTelegramToken,TelegramAllowedChatId,update.message_id);
        return;
    }
    AnswerTelegramCallback(PositionSizerTelegramToken,update.callback_id,"");
    if(action=="trade" || action=="confirm")
    {
        if(!TelegramTradingOn())
        {
            TelegramClearActiveButtons();
            TelegramReply("Telegram trading is off. Place the trade from the panel.");
            return;
        }
        if(action=="confirm" && !TelegramAwaitingConfirm) return;
        ExtDialog.RefreshValues();
        TelegramOfferSnapshot now; TelegramCurrentSnapshot(now);
        if(!TelegramShownHasSnapshot || !TelegramSnapshotsMatch(TelegramShownSnapshot,now))
        {
            TelegramReply("The panel changed since that message, so nothing was traded. Check the new summary below.");
            SendTelegramSummary();
            return;
        }
        if(action=="trade" && sets.AskForConfirmation)
        {
            TelegramOffer("Confirm this trade?\n"+TelegramPanelSummary(),"Confirm","confirm","Back","back",true);
            TelegramAwaitingConfirm=true;
        }
        else TelegramPlaceTrade();
    }
    else if(action=="switch")
    {
        string text=TelegramPendingSwitchText, symbol=TelegramPendingSwitchSymbol;
        TelegramClearActiveButtons(); TelegramPendingSwitchText=""; TelegramPendingSwitchSymbol="";
        if(text!="" && symbol!="") SwitchChartForSignal(text,"Telegram",symbol);
    }
    else if(action=="reset")
    {
        TelegramClearActiveButtons(); TelegramPendingSwitchText=""; TelegramPendingSwitchSymbol="";
        NeoResetPanelLevels();
        SetPositionSizerSignalStatus("Panel reset from Telegram.");
        TelegramReply(TelegramResetDoneText());
    }
    else // back, cancel
    {
        bool was_switch=(TelegramPendingSwitchText!="");
        TelegramClearActiveButtons(); TelegramPendingSwitchText=""; TelegramPendingSwitchSymbol="";
        // A trade offer's signal is already on the panel; only a declined chart switch left it untouched.
        TelegramReply(was_switch ? "Cancelled. The chart and panel were not changed."
                                 : "Cancelled. Nothing was traded; the signal's values stay on the panel.");
    }
}

// The "hello" reply, from this chart and terminal. The account number is left out on purpose.
string NeoHelloText()
{
    MqlTick tick; ZeroMemory(tick); SymbolInfoTick(SymbolForTrading,tick);
    string timeframe=EnumToString((ENUM_TIMEFRAMES)Period()); StringReplace(timeframe,"PERIOD_","");
    bool demo=(AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_REAL);
    bool algo=(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)!=0 && MQLInfoInteger(MQL_TRADE_ALLOWED)!=0);
    string quote_time=(tick.time>0 ? TimeToString(tick.time,TIME_DATE|TIME_MINUTES)+" server time" : "none");
    return BuildNeoHelloText(NEO_VERSION_NAME,AccountInfoString(ACCOUNT_COMPANY),AccountInfoString(ACCOUNT_SERVER),demo,
                             SymbolForTrading,timeframe,(int)SymbolInfoInteger(SymbolForTrading,SYMBOL_DIGITS),tick.bid,tick.ask,
                             SymbolInfoDouble(SymbolForTrading,SYMBOL_POINT),quote_time,TelegramTradingOn(),algo);
}

void TelegramHandleUpdate(const TelegramUpdate &update)
{
    if(update.kind==TG_UPDATE_CALLBACK) { TelegramHandleCallback(update); return; }
    if(update.kind!=TG_UPDATE_TEXT) return;
    double value=0;
    TelegramCommand command=ParseTelegramCommand(update.text,value);
    if(command==TG_CMD_RISK) { ExtDialog.SetRiskPercentFromTelegram(value); ExtDialog.RefreshValues(); SendTelegramSummary(); }
    else if(command==TG_CMD_LOTS) { ExtDialog.SetPositionSizeFromTelegram(value); ExtDialog.RefreshValues(); SendTelegramSummary(); }
    else if(command==TG_CMD_STATUS) { ExtDialog.RefreshValues(); SendTelegramSummary(); }
    else if(command==TG_CMD_HELLO) TelegramReply(NeoHelloText());
    else if(!LooksLikeSignalAttempt(update.text)) TelegramReply(TelegramNotUnderstoodText()); // Chat sent by mistake.
    else ApplyPositionSizerSignalText(update.text,"Telegram");
}

// Reports, once, the stale messages skipped since the last report.
void TelegramReportIgnoredMessages()
{
    if(TelegramIgnoredCount==0) return;
    datetime oldest_local=(datetime)(TelegramIgnoredOldest+(long)(TimeLocal()-TimeGMT()));
    string text=TelegramIgnoredMessagesText(TelegramIgnoredCount,TimeToString(oldest_local,TIME_DATE|TIME_MINUTES));
    TelegramReply(text);
    SetPositionSizerSignalStatus(text);
    TelegramIgnoredCount=0; TelegramIgnoredOldest=0;
}

void PollPositionSizerTelegramIfDue()
{
    if (PositionSizerTelegramActive && GetTickCount64() >= NextPositionSizerTelegramPoll)
    {
        NextPositionSizerTelegramPoll=GetTickCount64()+(ulong)TelegramPollSeconds*1000;
        TelegramUpdate update; string telegram_error=""; long next_offset=PositionSizerTelegramOffset;
        if (PollPositionSizerTelegram(PositionSizerTelegramToken,TelegramAllowedChatId,PositionSizerTelegramOffset,
                                      update,next_offset,telegram_error))
        {
            if (TelegramConnectionRestored(TelegramLastError))
            {
                Print("Telegram connection restored.");
                SetPositionSizerSignalStatus("Telegram signals are on. Send a signal to your bot.");
            }
            if (update.kind==TG_UPDATE_TEXT && TelegramMessageIsStale(update.date,(long)TimeGMT(),TelegramMaxMessageAgeSeconds))
            {
                // Sent while Neo was not reading Telegram: never act on it. Poll again at the next
                // timer event so a backlog clears quickly, and report once it is done.
                TelegramIgnoredCount++;
                if (TelegramIgnoredOldest==0 || update.date<TelegramIgnoredOldest) TelegramIgnoredOldest=update.date;
                NextPositionSizerTelegramPoll=0;
            }
            else
            {
                TelegramReportIgnoredMessages();
                TelegramHandleUpdate(update);
            }
            if (next_offset>PositionSizerTelegramOffset)
            {
                PositionSizerTelegramOffset=next_offset;
                string save_error="";
                if (!SavePositionSizerTelegramOffset(next_offset,save_error)) Print("Could not persist Telegram position-sizer offset; restart may replay the last signal.");
            }
        }
        else if (TelegramErrorIsNew(telegram_error,TelegramLastError))
        {
            Print("Telegram intake error: ",telegram_error);
            SetPositionSizerSignalStatus("Telegram: "+telegram_error,true);
            Alert("Neo Position Sizer: Telegram cannot be read: "+telegram_error);
        }
    }
}


#ifdef NEO_SELF_TEST
#include "NeoSelfTest.mqh"
#endif

#endif
