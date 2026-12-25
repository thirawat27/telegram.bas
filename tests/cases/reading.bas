' What an update says: every kind of message and update through the plain
' accessors, links in Thai text with emojis, and the fakes that make them.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
TgAllowUpdates "message, callback_query message_reaction"
TgFakeGroup "-100200", "7", "/ask@test_bot why", "33"
TgFakeMedia "42", "photo", "ph1", "cat"
TgFakeMedia "42", "voice", "vo1"
TgFakeMedia "42", "sticker", "st1"
TgFakeLocation "42", 13.75, -100.5
TgFakeCallback "42", "buy:7:8", "70"
TgFakeQuery "42", "cats"
TgFakeUpdate "{'message':{'message_id':5,'from':{'id':7,'first_name':'Ann','last_name':'Lee','language_code':'th'},'chat':{'id':-5,'type':'group','title':'G'},'date':1700000000,'message_thread_id':4,'animation':{'file_id':'an','file_name':'a.gif','file_size':5000000000},'document':{'file_id':'an2'},'reply_to_message':{'message_id':3,'from':{'id':9},'caption':'old'},'quote':{'text':'ol'}}}"
TgFakeUpdate "{'message':{'message_id':6,'from':{'id':7},'chat':{'id':7,'type':'private'},'photo':[{'file_id':'s','file_size':10},{'file_id':'b','file_size':99}]}}"
TgFakeUpdate "{'message':{'message_id':7,'from':{'id':7},'chat':{'id':7,'type':'private'},'contact':{'phone_number':'+668','first_name':'A','user_id':7}}}"
TgFakeUpdate "{'message':{'message_id':8,'from':{'id':7},'chat':{'id':7,'type':'private'},'venue':{'title':'T'},'location':{'latitude':1.5,'longitude':2}}}"
TgFakeUpdate "{'message':{'message_id':9,'from':{'id':7},'chat':{'id':-5,'type':'group'},'new_chat_members':[{'id':11,'first_name':'Bo'},{'id':12,'first_name':'Cy','username':'cy'}]}}"
TgFakeUpdate "{'message':{'message_id':10,'from':{'id':7},'chat':{'id':7,'type':'private'},'something_new':{}}}"
TgFakeUpdate "{'my_chat_member':{'chat':{'id':-6,'type':'group','title':'Club'},'from':{'id':7,'first_name':'Ann'},'date':5,'old_chat_member':{'status':'left','user':{'id':1}},'new_chat_member':{'status':'member','user':{'id':1}}}}"
TgFakeUpdate "{'message_reaction':{'chat':{'id':-6,'type':'group'},'message_id':44,'user':{'id':7,'first_name':'Ann'},'date':5,'old_reaction':[],'new_reaction':[{'type':'emoji','emoji':'❤'}]}}"
TgFakeUpdate "{'message_reaction':{'chat':{'id':-6,'type':'group'},'message_id':44,'user':{'id':7},'date':5,'old_reaction':[],'new_reaction':[]}}"
TgFakeUpdate "{'poll_answer':{'poll_id':'p1','user':{'id':7,'first_name':'Ann'},'option_ids':[0,2]}}"
TgFakeUpdate "{'poll_answer':{'poll_id':'p1','user':{'id':7},'option_ids':[]}}"
TgFakeUpdate "{'poll':{'id':'p2','question':'Q','options':[]}}"
TgFakeUpdate "{'chosen_inline_result':{'result_id':'r1','from':{'id':7},'query':'cats','inline_message_id':'im1'}}"
TgFakeUpdate "{'callback_query':{'id':'c9','from':{'id':7},'inline_message_id':'im2','chat_instance':'x','data':'go'}}"
' offsets count UTF-16 units: a Thai letter is 1, the emoji 2
TgFakeUpdate "{'message':{'message_id':11,'from':{'id':7},'chat':{'id':7,'type':'private'},'text':'ดู 😀 https://qb.dev กับ #ไทย และ นี่','entities':[{'type':'url','offset':6,'length':14},{'type':'hashtag','offset':25,'length':4},{'type':'text_link','offset':34,'length':3,'url':'https://a.b/'},{'type':'bold','offset':900,'length':5}]}}"
TgFakeUpdate "{'message':{'message_id':12,'from':{'id':7},'chat':{'id':7,'type':'private'},'photo':[],'caption':'@bob','caption_entities':[{'type':'mention','offset':0,'length':4}]}}"

DO WHILE TgPoll
    n = n + 1
    PRINT "#"; LTRIM$(STR$(n)); " "; TgKind; " content="; TgContent; " chat=["; TgChat; "] event chat=["; TgEventChat; "] "; TgChatTitle; " from="; TgFrom; " "; TgFirstName; " "; TgLastName; " "; TgLanguage; " date"; TgDate
    Item "file", TgFile
    Item "name", TgFileName
    IF TgFileSize > 0 THEN PRINT "   size"; TgFileSize
    IF TgContent = "location" OR TgContent = "venue" THEN PRINT "   at"; TgLatitude; TgLongitude
    Item "phone", TgPhone
    Item "thread", TgThreadId
    Item "args", TgArgs
    Item "reply to", TgReplyId
    Item "its text", TgReplyText
    Item "its sender", TgReplyFrom
    Item "quote", TgQuote
    Item "member", TgMember
    Item "was", TgMemberWas
    Item "now", TgMemberNow
    Item "reaction", TgReaction
    Item "reaction on", TgReactionId
    Item "poll", TgPollId
    Item "votes", TgVotes
    Item "query", TgQuery
    Item "chosen", TgChosen
    Item "inline message", TgInlineMessage
    IF TgCallbackLike("buy:") THEN PRINT "   buy ["; TgDataAfter("buy:"); "]"; TgCallbackLike("sell:"); TgDataAfter("sell:")
    FOR i = 0 TO TgNewMembers + 1
        IF TgNewMember(i) <> "" THEN PRINT "   new "; TgNewMember(i); " "; TgNewMember(i, "id"); " "; TgNewMember(i, "username")
    NEXT
    FOR i = 0 TO TgEntities + 1
        IF TgEntityType(i) <> "" THEN PRINT "   entity "; TgEntityType(i); " ["; TgEntityText(i); "] "; TgEntityUrl(i)
    NEXT
    IF TgCallback("go") THEN TgEdit TgChat, TgMessageId, "changed": PRINT "   "; TgRecordedBody(TgRecorded)
LOOP
PRINT TgRecordedBody(2)
PRINT "outside a turn: ["; TgContent; TgFile; TgPhone; TgEventChat; TgQuery; TgMember; TgVotes; "]"; TgEntities; TgNewMembers; TgLatitude; TgDate
SYSTEM

SUB Item (what AS STRING, value AS STRING)
    IF value <> "" THEN PRINT "   "; what; " "; value
END SUB
