#ifndef CORETRADER_SIGNAL_TELEGRAM_MQH
#define CORETRADER_SIGNAL_TELEGRAM_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: signal intake.

string TelegramTokenPath="PositionSizer\\telegram_token.txt";
string TelegramOffsetPath="PositionSizer\\telegram_offset.txt";

bool ReadPositionSizerTelegramToken(string &token,string &error)
  {
   token=""; error="";
   FolderCreate("PositionSizer"); // So the user only has to add the file.
   string full_path=TerminalInfoString(TERMINAL_DATA_PATH)+"\\MQL5\\Files\\"+TelegramTokenPath;
   if(FileIsExist(TelegramTokenPath+".txt"))
     { error="Rename telegram_token.txt.txt to telegram_token.txt (Windows hid the .txt extension) in "+full_path; return false; }
   int handle=FileOpen(TelegramTokenPath,FILE_READ|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE) { error="Save your bot token in "+full_path; return false; }
   token=FileReadString(handle); FileClose(handle); StringTrimLeft(token); StringTrimRight(token);
   if(token=="") { error="The local Telegram token file is empty."; return false; }
   return true;
  }

long LoadPositionSizerTelegramOffset()
  {
   FolderCreate("PositionSizer");
   int handle=FileOpen(TelegramOffsetPath,FILE_READ|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE) return 0;
   long offset=StringToInteger(FileReadString(handle)); FileClose(handle);
   return MathMax(0,offset);
  }

bool SavePositionSizerTelegramOffset(const long offset,string &error)
  {
   error=""; FolderCreate("PositionSizer");
   int handle=FileOpen(TelegramOffsetPath,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE) { error="Could not save the Telegram update offset."; return false; }
   uint bytes=FileWriteString(handle,IntegerToString(offset)); FileFlush(handle); FileClose(handle);
   if(bytes==0) { error="Could not write the Telegram update offset."; return false; }
   return true;
  }

bool JsonIntegerAfter(const string json,const string key,const int from,int &position,long &value)
  {
   position=StringFind(json,key,from); if(position<0) return false;
   int i=position+StringLen(key); while(i<StringLen(json) && (StringGetCharacter(json,i)==' ' || StringGetCharacter(json,i)==':')) i++;
   int start=i; if(i<StringLen(json) && StringGetCharacter(json,i)=='-') i++;
   while(i<StringLen(json) && StringGetCharacter(json,i)>='0' && StringGetCharacter(json,i)<='9') i++;
   if(i==start) return false;
   value=StringToInteger(StringSubstr(json,start,i-start)); return true;
  }

bool JsonStringAfter(const string json,const string key,const int from,int &position,string &value)
  {
   position=StringFind(json,key,from); if(position<0) return false;
   int i=position+StringLen(key); while(i<StringLen(json) && (StringGetCharacter(json,i)==' ' || StringGetCharacter(json,i)==':')) i++;
   if(i>=StringLen(json) || StringGetCharacter(json,i)!='"') return false;
   i++; value="";
   while(i<StringLen(json))
     {
      ushort c=StringGetCharacter(json,i++);
      if(c=='"') return true;
      if(c!='\\') { value+=ShortToString(c); continue; }
      if(i>=StringLen(json)) return false;
      ushort escaped=StringGetCharacter(json,i++);
      if(escaped=='"' || escaped=='\\' || escaped=='/') value+=ShortToString(escaped);
      else if(escaped=='n') value+="\n";
      else if(escaped=='r') value+="\r";
      else if(escaped=='t') value+="\t";
      else if(escaped=='b' || escaped=='f') value+=" ";
      else if(escaped=='u')
        {
         if(i+4>StringLen(json)) return false;
         ushort code=(ushort)StringToInteger("0x"+StringSubstr(json,i,4));
         value+=ShortToString(code); i+=4;
        }
      else return false;
     }
   return false;
  }

bool PollPositionSizerTelegram(const string token,const long allowed_chat,const long current_offset,
                               string &message,long &next_offset,string &error)
  {
   message=""; next_offset=current_offset; error="";
   char empty_request[],response[]; string headers="";
   string url="https://api.telegram.org/bot"+token+"/getUpdates?offset="+IntegerToString(current_offset)+"&limit=5&timeout=0";
   ResetLastError();
   int status=WebRequest("GET",url,"","",4000,empty_request,0,response,headers);
   if(status!=200)
     {
      int code=GetLastError();
      if(status==-1 && code==4014) error="add https://api.telegram.org under Tools > Options > Expert Advisors > Allow WebRequest.";
      else if(status==401 || status==404) error="the bot token was rejected; check telegram_token.txt.";
      else if(status==409) error="another program or a webhook is reading this bot; remove it or use a separate bot.";
      else error=StringFormat("request failed (HTTP %d, error %d); check the network and bot setup.",status,code);
      return false;
     }
   string json=CharArrayToString(response,0,-1,CP_UTF8);
   int update_pos=0; long update_id=0; int update_count=0; string first_text=""; long first_id=0;
   while(JsonIntegerAfter(json,"\"update_id\"",update_pos,update_pos,update_id))
     {
      update_count++; int record_start=update_pos;
      int next_key=StringFind(json,"\"update_id\"",record_start+1);
      int record_end=(next_key<0 ? StringLen(json):next_key);
      string record=StringSubstr(json,record_start,record_end-record_start);
      long chat_id=0; int chat_pos=StringFind(record,"\"chat\""); int id_pos=-1;
      bool has_chat=(chat_pos>=0 && JsonIntegerAfter(record,"\"id\"",chat_pos,id_pos,chat_id));
      int type_pos=-1; string chat_type="";
      bool has_type=(chat_pos>=0 && JsonStringAfter(record,"\"type\"",chat_pos,type_pos,chat_type));
      int text_pos=-1; string text="";
      bool has_text=JsonStringAfter(record,"\"text\"",0,text_pos,text);
      if(has_chat && has_type && chat_type=="private" && chat_id==allowed_chat && has_text && first_text=="")
        { first_text=text; first_id=update_id; }
      if(update_id+1>next_offset) next_offset=update_id+1;
      update_pos=record_end;
      if(update_count>=5 || record_end>=StringLen(json)) break;
     }
   if(first_text!="") { message=first_text; next_offset=first_id+1; }
   return true;
  }

#endif
