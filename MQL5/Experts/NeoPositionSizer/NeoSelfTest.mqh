#ifndef CORETRADER_NEO_SELF_TEST_MQH
#define CORETRADER_NEO_SELF_TEST_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.
// Panel self-test: loads a signal into the real panel the way Neo does, and checks what the panel then
// holds (levels, chart lines, order type, position size and its split across TPs, the Telegram summary,
// the risk and lots commands, Reset and hello). It catches upstream changes that still compile but change
// how the panel behaves. Compiled only into NeoSelfTest.mq5; runs in the Strategy Tester; places no trades.

int NeoSelfTestPassed=0;
int NeoSelfTestFailed=0;

void NeoSelfCheck(const bool ok,const string name)
{
    if(ok) { NeoSelfTestPassed++; Print("PASS ",name); }
    else   { NeoSelfTestFailed++; Print("FAIL ",name); }
}

bool NeoSelfNear(const double a,const double b,const double tolerance)
{
    return MathAbs(a-b)<=tolerance;
}

double NeoSelfLinePrice(const string name)
{
    return ObjectGetDouble(ChartID(),ObjectPrefix+name,OBJPROP_PRICE);
}

void NeoRunSelfTest()
{
    if(!(bool)MQLInfoInteger(MQL_TESTER))
    {
        // On a live chart the test would replace the panel's levels, and removing the EA clears that chart's
        // saved panel settings. The Strategy Tester keeps its own files.
        Alert("NeoSelfTest runs only in the Strategy Tester. Nothing was tested; remove it from this chart.");
        return;
    }
    int orders_before=OrdersTotal(), positions_before=PositionsTotal();
    double half_point=_Point/2;
    MqlTick tick;
    NeoSelfCheck(SymbolInfoTick(_Symbol,tick) && tick.bid>0,"live quote available");

    // A sell stop below the price, its stop loss above, three take profits below. Distances are far
    // outside the stops level and the spread, so the order type does not depend on the quote moving.
    long stops_level=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL);
    long spread_points=(long)MathRound((tick.ask-tick.bid)/_Point);
    double step=(double)MathMax(100,MathMax(stops_level,3*spread_points)+10)*_Point;
    double entry=NormalizeDouble(tick.bid-5*step,_Digits);
    double sl=NormalizeDouble(entry+10*step,_Digits);
    double tp[3];
    for(int i=0;i<3;i++) tp[i]=NormalizeDouble(entry-5*(i+1)*step,_Digits);
    string text=StringFormat("SELL %s @ %s | SL: %s | TP: %s, %s, %s",_Symbol,DoubleToString(entry,_Digits),DoubleToString(sl,_Digits),
                             DoubleToString(tp[0],_Digits),DoubleToString(tp[1],_Digits),DoubleToString(tp[2],_Digits));

    // Signal intake, as for a pasted or Telegram signal.
    PositionSizerSignal signal; string error="";
    bool parsed=ParsePositionSizerSignal(text,signal,error);
    NeoSelfCheck(parsed && !signal.buy && signal.target_count==3,"test signal parses: "+text+(error=="" ? "" : " ("+error+")"));
    string resolved=""; bool ambiguous=false;
    NeoSelfCheck(ResolvePositionSizerSignalSymbol(signal.symbol,resolved,ambiguous) && resolved==_Symbol,"signal symbol resolves to the chart symbol");
    string reason="", close_note="";
    PositionSizerSuggestedOrder order=NeoSuggestOrder(signal,tick,SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE),reason,close_note);
    NeoSelfCheck(order==SIGNAL_ORDER_STOP && close_note=="","sell entry below the price is suggested as a Stop order");

    // Load it into the panel and let the panel recalculate from its lines.
    LoadPositionSizerSignalLevels(signal,order);
    ExtDialog.RefreshValues();
    NeoSelfCheck(sets.TradeDirection==Short,"panel direction is Short");
    NeoSelfCheck(sets.EntryType==Pending,"panel order type is Pending");
    NeoSelfCheck(sets.TakeProfitsNumber==3,"panel has 3 take profits");
    NeoSelfCheck(NeoSelfNear(sets.EntryLevel,entry,half_point),"panel entry equals the signal entry");
    NeoSelfCheck(NeoSelfNear(sets.StopLossLevel,sl,half_point),"panel stop loss equals the signal stop loss");
    NeoSelfCheck(NeoSelfNear(sets.TakeProfitLevel,tp[0],half_point),"panel first take profit equals the signal's");
    NeoSelfCheck(ArraySize(sets.TP)>=3 && NeoSelfNear(sets.TP[1],tp[1],half_point) && NeoSelfNear(sets.TP[2],tp[2],half_point),
                 "panel second and third take profits equal the signal's");
    NeoSelfCheck(NeoSelfNear(NeoSelfLinePrice("EntryLine"),entry,half_point) && NeoSelfNear(NeoSelfLinePrice("StopLossLine"),sl,half_point),
                 "entry and stop-loss lines are at the signal prices");
    NeoSelfCheck(NeoSelfNear(NeoSelfLinePrice("TakeProfitLine"),tp[0],half_point) && NeoSelfNear(NeoSelfLinePrice("TakeProfitLine2"),tp[2],half_point),
                 "take-profit lines are at the signal prices");

    // Position size and its split across the take profits, as the Trade button will place it.
    NeoSelfCheck(OutputPositionSize>0,StringFormat("position size is calculated (%s lots)",DoubleToString(OutputPositionSize,LotStep_digits)));
    double split=0;
    for(int i=0;i<sets.TakeProfitsNumber && i<ArraySize(ArrayPositionSize);i++) split+=ArrayPositionSize[i];
    NeoSelfCheck(NeoSelfNear(split,OutputPositionSize,LotStep/2),"split across the TPs adds up to the position size");
    double risk_base=AccountInfoDouble(ACCOUNT_BALANCE)*sets.Risk/100;
    NeoSelfCheck(OutputRiskMoney>0 && OutputRiskMoney<=risk_base*1.01,"risk in money is within the risk setting");

    // What a Telegram reply and a Trade tap would use.
    string summary=TelegramPanelSummary();
    NeoSelfCheck(StringFind(summary,_Symbol+" SELL Stop @ "+DoubleToString(entry,_Digits))==0,"Telegram summary names the symbol, side, order and entry");
    NeoSelfCheck(StringFind(summary,"3 TPs (")>=0,"Telegram summary lists the 3 TPs");
    TelegramOfferSnapshot snapshot; TelegramCurrentSnapshot(snapshot);
    NeoSelfCheck(snapshot.symbol==_Symbol && !snapshot.buy && snapshot.tp_count==3 && NeoSelfNear(snapshot.entry,entry,half_point),
                 "Trade button snapshot matches the panel");

    // Telegram "risk 0.5" and "lots" commands.
    ExtDialog.SetRiskPercentFromTelegram(0.5);
    ExtDialog.RefreshValues();
    NeoSelfCheck(NeoSelfNear(sets.Risk,0.5,1e-9),"risk command sets the panel risk");
    double lots=MathMax(MinLot,LotStep*2);
    ExtDialog.SetPositionSizeFromTelegram(lots);
    ExtDialog.RefreshValues();
    NeoSelfCheck(NeoSelfNear(OutputPositionSize,lots,LotStep/2),"lots command sets the position size");

    // A market-order signal.
    LoadPositionSizerSignalLevels(signal,SIGNAL_ORDER_INSTANT);
    ExtDialog.RefreshValues();
    NeoSelfCheck(sets.EntryType==Instant,"market-order signal sets the panel to Instant");

    // Reset puts the levels back to start-up values.
    NeoResetPanelLevels();
    ExtDialog.RefreshValues();
    NeoSelfCheck(!NeoSelfNear(sets.StopLossLevel,sl,half_point),"Reset moves the stop loss off the signal's");

    NeoSelfCheck(StringFind(NeoHelloText(),"Chart: "+_Symbol)>=0,"hello reply names the chart");

    // Paste from clipboard is the only signal control: a compact button inside the panel, its status line below.
    // Positions are chart coordinates, so a layout that drops the panel's offset puts the button outside it.
    bool button_inside=ExtDialog.m_BtnSignalClipboard.Left()>=ExtDialog.Left() && ExtDialog.m_BtnSignalClipboard.Right()<=ExtDialog.Right() &&
                       ExtDialog.m_BtnSignalClipboard.Width()<ExtDialog.Width()/2 &&
                       ExtDialog.m_LblSignalStatus.Top()>ExtDialog.m_BtnSignalClipboard.Top() &&
                       ExtDialog.m_LblSignalStatus.Left()>=ExtDialog.Left();
    bool shown=(sets.SelectedTab!=MainTab || ExtDialog.IsMinimized() || ExtDialog.m_BtnSignalClipboard.IsVisible());
    NeoSelfCheck(button_inside && shown && ObjectFind(ChartID(),ExtDialog.PanelId()+"m_BtnSignalToggle")<0,
                 "Paste from clipboard is a compact button inside the panel, with no toggle");

    // A long status message wraps onto a second line inside the panel, and the panel grows to hold it.
    int height_before=ExtDialog.Height();
    string rejected="Format: BUY SYMBOL @ entry | SL: price | TP: price, price... (a long status, as a rejection with a reason)";
    ExtDialog.SetSignalStatus(rejected,true);
    string font=ObjectGetString(ChartID(),ExtDialog.m_LblSignalStatus.Name(),OBJPROP_FONT);
    double dpi_scale=TerminalInfoInteger(TERMINAL_SCREEN_DPI)/96.0; // As the panel computes it.
    string line1=ExtDialog.m_LblSignalStatus.Text(), line2=ExtDialog.m_LblSignalStatus2.Text();
    int line_right=ExtDialog.m_LblSignalStatus.Left()+MathMax(PositionSizerTextWidth(line1,font,NEO_SIGNAL_STATUS_FONT_SIZE,dpi_scale),
                                                              PositionSizerTextWidth(line2,font,NEO_SIGNAL_STATUS_FONT_SIZE,dpi_scale));
    NeoSelfCheck(ExtDialog.SignalStatusWrapped && line1+" "+line2==rejected && line_right<=ExtDialog.Right() &&
                 ExtDialog.m_LblSignalStatus2.Top()>ExtDialog.m_LblSignalStatus.Top() &&
                 (ExtDialog.IsMinimized() || ExtDialog.Height()>height_before),
                 "long status wraps onto two lines inside the panel");
    ExtDialog.SetSignalStatus("Signal loaded.");
    NeoSelfCheck(!ExtDialog.SignalStatusWrapped && (ExtDialog.IsMinimized() || ExtDialog.Height()==height_before),
                 "short status goes back to one line");
    // The format hint, the most common rejection, fits on one line.
    PositionSizerSignal not_a_signal; string format_error="";
    ParsePositionSizerSignal("hello there",not_a_signal,format_error);
    ExtDialog.SetSignalStatus(format_error,true);
    NeoSelfCheck(StringFind(format_error,"Use: BUY SYMB @ entry")==0 && !ExtDialog.SignalStatusWrapped &&
                 ExtDialog.m_LblSignalStatus.Text()==format_error,"format hint fits on one status line: "+format_error);
    ExtDialog.SetSignalStatus("Signal loaded.");
    NeoSelfCheck(OrdersTotal()==orders_before && PositionsTotal()==positions_before,"no order or position was placed");

    PrintFormat("NEO_SELF_TEST passed=%d failed=%d",NeoSelfTestPassed,NeoSelfTestFailed);
    // The panel then runs as a normal Neo Position Sizer until the test period ends.
}

#endif
