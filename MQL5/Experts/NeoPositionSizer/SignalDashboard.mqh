#ifndef CORETRADER_SIGNAL_DASHBOARD_MQH
#define CORETRADER_SIGNAL_DASHBOARD_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: dashboard signal controls.

#define NEO_SIGNAL_STATUS_FONT_SIZE 7 // Status line under Paste from clipboard, in points: a little smaller than the panel's labels.

string BuildPositionSizerChartMismatchPrompt(const string signal_symbol,const string chart_symbol)
  {
   return StringFormat("Warning: this signal is for %s, but Neo Position Sizer is loaded on %s. Would you like to switch this chart to %s?",
                       signal_symbol,chart_symbol,signal_symbol);
  }

// Width of text in screen pixels, in a chart label's font (font size in points, scale = screen DPI / 96).
int PositionSizerTextWidth(const string text,const string font,const int font_points,const double scale)
  {
   uint w=0,h=0;
   TextSetFont(font,-font_points*10);
   TextGetSize(text,w,h);
   return (int)MathCeil(w*scale);
  }

// The longest start of text (whole words where possible) that fits max_width; rest gets what is left over.
string TakePositionSizerLine(const string text,const string font,const int font_points,const double scale,const int max_width,string &rest)
  {
   rest="";
   if(PositionSizerTextWidth(text,font,font_points,scale)<=max_width) return text;
   int len=StringLen(text),cut=0;
   while(cut<len && PositionSizerTextWidth(StringSubstr(text,0,cut+1),font,font_points,scale)<=max_width) cut++;
   int space=cut;
   while(space>0 && StringGetCharacter(text,space)!=' ') space--;
   if(space>0) cut=space; // Break between words unless a single word is wider than the line.
   if(cut<1) cut=1;
   rest=StringSubstr(text,cut);
   StringTrimLeft(rest);
   string line=StringSubstr(text,0,cut);
   StringTrimRight(line);
   return line;
  }

// Splits a status message into at most two lines that each fit max_width; a longer message ends in "...".
// The status line is a chart label, which never wraps, and text past the panel's edge is lost.
void SplitPositionSizerStatus(const string message,const string font,const int font_points,const double scale,const int max_width,
                              string &line1,string &line2)
  {
   string rest="",overflow="";
   line1=TakePositionSizerLine(message,font,font_points,scale,max_width,rest);
   line2=(rest=="" ? "" : TakePositionSizerLine(rest,font,font_points,scale,max_width,overflow));
   if(overflow=="") return;
   while(StringLen(line2)>0 && PositionSizerTextWidth(line2+"...",font,font_points,scale)>max_width)
      line2=StringSubstr(line2,0,StringLen(line2)-1);
   line2+="...";
  }

#endif
