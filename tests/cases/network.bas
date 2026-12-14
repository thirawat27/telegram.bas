' Over real HTTP: a second copy of this program plays the Bot API on
' 127.0.0.1, and the bot talks to it with TgApiBase. A 502 on getUpdates is
' waited out, a 429 on sendMessage is retried after retry_after, and TgStop
' confirms the last update.
'$IMPORT:'telegram'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
port = FsStart
TgApiBase "http://127.0.0.1:" + LTRIM$(STR$(port))
TgToken "123:NET"
TgWait 1
DO WHILE TgPoll
    PRINT TgKind; " "; TgChat; " "; TgText; TgData
    IF TgCommand("ping") THEN TgButton "Again", "again": TgReply "pong"
    IF TgCallback("again") THEN TgAnswer "ok": TgEdit TgChat, TgMessageId, "pong pong"
    IF TgCommand("stop") THEN TgStop
LOOP
PRINT "bot @"; TgBotName; " last:"; TgOk; TgStatus; " sent "; TgSentId
r$ = Http_Get("http://127.0.0.1:" + LTRIM$(STR$(port)) + "/quit")
FsShowLog
SYSTEM

' The fake Bot API.
SUB Serve
    DIM q AS STRING, polls AS LONG, sends AS LONG, idle AS DOUBLE
    q = CHR$(34)
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            SELECT CASE MID$(FsPath, INSTR(2, FsPath, "/") + 1)
                CASE "getMe"
                    FsReply 200, J("{'ok':true,'result':{'id':5,'is_bot':true,'first_name':'Net','username':'net_bot'}}")
                CASE "getUpdates"
                    polls = polls + 1
                    IF polls = 1 THEN
                        FsReply 502, "Bad Gateway"
                    ELSEIF polls = 2 THEN
                        FsReply 200, J("{'ok':true,'result':[{'update_id':70,'message':{'message_id':1,'from':{'id':9,'is_bot':false,'first_name':'Ann'},'chat':{'id':9,'type':'private'},'date':0,'text':'/ping'}},{'update_id':71,'callback_query':{'id':'q1','from':{'id':9,'is_bot':false,'first_name':'Ann'},'message':{'message_id':900,'chat':{'id':9,'type':'private'},'date':0,'text':'pong'},'data':'again'}}]}")
                    ELSEIF polls = 3 THEN
                        FsReply 200, J("{'ok':true,'result':[{'update_id':72,'message':{'message_id':3,'from':{'id':9,'is_bot':false,'first_name':'Ann'},'chat':{'id':9,'type':'private'},'date':0,'text':'/stop@net_bot'}}]}")
                    ELSE
                        FsReply 200, J("{'ok':true,'result':[]}")
                    END IF
                CASE "sendMessage"
                    sends = sends + 1
                    IF sends = 1 THEN
                        FsReply 429, J("{'ok':false,'error_code':429,'description':'Too Many Requests: retry after 1','parameters':{'retry_after':1}}")
                    ELSE
                        FsReply 200, J("{'ok':true,'result':{'message_id':900,'chat':{'id':9},'date':0,'text':'pong'}}")
                    END IF
                CASE "editMessageText"
                    FsReply 200, J("{'ok':true,'result':{'message_id':900,'chat':{'id':9},'date':0,'text':'pong pong'}}")
                CASE "quit"
                    FsReply 200, "{}"
                    EXIT DO
                CASE ELSE
                    FsReply 200, J("{'ok':true,'result':true}")
            END SELECT
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB

' JSON text written with ' for ".
FUNCTION J$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    J$ = r
END FUNCTION
'$INCLUDE:'fakeserver.bm'
