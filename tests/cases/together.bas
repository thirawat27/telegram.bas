' telegram with clockwork, codemark, siamtext, webnest and linebot in one
' program: a job on a clock of its own sends a reminder with a Thai date, and a
' QR code goes out as a photo with exactly the bytes codemark made.
'$IMPORT:'telegram_webhook'
'$IMPORT:'linebot'
'$IMPORT:'clockwork'
'$IMPORT:'codemark'
'$IMPORT:'siamtext'
$CONSOLE:ONLY
TgRecord: LineRecord
ClockSetTime "2026-12-25 08:59:58"
Job "morning", "daily 09:00"
FOR s = 1 TO 5
    ClockAdvance 1
    IF ClockPoll THEN
        IF Due("morning") THEN
            TgSend "42", "สวัสดี " + ThaiDate(LEFT$(ClockText, 10))
            LinePush "U1", "hello"
        END IF
    END IF
NEXT
PRINT "sent:"; TgRecorded; LineRecorded; " "; TgRecordedField(1, "text")
png$ = QrPng(PromptPayPayload("081-234-5678", 50))
TgSendPhoto "42", TgMakeFile("pay.png", png$), ThaiMoney(50)
PRINT TgRecordedName(2); TgOk; " a PNG:"; (MID$(png$, 2, 3) = "PNG"); " all of it:"; (INSTR(TgRecordedBody(2), png$) > 0)
' the webhook of the bot takes JSON made with webnest
TgFakeUpdate "{" + JsonPair("update_id", "1") + "," + JsonPair("message", "{" + JsonPair("message_id", "1") + "," + JsonPair("chat", "{" + JsonPair("id", "42") + "}") + "," + JsonField("text", "a " + CHR$(34) + "b" + CHR$(34) + " \ " + CHR$(9) + "ก") + "}") + "}"
DO WHILE TgWebhookPoll
    PRINT "text: "; TgText
LOOP
SYSTEM
