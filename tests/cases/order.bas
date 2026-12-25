' Many requests wait at the same time: the updates come in the order the
' requests arrived, also when places of finished requests are taken again. And
' every control character arrives in the JSON of the bot as it was.
'$IMPORT:'telegram_webhook'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
TgRecord
TgWebhookSecret "abc"
TgWebhookStart 18479
Update 1
Turns
Update 2: Update 3: Update 4: Update 5
Turns
FOR n = 6 TO 25: Update n: NEXT
Turns
PRINT

bad = 0
FOR c = 1 TO 255
    t$ = "a" + CHR$(c) + CHR$(34) + CHR$(c) + "\" + CHR$(c)
    IF c > 127 THEN t$ = "ก😀" + CHR$(c - 128) + "x"
    IF INSTR(t$, CHR$(0)) = 0 THEN
        TgSend "42", t$
        IF TgRecordedField(TgRecorded, "text") <> t$ THEN bad = bad + 1: PRINT "different:"; c
    END IF
NEXT
PRINT "different texts:"; bad
SYSTEM

SUB Turns
    DIM t AS DOUBLE
    t = TIMER
    DO
        IF TgWebhookCheck THEN PRINT TgText; " ";
        IF TIMER - t > 20 OR TIMER < t THEN PRINT "too slow": SYSTEM 1
    LOOP UNTIL Pump
END SUB

SUB Update (n)
    DIM id AS STRING
    id = LTRIM$(STR$(n))
    AskBody "POST", "/telegram", "{" + JsonPair("update_id", id) + "," + JsonPair("message", "{" + JsonPair("message_id", id) + "," + JsonPair("chat", "{" + JsonPair("id", "42") + "}") + "," + JsonField("text", "u" + id) + "}") + "}", "X-Telegram-Bot-Api-Secret-Token: abc" + CHR$(13) + CHR$(10)
END SUB
'$INCLUDE:'client.bm'
