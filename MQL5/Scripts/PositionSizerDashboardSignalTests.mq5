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
   Check(HasPanelObjectSuffix("m_BtnSignalToggle"),"dashboard has signal toggle");
   Check(HasPanelObjectSuffix("m_EdtSignalPaste"),"dashboard has signal paste field");
   Check(HasPanelObjectSuffix("m_BtnSignalSubmit"),"dashboard has signal Submit button");
   string signal_edit=FindPanelObjectSuffix("m_EdtSignalPaste");
   Check(signal_edit!="" && ObjectGetInteger(ChartID(),signal_edit,OBJPROP_FONTSIZE)==5,
         "signal paste text uses compact five-point font");
   PrintFormat("POSITION_SIZER_DASHBOARD_TESTS passed=%d failed=%d",passed,failed);
  }
