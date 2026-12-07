#property strict
#property script_show_inputs

int passed=0,failed=0;

void Check(const bool condition,const string name)
  {
   if(condition) { passed++; Print("PASS ",name); }
   else { failed++; Print("FAIL ",name); }
  }

bool HasPanelObjectSuffix(const string suffix)
  {
   int total=ObjectsTotal(ChartID(),0,-1);
   for(int i=0;i<total;i++)
     {
      string name=ObjectName(ChartID(),i,0,-1);
      if(StringFind(name,suffix)>=0) return true;
     }
   return false;
  }

string FindPanelObjectSuffix(const string suffix)
  {
   int total=ObjectsTotal(ChartID(),0,-1);
   for(int i=0;i<total;i++)
     {
      string name=ObjectName(ChartID(),i,0,-1);
      if(StringFind(name,suffix)>=0) return name;
     }
   return "";
  }

void OnStart()
  {
   // Paste from clipboard is the only signal control: no Paste signal / Hide signal toggle.
   Check(!HasPanelObjectSuffix("m_BtnSignalToggle"),"dashboard has no signal toggle");
   Check(HasPanelObjectSuffix("m_BtnSignalClipboard"),"dashboard has Paste from clipboard button");
   // MT5 edit boxes hold at most 63 characters, so a full signal cannot be pasted into one.
   Check(!HasPanelObjectSuffix("m_EdtSignalPaste"),"dashboard has no length-limited signal edit box");
   string clipboard_button=FindPanelObjectSuffix("m_BtnSignalClipboard");
   Check(clipboard_button!="" && StringFind(ObjectGetString(ChartID(),clipboard_button,OBJPROP_TEXT),"clipboard")>=0,
         "clipboard button caption names the clipboard");
   PrintFormat("POSITION_SIZER_DASHBOARD_TESTS passed=%d failed=%d",passed,failed);
  }
