'===============================================================================
' telegram_webhook ('$IMPORT:'telegram_webhook')
'===============================================================================
' A Telegram bot that Telegram calls (a webhook), on a webnest server. All of
' telegram comes with it; only the loop is another one:
'
'   '$IMPORT:'telegram_webhook'
'   TgToken Sys_Env("TELEGRAM_TOKEN")
'   TgWebhookStart 8080
'   TgSetWebhook "https://bot.example.com/telegram"
'   DO WHILE TgWebhookPoll
'       IF TgCommand("start") THEN TgReply "Hello, " + TgFirstName + "!"
'   LOOP
'
' Telegram sends to https addresses only, on the ports 443, 80, 88 and 8443.
' webnest speaks http, so a web server with a certificate (Caddy, nginx, a
' tunnel) stands in front and passes the requests on to the port of the bot.
'
' Every request must have the secret of TgSetWebhook in its header; others are
' refused. A program that has a web site too uses TgWebhookRequest in the loop
' of webnest.
'
' Names that start with tg are the module's own and may change.
'===============================================================================

'$IMPORT:'telegram'
'$IMPORT:'webnest'

CONST tggHkMaxSeen = 256 ' update ids remembered

' the server of TgWebhookStart, the secret, requests refused, the wait after a
' failure
DIM SHARED tggHkOpen AS LONG, tggHkPath AS STRING, tggHkSecret AS STRING, tggHkTold AS LONG
DIM SHARED tggHkBad AS LONG, tggHkPause AS DOUBLE

' the ids of the last updates: Telegram sends one again when it got no answer
DIM SHARED tggHkSeen(1 TO 256) AS STRING, tggHkSeenAt AS LONG

tggHkPath = "/telegram"

' Starts the web server on port, for requests to path. Other paths are answered
' 404. The server prints no line for each request; WebQuiet 0 turns them on.
SUB TgWebhookStart (port AS LONG, OPTIONAL path AS STRING = "/telegram")
    tggHkPath = path
    IF LEFT$(tggHkPath, 1) <> "/" THEN tggHkPath = "/" + tggHkPath
    WebQuiet
    Web port
    tggHkOpen = -1
END SUB

' Tells Telegram to send the updates to url (setWebhook); TgPoll does not work
' until TgDeleteWebhook. secret is 1 to 256 letters, digits, _ and -; without it
' the one of TgWebhookSecret is used, or a new random one. dropAll -1 forgets the
' updates that wait. certificate is the file of your own public key, when the
' certificate is self-signed. connections is how many requests may come at the
' same time (Telegram's default is 40); updates come in the order in which their
' requests arrived. TgAllowUpdates counts here too. TgOk tells whether it worked.
SUB TgSetWebhook (url AS STRING, OPTIONAL secret AS STRING = "", OPTIONAL dropAll AS LONG = 0, OPTIONAL certificate AS STRING = "", OPTIONAL connections AS LONG = 0)
    DIM s AS STRING
    ' a Bot API server of your own takes http and more connections
    IF LCASE$(LEFT$(url, 8)) <> "https://" AND (tggBase = "https://api.telegram.org" OR LCASE$(LEFT$(url, 7)) <> "http://") THEN tgFail "a webhook needs an address that starts with https://": EXIT SUB
    IF connections < 0 OR (connections > 100 AND tggBase = "https://api.telegram.org") THEN tgFail "a webhook takes 1 to 100 connections": EXIT SUB
    s = secret
    IF s = "" THEN s = tggHkSecret
    IF s = "" THEN s = RandomToken$
    IF NOT tgSecretOk(s) THEN tgFail "a webhook secret is 1 to 256 letters, digits, _ and -": EXIT SUB
    tggFldN = 0
    tgAddText "url", url
    IF certificate <> "" THEN
        IF NOT _FILEEXISTS(certificate) THEN tgFail "there is no file " + certificate: EXIT SUB
        tgAddFile "certificate", certificate
        IF tggFldN < 2 THEN tggWrong = "": tgFail "cannot read " + certificate: EXIT SUB
    END IF
    IF connections THEN tgAddJson "max_connections", LTRIM$(STR$(connections))
    IF tggAllow <> "" THEN tgAddJson "allowed_updates", tggAllow
    IF dropAll THEN tgAddJson "drop_pending_updates", "true"
    tgAddText "secret_token", s
    tgSendFields "setWebhook"
    IF tggOk THEN tggHkSecret = s
END SUB

' The secret of a webhook that was set by another program. A program that calls
' TgSetWebhook does not need this.
SUB TgWebhookSecret (secret AS STRING)
    tggHkSecret = secret
END SUB

' Waits for the next update and gives -1 when it is there; 0 once TgStop was
' called. The loop of a bot with TgWebhookStart:
'   DO WHILE TgWebhookPoll ... LOOP
' In record mode without a server it gives 0 when no fake update is left.
FUNCTION TgWebhookPoll%
    TgWebhookPoll% = 0
    DO
        IF TgWebhookCheck THEN TgWebhookPoll% = -1: EXIT FUNCTION
        IF tggStop THEN EXIT FUNCTION
        IF NOT tggHkOpen THEN
            IF NOT tggRec THEN PRINT "telegram: no webhook server (TgWebhookStart port)"
            EXIT FUNCTION
        END IF
        _DELAY 0.002
    LOOP
END FUNCTION

' Like TgWebhookPoll but never waits: -1 when an update is there now, else 0.
' For a program that does something else too, such as the jobs of clockwork.
FUNCTION TgWebhookCheck%
    DIM i AS LONG
    TgWebhookCheck% = 0
    IF tgNext THEN TgWebhookCheck% = -1: EXIT FUNCTION
    IF tggStop THEN
        IF tggHkOpen THEN WebClose: tggHkOpen = 0
        EXIT FUNCTION
    END IF
    IF tggHkOpen OR tggRec THEN
        IF tgPauseLeft > 0 THEN EXIT FUNCTION
        IF NOT tgStart(tggHkPause) THEN EXIT FUNCTION
    END IF
    ' record mode: TgFakeMessage and the others
    FOR i = 1 TO tggFakeUpN
        tgQueue tggFakeUp(i)
    NEXT
    tggFakeUpN = 0
    IF tggQAt >= tggQN AND tggHkOpen <> 0 THEN
        IF WebPoll THEN
            IF Route("POST", tggHkPath) THEN tgTakeWebhook
        END IF
    END IF
    IF tgNext THEN TgWebhookCheck% = -1
END FUNCTION

' For a web site and a bot in one program, in the loop of webnest: -1 when this
' web request is an update for the bot. The request is answered already.
'   DO WHILE WebOpen
'       IF TgWebhookRequest THEN ... the commands ...
'       IF Route("GET", "/") THEN ReplyHtml "<h1>Hello</h1>"
'   LOOP
' Answer a button press with TgAnswer here: the turn ends with the next request.
FUNCTION TgWebhookRequest% (OPTIONAL path AS STRING = "/telegram")
    TgWebhookRequest% = 0
    IF Route("POST", path) THEN
        ' no name of the bot yet, or it stops: Telegram sends the update again
        IF tggStop THEN
            ReplyStatus 503, "the bot stops"
        ELSEIF tgStart(tggHkPause) THEN
            tgTakeWebhook
        ELSE
            ReplyStatus 503, "try again"
        END IF
    END IF
    IF tgNext THEN TgWebhookRequest% = -1
END FUNCTION

' How many requests were refused because the secret was not right.
FUNCTION TgWebhookRefused&
    TgWebhookRefused& = tggHkBad
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

' The web request to the webhook: checks the secret, answers, and puts the
' update in the queue. Telegram sends an update again after any answer but 2xx.
SUB tgTakeWebhook
    DIM body AS STRING, id AS STRING, h AS INTEGER, i AS LONG
    IF tggHkSecret = "" THEN
        IF NOT tggHkTold THEN PRINT "telegram: no webhook secret (TgSetWebhook url$ or TgWebhookSecret secret$): requests are refused": tggHkTold = -1
        ReplyStatus 500, "no secret"
        EXIT SUB
    END IF
    IF NOT SafeEqual(RequestHeader("X-Telegram-Bot-Api-Secret-Token"), tggHkSecret) THEN
        tggHkBad = tggHkBad + 1
        ReplyStatus 401, "wrong secret"
        EXIT SUB
    END IF
    body = RequestBody
    h = Json_Parse(body)
    IF h = 0 THEN
        ' no room for its values in this program now: later perhaps. Else it
        ' would come again and again
        IF NOT tgJsonRoom THEN ReplyStatus 503, "try again": EXIT SUB
        PRINT "telegram: an update cannot be read and is skipped"
        Reply "skipped"
        EXIT SUB
    END IF
    id = Json_Str(h, "update_id")
    IF NOT tgIsInt(id) THEN Json_Free h: ReplyStatus 400, "no update": EXIT SUB
    Reply "ok"
    FOR i = 1 TO tggHkMaxSeen
        IF tggHkSeen(i) = id THEN Json_Free h: EXIT SUB
    NEXT
    tggHkSeenAt = (tggHkSeenAt MOD tggHkMaxSeen) + 1
    tggHkSeen(tggHkSeenAt) = id
    IF tggQAt >= tggQN THEN tggAhead = h ELSE Json_Free h
    tgQueue body
END SUB

' -1 when secret is one Telegram takes.
FUNCTION tgSecretOk% (secret AS STRING)
    DIM i AS LONG
    tgSecretOk% = 0
    IF LEN(secret) < 1 OR LEN(secret) > 256 THEN EXIT FUNCTION
    FOR i = 1 TO LEN(secret)
        SELECT CASE ASC(secret, i)
            CASE 48 TO 57, 65 TO 90, 97 TO 122, 45, 95
            CASE ELSE: EXIT FUNCTION
        END SELECT
    NEXT
    tgSecretOk% = -1
END FUNCTION
