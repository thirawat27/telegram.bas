' A helper for a group: it welcomes new members, answers in the topic it was
' asked in, makes polls, and lets administrators mute and pin by answering a
' message with /mute 10 (minutes) or /pin. The bot must be an administrator.
' @your_bot words, in any chat, offers the words in other shapes (turn on
' inline mode in @BotFather).
'   set TELEGRAM_TOKEN=123456:ABC...
'   qb run examples/group.bas
'$IMPORT:'telegram_admin'
'$IMPORT:'telegram_inline'
'$IMPORT:'sys'
$CONSOLE:ONLY

TgToken Sys_Env("TELEGRAM_TOKEN")
IF Sys_Env("TELEGRAM_TOKEN") = "" THEN PRINT "Set TELEGRAM_TOKEN first.": SYSTEM 1
TgSetCommands "poll=Ask the group", "all_group_chats"
TgSetCommands "poll=Ask the group|mute=Mute for some minutes|pin=Pin a message", "all_chat_administrators"
TgMaxWait 60 ' do not stand still for long when Telegram says "too many"
PRINT "The bot is on. Ctrl+C ends it."

DO WHILE TgPoll
    IF TgContent = "new_chat_members" THEN
        FOR i = 1 TO TgNewMembers
            TgSilent
            TgThread TgThreadId
            TgReply "Welcome, " + TgNewMember(i) + "!"
        NEXT
    ELSEIF TgCommand("poll") THEN
        ' /poll Lunch?|Rice|Noodles
        p = INSTR(TgArgs, "|")
        TgThread TgThreadId
        IF p THEN TgSendPoll TgChat, LEFT$(TgArgs, p - 1), MID$(TgArgs, p + 1) ELSE TgReply "/poll Question|One|Two"
    ELSEIF TgCommand("mute") OR TgCommand("pin") THEN
        IF TgReplyId = "" THEN
            TgReply "Answer a message with this command."
        ELSEIF TgIsAdmin(TgChat, TgFrom) THEN
            minutes& = VAL(TgArgs)
            IF minutes& < 1 OR minutes& > 1440 THEN minutes& = 10
            IF TgCommand("mute") THEN TgRestrict TgChat, TgReplyFrom, "", minutes& * 60 ELSE TgPin TgChat, TgReplyId, -1
            IF NOT TgOk THEN TgReply "That did not work: " + TgError
        END IF
    ELSEIF TgKind = "inline_query" THEN
        IF TgQuery <> "" THEN
            TgInlineArticle "upper", UCASE$(TgQuery), UCASE$(TgQuery)
            TgParseMode "HTML"
            TgInlineArticle "code", "As code", "<code>" + TgHtml(TgQuery) + "</code>"
            TgParseMode ""
        END IF
        TgAnswerInline
    END IF
LOOP
