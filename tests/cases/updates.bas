' The loop over updates: commands, arguments, who and where, button presses
' (answered or not), edits, deletes and TgStop, in record mode (no network).
'$IMPORT:'telegram'
'$IMPORT:'json'
$CONSOLE:ONLY
q$ = CHR$(34)
TgRecord
TgToken "123456:TEST-TOKEN"
TgFakeMessage "42", "/start"
TgFakeMessage "42", "/Say@test_bot  hello there "
TgFakeMessage "42", "/start@other_bot"
TgFakeMessage "-1001234567890123", "just words"
TgFakeUpdate J("{'update_id':2001,'callback_query':{'id':'cb1','from':{'id':7,'is_bot':false,'first_name':'Ann','username':'ann'},'message':{'message_id':77,'chat':{'id':42,'type':'private'},'date':0,'text':'Sure?'},'data':'yes'}}")
TgFakeUpdate J("{'update_id':2002,'callback_query':{'id':'cb2','from':{'id':7,'is_bot':false,'first_name':'Ann'},'message':{'message_id':78,'chat':{'id':42,'type':'private'},'date':0,'text':'Sure?'},'data':'no'}}")
TgFakeUpdate J("{'update_id':2003,'edited_message':{'message_id':5,'from':{'id':8,'is_bot':false,'first_name':'Bo'},'chat':{'id':-99,'type':'group','title':'G'},'date':0,'text':'/help'}}")
TgFakeUpdate J("{'update_id':2004,'message':{'message_id':6,'from':{'id':8,'is_bot':false,'first_name':'Bo'},'chat':{'id':8,'type':'private'},'date':0,'caption':'cat','photo':[{'file_id':'small','width':90},{'file_id':'big','width':800}]}}")
TgFakeUpdate J("{'update_id':2005,'message':{'message_id':7,'from':{'id':8,'is_bot':false,'first_name':'Bo'},'chat':{'id':8,'type':'private'},'date':0,'document':{'file_id':'doc1','file_name':'a.pdf'},'location':{'latitude':13.75,'longitude':100.5}}}")
TgFakeMessage "42", "/stop"
TgFakeMessage "42", "never seen"
DO WHILE TgPoll
    n = n + 1
    PRINT "#"; LTRIM$(STR$(n)); " "; TgKind; " chat="; TgChat; " ("; TgChatType; ") from="; TgFrom; " "; TgFirstName; " @"; TgUserName; " msg="; TgMessageId
    PRINT "   text=["; TgText; "] command=["; TgCommandName; "] args=["; TgArgs; "] data=["; TgData; "]"
    IF TgCommand("start") THEN TgReply "Welcome!"
    IF TgCommand("/say") THEN TgReply TgArgs
    IF TgCommand("help") THEN PRINT "   help in an edited message"
    IF TgCallback("yes") THEN TgAnswer "Saved", -1: TgEdit TgChat, TgMessageId, "Saved."
    IF TgCallback("") THEN PRINT "   a button:"; TgCallback("yes"); TgCallback("no")
    IF TgPhoto <> "" THEN PRINT "   photo "; TgPhoto
    IF TgDocument <> "" THEN PRINT "   document "; TgDocument; " "; TgDocumentName; " at "; TgField("message.location.latitude"); ","; TgField("message.location.longitude")
    IF TgCommand("stop") THEN TgDelete TgChat, TgMessageId: TgStop
LOOP
PRINT "bot name: "; TgBotName; "  poll again:"; TgPoll
FOR i = 1 TO TgRecorded
    u$ = TgRecordedUrl(i)
    b$ = TgRecordedBody(i)
    ok$ = ""
    IF b$ <> "" THEN
        h = Json_Parse(b$)
        IF h = 0 THEN ok$ = " NOT JSON" ELSE Json_Free h
    END IF
    PRINT TgRecordedMethod(i); " "; MID$(u$, INSTR(u$, "/bot")); " "; TgRecordedHeaders(i); ok$
    IF b$ <> "" THEN PRINT "   "; b$
NEXT
SYSTEM

' JSON text written with ' for " (QBasic strings have no escapes).
FUNCTION J$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    J$ = r
END FUNCTION
