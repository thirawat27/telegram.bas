' The bot of echo.bas without a token and without Telegram: record mode makes
' up the messages and shows the requests the bot would send.
'   qb run examples/offline.bas
'$IMPORT:'telegram'
$CONSOLE:ONLY

TgRecord
TgFakeMessage "1001", "/start"
TgFakeMessage "1001", "/roll"
TgFakeMessage "1001", "Hello there"

DO WHILE TgPoll
    PRINT "> "; TgText
    IF TgCommand("start") THEN
        TgButton "Roll a die", "roll"
        TgReply "Hello, " + TgFirstName + "!"
    ELSEIF TgCommand("roll") THEN
        TgReply "You rolled 4."
    ELSE
        TgReply TgText
    END IF
LOOP

PRINT
PRINT "What the bot sent:"
FOR i = 1 TO TgRecorded
    u$ = TgRecordedUrl(i)
    PRINT TgRecordedMethod(i); " "; MID$(u$, _INSTRREV(u$, "/") + 1); " "; TgRecordedBody(i)
NEXT
