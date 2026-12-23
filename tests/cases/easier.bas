' JSON written with ' for ", and calls that lose work say so.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
TgSend "1", "before"
TgButton "Yes", "yes"
TgReply "outside a turn"
PRINT "reply:"; TgOk; TgStatus; TgRecorded; " id=["; TgSentId; "] "; TgError
TgSend "2", "next": PRINT TgRecordedBody(TgRecorded)
TgAnswer "outside a turn": PRINT "answer:"; TgOk; " "; TgError
TgAnswer: TgSend "2", "x": TgAnswer: PRINT "no text, nothing lost:"; TgOk; " ["; TgError; "]"

TgFakeUpdate " { 'message':{'chat':{'id':42},'text':'it\'s " + CHR$(34) + "so" + CHR$(34) + " \\ \n [{\'a\'}]','n':[1,-2.5e3,true,null,'']}}"
TgFakeUpdate "{" + CHR$(34) + "message" + CHR$(34) + ":{" + CHR$(34) + "text" + CHR$(34) + ":" + CHR$(34) + "it's {'a':'b'}" + CHR$(34) + "}}"
TgFakeUpdate "{'message':{'text':'it's open'}}" ' not JSON: the ' in it's ends the text
TgFakeUpdate "{'callback_query':{'id':'c1','data':'go'}}"
DO WHILE TgPoll
    PRINT TgKind; " "; TgText; TgData; " n="; TgField("message.n[1]")
    IF TgCallback("go") THEN TgAnswer "one": PRINT "first:"; TgOk: TgAnswer "two": PRINT "second:"; TgOk; " "; TgError
LOOP
TgFakeReply "{'ok':false,'error_code':400,'description':'Bad Request: it\'s wrong'}"
r$ = TgCall("getChat", "{'chat_id':42}")
PRINT TgRecordedBody(TgRecorded); " "; TgStatus; TgError
' everything else goes through byte for byte
FOR i = 1 TO 6
    READ a$: r$ = TgCall("x", a$)
    IF TgRecordedBody(TgRecorded) = a$ THEN PRINT "as it was: "; a$ ELSE PRINT "changed: "; a$; " -> "; TgRecordedBody(TgRecorded)
NEXT
DATA "{}","{a:'b'}","['a']","'a'","[ {   'a' : 'b' } ]"," {x 'a':'b'}"
SYSTEM
