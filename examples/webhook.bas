' The bot of echo.bas, called by Telegram: a webhook on webnest. Telegram needs
' an https address, so a web server with a certificate stands in front and
' passes /telegram on to port 8080. With Caddy that is one line:
'   caddy reverse-proxy --from bot.example.com --to localhost:8080
'   set TELEGRAM_TOKEN=123456:ABC...
'   set BOT_URL=https://bot.example.com/telegram
'   qb run examples/webhook.bas
' To go back to TgPoll: TgDeleteWebhook.
'$IMPORT:'telegram_webhook'
'$IMPORT:'sys'
$CONSOLE:ONLY

IF Sys_Env("TELEGRAM_TOKEN") = "" OR Sys_Env("BOT_URL") = "" THEN PRINT "Set TELEGRAM_TOKEN and BOT_URL first.": SYSTEM 1
TgToken Sys_Env("TELEGRAM_TOKEN")
TgSetWebhook Sys_Env("BOT_URL")
IF NOT TgOk THEN PRINT "The webhook was not set: "; TgError: SYSTEM 1
Web 8080
PRINT "The bot and its page are on. Ctrl+C ends them."

DO WHILE WebOpen
    IF TgWebhookRequest THEN
        IF TgCommand("start") THEN
            TgReply "Hello, " + TgFirstName + "! Send me something."
        ELSEIF TgText <> "" THEN
            TgReply TgText
        END IF
    END IF
    IF Route("GET", "/") THEN ReplyPage "My bot", "<h1>My bot</h1><p>It is awake.</p>"
LOOP
