' A web site and a bot in one webnest loop (TgWebhookRequest).
'$IMPORT:'telegram_webhook'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
TgRecord
TgWebhookSecret "abc"
WebQuiet
Web 18477
u$ = "{" + JsonPair("update_id", "5") + "," + JsonPair("message", "{" + JsonPair("message_id", "1") + "," + JsonPair("chat", "{" + JsonPair("id", "42") + "}") + "," + JsonField("text", "/hi") + "}") + "}"
AskGet "/": Turns
AskBody "POST", "/telegram", u$, "X-Telegram-Bot-Api-Secret-Token: abc" + CHR$(13) + CHR$(10): Turns
AskBody "POST", "/telegram", u$, "X-Telegram-Bot-Api-Secret-Token: abd" + CHR$(13) + CHR$(10): Turns
AskGet "/none": Turns
ShowAll ""
PRINT TgRecordedName(TgRecorded); " "; TgRecordedField(TgRecorded, "text")
WebClose
SYSTEM

' The loop of the program, until the request has its answer.
SUB Turns
    DIM t AS DOUBLE
    t = TIMER
    DO
        IF WebPoll THEN
            IF TgWebhookRequest THEN
                PRINT "bot: "; TgText
                IF TgCommand("hi") THEN TgReply "Hi from the bot"
            END IF
            IF Route("GET", "/") THEN PRINT "site ["; TgText; "]": Reply "Hi from the site"
        END IF
        IF TIMER - t > 20 OR TIMER < t THEN PRINT "too slow": SYSTEM 1
    LOOP UNTIL Pump
END SUB
'$INCLUDE:'client.bm'
