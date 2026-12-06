#ifndef CORETRADER_SIGNAL_TELEGRAM_MQH
#define CORETRADER_SIGNAL_TELEGRAM_MQH

// Neo Position Sizer by CoreTrader, based on EarnForex Position Sizer 3.17: signal intake.

#include "SignalTelegramTrade.mqh"

// Neo's own files live in MQL5\Files\NeoPositionSizer (upstream keeps its settings in PS_Settings).
string NeoFilesFolder="NeoPositionSizer";
string TelegramTokenPath=NeoFilesFolder+"\\telegram_token.txt";
string TelegramOffsetPath=NeoFilesFolder+"\\telegram_offset.txt";
string TelegramOldTokenPath="PositionSizer\\telegram_token.txt"; // Where Neo 1.0 read the token.

string TelegramTokenMoveText(const string old_full_path,const string new_folder)
  {
   return "Move telegram_token.txt from "+old_full_path+" to "+new_folder+" (Neo's files moved to the NeoPositionSizer folder).";
  }

bool ReadPositionSizerTelegramToken(string &token,string &error)
  {
   token=""; error="";
   FolderCreate(NeoFilesFolder); // So the user only has to add the file.
   string files=TerminalInfoString(TERMINAL_DATA_PATH)+"\\MQL5\\Files\\";
   string full_path=files+TelegramTokenPath;
   if(FileIsExist(TelegramTokenPath+".txt"))
     { error="Rename telegram_token.txt.txt to telegram_token.txt (Windows hid the .txt extension) in "+full_path; return false; }
   int handle=FileOpen(TelegramTokenPath,FILE_READ|FILE_TXT|FILE_ANSI);
   if(handle==INVALID_HANDLE)
     {
      if(FileIsExist(TelegramOldTokenPath)) error=TelegramTokenMoveText(files+TelegramOldTokenPath,files+NeoFilesFolder);
      else error="Save your bot token in "+full_path;
      return false;
     }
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

// Returns the index just past the JSON string that opens at position (a '"'), or -1.
int JsonSkipString(const string json,const int position)
  {
   int i=position+1;
   while(i<StringLen(json))
     {
      ushort c=StringGetCharacter(json,i++);
      if(c=='\\') { i++; continue; }
      if(c=='"') return i;
     }
   return -1;
  }

// Reads key's string value from the object opening at object_start ('{') itself, skipping nested
// objects such as reply_to_message and quote, and anything inside strings.
int JsonObjectMemberPosition(const string json,const int object_start,const string key)
  {
   int depth=0; int i=object_start;
   while(i<StringLen(json))
     {
      ushort c=StringGetCharacter(json,i);
      if(c=='"')
        {
         int end=JsonSkipString(json,i); if(end<0) return -1;
         if(depth==1 && StringSubstr(json,i,end-i)==key)
           {
            int j=end; while(j<StringLen(json) && StringGetCharacter(json,j)==' ') j++;
            if(j<StringLen(json) && StringGetCharacter(json,j)==':') return i;
           }
         i=end; continue;
        }
      if(c=='{' || c=='[') depth++;
      else if(c=='}' || c==']') { depth--; if(depth<=0) return -1; }
      i++;
     }
   return -1;
  }

bool JsonObjectMemberString(const string json,const int object_start,const string key,string &value)
  {
   value=""; int pos=JsonObjectMemberPosition(json,object_start,key);
   return pos>=0 && JsonStringAfter(json,key,pos,pos,value);
  }

bool JsonObjectMemberInteger(const string json,const int object_start,const string key,long &value)
  {
   value=0; int pos=JsonObjectMemberPosition(json,object_start,key);
   return pos>=0 && JsonIntegerAfter(json,key,pos,pos,value);
  }

enum TelegramUpdateKind
  {
   TG_UPDATE_NONE,
   TG_UPDATE_TEXT,
   TG_UPDATE_CALLBACK
  };

struct TelegramUpdate
  {
   TelegramUpdateKind kind;
   long              update_id;
   string            text;
   string            callback_id;
   string            callback_data;
   long              message_id;
   long              date;       // Send time of a typed message (Unix time, UTC); 0 if unknown.
  };

// A typed message older than max_age seconds is stale. max_age 0 turns the check off.
bool TelegramMessageIsStale(const long message_date,const long now_utc,const int max_age)
  {
   return max_age>0 && message_date>0 && now_utc-message_date>max_age;
  }

string TelegramIgnoredMessagesText(const int count,const string oldest_time)
  {
   return StringFormat("Ignored %d old message(s), the oldest sent at %s, because they arrived while Neo was not reading Telegram. "
                       "Send a signal or command again if it is still valid.",count,oldest_time);
  }

// Only one chart may read the bot: two readers take each other's messages. The lock is a terminal
// global variable holding a token derived from the owner's chart ID (chart IDs are too large to
// store exactly in a double).
double TelegramChartToken(const long chart_id)
  {
   return (double)(chart_id%1000000007)+1;
  }

bool TelegramTokenChartOpen(const double token)
  {
   for(long chart=ChartFirst(); chart>=0; chart=ChartNext(chart))
      if(TelegramChartToken(chart)==token) return true;
   return false;
  }

bool ClaimTelegramLock(const string name,const double token)
  {
   if(!GlobalVariableCheck(name)) { GlobalVariableTemp(name); GlobalVariableSet(name,0); }
   double owner=GlobalVariableGet(name);
   if(owner==token) return true;
   if(owner!=0 && TelegramTokenChartOpen(owner)) return false;
   return GlobalVariableSetOnCondition(name,token,owner);
  }

void ReleaseTelegramLock(const string name,const double token)
  {
   if(GlobalVariableCheck(name) && GlobalVariableGet(name)==token) GlobalVariableDel(name);
  }

// Reads the chat id and type of the "chat" object that follows position from.
bool TelegramChatAfter(const string record,const int from,long &chat_id,string &chat_type)
  {
   chat_id=0; chat_type="";
   int chat_pos=StringFind(record,"\"chat\"",from); int pos=-1;
   if(chat_pos<0) return false;
   return JsonIntegerAfter(record,"\"id\"",chat_pos,pos,chat_id) && JsonStringAfter(record,"\"type\"",chat_pos,pos,chat_type);
  }

// Parses the first update in a getUpdates response. A button tap (callback_query) is kept apart from a
// typed message: the tapped message's own text is Neo's reply and must never be read as a signal.
bool ParseTelegramUpdate(const string json,const long allowed_chat,TelegramUpdate &update,long &next_offset)
  {
   update.kind=TG_UPDATE_NONE; update.update_id=0; update.text=""; update.callback_id="";
   update.callback_data=""; update.message_id=0; update.date=0;
   int start=-1; long update_id=0;
   if(!JsonIntegerAfter(json,"\"update_id\"",0,start,update_id)) return false;
   update.update_id=update_id; next_offset=update_id+1;
   int next_key=StringFind(json,"\"update_id\"",start+1);
   string record=StringSubstr(json,start,(next_key<0 ? StringLen(json) : next_key)-start);
   int callback_pos=StringFind(record,"\"callback_query\""), message_pos=StringFind(record,"\"message\"");
   int pos=-1; long chat_id=0; string chat_type="";
   if(callback_pos>=0 && (message_pos<0 || callback_pos<message_pos))
     {
      long from_id=0; string id="", data="";
      int from_pos=StringFind(record,"\"from\"",callback_pos);
      int inner_message=StringFind(record,"\"message\"",callback_pos);
      int instance_pos=StringFind(record,"\"chat_instance\"",callback_pos); // "data" follows the embedded message.
      if(!JsonStringAfter(record,"\"id\"",callback_pos,pos,id) || from_pos<0 || inner_message<0 ||
         !JsonIntegerAfter(record,"\"id\"",from_pos,pos,from_id) ||
         !JsonIntegerAfter(record,"\"message_id\"",inner_message,pos,update.message_id) ||
         !TelegramChatAfter(record,inner_message,chat_id,chat_type) ||
         !JsonStringAfter(record,"\"data\"",(instance_pos>=0 ? instance_pos : inner_message),pos,data)) return true;
      if(from_id==allowed_chat && chat_id==allowed_chat && chat_type=="private" && data!="")
        { update.kind=TG_UPDATE_CALLBACK; update.callback_id=id; update.callback_data=data; }
      else update.message_id=0;
      return true;
     }
   if(message_pos<0) return true;
   string text="";
   int message_object=StringFind(record,"{",message_pos); // A reply also carries the quoted message's text.
   if(TelegramChatAfter(record,message_pos,chat_id,chat_type) && chat_type=="private" && chat_id==allowed_chat &&
      message_object>=0 && JsonObjectMemberString(record,message_object,"\"text\"",text) && text!="")
     {
      update.kind=TG_UPDATE_TEXT; update.text=text;
      JsonObjectMemberInteger(record,message_object,"\"date\"",update.date);
      JsonIntegerAfter(record,"\"message_id\"",message_pos,pos,update.message_id);
     }
   return true;
  }

// A poll error is reported only when it differs from the last one reported, so a lasting
// problem gives one alert instead of a log line every few seconds.
bool TelegramErrorIsNew(const string error,string &last_error)
  {
   if(error==last_error) return false;
   last_error=error;
   return true;
  }

// True once after an error, when a poll succeeds again.
bool TelegramConnectionRestored(string &last_error)
  {
   if(last_error=="") return false;
   last_error="";
   return true;
  }

string TelegramRequestError(const int status)
  {
   int code=GetLastError();
   if(status==-1 && code==4014) return "add https://api.telegram.org under Tools > Options > Expert Advisors > Allow WebRequest.";
   if(status==401 || status==404) return "the bot token was rejected; check telegram_token.txt.";
   if(status==409) return "another program or a webhook is reading this bot; remove it or use a separate bot.";
   return StringFormat("request failed (HTTP %d, error %d); check the network and bot setup.",status,code);
  }

bool PollPositionSizerTelegram(const string token,const long allowed_chat,const long current_offset,
                               TelegramUpdate &update,long &next_offset,string &error)
  {
   update.kind=TG_UPDATE_NONE; next_offset=current_offset; error="";
   char empty_request[],response[]; string headers="";
   string url="https://api.telegram.org/bot"+token+"/getUpdates?offset="+IntegerToString(current_offset)+"&limit=1&timeout=0";
   ResetLastError();
   int status=WebRequest("GET",url,"","",4000,empty_request,0,response,headers);
   if(status!=200) { error=TelegramRequestError(status); return false; }
   ParseTelegramUpdate(CharArrayToString(response,0,-1,CP_UTF8),allowed_chat,update,next_offset);
   return true;
  }

bool TelegramPost(const string token,const string method,const string body_json,string &response_json,string &error)
  {
   response_json=""; error="";
   char body[],response[]; string headers="";
   int length=StringToCharArray(body_json,body,0,WHOLE_ARRAY,CP_UTF8);
   if(length>0) ArrayResize(body,length-1); // Drop the terminating null.
   ResetLastError();
   int status=WebRequest("POST","https://api.telegram.org/bot"+token+"/"+method,
                         "Content-Type: application/json\r\n",4000,body,response,headers);
   response_json=CharArrayToString(response,0,-1,CP_UTF8);
   if(status!=200) { error=TelegramRequestError(status); return false; }
   return true;
  }

// One row of inline buttons: two, or one when label2 is empty.
string TelegramKeyboard(const string label1,const string data1,const string label2,const string data2)
  {
   string row="{\"text\":\""+TelegramJsonEscape(label1)+"\",\"callback_data\":\""+TelegramJsonEscape(data1)+"\"}";
   if(label2!="")
      row+=",{\"text\":\""+TelegramJsonEscape(label2)+"\",\"callback_data\":\""+TelegramJsonEscape(data2)+"\"}";
   return "[["+row+"]]";
  }

// Returns the new message_id, or 0 on failure. keyboard_json is "" or an inline_keyboard array.
long SendTelegramMessage(const string token,const long chat,const string text,const string keyboard_json,string &error)
  {
   string body="{\"chat_id\":"+IntegerToString(chat)+",\"text\":\""+TelegramJsonEscape(text)+"\"";
   if(keyboard_json!="") body+=",\"reply_markup\":{\"inline_keyboard\":"+keyboard_json+"}";
   body+="}";
   string response=""; int pos=-1; long message_id=0;
   if(!TelegramPost(token,"sendMessage",body,response,error)) return 0;
   if(!JsonIntegerAfter(response,"\"message_id\"",0,pos,message_id)) return 0;
   return message_id;
  }

void ClearTelegramButtons(const string token,const long chat,const long message_id)
  {
   if(message_id<=0) return;
   string response="",error="";
   TelegramPost(token,"editMessageReplyMarkup","{\"chat_id\":"+IntegerToString(chat)+",\"message_id\":"+
                IntegerToString(message_id)+",\"reply_markup\":{\"inline_keyboard\":[]}}",response,error); // Failures ignored.
  }

void AnswerTelegramCallback(const string token,const string callback_id,const string text)
  {
   string response="",error="";
   TelegramPost(token,"answerCallbackQuery","{\"callback_query_id\":\""+TelegramJsonEscape(callback_id)+
                "\",\"text\":\""+TelegramJsonEscape(text)+"\"}",response,error);
  }

#endif
