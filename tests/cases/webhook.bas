' The webhook over real HTTP: only requests with the right secret count, an
' update that comes twice is taken once, what cannot be read does not come for
' ever, and a web site can be in the same program. The answers of the bot are
' kept in record mode; a test client in the same program sends the requests.
'$IMPORT:'telegram_webhook'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
TgRecord
TgToken "123:TEST"
TgWebhookStart 18476, "bot"
Update "/bot", Msg$("9", "too early"), "S_1-x"
Show 1, ""
TgSetWebhook "https://bot.example.com/bot", "S_1-x"
tcN = 0
Update "/bot", Msg$("10", "/start now"), "S_1-x"
Update "/bot", Msg$("11", "bad secret"), "S_1-y"
Update "/bot", Msg$("12", "longer secret"), "S_1-xS_1-x"
Update "/bot", Msg$("13", "no secret"), ""
Update "/other", Msg$("14", "other path"), "S_1-x"
AskGet "/bot": Turns
Update "/bot", Msg$("10", "/start now"), "S_1-x"
Update "/bot", "not json", "S_1-x"
Update "/bot", "{}", "S_1-x"
Update "/bot", J$("{'update_id':15,'callback_query':{'id':'cb1','from':{'id':7,'first_name':'Ann'},'data':'go','message':{'message_id':3,'chat':{'id':42,'type':'private'}}}}"), "S_1-x"
Update "/bot", Msg$("16", "สวัสดี"), "S_1-x"
ShowAll ""
tcN = 0
Update "/bot", Msg$("17", "/stop"), "S_1-x"
Show 1, ""
PRINT "refused:"; TgWebhookRefused; " stopped:"; TgWebhookPoll; TgWebhookPoll
FOR i = 1 TO TgRecorded
    PRINT TgRecordedName(i); " "; TgRecordedBody(i)
NEXT
SYSTEM

' Runs the bot until every request has its answer.
SUB Turns
    DIM t AS DOUBLE
    t = TIMER
    DO
        IF TgWebhookCheck THEN
            PRINT "update: "; TgKind; " ["; TgText; "] args=["; TgArgs; "] data=["; TgData; "] from "; TgFirstName
            IF TgCommand("start") THEN TgReply "Welcome!"
            IF TgText = "สวัสดี" THEN TgReply "สวัสดี " + TgFirstName
            IF TgCommand("stop") THEN TgStop
        END IF
        IF TIMER - t > 20 OR TIMER < t THEN PRINT "too slow": SYSTEM 1
    LOOP UNTIL Pump
END SUB

SUB Update (path AS STRING, content AS STRING, secret AS STRING)
    DIM extra AS STRING
    IF secret <> "" THEN extra = "X-Telegram-Bot-Api-Secret-Token: " + secret + CHR$(13) + CHR$(10)
    AskBody "POST", path, content, "Content-Type: application/json" + CHR$(13) + CHR$(10) + extra
    tcDone(tcN) = 0: tcGot(tcN) = ""
    Turns
END SUB

FUNCTION Msg$ (id AS STRING, text AS STRING)
    Msg$ = J$("{'update_id':" + id + ",'message':{'message_id':1,'from':{'id':7,'first_name':'Ann'},'chat':{'id':42,'type':'private'},'date':0,'text':'" + text + "'}}")
END FUNCTION

' JSON text written with ' for ".
FUNCTION J$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    J$ = r
END FUNCTION
'$INCLUDE:'client.bm'
