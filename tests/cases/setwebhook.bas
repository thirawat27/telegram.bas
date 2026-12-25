' TgSetWebhook, the loop in record mode and files made in memory, checked with
' qbtest.
'$IMPORT:'telegram_webhook'
'$IMPORT:'qbtest'
$CONSOLE:ONLY
TestTiming 0
TgRecord

Test "an address that is not https is refused"
    TgSetWebhook "http://bot.example.com/", "abc"
    ExpectEqual TgOk, 0
    ExpectText TgError, "a webhook needs an address that starts with https://"
Test "a secret Telegram does not take is refused, and not shown"
    TgSetWebhook "https://bot.example.com/", "a b"
    ExpectEqual TgOk, 0
    ExpectText TgError, "a webhook secret is 1 to 256 letters, digits, _ and -"
    TgSetWebhook "https://bot.example.com/", STRING$(257, "a")
    ExpectEqual TgOk, 0
Test "too many connections and a certificate that is not there"
    TgSetWebhook "https://bot.example.com/", "abc", 0, "", 101
    ExpectText TgError, "a webhook takes 1 to 100 connections"
    TgSetWebhook "https://bot.example.com/", "abc", 0, "no.pem"
    ExpectText TgError, "there is no file no.pem"
    ExpectEqual TgRecorded, 0, "requests"
Test "every field goes along"
    TgAllowUpdates "message callback_query"
    TgSetWebhook "https://bot.example.com/tg", STRING$(256, "a"), -1, "", 100
    ExpectEqual TgOk, -1
    ExpectText TgRecordedName(1), "setWebhook"
    ExpectText TgRecordedField(1, "url"), "https://bot.example.com/tg"
    ExpectText TgRecordedField(1, "secret_token"), STRING$(256, "a")
    ExpectText TgRecordedField(1, "max_connections"), "100"
    ExpectText TgRecordedField(1, "drop_pending_updates"), "true"
    ExpectText TgRecordedField(1, "allowed_updates[1]"), "callback_query"
Test "without a secret the last one is used"
    TgSetWebhook "https://bot.example.com/tg"
    ExpectText TgRecordedField(2, "secret_token"), STRING$(256, "a")
Test "without any secret a random one is made"
    TgWebhookSecret ""
    TgSetWebhook "https://bot.example.com/tg"
    ExpectEqual LEN(TgRecordedField(3, "secret_token")), 43
Test "a Bot API server of your own takes http"
    TgApiBase "http://127.0.0.1:8081"
    TgSetWebhook "http://127.0.0.1:8080/telegram", "abc", 0, "", 5000
    ExpectEqual TgOk, -1
    TgApiBase "https://api.telegram.org"
Test "a certificate is uploaded"
    OPEN "own.pem" FOR OUTPUT AS #1: PRINT #1, "PUBLIC KEY": CLOSE #1
    TgSetWebhook "https://bot.example.com/tg", "abc", 0, "own.pem"
    KILL "own.pem"
    ExpectContains TgRecordedHeaders(5), "multipart/form-data"
    ExpectContains TgRecordedBody(5), "name=" + CHR$(34) + "certificate" + CHR$(34) + "; filename=" + CHR$(34) + "own.pem" + CHR$(34)
    ExpectContains TgRecordedBody(5), "PUBLIC KEY"
Test "the loop of the webhook takes fake updates and ends"
    TgFakeMessage "42", "/a"
    TgFakeMessage "42", "/b"
    got$ = ""
    DO WHILE TgWebhookPoll
        got$ = got$ + TgCommandName + " "
    LOOP
    ExpectText got$, "a b "
Test "a file from memory is uploaded with its name"
    b$ = "PNG" + CHR$(0) + CHR$(255) + CHR$(13) + CHR$(10) + "end"
    TgSendPhoto "42", TgMakeFile("one.png", b$), "One"
    ExpectEqual TgOk, -1
    r$ = TgRecordedBody(TgRecorded)
    ExpectContains r$, "filename=" + CHR$(34) + "one.png" + CHR$(34)
    ExpectContains r$, CHR$(13) + CHR$(10) + CHR$(13) + CHR$(10) + b$ + CHR$(13) + CHR$(10) + "--"
Test "an album of files from memory"
    TgAlbum "photo", TgMakeFile("a.png", "AAA")
    TgAlbum "photo", TgMakeFile("", "BBB")
    TgSendAlbum "42"
    ExpectEqual TgOk, -1
    r$ = TgRecordedBody(TgRecorded)
    ExpectContains r$, "attach://"
    ExpectContains r$, "AAA"
    ExpectContains r$, "filename=" + CHR$(34) + "file" + CHR$(34)
Test "a file without bytes is not sent"
    n = TgRecorded
    TgSendDocument "42", TgMakeFile("empty.txt", "")
    ExpectText TgError, "no bytes for empty.txt"
    ExpectEqual TgRecorded, n
TestDone
