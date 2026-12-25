' Long texts cut into messages: at line breaks and spaces, never inside a
' letter; Thai vowels stay with their consonant. And the escapes.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
q$ = CHR$(34)
PRINT "length:"; TgLength("abc"); TgLength("กี่"); TgLength(Emoji$); TgLength("")

PRINT "-- short: one message"
Try "hello", 1
PRINT "-- exactly 4096, then one more"
Try STRING$(4096, "x"), 1
Try STRING$(4097, "x"), 2
PRINT "-- 2048 emojis are 4096"
t$ = "": FOR i = 1 TO 2049: t$ = t$ + Emoji$: NEXT
Try t$, 2
PRINT "-- line breaks first, then spaces"
Try STRING$(3000, "a") + CHR$(10) + STRING$(500, "b") + " " + STRING$(2000, "c"), 2
Try STRING$(3000, "a") + " " + STRING$(2000, "c"), 2
Try "a " + STRING$(5000, "c"), 2
PRINT "-- Thai: 4095 letters, then a letter with two marks above"
t$ = "": FOR i = 1 TO 4094: t$ = t$ + "ก": NEXT
Try t$ + "ปี่" + "xyz", 2
PRINT TgRecordedField(TgRecorded, "text")
PRINT "-- a joined emoji is not cut"
t$ = STRING$(4093, "x") + Emoji$ + CHR$(226) + CHR$(128) + CHR$(141) + Emoji$
Try t$, 2
PRINT "-- only marks: cut all the same"
t$ = "": FOR i = 1 TO 5000: t$ = t$ + "่": NEXT
Try t$, 2
PRINT "-- blank parts are not sent"
Try STRING$(4096, "x") + SPACE$(5000), 1
PRINT "-- buttons on the last, reply on the first, silent on all"
n = TgRecorded
TgSilent: TgThread "9": TgReplyTo "5": TgWith "message_effect_id", "e": TgKeyboard "hint": TgKey "OK"
TgSendLong "42", STRING$(4000, "a") + CHR$(10) + STRING$(4000, "b") + CHR$(10) + "end"
PRINT "ids "; TgSentIds; " ok"; TgOk
FOR i = n + 1 TO TgRecorded
    b$ = TgRecordedBody(i)
    PRINT LEN(TgRecordedField(i, "text")); MID$(b$, INSTR(b$, q$ + ",") + 1)
NEXT
PRINT "-- an error in the middle ends it"
TgFakeReply "{'ok':true,'result':{'message_id':900}}"
TgFakeReply "{'ok':false,'error_code':400,'description':'Bad Request: no'}"
n = TgRecorded
TgSendLong "42", STRING$(9000, "x")
PRINT TgOk; TgError; " ids "; TgSentIds; " asked"; TgRecorded - n
TgThread "x": TgSendLong "42", "wrong": PRINT TgOk; TgError
PRINT "-- a parse mode is cut at line breaks"
TgParseMode "HTML"
Try "<b>" + STRING$(500, "a") + "</b>" + CHR$(10) + "<b>" + STRING$(1800, "b") + " " + STRING$(1800, "b") + "</b>", 2
TgParseMode ""

PRINT "-- escapes"
PRINT TgHtml("a<b> & " + q$ + "ไทย" + q$)
PRINT TgMarkdown("1.5 * (2-3)! \ _x_ [y]{z} ~`>#+=| ไทย")
PRINT TgMarkdownCode("a`b\c*d")
SYSTEM

FUNCTION Emoji$
    Emoji$ = CHR$(240) + CHR$(159) + CHR$(152) + CHR$(128)
END FUNCTION

' Sends a text; the parts must be whole UTF-8, not over the limit, and give the
' text again when they are put together (but for blank parts).
SUB Try (text AS STRING, want AS LONG)
    DIM n AS LONG, i AS LONG, all AS STRING, p AS STRING, c AS LONG
    n = TgRecorded
    TgSendLong "42", text
    PRINT "parts"; TgRecorded - n; ":";
    FOR i = n + 1 TO TgRecorded
        p = TgRecordedField(i, "text")
        all = all + p
        PRINT TgLength(p);
        IF TgLength(p) > 4096 THEN PRINT "TOO LONG";
        c = ASC(p, 1)
        IF c >= 128 AND c < 192 THEN PRINT "BROKEN LETTER";
    NEXT
    IF TgRecorded - n <> want THEN PRINT "WANTED"; want;
    IF RTRIM$(all) <> RTRIM$(text) THEN PRINT "LOST TEXT";
    PRINT
END SUB
