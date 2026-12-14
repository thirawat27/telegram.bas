' Sending: text with JSON escapes, parse mode, inline buttons, keyboards,
' photos and files by URL, file_id and upload, chat actions, commands of the
' menu, raw calls, errors and 429 retries, in record mode (no network).
'$IMPORT:'telegram'
'$IMPORT:'json'
$CONSOLE:ONLY
q$ = CHR$(34)
TgRecord
TgToken "123456:TEST-TOKEN"
TgApiBase "http://127.0.0.1:9/"
TgSend "42", "He said " + q$ + "hi" + q$ + " \ " + CHR$(10) + CHR$(9) + CHR$(1) + "ไทย"
PRINT "sent id "; TgSentId; " ok"; TgOk
TgParseMode "HTML"
TgButton "One", "1": TgButton "Two", "2": TgButtonRow: TgButtonRow: TgUrlButton "Docs", "https://core.telegram.org/bots/api"
TgSend "@mychannel", "<b>bold</b>"
TgSend "42", "no buttons left"
TgParseMode ""
TgKey "Red": TgKey "Green": TgButtonRow: TgKey "Blue"
TgSend "42", "pick a color"
TgButton "lost", "x": TgKey "only keys"
TgSend "42", "keys win"
TgKeyRemove
TgSend "42", "keyboard gone"
TgSendPhoto "42", "https://example.com/cat.jpg"
TgButton "Like", "like"
TgSendPhoto "42", "AgACAgIAAxkBAAIB", "a cat"
OPEN "cat.jpg" FOR OUTPUT AS #1: CLOSE #1
OPEN "cat.jpg" FOR BINARY AS #1: bytes$ = "JPG" + CHR$(0) + CHR$(255) + "data": PUT #1, , bytes$: CLOSE #1
TgParseMode "MarkdownV2"
TgSendPhoto "42", "cat.jpg", "*my* cat"
TgParseMode ""
TgSendDocument "-100200", "cat.jpg"
PRINT "upload id "; TgSentId
TgAction "42", "typing"
TgSetCommands "start=Start the bot| Help = What I do |bad|stop=Stop"
r$ = TgCall("getChat", "{" + q$ + "chat_id" + q$ + ":42}")
PRINT "raw answer "; r$
TgFakeReply "{" + q$ + "ok" + q$ + ":false," + q$ + "error_code" + q$ + ":400," + q$ + "description" + q$ + ":" + q$ + "Bad Request: chat not found" + q$ + "}"
TgSend "999", "to nowhere"
PRINT "error:"; TgOk; TgStatus; " "; TgError; " id=["; TgSentId; "]"
TgFakeReply "{" + q$ + "ok" + q$ + ":false," + q$ + "error_code" + q$ + ":429," + q$ + "description" + q$ + ":" + q$ + "Too Many Requests: retry after 3" + q$ + "," + q$ + "parameters" + q$ + ":{" + q$ + "retry_after" + q$ + ":3}}"
TgSend "42", "after a wait"
PRINT "retried:"; TgOk; TgStatus; " id "; TgSentId
TgFakeReply "", -1
TgSend "42", "no answer"
PRINT "no answer:"; TgOk; TgStatus; " "; TgError
TgEdit "42", "abc", "bad id becomes 0"
FOR i = 1 TO TgRecorded
    u$ = TgRecordedUrl(i)
    b$ = TgRecordedBody(i)
    h$ = TgRecordedHeaders(i)
    ok$ = ""
    IF LEFT$(h$, 30) = "Content-Type: application/json" THEN
        j = Json_Parse(b$)
        IF j = 0 THEN ok$ = " NOT JSON" ELSE Json_Free j
    END IF
    PRINT TgRecordedMethod(i); " "; u$; " "; h$; ok$
    b$ = Shown(b$)
    IF b$ <> "" THEN PRINT "   "; b$
NEXT
KILL "cat.jpg"
SYSTEM

' CR LF as |, other bytes below 32 and above 126 (but not UTF-8 text) as <n>.
FUNCTION Shown$ (s AS STRING)
    DIM r AS STRING, i AS LONG, a AS LONG
    i = 1
    DO WHILE i <= LEN(s)
        a = ASC(s, i)
        IF a = 13 AND MID$(s, i + 1, 1) = CHR$(10) THEN
            r = r + "|": i = i + 1
        ELSEIF a < 32 OR a = 255 THEN
            r = r + "<" + LTRIM$(STR$(a)) + ">"
        ELSE
            r = r + CHR$(a)
        END IF
        i = i + 1
    LOOP
    Shown$ = r
END FUNCTION
