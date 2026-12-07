#ifndef CORETRADER_SIGNAL_CLIPBOARD_MQH
#define CORETRADER_SIGNAL_CLIPBOARD_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17.
// Reads a signal from the Windows clipboard. MT5 edit boxes hold at most 63
// characters, which is shorter than a complete signal, so the dashboard reads
// the clipboard directly instead. Requires "Allow DLL imports" for this EA.

#ifdef NEO_SELF_TEST
// The Strategy Tester does not load DLLs, and the self-test does not use the clipboard.
bool ReadPositionSizerClipboardText(string &text,string &error)
  {
   text=""; error="The clipboard is not available in the self-test.";
   return false;
  }
#else
#import "user32.dll"
int  IsClipboardFormatAvailable(uint format);
int  OpenClipboard(long window);
long GetClipboardData(uint format);
int  CloseClipboard();
#import
#import "kernel32.dll"
long GlobalLock(long memory);
int  GlobalUnlock(long memory);
long GlobalSize(long memory);
void RtlMoveMemory(ushort &destination[],long source,long length);
#import

#define SIGNAL_CLIPBOARD_UNICODE_TEXT 13
#define SIGNAL_CLIPBOARD_MAX_CHARS    4096

bool ReadPositionSizerClipboardText(string &text,string &error)
  {
   text=""; error="";
   // The EA's own permission (Dependencies tab) governs; the terminal-wide option is only the default.
   if(!MQLInfoInteger(MQL_DLLS_ALLOWED))
     {
      PrintFormat("Clipboard paste blocked: DLL imports allowed for this EA=%d, terminal default=%d.",
                  MQLInfoInteger(MQL_DLLS_ALLOWED),TerminalInfoInteger(TERMINAL_DLLS_ALLOWED));
      error="Press F7, open Dependencies, tick Allow DLL imports, then paste again.";
      return false;
     }
   if(IsClipboardFormatAvailable(SIGNAL_CLIPBOARD_UNICODE_TEXT)==0)
     { error="The clipboard has no text. Copy the signal, then try again."; return false; }
   if(OpenClipboard(0)==0) { error="The clipboard is in use by another program. Try again."; return false; }
   long handle=GetClipboardData(SIGNAL_CLIPBOARD_UNICODE_TEXT);
   long pointer=(handle!=0 ? GlobalLock(handle) : 0);
   if(pointer==0) { CloseClipboard(); error="Could not read text from the clipboard."; return false; }
   int chars=(int)MathMin(GlobalSize(handle)/2,SIGNAL_CLIPBOARD_MAX_CHARS);
   ushort buffer[]; ArrayResize(buffer,chars+1); ArrayInitialize(buffer,0);
   if(chars>0) RtlMoveMemory(buffer,pointer,(long)chars*2);
   GlobalUnlock(handle); CloseClipboard();
   buffer[chars]=0;
   text=NormalizePositionSizerSignalText(ShortArrayToString(buffer));
   if(text=="") { error="The clipboard text is empty. Copy the signal, then try again."; return false; }
   return true;
  }
#endif

#endif
