' A bot that answers /start, /help and /roll and says back everything else.
'   set TELEGRAM_TOKEN=123456:ABC...        (the token BotFather gave you)
'   qb run examples/echo.bas
'$IMPORT:'telegram'
'$IMPORT:'sys'
$CONSOLE:ONLY

TgToken Sys_Env("TELEGRAM_TOKEN")
IF Sys_Env("TELEGRAM_TOKEN") = "" THEN PRINT "Set TELEGRAM_TOKEN first.": SYSTEM 1
TgSetCommands "start=Say hello|help=What I can do|roll=Roll a die"
RANDOMIZE TIMER
PRINT "The bot is on. Ctrl+C ends it."

DO WHILE TgPoll
    PRINT TgFirstName; ": "; TgText
    IF TgCommand("start") THEN
        TgReply "Hello, " + TgFirstName + "! Send me anything and I send it back."
    ELSEIF TgCommand("help") THEN
        TgReply "/roll rolls a die. Anything else comes back to you."
    ELSEIF TgCommand("roll") THEN
        TgReply "You rolled" + STR$(INT(RND * 6) + 1) + "."
    ELSEIF TgPhoto <> "" THEN
        TgSendPhoto TgChat, TgPhoto, "Nice picture!"
    ELSEIF TgText <> "" THEN
        TgReply TgText
    END IF
LOOP
