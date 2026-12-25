'===============================================================================
' telegram ('$IMPORT:'telegram')
'===============================================================================
' Telegram bots as plain BASIC statements, on the Telegram Bot API:
'
'   '$IMPORT:'telegram'
'   TgToken Sys_Env("TELEGRAM_TOKEN")
'   DO WHILE TgPoll
'       IF TgCommand("start") THEN TgReply "Hello, " + TgFirstName + "!"
'       IF TgCommand("menu") THEN
'           TgButton "Yes", "yes": TgButton "No", "no"
'           TgReply "Are you sure?"
'       END IF
'       IF TgCallback("yes") THEN TgAnswer "Done": TgEdit TgChat, TgMessageId, "Yes it is."
'   LOOP
'
' TgPoll waits for the next update (long polling with getUpdates) and gives
' -1; the loop runs once for every update. There are no callbacks, no
' threads and no web server: the bot asks Telegram, so it works behind any
' router or firewall. ('$IMPORT:'telegram_webhook' is the other way: Telegram
' calls the bot.)
'
' TgSendVideo, TgSendAlbum, TgSendPoll, ... send every kind of message; TgContent
' and TgFile tell what came. TgReplyTo, TgThread, TgSilent, ... set up the next
' message, as the buttons do. TgStep and TgValue hold a conversation, and
' TgKeepState keeps it when the bot is started again. docs/reference.md has the
' whole list. '$IMPORT:'telegram_admin' (groups and their members) and
' '$IMPORT:'telegram_inline' (inline mode) have more.
'
' TgRecord turns the network off: every request is kept (TgRecorded...) and
' answered by TgFakeReply, TgFakeMessage or TgFakeUpdate. Tests and demos
' run without a token and without Telegram.
'
' Names that start with tg are the module's own and may change.
'===============================================================================

'$IMPORT:'http'
'$IMPORT:'json'
'$IMPORT:'datetime'
'$IMPORT:'webnest_kit'

CONST tggMaxQueue = 128 ' updates kept from one getUpdates answer
CONST tggMaxRec = 512 ' requests kept in record mode

' the bot: token, API address, long polling, stop, the bot's own username
DIM SHARED tggToken AS STRING, tggBase AS STRING, tggWait AS LONG, tggStop AS LONG
DIM SHARED tggStarted AS LONG, tggUser AS STRING, tggLastCheck AS DOUBLE, tggOffset AS DOUBLE
DIM SHARED tggPauseFrom AS DOUBLE, tggPause AS DOUBLE ' after a failure: when, and how long to wait

' the updates of the last getUpdates answer: tggQAt of tggQN are done, and
' tggAhead is the next one when it is parsed already
DIM SHARED tggQN AS LONG, tggQAt AS LONG, tggQ(1 TO 128) AS STRING, tggAhead AS INTEGER

' the update of this turn, and what many bots ask for again and again in it
DIM SHARED tggUpd AS STRING, tggCur AS INTEGER, tggKind AS STRING, tggMsg AS STRING
DIM SHARED tggAnswered AS LONG, tggCommand AS STRING, tggData AS STRING, tggWho AS STRING

' the last answer of the API
DIM SHARED tggOk AS LONG, tggError AS STRING, tggStatus AS LONG, tggAnswer AS STRING, tggSentId AS STRING
DIM SHARED tggAnsJson AS INTEGER, tggAnsNo AS LONG ' that answer parsed (tgAnswerJson), and its number

' what the next message carries: parse mode, buttons, keyboard
DIM SHARED tggParse AS STRING, tggRows AS STRING, tggRow AS STRING, tggKbKind AS LONG
DIM SHARED tggKbOnce AS LONG, tggKbPersist AS LONG, tggKbSelect AS LONG, tggKbFull AS LONG, tggKbHint AS STRING, tggStyle AS STRING

' what else goes with the next message: topic, silent, protected, reply, link
' preview, spoiler, caption above, fields of TgWith, and what was wrong in them
DIM SHARED tggThread AS STRING, tggSilent AS LONG, tggProtect AS LONG, tggReplyTo AS STRING, tggPreview AS STRING
DIM SHARED tggSpoiler AS LONG, tggAbove AS LONG, tggWrong AS STRING
DIM SHARED tggWithN AS LONG, tggWithName(1 TO 16) AS STRING, tggWithVal(1 TO 16) AS STRING, tggWithKind(1 TO 16) AS LONG

' the fields of the request being made; kind 0 is JSON, 1 text, 2 the bytes of a
' file, 3 a file on the disk (tggFldVal is its path); tggFldFile is the file's name
DIM SHARED tggFldN AS LONG, tggFldName(1 TO 48) AS STRING, tggFldVal(1 TO 48) AS STRING, tggFldKind(1 TO 48) AS LONG
DIM SHARED tggFldFile(1 TO 48) AS STRING, tggFldSize(1 TO 48) AS LONG

' the album being made
DIM SHARED tggAlbN AS LONG, tggAlbKind(1 TO 10) AS STRING, tggAlbFile(1 TO 10) AS STRING, tggAlbCap(1 TO 10) AS STRING

' more of the last answer: every message id, retry_after, where a group moved
DIM SHARED tggSentIds AS STRING, tggRetry AS DOUBLE, tggMoved AS STRING, tggMaxWait AS LONG, tggAllow AS STRING

' the steps and values of the chats, oldest first, and the file that keeps them
CONST tggMaxNotes = 10000 ' values kept for all chats together
' (a place with the key "" is free; tggNoteHead and tggNoteNext chain the notes of a user)
DIM SHARED tggNoteN AS LONG, tggNoteLive AS LONG, tggNoteHead(0 TO 1023) AS LONG
REDIM SHARED tggNoteKey(1 TO 32) AS STRING, tggNoteName(1 TO 32) AS STRING, tggNoteVal(1 TO 32) AS STRING
REDIM SHARED tggNoteNext(1 TO 32) AS LONG
DIM SHARED tggKeepFile AS STRING, tggKeepRead AS LONG, tggKeepNew AS LONG, tggKeepOffset AS DOUBLE
DIM SHARED tggKeepLog AS STRING, tggKeepMore AS LONG ' the changes of this turn, and the bytes of earlier ones at the end of the file

' record mode: the requests, the answers to give, the updates to give
DIM SHARED tggRec AS LONG, tggRecN AS LONG
DIM SHARED tggRecMethod(1 TO 512) AS STRING, tggRecUrl(1 TO 512) AS STRING
DIM SHARED tggRecHead(1 TO 512) AS STRING, tggRecBody(1 TO 512) AS STRING
DIM SHARED tggFakeN AS LONG, tggFake(1 TO 128) AS STRING, tggFakeSt(1 TO 128) AS LONG
DIM SHARED tggFakeUpN AS LONG, tggFakeUp(1 TO 128) AS STRING, tggFakeSeq AS LONG
DIM SHARED tggFakeRich AS LONG, tggFakeFile AS STRING

' what the files of TgMakeFile start with
DIM SHARED tggMade AS STRING

tggBase = "https://api.telegram.org"
tggWait = 25
tggMaxWait = -1
tggFakeFile = "fake file"
tggMade = CHR$(0) + "made" + CHR$(0)

'-------------------------------------------------------------------------------
' The bot
'-------------------------------------------------------------------------------

' The token BotFather gave the bot (123456:ABC-...). Keep it out of the
' source: TgToken Sys_Env("TELEGRAM_TOKEN").
SUB TgToken (token AS STRING)
    tggToken = token
END SUB

' Where the Bot API is: "https://api.telegram.org" (the default), or a Bot
' API server of your own, or a fake one in a test.
SUB TgApiBase (url AS STRING)
    tggBase = url
    DO WHILE RIGHT$(tggBase, 1) = "/"
        tggBase = LEFT$(tggBase, LEN(tggBase) - 1)
    LOOP
END SUB

' How long one getUpdates call may wait for an update, in seconds (default
' 25; 0 asks and comes back at once).
SUB TgWait (seconds AS LONG)
    tggWait = seconds
    IF tggWait < 0 THEN tggWait = 0
    IF tggWait > 50 THEN tggWait = 50
END SUB

' Which kinds of update Telegram sends: "message callback_query
' message_reaction". "" is Telegram's own choice again: all but "chat_member",
' "message_reaction" and "message_reaction_count". Telegram remembers it.
SUB TgAllowUpdates (list AS STRING)
    DIM rest AS STRING, one AS STRING, r AS STRING
    rest = list
    DO WHILE rest <> ""
        one = LCASE$(tgTakeWord$(rest))
        IF one <> "" THEN
            IF r <> "" THEN r = r + ","
            r = r + wnJsonText$(one)
        END IF
    LOOP
    tggAllow = "[" + r + "]"
END SUB

' Waits for the next update and gives -1 when it is there; 0 once TgStop was
' called. The loop of a bot:
'   DO WHILE TgPoll ... LOOP
' In record mode it gives 0 when no fake update is left.
FUNCTION TgPoll%
    DIM w AS DOUBLE
    DO
        IF tgNext THEN TgPoll% = -1: EXIT FUNCTION
        IF tggStop THEN tgConfirm: TgPoll% = 0: EXIT FUNCTION
        IF tggRec THEN
            IF tggFakeUpN = 0 THEN TgPoll% = 0: EXIT FUNCTION
        END IF
        w = tgPauseLeft
        IF w > 0 THEN tgSleep w
        tgFetch tggWait
    LOOP
END FUNCTION

' Like TgPoll but never waits long: -1 when an update is there now, else 0.
' It asks Telegram at most once a second, and after a failure not before its
' wait is over. For a program that does something else too:
'   DO
'       IF TgCheck THEN ... the commands ...
'       IF ClockPoll THEN ... the jobs ...
'   LOOP
FUNCTION TgCheck%
    DIM t AS DOUBLE
    TgCheck% = 0
    IF tgNext THEN TgCheck% = -1: EXIT FUNCTION
    IF tggStop THEN tgConfirm: EXIT FUNCTION
    t = TIMER
    IF NOT tggRec AND tggStarted THEN
        IF t >= tggLastCheck AND t - tggLastCheck < 1 THEN EXIT FUNCTION
    END IF
    IF tgPauseLeft > 0 THEN EXIT FUNCTION
    tggLastCheck = t
    tgFetch 0
    IF tgNext THEN TgCheck% = -1
END FUNCTION

' Ends the loop: TgPoll gives 0 after this turn. Telegram is told which
' updates were handled, so they do not come again when the bot restarts.
SUB TgStop
    tggStop = -1
END SUB

' The bot's own username (without @), from getMe; known after the first
' TgPoll or TgCheck.
FUNCTION TgBotName$
    TgBotName$ = tggUser
END FUNCTION

'-------------------------------------------------------------------------------
' The update of this turn
'-------------------------------------------------------------------------------

' What came: "message", "edited_message", "callback_query", "channel_post",
' "edited_channel_post", "my_chat_member", ... (the name in the Bot API).
FUNCTION TgKind$
    TgKind$ = tggKind
END FUNCTION

' The text of the message (or the caption of a photo or file); "" for a
' button press.
FUNCTION TgText$
    DIM t AS STRING
    IF tggMsg = "" OR tggKind = "callback_query" THEN EXIT FUNCTION
    t = tgGet(tggMsg + ".text")
    IF t = "" THEN t = tgGet(tggMsg + ".caption")
    TgText$ = t
END FUNCTION

' The chat to answer in (a number as text; also for a button press).
FUNCTION TgChat$
    IF tggMsg <> "" THEN TgChat$ = tgGet(tggMsg + ".chat.id")
END FUNCTION

' "private", "group", "supergroup" or "channel".
FUNCTION TgChatType$
    IF tggMsg <> "" THEN TgChatType$ = tgGet(tggMsg + ".chat.type")
END FUNCTION

' The id of the message (for a button press: the message with the button).
FUNCTION TgMessageId$
    IF tggMsg <> "" THEN TgMessageId$ = tgGet(tggMsg + ".message_id")
END FUNCTION

' The id of the user who sent it or pressed the button.
FUNCTION TgFrom$
    TgFrom$ = tgGet(tgWho$ + ".id")
END FUNCTION

' The first name of that user.
FUNCTION TgFirstName$
    TgFirstName$ = tgGet(tgWho$ + ".first_name")
END FUNCTION

' The @username of that user, without @ ("" when the user has none).
FUNCTION TgUserName$
    TgUserName$ = tgGet(tgWho$ + ".username")
END FUNCTION

' -1 when the message is the command /name: "/start", "/start@this_bot" or
' "/start something". Letters may be in any case. A command for another bot
' ("/start@other_bot") is not one.
'   IF TgCommand("start") THEN TgReply "Welcome!"
FUNCTION TgCommand% (cmdName AS STRING)
    DIM want AS STRING
    TgCommand% = 0
    want = LCASE$(cmdName)
    IF LEFT$(want, 1) = "/" THEN want = MID$(want, 2)
    IF want <> "" AND tggCommand = want THEN TgCommand% = -1
END FUNCTION

' The command without / and @bot, in lower case ("" when the message is not
' a command).
FUNCTION TgCommandName$
    TgCommandName$ = tggCommand
END FUNCTION

' The text after the command: "/say hello there" gives "hello there" ("" when
' the message is not a command).
FUNCTION TgArgs$
    DIM t AS STRING, p AS LONG
    IF TgCommandName$ = "" THEN EXIT FUNCTION
    t = TgText$
    p = tgWordEnd(t)
    IF p = 0 THEN EXIT FUNCTION
    TgArgs$ = tgTrim$(MID$(t, p))
END FUNCTION

' -1 when this turn is a press of an inline button whose data is data$
' ("" takes any button).
FUNCTION TgCallback% (cbData AS STRING)
    TgCallback% = 0
    IF tggKind <> "callback_query" THEN EXIT FUNCTION
    IF cbData = "" OR tggData = cbData THEN TgCallback% = -1
END FUNCTION

' The data of the pressed button ("" when this turn is not a button press).
FUNCTION TgData$
    TgData$ = tggData
END FUNCTION

' The file_id of the largest size of a photo in the message ("" when none).
FUNCTION TgPhoto$
    DIM n AS LONG
    IF tggMsg = "" OR tggKind = "callback_query" THEN EXIT FUNCTION
    n = Json_Count(tggCur, tggMsg + ".photo")
    IF n > 0 THEN TgPhoto$ = tgGet(tggMsg + ".photo[" + LTRIM$(STR$(n - 1)) + "].file_id")
END FUNCTION

' The file_id of a file (document) in the message ("" when none).
FUNCTION TgDocument$
    IF tggMsg = "" OR tggKind = "callback_query" THEN EXIT FUNCTION
    TgDocument$ = tgGet(tggMsg + ".document.file_id")
END FUNCTION

' The name of that file.
FUNCTION TgDocumentName$
    IF tggMsg = "" OR tggKind = "callback_query" THEN EXIT FUNCTION
    TgDocumentName$ = tgGet(tggMsg + ".document.file_name")
END FUNCTION

' The chat of an update of any kind: also for "my_chat_member",
' "chat_join_request", "message_reaction", ... where TgChat gives "".
FUNCTION TgEventChat$
    IF tggMsg <> "" THEN TgEventChat$ = TgChat$: EXIT FUNCTION
    IF tggKind <> "" THEN TgEventChat$ = tgGet(tggKind + ".chat.id")
END FUNCTION

' The title of the chat ("" for a private chat).
FUNCTION TgChatTitle$
    IF tggMsg <> "" THEN TgChatTitle$ = tgGet(tggMsg + ".chat.title"): EXIT FUNCTION
    IF tggKind <> "" THEN TgChatTitle$ = tgGet(tggKind + ".chat.title")
END FUNCTION

' The last name of the user ("" when there is none).
FUNCTION TgLastName$
    TgLastName$ = tgGet(tgWho$ + ".last_name")
END FUNCTION

' The language of the user's Telegram ("th", "en-US"; may be "").
FUNCTION TgLanguage$
    TgLanguage$ = tgGet(tgWho$ + ".language_code")
END FUNCTION

' When the message was sent: seconds since 1970 (UTC); 0 when unknown.
FUNCTION TgDate#
    IF tggMsg <> "" THEN TgDate# = VAL(tgGet(tggMsg + ".date")): EXIT FUNCTION
    IF tggKind <> "" THEN TgDate# = VAL(tgGet(tggKind + ".date"))
END FUNCTION

' Any field of the message of this turn, in whatever kind of update it came:
' TgMessage("dice.value"), TgMessage("forward_origin.type"). For a button
' press it is the message with the button.
FUNCTION TgMessage$ (path AS STRING)
    IF tggMsg <> "" THEN TgMessage$ = tgGet(tggMsg + "." + path)
END FUNCTION

' What the message is: "text", "photo", "audio", "voice", "video",
' "video_note", "animation", "sticker", "document", "location", "venue",
' "contact", "poll", "dice", "new_chat_members", "successful_payment", ...
' (the name of the field in the Bot API); "other" for the rest, "" when this
' turn has no message or is a button press.
FUNCTION TgContent$
    DIM list AS STRING, one AS STRING, i AS LONG, p AS LONG, first AS LONG
    IF tggMsg = "" OR tggKind = "callback_query" THEN EXIT FUNCTION
    ' the first one in this list counts: a venue has a location too, an animation
    ' a document, a live photo a photo
    list = " text live_photo photo animation audio document sticker story video video_note voice paid_media contact dice game poll venue location "
    list = list + "new_chat_members left_chat_member new_chat_title new_chat_photo delete_chat_photo group_chat_created pinned_message "
    list = list + "migrate_to_chat_id migrate_from_chat_id successful_payment refunded_payment invoice users_shared chat_shared web_app_data "
    list = list + "write_access_allowed forum_topic_created forum_topic_edited forum_topic_closed forum_topic_reopened checklist rich_message widget "
    TgContent$ = "other"
    first = LEN(list)
    FOR i = 0 TO Json_Count(tggCur, tggMsg) - 1
        one = Json_Key(tggCur, i, tggMsg)
        p = INSTR(list, " " + one + " ")
        IF p > 0 AND p < first THEN first = p: TgContent$ = one
    NEXT
END FUNCTION

' The file_id of the photo, document, audio, voice, video, video note,
' animation or sticker in the message ("" when it has none).
FUNCTION TgFile$
    DIM k AS STRING
    k = TgContent$
    IF k = "photo" THEN TgFile$ = TgPhoto$: EXIT FUNCTION
    IF tgIsFileKind(k) THEN TgFile$ = tgGet(tggMsg + "." + k + ".file_id")
END FUNCTION

' The name of that file ("" when Telegram gives none).
FUNCTION TgFileName$
    DIM k AS STRING
    k = TgContent$
    IF tgIsFileKind(k) THEN TgFileName$ = tgGet(tggMsg + "." + k + ".file_name")
END FUNCTION

' The size of that file in bytes (0 when Telegram does not say).
FUNCTION TgFileSize#
    DIM k AS STRING, n AS LONG
    k = TgContent$
    IF k = "photo" THEN
        n = Json_Count(tggCur, tggMsg + ".photo")
        TgFileSize# = VAL(tgGet(tggMsg + ".photo[" + LTRIM$(STR$(n - 1)) + "].file_size"))
    ELSEIF tgIsFileKind(k) THEN
        TgFileSize# = VAL(tgGet(tggMsg + "." + k + ".file_size"))
    END IF
END FUNCTION

' Where a location or venue is (TgContent says whether there is one), or the
' user of an inline query when the bot asks for that.
FUNCTION TgLatitude#
    IF tggMsg <> "" THEN TgLatitude# = VAL(tgGet(tggMsg + ".location.latitude")) ELSE TgLatitude# = VAL(tgGet(tggKind + ".location.latitude"))
END FUNCTION

FUNCTION TgLongitude#
    IF tggMsg <> "" THEN TgLongitude# = VAL(tgGet(tggMsg + ".location.longitude")) ELSE TgLongitude# = VAL(tgGet(tggKind + ".location.longitude"))
END FUNCTION

' The phone number of a contact, as TgContactKey sends it. Compare
' TgMessage("contact.user_id") with TgFrom to know that it is the user's own.
FUNCTION TgPhone$
    TgPhone$ = TgMessage$("contact.phone_number")
END FUNCTION

' The topic (message thread) of the message ("" when it is in none).
FUNCTION TgThreadId$
    TgThreadId$ = TgMessage$("message_thread_id")
END FUNCTION

' The message this one answers: its id ("" when it is no reply), its text or
' caption, its sender, and the part that was quoted.
FUNCTION TgReplyId$
    TgReplyId$ = TgMessage$("reply_to_message.message_id")
END FUNCTION

FUNCTION TgReplyText$
    DIM t AS STRING
    t = TgMessage$("reply_to_message.text")
    IF t = "" THEN t = TgMessage$("reply_to_message.caption")
    TgReplyText$ = t
END FUNCTION

FUNCTION TgReplyFrom$
    TgReplyFrom$ = TgMessage$("reply_to_message.from.id")
END FUNCTION

FUNCTION TgQuote$
    TgQuote$ = TgMessage$("quote.text")
END FUNCTION

' The links, mentions, #tags, bold parts, ... of the text: how many, the type
' of number n (1 is the first; "url", "mention", "hashtag", "text_link",
' "bold", ...), its text, and the page it opens ("" when it opens none).
FUNCTION TgEntities&
    IF tggMsg <> "" AND tggKind <> "callback_query" THEN TgEntities& = Json_Count(tggCur, tggMsg + tgEntityList$)
END FUNCTION

FUNCTION TgEntityType$ (n AS LONG)
    IF n >= 1 AND n <= TgEntities& THEN TgEntityType$ = tgGet(tggMsg + tgEntityList$ + "[" + LTRIM$(STR$(n - 1)) + "].type")
END FUNCTION

FUNCTION TgEntityText$ (n AS LONG)
    DIM p AS STRING, t AS STRING, from AS DOUBLE, size AS DOUBLE
    IF n < 1 OR n > TgEntities& THEN EXIT FUNCTION
    p = tggMsg + tgEntityList$ + "[" + LTRIM$(STR$(n - 1)) + "]"
    t = TgText$
    from = VAL(tgGet(p + ".offset")): size = VAL(tgGet(p + ".length"))
    IF from < 0 OR size < 1 OR from > LEN(t) OR size > LEN(t) THEN EXIT FUNCTION
    t = MID$(t, tgUnitPos(t, from))
    TgEntityText$ = LEFT$(t, tgUnitPos(t, size) - 1)
END FUNCTION

FUNCTION TgEntityUrl$ (n AS LONG)
    SELECT CASE TgEntityType$(n)
        CASE "url": TgEntityUrl$ = TgEntityText$(n)
        CASE "text_link": TgEntityUrl$ = tgGet(tggMsg + tgEntityList$ + "[" + LTRIM$(STR$(n - 1)) + "].url")
    END SELECT
END FUNCTION

' -1 when the data of the pressed button starts with start$, and what comes
' after it: with buttons "buy:7", "buy:8",
'   IF TgCallbackLike("buy:") THEN item$ = TgDataAfter("buy:")
FUNCTION TgCallbackLike% (start AS STRING)
    TgCallbackLike% = (tggKind = "callback_query" AND LEFT$(tggData, LEN(start)) = start)
END FUNCTION

FUNCTION TgDataAfter$ (start AS STRING)
    IF TgCallbackLike(start) THEN TgDataAfter$ = MID$(tggData, LEN(start) + 1)
END FUNCTION

' The users of a "new_chat_members" message: how many, and a field of number
' n: TgNewMember(1) is the first name, TgNewMember(1, "id") the id.
FUNCTION TgNewMembers&
    IF tggMsg <> "" AND tggKind <> "callback_query" THEN TgNewMembers& = Json_Count(tggCur, tggMsg + ".new_chat_members")
END FUNCTION

FUNCTION TgNewMember$ (n AS LONG, OPTIONAL field AS STRING = "first_name")
    IF n >= 1 AND n <= TgNewMembers& THEN TgNewMember$ = tgGet(tggMsg + ".new_chat_members[" + LTRIM$(STR$(n - 1)) + "]." + field)
END FUNCTION

' "my_chat_member" (this bot) and "chat_member" (anybody else) updates: whose
' place in the chat changed, what it is now ("creator", "administrator",
' "member", "restricted", "left" or "kicked"), and what it was.
FUNCTION TgMember$
    TgMember$ = tgGet(tggKind + ".new_chat_member.user.id")
END FUNCTION

FUNCTION TgMemberNow$
    TgMemberNow$ = tgGet(tggKind + ".new_chat_member.status")
END FUNCTION

FUNCTION TgMemberWas$
    TgMemberWas$ = tgGet(tggKind + ".old_chat_member.status")
END FUNCTION

' The emoji of a "message_reaction" update ("" when it was taken away; a
' custom emoji gives its id), and the message it is on.
FUNCTION TgReaction$
    DIM r AS STRING
    r = tgGet("message_reaction.new_reaction[0].emoji")
    IF r = "" THEN r = tgGet("message_reaction.new_reaction[0].custom_emoji_id")
    TgReaction$ = r
END FUNCTION

FUNCTION TgReactionId$
    TgReactionId$ = tgGet("message_reaction.message_id")
END FUNCTION

' The poll of a "poll_answer" or "poll" update, and the options the user
' chose: "1,3" is the first and the third, "" when the vote was taken back.
FUNCTION TgPollId$
    IF tggKind = "poll_answer" THEN TgPollId$ = tgGet("poll_answer.poll_id") ELSE TgPollId$ = tgGet("poll.id")
END FUNCTION

FUNCTION TgVotes$
    DIM r AS STRING, i AS LONG
    IF tggKind <> "poll_answer" THEN EXIT FUNCTION
    FOR i = 0 TO Json_Count(tggCur, "poll_answer.option_ids") - 1
        IF i THEN r = r + ","
        r = r + LTRIM$(STR$(VAL(tgGet("poll_answer.option_ids[" + LTRIM$(STR$(i)) + "]")) + 1))
    NEXT
    TgVotes$ = r
END FUNCTION

' The text typed after @your_bot in an "inline_query" update, and where the
' next results start (what TgAnswerInline gave as next$; "" the first time).
FUNCTION TgQuery$
    IF tggKind = "chosen_inline_result" THEN TgQuery$ = tgGet("chosen_inline_result.query") ELSE TgQuery$ = tgGet("inline_query.query")
END FUNCTION

FUNCTION TgQueryOffset$
    TgQueryOffset$ = tgGet("inline_query.offset")
END FUNCTION

' The id of the result a user chose ("chosen_inline_result" update).
FUNCTION TgChosen$
    TgChosen$ = tgGet("chosen_inline_result.result_id")
END FUNCTION

' The id of a message sent in inline mode, of a button press or a chosen
' result. TgEdit "", TgInlineMessage, text$ changes it.
FUNCTION TgInlineMessage$
    IF tggKind = "callback_query" OR tggKind = "chosen_inline_result" THEN TgInlineMessage$ = tgGet(tggKind + ".inline_message_id")
END FUNCTION

' Any field of the update, by its path in the Bot API:
' TgField("message.location.latitude"). "" when it is not there.
FUNCTION TgField$ (path AS STRING)
    TgField$ = tgGet(path)
END FUNCTION

' The whole update as JSON text.
FUNCTION TgUpdate$
    DIM t AS STRING
    IF tggCur THEN t = Json_Stringify(tggCur)
    IF t = "" THEN t = tggUpd
    TgUpdate$ = t
END FUNCTION

'-------------------------------------------------------------------------------
' Sending
'-------------------------------------------------------------------------------

' Sends text to the chat of this turn.
SUB TgReply (text AS STRING)
    TgSend TgChat$, text
    IF tggCur = 0 AND tggError = "" THEN tggError = "no message to reply to: TgReply works in the turn of an update"
END SUB

' Sends text to a chat (its id, or "@channelname"). Buttons or a keyboard
' made before go with it. TgSentId is the id of the new message.
SUB TgSend (chatId AS STRING, text AS STRING)
    tggFldN = 0
    tgAddChat chatId
    tgAddText "text", text
    tgFinish "sendMessage", "P L M"
END SUB

' Sends a photo: a URL, a file_id, or a file on this computer (uploaded).
SUB TgSendPhoto (chatId AS STRING, photo AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendPhoto", "photo", chatId, photo, caption
END SUB

' Sends a file (document): a URL, a file_id, or a file on this computer.
SUB TgSendDocument (chatId AS STRING, document AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendDocument", "document", chatId, document, caption
END SUB

' Changes the text of a message the bot sent. Buttons made before replace
' its buttons. chatId "" takes messageId as the id of a message sent in inline
' mode (TgInlineMessage$).
SUB TgEdit (chatId AS STRING, messageId AS STRING, text AS STRING)
    tggFldN = 0
    tgAddTarget chatId, messageId
    tgAddText "text", text
    tgFinish "editMessageText", "E P L M"
END SUB

' Deletes a message, or up to 100 of one chat: TgDelete TgChat, "5,6,7".
SUB TgDelete (chatId AS STRING, messageId AS STRING)
    DIM ids AS STRING, n AS LONG
    ids = tgIdList$(messageId, n)
    IF n > 100 THEN tgFail "100 messages at once are the most": EXIT SUB
    IF n > 1 THEN tgChatDo "deleteMessages", chatId, wnJsonPair$("message_ids", "[" + ids + "]"): EXIT SUB
    tgChatDo "deleteMessage", chatId, wnJsonPair$("message_id", ids)
END SUB

' Answers the button press of this turn: text shows for a moment at the top
' of the chat, or in a box when alert is -1; "" only stops the button's
' clock. A press that is not answered is answered with "" in the next turn.
SUB TgAnswer (OPTIONAL text AS STRING = "", OPTIONAL alert AS LONG = 0)
    DIM b AS STRING, r AS STRING
    IF tggAnswered THEN
        IF text <> "" THEN tgFail "this button press was answered already"
        EXIT SUB
    END IF
    IF tggKind <> "callback_query" THEN
        IF text <> "" THEN tgFail "this turn is not a button press"
        EXIT SUB
    END IF
    tggAnswered = -1
    b = "{" + wnJsonField$("callback_query_id", tgGet("callback_query.id"))
    IF text <> "" THEN b = b + "," + wnJsonField$("text", text)
    IF alert THEN b = b + "," + wnJsonPair$("show_alert", "true")
    r = tgApi("answerCallbackQuery", b + "}")
END SUB

' Shows "typing..." (or "upload_photo", "upload_document", ...) in a chat
' for a few seconds; threadId is the topic of a forum.
SUB TgAction (chatId AS STRING, action AS STRING, OPTIONAL threadId AS STRING = "")
    DIM r AS STRING, more AS STRING
    IF threadId <> "" THEN more = "," + wnJsonPair$("message_thread_id", tgNumJson(threadId))
    r = tgApi("sendChatAction", "{" + wnJsonPair$("chat_id", tgChatJson(chatId)) + "," + wnJsonField$("action", action) + more + "}")
END SUB

' How the text of the next messages is read: "HTML", "MarkdownV2" or ""
' (plain text, the default).
SUB TgParseMode (mode AS STRING)
    tggParse = mode
END SUB

' The commands in the menu of the bot: "start=Start the bot|help=What I do".
' scope says who sees them: "" (everybody), "all_private_chats",
' "all_group_chats", "all_chat_administrators", "chat:<id>",
' "chat_administrators:<id>" or "chat_member:<chat id>:<user id>"; language
' is a two-letter code ("th"), "" for every language without a list of its own.
SUB TgSetCommands (list AS STRING, OPTIONAL scope AS STRING = "", OPTIONAL language AS STRING = "")
    DIM more AS STRING, bad AS LONG
    more = tgScope$(scope, language, bad)
    IF bad THEN tgFail "there is no command scope " + scope: EXIT SUB
    DIM b AS STRING, rest AS STRING, one AS STRING, p AS LONG, e AS LONG, n AS LONG, r AS STRING
    rest = list
    b = "{" + wnJsonPair$("commands", "[")
    DO WHILE LEN(rest)
        p = INSTR(rest, "|")
        IF p THEN one = LEFT$(rest, p - 1): rest = MID$(rest, p + 1) ELSE one = rest: rest = ""
        e = INSTR(one, "=")
        IF e > 1 THEN
            IF n THEN b = b + ","
            b = b + "{" + wnJsonField$("command", LCASE$(tgTrim$(LEFT$(one, e - 1)))) + "," + wnJsonField$("description", tgTrim$(MID$(one, e + 1))) + "}"
            n = n + 1
        END IF
    LOOP
    r = tgApi("setMyCommands", b + "]" + more + "}")
END SUB

' The id of the message the last TgSend, TgReply, TgSendPhoto,
' TgSendDocument or TgEdit made.
FUNCTION TgSentId$
    TgSentId$ = tggSentId
END FUNCTION

' Sends a long text in as many messages as it needs (Telegram takes 4096
' characters in one). It is cut at line breaks, else at spaces, and never
' inside a letter or before a Thai vowel or tone mark. Buttons go with the last
' message, TgReplyTo with the first; TgSentIds has all the ids. With a parse
' mode, let no tag go over a line break.
SUB TgSendLong (chatId AS STRING, text AS STRING)
    DIM start AS LONG, size AS LONG, part AS STRING, ids AS STRING, n AS LONG, last AS LONG
    DIM rows AS STRING, row AS STRING, kind AS LONG, hint AS STRING, once AS LONG, persist AS LONG, chosen AS LONG, full AS LONG
    DIM topic AS STRING, quiet AS LONG, safe AS LONG, look AS STRING, more AS LONG, wrong AS STRING
    rows = tggRows: row = tggRow: kind = tggKbKind
    hint = tggKbHint: once = tggKbOnce: persist = tggKbPersist: chosen = tggKbSelect: full = tggKbFull
    topic = tggThread: quiet = tggSilent: safe = tggProtect: look = tggPreview: more = tggWithN: wrong = tggWrong
    IF wrong <> "" THEN tgNotSent wrong: EXIT SUB
    start = 1
    DO
        size = tgCut(text, start, 4096)
        part = MID$(text, start, size)
        start = start + size
        last = tgBlankFrom(text, start)
        IF NOT tgBlankFrom(part, 1) OR (last AND n = 0) THEN
            n = n + 1
            tggRows = "": tggRow = "": tggKbKind = 0
            tggThread = topic: tggSilent = quiet: tggProtect = safe: tggPreview = look: tggWithN = more
            IF last THEN
                tggRows = rows: tggRow = row: tggKbKind = kind
                tggKbHint = hint: tggKbOnce = once: tggKbPersist = persist: tggKbSelect = chosen: tggKbFull = full
            END IF
            TgSend chatId, part
            IF NOT tggOk THEN tggSentIds = ids: EXIT SUB
            IF ids <> "" THEN ids = ids + ","
            ids = ids + tggSentId
        END IF
    LOOP UNTIL last
    tggSentIds = ids
END SUB

' How many characters a text is for the limits of Telegram (4096 in a message,
' 1024 in a caption), counted as Telegram counts positions: an emoji may be 2.
FUNCTION TgLength& (text AS STRING)
    DIM i AS LONG, n AS LONG, c AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c < 128 OR c >= 192 THEN n = n + 1
        IF c >= 240 THEN n = n + 1
    NEXT
    TgLength& = n
END FUNCTION

' Text of a user inside an HTML message: < > & and " are no tags then.
'   TgParseMode "HTML": TgReply "<b>" + TgHtml(TgFirstName) + "</b>"
FUNCTION TgHtml$ (text AS STRING)
    DIM r AS STRING, i AS LONG
    FOR i = 1 TO LEN(text)
        SELECT CASE ASC(text, i)
            CASE 38: r = r + "&amp;"
            CASE 60: r = r + "&lt;"
            CASE 62: r = r + "&gt;"
            CASE 34: r = r + "&quot;"
            CASE ELSE: r = r + MID$(text, i, 1)
        END SELECT
    NEXT
    TgHtml$ = r
END FUNCTION

' Text inside a MarkdownV2 message: every sign with a meaning gets a \.
FUNCTION TgMarkdown$ (text AS STRING)
    TgMarkdown$ = tgSlash$(text, "\_*[]()~`>#+-=|{}.!")
END FUNCTION

' The same for text between ` or ``` signs, where only ` and \ have a meaning.
FUNCTION TgMarkdownCode$ (text AS STRING)
    TgMarkdownCode$ = tgSlash$(text, "\`")
END FUNCTION

' Sends music (MP3 or M4A) for the music player: a URL, a file_id, or a file
' on this computer, as in all the statements below.
SUB TgSendAudio (chatId AS STRING, audio AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendAudio", "audio", chatId, audio, caption
END SUB

' Sends a voice message (OGG with OPUS, MP3 or M4A).
SUB TgSendVoice (chatId AS STRING, voice AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendVoice", "voice", chatId, voice, caption
END SUB

' Sends a video (MPEG4).
SUB TgSendVideo (chatId AS STRING, video AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendVideo", "video", chatId, video, caption
END SUB

' Sends an animation (GIF, or MPEG4 without sound).
SUB TgSendAnimation (chatId AS STRING, animation AS STRING, OPTIONAL caption AS STRING = "")
    tgSendFile "sendAnimation", "animation", chatId, animation, caption
END SUB

' Sends a round video of up to a minute (MPEG4): a file_id or a file here;
' Telegram takes no URL for it.
SUB TgSendVideoNote (chatId AS STRING, video AS STRING)
    tggFldN = 0
    tgAddChat chatId
    tgAddFile "video_note", video
    tgFinish "sendVideoNote", "M"
END SUB

' Sends a sticker (WEBP, TGS or WEBM).
SUB TgSendSticker (chatId AS STRING, sticker AS STRING)
    tggFldN = 0
    tgAddChat chatId
    tgAddFile "sticker", sticker
    tgFinish "sendSticker", "M"
END SUB

' Puts a "photo", "video", "document" or "audio" in the album that TgSendAlbum
' sends: 2 to 10 of them; documents and audio go only with their own kind.
'   TgAlbum "photo", "a.jpg", "The first": TgAlbum "photo", "b.jpg"
'   TgSendAlbum TgChat
SUB TgAlbum (kind AS STRING, file AS STRING, OPTIONAL caption AS STRING = "")
    SELECT CASE LCASE$(kind)
        CASE "photo", "video", "document", "audio"
        CASE ELSE: tgWrong "an album takes photo, video, document or audio, not " + kind: EXIT SUB
    END SELECT
    IF tggAlbN >= 10 THEN tgWrong "an album has room for 10": EXIT SUB
    tggAlbN = tggAlbN + 1
    tggAlbKind(tggAlbN) = LCASE$(kind): tggAlbFile(tggAlbN) = file: tggAlbCap(tggAlbN) = caption
END SUB

' Sends the album. TgSentIds has the ids of its messages, TgSentId the first.
SUB TgSendAlbum (chatId AS STRING)
    DIM i AS LONG, media AS STRING
    IF tggAlbN < 2 THEN tgWrong "an album needs 2 to 10 files (TgAlbum)"
    tggFldN = 0
    tgAddChat chatId
    IF tggWrong = "" THEN
        FOR i = 1 TO tggAlbN
            IF i > 1 THEN media = media + ","
            media = media + tgMedia$(tggAlbKind(i), tggAlbFile(i), tggAlbCap(i), "file" + LTRIM$(STR$(i)))
        NEXT
        tgAddJson "media", "[" + media + "]"
    END IF
    tggAlbN = 0
    tgFinish "sendMediaGroup", ""
END SUB

' Sends a point on the map. liveSeconds (60 to 86400) makes it a live
' location, which TgMoveLocation moves and TgStopLocation ends.
SUB TgSendLocation (chatId AS STRING, latitude AS DOUBLE, longitude AS DOUBLE, OPTIONAL liveSeconds AS LONG = 0)
    tggFldN = 0
    tgAddChat chatId
    tgAddPlace latitude, longitude
    IF liveSeconds THEN tgAddJson "live_period", LTRIM$(STR$(liveSeconds))
    tgFinish "sendLocation", "M"
END SUB

SUB TgMoveLocation (chatId AS STRING, messageId AS STRING, latitude AS DOUBLE, longitude AS DOUBLE)
    tggFldN = 0
    tgAddTarget chatId, messageId
    tgAddPlace latitude, longitude
    tgFinish "editMessageLiveLocation", "E M"
END SUB

SUB TgStopLocation (chatId AS STRING, messageId AS STRING)
    tggFldN = 0
    tgAddTarget chatId, messageId
    tgFinish "stopMessageLiveLocation", "E M"
END SUB

' Sends a place on the map with its name and address.
SUB TgSendVenue (chatId AS STRING, latitude AS DOUBLE, longitude AS DOUBLE, title AS STRING, address AS STRING)
    tggFldN = 0
    tgAddChat chatId
    tgAddPlace latitude, longitude
    tgAddText "title", title
    tgAddText "address", address
    tgFinish "sendVenue", "M"
END SUB

' Sends a phone contact.
SUB TgSendContact (chatId AS STRING, phone AS STRING, firstName AS STRING, OPTIONAL lastName AS STRING = "")
    tggFldN = 0
    tgAddChat chatId
    tgAddText "phone_number", phone
    tgAddText "first_name", firstName
    IF lastName <> "" THEN tgAddText "last_name", lastName
    tgFinish "sendContact", "M"
END SUB

' Sends a poll: TgSendPoll TgChat, "Lunch?", "Rice|Noodles|Salad". multiple
' -1 lets people choose more than one; shown -1 shows who voted what, and the
' votes come as "poll_answer" updates (TgVotes). TgResult("poll.id") is its id.
SUB TgSendPoll (chatId AS STRING, question AS STRING, options AS STRING, OPTIONAL multiple AS LONG = 0, OPTIONAL shown AS LONG = 0)
    DIM n AS LONG
    tggFldN = 0
    tgAddChat chatId
    tgAddText "question", question
    tgAddJson "options", tgOptions$(options, n)
    IF n = 0 THEN tgWrong "a poll needs options: " + CHR$(34) + "Yes|No" + CHR$(34)
    IF shown THEN tgAddJson "is_anonymous", "false"
    IF multiple THEN tgAddJson "allows_multiple_answers", "true"
    tgFinish "sendPoll", "M"
END SUB

' Sends a quiz: a poll with one right option (1 is the first) and maybe a text
' that is shown after a wrong answer.
SUB TgSendQuiz (chatId AS STRING, question AS STRING, options AS STRING, correct AS LONG, OPTIONAL explanation AS STRING = "", OPTIONAL shown AS LONG = 0)
    DIM n AS LONG
    tggFldN = 0
    tgAddChat chatId
    tgAddText "question", question
    tgAddJson "options", tgOptions$(options, n)
    IF correct < 1 OR correct > n THEN tgWrong "a quiz needs the number of its right option, 1 to" + STR$(n)
    tgAddText "type", "quiz"
    tgAddJson "correct_option_ids", "[" + LTRIM$(STR$(correct - 1)) + "]"
    IF explanation <> "" THEN tgAddText "explanation", explanation
    IF shown THEN tgAddJson "is_anonymous", "false"
    tgFinish "sendPoll", "M"
END SUB

' Closes a poll of the bot; TgResult("total_voter_count") and
' TgResult("options[0].voter_count") tell how it ended.
SUB TgStopPoll (chatId AS STRING, messageId AS STRING)
    tggFldN = 0
    tgAddChat chatId
    tgAddJson "message_id", tgNumJson(messageId)
    tgFinish "stopPoll", "E M"
END SUB

' Throws a die that everybody sees; VAL(TgResult("dice.value")) is what came
' up. emoji may also be the dart, basketball, football, bowling or slot machine.
SUB TgSendDice (chatId AS STRING, OPTIONAL emoji AS STRING = "")
    tggFldN = 0
    tgAddChat chatId
    IF emoji <> "" THEN tgAddText "emoji", emoji
    tgFinish "sendDice", "M"
END SUB

' Sends an invoice. prices is "Coffee=6500|Delivery=2000" in the smallest unit
' of the currency (satang, cents); currency "XTR" is Telegram Stars, with one
' price and no providerToken. A "pre_checkout_query" update comes when the user
' pays (TgAnswerCheckout), then a message with TgContent "successful_payment".
SUB TgSendInvoice (chatId AS STRING, title AS STRING, description AS STRING, payload AS STRING, currency AS STRING, prices AS STRING, OPTIONAL providerToken AS STRING = "")
    DIM rest AS STRING, one AS STRING, list AS STRING, e AS LONG, n AS LONG, amount AS STRING
    tggFldN = 0
    tgAddChat chatId
    tgAddText "title", title
    tgAddText "description", description
    tgAddText "payload", payload
    IF providerToken <> "" THEN tgAddText "provider_token", providerToken
    tgAddText "currency", currency
    rest = prices
    DO WHILE rest <> ""
        one = tgTake$(rest)
        e = _INSTRREV(one, "=")
        IF one <> "" THEN
            amount = tgTrim$(MID$(one, e + 1))
            IF e < 2 OR NOT tgIsInt(amount) OR LEN(amount) > 15 THEN tgWrong "a price is " + CHR$(34) + "label=amount" + CHR$(34) + " with a whole amount, not " + one: EXIT DO
            IF n THEN list = list + ","
            list = list + "{" + wnJsonField$("label", tgTrim$(LEFT$(one, e - 1))) + "," + wnJsonPair$("amount", tgNum$(VAL(amount))) + "}"
            n = n + 1
        END IF
    LOOP
    IF n = 0 THEN tgWrong "an invoice needs prices: " + CHR$(34) + "Coffee=6500" + CHR$(34)
    IF currency = "XTR" AND n > 1 THEN tgWrong "an invoice in Telegram Stars (XTR) has one price"
    tgAddJson "prices", "[" + list + "]"
    tgFinish "sendInvoice", "M"
END SUB

' Answers the "pre_checkout_query" of this turn: go on, or stop the payment
' with the reason the user sees.
SUB TgAnswerCheckout (OPTIONAL reason AS STRING = "")
    DIM b AS STRING
    IF tggKind <> "pre_checkout_query" THEN tgFail "this turn is not a checkout": EXIT SUB
    b = wnJsonField$("pre_checkout_query_id", tgGet("pre_checkout_query.id"))
    IF reason = "" THEN b = b + "," + wnJsonPair$("ok", "true") ELSE b = b + "," + wnJsonPair$("ok", "false") + "," + wnJsonField$("error_message", reason)
    tgDo "answerPreCheckoutQuery", b
END SUB

' Changes the caption of a photo, video or file the bot sent; "" takes it away.
SUB TgEditCaption (chatId AS STRING, messageId AS STRING, caption AS STRING)
    tggFldN = 0
    tgAddTarget chatId, messageId
    tgAddText "caption", caption
    tgFinish "editMessageCaption", "E P A M"
END SUB

' Puts another "photo", "video", "animation", "audio" or "document" in the
' place of the one in a message.
SUB TgEditMedia (chatId AS STRING, messageId AS STRING, kind AS STRING, file AS STRING, OPTIONAL caption AS STRING = "")
    tggFldN = 0
    tgAddTarget chatId, messageId
    SELECT CASE LCASE$(kind)
        CASE "photo", "video", "animation", "audio", "document": tgAddJson "media", tgMedia$(LCASE$(kind), file, caption, "file1")
        CASE ELSE: tgWrong "a message cannot be changed to " + kind
    END SELECT
    tgFinish "editMessageMedia", "E M"
END SUB

' Changes only the buttons under a message to the ones made before; without
' any it takes them away.
SUB TgEditButtons (chatId AS STRING, messageId AS STRING)
    tggFldN = 0
    tgAddTarget chatId, messageId
    tgFinish "editMessageReplyMarkup", "E M"
END SUB

' Forwards a message, or up to 100 of one chat: "5,6,7". TgSentId is the id of
' the new one, TgSentIds of all.
SUB TgForward (toChat AS STRING, fromChat AS STRING, messageId AS STRING)
    tgPass "forwardMessage", toChat, fromChat, messageId, ""
END SUB

' Copies a message (or up to 100) without the name of who sent it. caption
' takes the place of the caption of a photo or file.
SUB TgCopy (toChat AS STRING, fromChat AS STRING, messageId AS STRING, OPTIONAL caption AS STRING = "")
    tgPass "copyMessage", toChat, fromChat, messageId, caption
END SUB

' Puts an emoji reaction on a message ("" takes it away); big -1 plays the big
' animation. Telegram takes only the emojis its own apps offer.
SUB TgReact (chatId AS STRING, messageId AS STRING, OPTIONAL emoji AS STRING = "", OPTIONAL big AS LONG = 0)
    DIM b AS STRING, one AS STRING
    IF emoji <> "" THEN one = "{" + wnJsonField$("type", "emoji") + "," + wnJsonField$("emoji", emoji) + "}"
    b = wnJsonPair$("message_id", tgNumJson(messageId)) + "," + wnJsonPair$("reaction", "[" + one + "]")
    IF big THEN b = b + "," + wnJsonPair$("is_big", "true")
    tgChatDo "setMessageReaction", chatId, b
END SUB

' The ids of all the messages the last send made, with commas between
' (TgSendLong, TgSendAlbum, TgForward, TgCopy).
FUNCTION TgSentIds$
    TgSentIds$ = tggSentIds
END FUNCTION

' A field of the result of the last request: after TgGetChat, TgResult("title").
' "" gives the whole result as JSON text (text without quotes).
FUNCTION TgResult$ (OPTIONAL path AS STRING = "")
    TgResult$ = Json_Str(tgAnswerJson, tgResultPath$(path))
END FUNCTION

' How many elements a list in that result has ("" is the result itself).
FUNCTION TgResults& (OPTIONAL path AS STRING = "")
    IF Json_Type(tgAnswerJson, tgResultPath$(path)) = "array" THEN TgResults& = Json_Count(tgAnswerJson, tgResultPath$(path))
END FUNCTION

' The seconds Telegram asked to wait after the last request (429), else 0.
FUNCTION TgRetryAfter&
    TgRetryAfter& = tggRetry
END FUNCTION

' The new id of a group that became a supergroup, when the last request failed
' because of it, else "".
FUNCTION TgMovedTo$
    TgMovedTo$ = tggMoved
END FUNCTION

' The longest wait a send may make after a 429 before it tries again; when
' Telegram asks for more, the send fails and TgRetryAfter says how long. -1 (the
' default) waits as long as Telegram asks, 0 never waits.
SUB TgMaxWait (seconds AS LONG)
    tggMaxWait = seconds
END SUB

' Calls any Bot API method with a JSON object and gives the whole answer
' (JSON text): TgCall("getChat", "{...}"). TgOk and TgError tell how it went.
FUNCTION TgCall$ (method AS STRING, json AS STRING)
    TgCall$ = tgApi(method, tgJson$(json))
    tgDropAnswer ' leaves the room for JSON values to the program
END FUNCTION

' -1 when the last request worked.
FUNCTION TgOk%
    TgOk% = tggOk
END FUNCTION

' Why the last request did not work ("" when it did).
FUNCTION TgError$
    TgError$ = tggError
END FUNCTION

' The HTTP status of the last answer (200, 400, 429, ...; -1 when none came).
FUNCTION TgStatus&
    TgStatus& = tggStatus
END FUNCTION

'-------------------------------------------------------------------------------
' What goes with the next message (then it is gone, like the buttons)
'-------------------------------------------------------------------------------

' The next message answers message messageId; quote is a part of its text to
' show, letter by letter as it is there. When that message is gone, it is sent
' all the same. fromChat is needed when that message is in another chat.
SUB TgReplyTo (messageId AS STRING, OPTIONAL quote AS STRING = "", OPTIONAL fromChat AS STRING = "")
    IF messageId = "" THEN tggReplyTo = "": EXIT SUB
    IF NOT tgIsInt(messageId) THEN tgWrong "TgReplyTo needs a message id, not " + messageId: EXIT SUB
    tggReplyTo = wnJsonPair$("message_id", messageId)
    IF fromChat <> "" THEN tggReplyTo = tggReplyTo + "," + wnJsonPair$("chat_id", tgChatJson(fromChat)) ELSE tggReplyTo = tggReplyTo + "," + wnJsonPair$("allow_sending_without_reply", "true")
    IF quote <> "" THEN tggReplyTo = tggReplyTo + "," + wnJsonField$("quote", quote)
END SUB

' The next message goes into a topic of a forum: TgThread TgThreadId answers in
' the topic of this turn ("" is no topic).
SUB TgThread (threadId AS STRING)
    IF threadId <> "" AND NOT tgIsInt(threadId) THEN tgWrong "TgThread needs a topic id, not " + threadId: EXIT SUB
    tggThread = threadId
END SUB

' The next message comes without a sound.
SUB TgSilent
    tggSilent = -1
END SUB

' The next message cannot be forwarded or saved.
SUB TgProtect
    tggProtect = -1
END SUB

' The preview of a link in the next text: url "" takes the first link of the
' text; size is "small", "large" or ""; above -1 puts it over the text.
SUB TgPreview (OPTIONAL url AS STRING = "", OPTIONAL size AS STRING = "", OPTIONAL above AS LONG = 0)
    DIM p AS STRING
    IF url <> "" THEN p = "," + wnJsonField$("url", url)
    SELECT CASE LCASE$(size)
        CASE ""
        CASE "small": p = p + "," + wnJsonPair$("prefer_small_media", "true")
        CASE "large": p = p + "," + wnJsonPair$("prefer_large_media", "true")
        CASE ELSE: tgWrong "the size of a preview is small or large, not " + size: EXIT SUB
    END SELECT
    IF above THEN p = p + "," + wnJsonPair$("show_above_text", "true")
    IF p <> "" THEN tggPreview = "{" + MID$(p, 2) + "}" ELSE tggPreview = ""
END SUB

' The next text shows no preview of its links.
SUB TgNoPreview
    tggPreview = "{" + wnJsonPair$("is_disabled", "true") + "}"
END SUB

' The next photo, video or animation is covered until it is tapped.
SUB TgSpoiler
    tggSpoiler = -1
END SUB

' The caption of the next photo, video or animation goes above it.
SUB TgCaptionAbove
    tggAbove = -1
END SUB

' Any other field of the Bot API with the next message: TgWith is text,
' TgWithJson a number, true, or a JSON object.
'   TgWith "performer", "Ann": TgWithJson "duration", "215"
'   TgSendAudio TgChat, "song.mp3"
SUB TgWith (field AS STRING, value AS STRING)
    tgAddWith field, value, 1
END SUB

SUB TgWithJson (field AS STRING, json AS STRING)
    DIM h AS INTEGER, v AS STRING
    v = tgJson$(json)
    h = Json_Parse(v)
    IF h = 0 THEN tgWrong "TgWithJson " + field + ": this is not JSON: " + json: EXIT SUB
    Json_Free h
    tgAddWith field, v, 0
END SUB

'-------------------------------------------------------------------------------
' Files from Telegram
'-------------------------------------------------------------------------------

' The bytes of a file a user sent (TgFile), up to 20 MB; "" when it did not
' work (TgOk, TgError).
FUNCTION TgFileData$ (fileId AS STRING)
    DIM path AS STRING, url AS STRING, r AS STRING, i AS LONG
    tgDo "getFile", wnJsonField$("file_id", fileId)
    IF NOT tggOk THEN EXIT FUNCTION
    path = TgResult$("file_path")
    IF path = "" THEN tgFail "Telegram gives no path for this file": EXIT FUNCTION
    url = tggBase + "/file/bot" + tggToken + "/"
    FOR i = 1 TO LEN(path)
        IF MID$(path, i, 1) = "/" THEN url = url + "/" ELSE url = url + wnUrlEncode$(MID$(path, i, 1))
    NEXT
    IF tggRec THEN
        tgKeepRequest "GET", url, "", ""
        TgFileData$ = tggFakeFile
        EXIT FUNCTION
    END IF
    r = Http_Request("GET", url, "", "", 120000)
    IF Http_Status = 200 THEN TgFileData$ = r: EXIT FUNCTION
    i = Http_Status
    ' LastError may hold the address, and the token in it
    IF i = -1 THEN tgFail "no answer while the file came" ELSE tgFail "the file did not come: HTTP" + STR$(i): tggStatus = i
END FUNCTION

' A file made by the program, without a disk: give it where a file is asked for.
'   TgSendPhoto TgChat, TgMakeFile("qr.png", QrPng("https://example.com"))
' name is the name the file has in Telegram.
FUNCTION TgMakeFile$ (fileName AS STRING, bytes AS STRING)
    DIM n AS STRING, p AS LONG
    n = fileName
    p = INSTR(n, CHR$(0)): IF p THEN n = LEFT$(n, p - 1)
    IF n = "" THEN n = "file"
    TgMakeFile$ = tggMade + n + CHR$(0) + bytes
END FUNCTION

' Saves a file a user sent: TgDownload TgFile, "photo.jpg". A file of that name
' is written over, but only when the new one came. Do not take the name from
' TgFileName as it is: a user chose it.
SUB TgDownload (fileId AS STRING, saveAs AS STRING)
    DIM bytes AS STRING, f AS LONG, failed AS LONG
    bytes = TgFileData$(fileId)
    IF NOT tggOk THEN EXIT SUB
    f = FREEFILE
    TRY
        OPEN saveAs FOR OUTPUT AS #f
        CLOSE #f
        OPEN saveAs FOR BINARY AS #f
        PUT #f, , bytes
    CATCH failed
    END TRY
    CLOSE #f
    IF failed THEN tgFail "cannot write " + saveAs + ": " + _ERRORMESSAGE$(failed)
END SUB

'-------------------------------------------------------------------------------
' The webhook
'-------------------------------------------------------------------------------

' The address of the webhook of the bot, "" when there is none (then TgPoll
' works). TgResult("pending_update_count"), TgResult("last_error_message") tell
' more.
FUNCTION TgWebhook$
    tgDo "getWebhookInfo", ""
    IF tggOk THEN TgWebhook$ = TgResult$("url")
END FUNCTION

' Removes the webhook, so that TgPoll works; dropAll -1 forgets the updates that
' wait.
SUB TgDeleteWebhook (OPTIONAL dropAll AS LONG = 0)
    IF dropAll THEN tgDo "deleteWebhook", wnJsonPair$("drop_pending_updates", "true") ELSE tgDo "deleteWebhook", ""
END SUB

'-------------------------------------------------------------------------------
' Conversations: where a user is, and what was said so far
'-------------------------------------------------------------------------------

' The step of the conversation with this user in this chat ("" at first):
'   IF TgCommand("order") THEN TgSetStep "name": TgReply "Your name?"
'   ELSEIF TgStep = "name" THEN TgSetValue "name", TgText: TgSetStep "size" ...
FUNCTION TgStep$
    TgStep$ = tgNote$("")
END FUNCTION

SUB TgSetStep (stepName AS STRING)
    tgSetNote "", stepName
END SUB

' A value kept for this user in this chat, by its name ("" when there is none).
' The program keeps up to 10,000 steps and values; then the oldest one goes.
FUNCTION TgValue$ (valueName AS STRING)
    IF valueName <> "" THEN TgValue$ = tgNote$(valueName)
END FUNCTION

SUB TgSetValue (valueName AS STRING, value AS STRING)
    IF valueName = "" THEN tgFail "TgSetValue needs a name": EXIT SUB
    tgSetNote valueName, value
END SUB

' Ends the conversation: forgets the step and the values of this user in this
' chat.
SUB TgEndSteps
    DIM i AS LONG, who AS STRING
    who = tgNoteWho$
    IF who = "" THEN EXIT SUB
    i = tggNoteHead(tgNoteChain(who))
    DO WHILE i
        IF tggNoteKey(i) = who THEN tgKeepNote who, tggNoteName(i), "": tgDropNote i
        i = tggNoteNext(i)
    LOOP
END SUB

' Keeps the steps, the values and the last update that was done in a file, so
' that a bot that is started again goes on where it was. Call it before the
' loop. The file holds what users wrote, but not the token.
SUB TgKeepState (file AS STRING)
    DIM head AS STRING, failed AS LONG
    tggKeepFile = "": tggKeepRead = 0
    IF _FILEEXISTS(file) THEN
        tgReadFile file, 24, head, failed
        IF failed THEN
            tgFail "cannot read " + file + ": " + _ERRORMESSAGE$(failed) + "; nothing is kept"
            PRINT "telegram: " + tggError
            EXIT SUB
        END IF
        IF head <> "" AND head <> "qbnex-telegram-state 1" + CHR$(10) + "{" THEN
            tgFail file + " is not a state file; nothing is kept"
            PRINT "telegram: " + tggError
            EXIT SUB
        END IF
    END IF
    tggKeepFile = file
END SUB

'-------------------------------------------------------------------------------
' Buttons and keyboards (they go with the next message, then are gone)
'-------------------------------------------------------------------------------

' An inline button under the next message; pressing it gives a turn where
' TgCallback(data$) is -1. data$ is up to 64 bytes.
SUB TgButton (caption AS STRING, cbData AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonField$("callback_data", cbData)
END SUB

' An inline button that opens a web page.
SUB TgUrlButton (caption AS STRING, url AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonField$("url", url)
END SUB

' An inline button that opens a web app (https; in private chats).
SUB TgWebAppButton (caption AS STRING, url AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonPair$("web_app", tgUrlJson$(url))
END SUB

' An inline button that opens a page (https) and tells it who the user is.
SUB TgLoginButton (caption AS STRING, url AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonPair$("login_url", tgUrlJson$(url))
END SUB

' An inline button that copies text (up to 256 characters).
SUB TgCopyButton (caption AS STRING, text AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonPair$("copy_text", "{" + wnJsonField$("text", text) + "}")
END SUB

' An inline button that types @this_bot and query: in a chat the user picks
' (where ""), in this chat ("here"), or in a chat of the kinds "users", "bots",
' "groups", "channels" (several with spaces between).
SUB TgSwitchButton (caption AS STRING, query AS STRING, OPTIONAL where AS STRING = "")
    DIM b AS STRING, rest AS STRING, one AS STRING
    SELECT CASE LCASE$(tgTrim$(where))
        CASE "": b = wnJsonField$("switch_inline_query", query)
        CASE "here": b = wnJsonField$("switch_inline_query_current_chat", query)
        CASE ELSE
            b = wnJsonField$("query", query)
            rest = LCASE$(where)
            DO WHILE rest <> ""
                one = tgTakeWord$(rest)
                SELECT CASE one
                    CASE ""
                    CASE "users", "bots", "groups", "channels": b = b + "," + wnJsonPair$("allow_" + LEFT$(one, LEN(one) - 1) + "_chats", "true")
                    CASE ELSE: tgWrong "TgSwitchButton knows users, bots, groups, channels and here, not " + one: EXIT SUB
                END SELECT
            LOOP
            b = wnJsonPair$("switch_inline_query_chosen_chat", "{" + b + "}")
    END SELECT
    tgAddButton 1, wnJsonField$("text", caption) + "," + b
END SUB

' The Pay button of TgSendInvoice, when it has buttons: it must be the first.
SUB TgPayButton (caption AS STRING)
    tgAddButton 1, wnJsonField$("text", caption) + "," + wnJsonPair$("pay", "true")
END SUB

' The colour of the next button or key: "danger" (red), "success" (green) or
' "primary" (blue).
SUB TgButtonStyle (style AS STRING)
    SELECT CASE LCASE$(style)
        CASE "", "danger", "success", "primary": tggStyle = LCASE$(style)
        CASE ELSE: tgWrong "a button style is danger, success or primary, not " + style
    END SELECT
END SUB

' The next buttons (or keys) go on a new row.
SUB TgButtonRow
    IF tggRow = "" THEN EXIT SUB
    IF tggRows <> "" THEN tggRows = tggRows + ","
    tggRows = tggRows + "[" + tggRow + "]"
    tggRow = ""
END SUB

' A key of a keyboard that takes the place of the phone's keyboard; pressing
' it sends caption$ as a message.
SUB TgKey (caption AS STRING)
    tgAddButton 2, wnJsonField$("text", caption)
END SUB

' Keys that send something else than their caption (in private chats): the
' phone number of the user (TgPhone), the place where the user is (TgLatitude,
' TgLongitude), a poll the user makes (kind "quiz", "regular" or "" for both),
' or what a web app sends back (TgMessage("web_app_data.data")).
SUB TgContactKey (caption AS STRING)
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("request_contact", "true")
END SUB

SUB TgLocationKey (caption AS STRING)
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("request_location", "true")
END SUB

SUB TgPollKey (caption AS STRING, OPTIONAL kind AS STRING = "")
    DIM b AS STRING
    SELECT CASE LCASE$(kind)
        CASE ""
        CASE "quiz", "regular": b = wnJsonField$("type", LCASE$(kind))
        CASE ELSE: tgWrong "TgPollKey knows quiz and regular, not " + kind: EXIT SUB
    END SELECT
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("request_poll", "{" + b + "}")
END SUB

SUB TgWebAppKey (caption AS STRING, url AS STRING)
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("web_app", tgUrlJson$(url))
END SUB

' Keys that let the user pick users (most: 1 to 10) or a chat. requestId, a
' number of your own, comes back with a message whose TgContent is
' "users_shared" (TgMessage("users_shared.users[0].user_id")) or "chat_shared"
' (TgMessage("chat_shared.chat_id")).
SUB TgUsersKey (caption AS STRING, requestId AS LONG, OPTIONAL most AS LONG = 1)
    DIM b AS STRING
    b = wnJsonPair$("request_id", LTRIM$(STR$(requestId)))
    IF most <> 1 THEN b = b + "," + wnJsonPair$("max_quantity", LTRIM$(STR$(most)))
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("request_users", "{" + b + "}")
END SUB

SUB TgChatKey (caption AS STRING, requestId AS LONG, OPTIONAL channel AS LONG = 0)
    DIM b AS STRING
    b = wnJsonPair$("request_id", LTRIM$(STR$(requestId))) + "," + wnJsonPair$("chat_is_channel", "false")
    IF channel THEN b = LEFT$(b, LEN(b) - 5) + "true"
    tgAddButton 2, wnJsonField$("text", caption) + "," + wnJsonPair$("request_chat", "{" + b + "}")
END SUB

' How the keys of the next message behave: hint is the grey text in the field
' where the user types (up to 64 characters), once -1 hides them after a press,
' stay -1 keeps them in view, chosen -1 shows them only to the user who is
' answered or named, full -1 gives them the height of the phone's keyboard.
SUB TgKeyboard (OPTIONAL hint AS STRING = "", OPTIONAL once AS LONG = 0, OPTIONAL stay AS LONG = 0, OPTIONAL chosen AS LONG = 0, OPTIONAL full AS LONG = 0)
    tggKbHint = hint: tggKbOnce = once: tggKbPersist = stay: tggKbSelect = chosen: tggKbFull = full
END SUB

' The next message asks for an answer: the phone shows it as if the user had
' tapped Reply. hint and chosen as in TgKeyboard.
SUB TgForceReply (OPTIONAL hint AS STRING = "", OPTIONAL chosen AS LONG = 0)
    tggRows = "": tggRow = "": tggKbKind = 4
    tggKbHint = hint: tggKbSelect = chosen
END SUB

' The next message takes the keyboard of TgKey away.
SUB TgKeyRemove
    tggRows = "": tggRow = "": tggKbKind = 3
END SUB

'-------------------------------------------------------------------------------
' Record mode: no network; for tests and demos
'-------------------------------------------------------------------------------

' From now on no request goes to the network: each one is kept and gets the
' next TgFakeReply, or an answer that says it worked.
SUB TgRecord
    tggRec = -1
END SUB

' How many requests were kept.
FUNCTION TgRecorded&
    TgRecorded& = tggRecN
END FUNCTION

' The HTTP method of kept request n (1 is the first): GET or POST.
FUNCTION TgRecordedMethod$ (n AS LONG)
    IF n >= 1 AND n <= tggRecN AND n <= tggMaxRec THEN TgRecordedMethod$ = tggRecMethod(n)
END FUNCTION

' The URL of kept request n.
FUNCTION TgRecordedUrl$ (n AS LONG)
    IF n >= 1 AND n <= tggRecN AND n <= tggMaxRec THEN TgRecordedUrl$ = tggRecUrl(n)
END FUNCTION

' The header lines of kept request n.
FUNCTION TgRecordedHeaders$ (n AS LONG)
    IF n >= 1 AND n <= tggRecN AND n <= tggMaxRec THEN TgRecordedHeaders$ = tggRecHead(n)
END FUNCTION

' The body of kept request n (JSON, or multipart/form-data for an upload).
FUNCTION TgRecordedBody$ (n AS LONG)
    IF n >= 1 AND n <= tggRecN AND n <= tggMaxRec THEN TgRecordedBody$ = tggRecBody(n)
END FUNCTION

' Forgets the kept requests.
SUB TgRecordClear
    tggRecN = 0
END SUB

' The answer the next request gets in record mode (JSON text). status 0
' takes the status from error_code, else 200; -1 is no answer at all.
SUB TgFakeReply (json AS STRING, OPTIONAL status AS LONG = 0)
    IF tggFakeN >= 128 THEN EXIT SUB
    tggFakeN = tggFakeN + 1
    tggFake(tggFakeN) = tgJson$(json): tggFakeSt(tggFakeN) = status
END SUB

' An update the next getUpdates gives in record mode (JSON text of one
' Update object; update_id is added when it has none).
SUB TgFakeUpdate (json AS STRING)
    DIM h AS INTEGER
    IF tggFakeUpN >= 128 THEN EXIT SUB
    tggFakeSeq = tggFakeSeq + 1
    h = Json_Parse(tgJson$(json))
    IF h = 0 THEN EXIT SUB
    IF NOT Json_Has(h, "update_id") THEN Json_SetNum h, "update_id", 1000 + tggFakeSeq
    tggFakeUpN = tggFakeUpN + 1
    tggFakeUp(tggFakeUpN) = Json_Stringify(h)
    Json_Free h
END SUB

' A text message from a user in a private chat, as the next update in record
' mode: TgFakeMessage "42", "/start".
SUB TgFakeMessage (chatId AS STRING, text AS STRING)
    tgFakeMade tgFakeChat$(chatId, "private"), chatId, wnJsonField$("text", text)
END SUB

' A press of an inline button by user chat$ under message messageId.
SUB TgFakeCallback (chatId AS STRING, cbData AS STRING, OPTIONAL messageId AS STRING = "1")
    DIM m AS STRING
    m = "{" + wnJsonPair$("message_id", tgNumJson(messageId)) + "," + wnJsonPair$("chat", tgFakeChat$(chatId, "private")) + "," + wnJsonPair$("date", "0") + "}"
    m = wnJsonPair$("from", tgFakeUser$(chatId)) + "," + wnJsonPair$("message", m) + "," + wnJsonField$("data", cbData)
    TgFakeUpdate "{" + wnJsonPair$("callback_query", "{" + wnJsonField$("id", "cb" + LTRIM$(STR$(tggFakeSeq + 1))) + "," + m + "}") + "}"
END SUB

' A text message from user userId in supergroup chatId, maybe in a topic.
SUB TgFakeGroup (chatId AS STRING, userId AS STRING, text AS STRING, OPTIONAL threadId AS STRING = "")
    DIM m AS STRING
    m = wnJsonField$("text", text)
    IF threadId <> "" THEN m = m + "," + wnJsonPair$("message_thread_id", tgNumJson(threadId)) + "," + wnJsonPair$("is_topic_message", "true")
    tgFakeMade tgFakeChat$(chatId, "supergroup"), userId, m
END SUB

' A message with a file: kind is "photo", "document", "audio", "voice",
' "video", "video_note", "animation" or "sticker".
SUB TgFakeMedia (chatId AS STRING, kind AS STRING, fileId AS STRING, OPTIONAL caption AS STRING = "")
    DIM m AS STRING
    m = "{" + wnJsonField$("file_id", fileId) + "}"
    IF kind = "photo" THEN m = "[" + m + "]"
    m = wnJsonPair$(kind, m)
    IF caption <> "" THEN m = m + "," + wnJsonField$("caption", caption)
    tgFakeMade tgFakeChat$(chatId, "private"), chatId, m
END SUB

' A message with a location.
SUB TgFakeLocation (chatId AS STRING, latitude AS DOUBLE, longitude AS DOUBLE)
    tgFakeMade tgFakeChat$(chatId, "private"), chatId, wnJsonPair$("location", "{" + wnJsonPair$("latitude", tgDecimal$(latitude)) + "," + wnJsonPair$("longitude", tgDecimal$(longitude)) + "}")
END SUB

' An inline query: user userId types "@this_bot query".
SUB TgFakeQuery (userId AS STRING, query AS STRING)
    DIM m AS STRING
    m = wnJsonField$("id", "iq" + LTRIM$(STR$(tggFakeSeq + 1))) + "," + wnJsonPair$("from", tgFakeUser$(userId)) + "," + wnJsonField$("query", query) + "," + wnJsonField$("offset", "")
    TgFakeUpdate "{" + wnJsonPair$("inline_query", "{" + m + "}") + "}"
END SUB

' The bytes TgDownload and TgFileData get in record mode from now on.
SUB TgFakeFile (bytes AS STRING)
    tggFakeFile = bytes
END SUB

' The Bot API method of kept request n ("sendMessage"), and a field of its
' JSON body: TgRecordedField(3, "reply_markup.inline_keyboard[0][0].text").
FUNCTION TgRecordedName$ (n AS LONG)
    DIM u AS STRING
    u = TgRecordedUrl$(n)
    TgRecordedName$ = MID$(u, _INSTRREV(u, "/") + 1)
END FUNCTION

FUNCTION TgRecordedField$ (n AS LONG, path AS STRING)
    DIM h AS INTEGER
    IF LEFT$(TgRecordedBody$(n), 1) <> "{" THEN EXIT FUNCTION
    h = Json_Parse(TgRecordedBody$(n))
    IF h = 0 THEN EXIT FUNCTION
    TgRecordedField$ = Json_Str(h, path)
    Json_Free h
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

' Takes the next update of the queue as the update of this turn.
FUNCTION tgNext%
    DIM i AS LONG
    tgNext% = 0
    IF tggKind = "callback_query" AND NOT tggAnswered AND tggCur <> 0 THEN TgAnswer
    IF tggCur THEN
        ' after Json_FreeAll the number may be a value of the program
        IF VAL(Json_Str(tggCur, "update_id")) + 1 = tggOffset THEN Json_Free tggCur
        tggCur = 0
    END IF
    tggUpd = "": tggKind = "": tggMsg = "": tggAnswered = 0: tggCommand = "": tggData = "": tggWho = ""
    IF tggKeepFile <> "" THEN tgKeepSave
    IF tggQAt >= tggQN OR tggStop THEN EXIT FUNCTION
    tggQAt = tggQAt + 1
    tggUpd = tggQ(tggQAt): tggQ(tggQAt) = ""
    IF tggAhead THEN tggCur = tggAhead: tggAhead = 0 ELSE tggCur = Json_Parse(tggUpd)
    ' one that cannot be read: tgFetch asks again from here on and looks closer
    IF tggCur = 0 THEN tggQN = 0: tggQAt = 0: EXIT FUNCTION
    tggOffset = VAL(Json_Str(tggCur, "update_id")) + 1
    FOR i = 0 TO Json_Count(tggCur) - 1
        IF Json_Key(tggCur, i) <> "update_id" THEN tggKind = Json_Key(tggCur, i): EXIT FOR
    NEXT
    SELECT CASE tggKind
        CASE "callback_query"
            IF Json_Has(tggCur, "callback_query.message") THEN tggMsg = "callback_query.message"
            tggData = tgGet("callback_query.data")
        CASE "message", "edited_message", "channel_post", "edited_channel_post", "business_message", "edited_business_message"
            tggMsg = tggKind
            tggCommand = tgCommandOf$(TgText$)
    END SELECT
    tgNext% = -1
END FUNCTION

' The command a text starts with, without / and @bot; "" when it is none, or
' one for another bot.
FUNCTION tgCommandOf$ (text AS STRING)
    DIM w AS STRING, at AS LONG
    IF LEFT$(text, 1) <> "/" THEN EXIT FUNCTION
    at = tgWordEnd(text)
    IF at THEN w = LCASE$(MID$(text, 2, at - 2)) ELSE w = LCASE$(MID$(text, 2))
    at = INSTR(w, "@")
    IF at THEN
        IF tggUser <> "" AND MID$(w, at + 1) <> LCASE$(tggUser) THEN EXIT FUNCTION
        w = LEFT$(w, at - 1)
    END IF
    tgCommandOf$ = w
END FUNCTION

' Puts the text of an update into the queue.
SUB tgQueue (update AS STRING)
    IF tggQAt >= tggQN THEN tggQAt = 0: tggQN = 0
    IF tggQN < tggMaxQueue THEN tggQN = tggQN + 1: tggQ(tggQN) = update
END SUB

' Before the first update: getMe tells whether the token is right and what the
' bot is called. 0 when Telegram did not answer; pause is the wait after that.
FUNCTION tgStart% (pause AS DOUBLE)
    DIM r AS STRING, h AS INTEGER
    tgStart% = -1
    IF tggStarted THEN EXIT FUNCTION
    IF tgNoToken THEN PRINT "telegram: no bot token (TgToken token$)": SYSTEM 1
    r = tgApi("getMe", "")
    IF tggStatus = 401 OR tggStatus = 404 THEN PRINT "telegram: the bot token was refused (" + tggError + ")": SYSTEM 1
    IF NOT tggOk THEN tgBackoff pause: tgStart% = 0: EXIT FUNCTION
    tggStarted = -1
    IF tggKeepFile <> "" AND NOT tggKeepRead THEN tgKeepRead
    h = Json_Parse(r)
    IF h THEN tggUser = Json_Str(h, "result.username"): Json_Free h
END FUNCTION

' Asks for updates (getUpdates) and puts them in the queue.
SUB tgFetch (waitSeconds AS LONG)
    STATIC pause AS DOUBLE
    DIM b AS STRING, h AS INTEGER, n AS LONG, i AS LONG, limit AS LONG, first AS DOUBLE
    IF NOT tgStart(pause) THEN EXIT SUB
    DO
        b = "{" + wnJsonPair$("timeout", LTRIM$(STR$(waitSeconds)))
        IF tggOffset > 0 THEN b = b + "," + wnJsonPair$("offset", tgNum$(tggOffset))
        IF tggAllow <> "" THEN b = b + "," + wnJsonPair$("allowed_updates", tggAllow)
        IF limit THEN b = b + "," + wnJsonPair$("limit", LTRIM$(STR$(limit)))
        tgRequest "getUpdates", b + "}", "Content-Type: application/json", (waitSeconds + 15) * 1000
        first = -1
        IF tggStatus = 200 THEN
            IF tgCutUpdates(limit, first) THEN tggOk = -1: pause = 0: EXIT SUB
        END IF
        tgReadAnswer
        IF tggOk THEN EXIT DO
        IF tggStatus = 401 OR tggStatus = 404 THEN PRINT "telegram: the bot token was refused (" + tggError + ")": SYSTEM 1
        IF tggStatus = 409 THEN PRINT "telegram: getUpdates was refused (" + tggError + "); another copy of the bot runs, or a webhook is set (TgCall " + CHR$(34) + "deleteWebhook" + CHR$(34) + ", " + CHR$(34) + "{}" + CHR$(34) + ")": SYSTEM 1
        ' updates that cannot be parsed (Json_Parse has room for 32767 values):
        ' ask for fewer, down to one, and step past that one
        IF tggStatus <> 200 OR first < tggOffset THEN tgBackoff pause: EXIT SUB
        IF limit = 1 THEN
            IF NOT tgJsonRoom THEN tgBackoff pause: EXIT SUB
            tggOffset = first + 1
            tggError = "update " + tgNum$(first) + " cannot be read"
            PRINT "telegram: " + tggError + " and is skipped"
            pause = 0
            EXIT SUB
        END IF
        IF limit = 0 THEN limit = 50 ELSE limit = limit \ 2
    LOOP
    ' the answer of another server than Telegram's, written in another way
    pause = 0
    h = tgAnswerJson
    n = Json_Count(h, "result")
    FOR i = 0 TO n - 1
        tgQueue Json_Stringify(Json_Get(h, "result[" + LTRIM$(STR$(i)) + "]"))
    NEXT
    tgDropAnswer
END SUB

' Cuts the answer to getUpdates into its updates and puts them in the queue,
' which takes far less time than Json_Parse for all of them; every one is parsed
' in its turn, the first one here. 0 when that does not work; then first is the
' update_id of the first update, or -1 when the text is no whole answer (an error
' page of a proxy) or holds more updates than the limit asked for (0: no limit).
FUNCTION tgCutUpdates% (limit AS LONG, first AS DOUBLE)
    DIM i AS LONG, start AS LONG, from AS LONG, depth AS LONG, c AS LONG, n AS LONG, values AS LONG, size AS LONG, rest AS STRING
    tgCutUpdates% = 0
    first = -1
    IF LEFT$(tgTrim$(LEFT$(tggAnswer, 100)), 1) <> "{" OR RIGHT$(tgTrim$(RIGHT$(tggAnswer, 100)), 1) <> "}" THEN EXIT FUNCTION
    size = LEN(tggAnswer)
    FOR i = 1 TO size
        c = ASC(tggAnswer, i)
        SELECT CASE c
            CASE 123, 91
                depth = depth + 1: values = values + 1
                IF depth = 3 THEN from = i: n = n + 1
            CASE 125, 93
                depth = depth - 1
                IF depth = 2 THEN tgQueue MID$(tggAnswer, from, i - from + 1)
            CASE 44: values = values + 1
            CASE 34
                start = i
                DO
                    i = i + 1
                    IF i > size THEN first = -1: tggQN = 0: EXIT FUNCTION
                    c = ASC(tggAnswer, i)
                    IF c = 92 THEN i = i + 1
                LOOP UNTIL c = 34
                ' {"result":[{"update_id": is three deep
                IF depth = 3 AND i - start = 10 AND first < 0 THEN
                    rest = tgTrim$(MID$(tggAnswer, i + 1, 40))
                    IF MID$(tggAnswer, start, 11) = wnJsonText$("update_id") AND LEFT$(rest, 1) = ":" THEN first = VAL(MID$(rest, 2))
                END IF
        END SELECT
    NEXT
    IF depth <> 0 THEN first = -1
    IF depth = 0 AND values < 32000 AND LEFT$(tggAnswer, 21) = "{" + wnJsonPair$("ok", "true") + "," + wnJsonPair$("result", "[") THEN
        IF tggQN THEN tggAhead = Json_Parse(tggQ(1))
        IF tggAhead <> 0 OR n = 0 THEN tgCutUpdates% = -1: EXIT FUNCTION
    END IF
    tggQN = 0
    IF limit > 0 AND n > limit THEN first = -1
END FUNCTION

' -1 when Json_Parse has room for 16000 values; 0 when the program itself
' holds so many that an update may not be to blame.
FUNCTION tgJsonRoom%
    DIM t AS STRING, i AS LONG, h AS INTEGER
    t = STRING$(31999, "0")
    FOR i = 2 TO 31998 STEP 2: ASC(t, i) = 44: NEXT
    h = Json_Parse("[" + t + "]")
    IF h THEN Json_Free h: tgJsonRoom% = -1 ELSE tgJsonRoom% = 0
END FUNCTION

' How long to wait before asking again after a failure: 1 s, 2 s, 4 s ... up
' to 30 s, or what Telegram said (retry_after, or the Retry-After header).
SUB tgBackoff (pause AS DOUBLE)
    DIM ra AS DOUBLE
    IF pause = 0 THEN pause = 1 ELSE pause = pause * 2
    IF pause > 30 THEN pause = 30
    ra = tggRetry
    IF ra <= 0 AND tggStatus = 429 AND NOT tggRec THEN ra = VAL(Http_Header("retry-after"))
    IF ra > 0 THEN tggPause = ra ELSE tggPause = pause
    tggPauseFrom = TIMER(.001)
END SUB

' The seconds of that wait that are left (0 in record mode).
FUNCTION tgPauseLeft#
    DIM t AS DOUBLE
    tgPauseLeft# = 0
    IF tggRec OR tggPause = 0 THEN EXIT FUNCTION
    t = TIMER(.001) - tggPauseFrom
    IF t >= 0 AND t < tggPause THEN tgPauseLeft# = tggPause - t ELSE tggPause = 0
END FUNCTION

' Tells Telegram the updates up to the last one handled are done.
SUB tgConfirm
    DIM r AS STRING
    STATIC done AS LONG
    IF done OR tggOffset = 0 THEN EXIT SUB
    done = -1
    r = tgApi("getUpdates", "{" + wnJsonPair$("offset", tgNum$(tggOffset)) + "," + wnJsonPair$("limit", "1") + "," + wnJsonPair$("timeout", "0") + "}")
END SUB

' Sends a photo, document, video ...: by URL or file_id, or a file uploaded.
SUB tgSendFile (method AS STRING, field AS STRING, chatId AS STRING, what AS STRING, caption AS STRING)
    DIM flags AS STRING
    tggFldN = 0
    tgAddChat chatId
    tgAddFile field, what
    IF caption <> "" THEN tgAddText "caption", caption
    flags = "M"
    IF caption <> "" OR tggFldKind(tggFldN) < 2 THEN flags = "P M"
    IF field = "photo" OR field = "video" OR field = "animation" THEN flags = flags + " S A"
    tgFinish method, flags
END SUB

' One field of a multipart/form-data body.
FUNCTION tgPart$ (bd AS STRING, field AS STRING, value AS STRING)
    DIM crlf AS STRING
    crlf = CHR$(13) + CHR$(10)
    tgPart$ = "--" + bd + crlf + "Content-Disposition: form-data; name=" + CHR$(34) + field + CHR$(34) + crlf + crlf + value + crlf
END FUNCTION

' Sends the fields made with tgAdd..., together with what was set for the next
' message; that is gone after this. flags: E is an edit (no topic, sound,
' reply), F a forward (no reply), P parse_mode, L link preview, S spoiler, A
' caption above, M buttons.
SUB tgFinish (method AS STRING, flags AS STRING)
    DIM i AS LONG, m AS STRING, why AS STRING
    IF tggWrong <> "" THEN why = tggWrong: tgNotSent why: EXIT SUB
    IF INSTR(flags, "P") > 0 AND tggParse <> "" THEN tgAddText "parse_mode", tggParse
    IF INSTR(flags, "E") = 0 THEN
        IF tggThread <> "" THEN tgAddJson "message_thread_id", tggThread
        IF tggSilent THEN tgAddJson "disable_notification", "true"
        IF tggProtect THEN tgAddJson "protect_content", "true"
        IF tggReplyTo <> "" AND INSTR(flags, "F") = 0 THEN tgAddJson "reply_parameters", "{" + tggReplyTo + "}"
    END IF
    IF INSTR(flags, "L") > 0 AND tggPreview <> "" THEN tgAddJson "link_preview_options", tggPreview
    IF INSTR(flags, "S") > 0 AND tggSpoiler <> 0 THEN tgAddJson "has_spoiler", "true"
    IF INSTR(flags, "A") > 0 AND tggAbove <> 0 THEN tgAddJson "show_caption_above_media", "true"
    IF INSTR(flags, "M") THEN m = tgMarkup$
    IF m <> "" THEN tgAddJson "reply_markup", m
    FOR i = 1 TO tggWithN
        tgAddField tggWithName(i), tggWithVal(i), tggWithKind(i)
    NEXT
    tgClearNext
    tgSendFields method
END SUB

' Forgets what was made for the next message.
SUB tgClearNext
    tggRows = "": tggRow = "": tggKbKind = 0: tggStyle = ""
    tggKbOnce = 0: tggKbPersist = 0: tggKbSelect = 0: tggKbFull = 0: tggKbHint = ""
    tggThread = "": tggSilent = 0: tggProtect = 0: tggReplyTo = "": tggPreview = ""
    tggSpoiler = 0: tggAbove = 0: tggWithN = 0: tggWrong = ""
END SUB

' What is wrong with the message being made (the first thing counts); it is
' not sent then.
SUB tgWrong (why AS STRING)
    IF tggWrong = "" THEN tggWrong = why
END SUB

' One more field of the request being made; a field of the same name gets the
' new value.
SUB tgAddField (fname AS STRING, value AS STRING, kind AS LONG)
    DIM i AS LONG
    FOR i = 1 TO tggFldN
        IF tggFldName(i) = fname THEN EXIT FOR
    NEXT
    IF i > 48 THEN EXIT SUB ' never: a message has far fewer
    IF i > tggFldN THEN tggFldN = i
    tggFldName(i) = fname: tggFldVal(i) = value: tggFldKind(i) = kind: tggFldFile(i) = ""
END SUB

SUB tgAddText (fname AS STRING, value AS STRING)
    tgAddField fname, value, 1
END SUB

SUB tgAddJson (fname AS STRING, value AS STRING)
    tgAddField fname, value, 0
END SUB

' The chat a request is for.
SUB tgAddChat (chatId AS STRING)
    IF tgIsInt(chatId) THEN tgAddJson "chat_id", chatId ELSE tgAddText "chat_id", chatId
END SUB

' The message an edit is for: chat and message, or a message of inline mode.
SUB tgAddTarget (chatId AS STRING, messageId AS STRING)
    IF chatId = "" AND messageId <> "" THEN tgAddText "inline_message_id", messageId: EXIT SUB
    IF chatId = "" AND TgInlineMessage$ <> "" THEN tgAddText "inline_message_id", TgInlineMessage$: EXIT SUB
    tgAddChat chatId
    tgAddJson "message_id", tgNumJson(messageId)
END SUB

SUB tgAddPlace (latitude AS DOUBLE, longitude AS DOUBLE)
    IF tgBadPlace(latitude, longitude) THEN EXIT SUB
    tgAddJson "latitude", tgDecimal$(latitude)
    tgAddJson "longitude", tgDecimal$(longitude)
END SUB

' -1 when this is no place on the earth.
FUNCTION tgBadPlace% (latitude AS DOUBLE, longitude AS DOUBLE)
    IF latitude >= -90 AND latitude <= 90 AND longitude >= -180 AND longitude <= 180 THEN EXIT FUNCTION
    tgWrong "a latitude is -90 to 90 and a longitude -180 to 180"
    tgBadPlace% = -1
END FUNCTION

' A field that is a file: a URL or file_id as text, a file here as its bytes.
SUB tgAddFile (fname AS STRING, what AS STRING)
    DIM failed AS LONG, p AS LONG, short AS STRING, f AS LONG, size AS _INTEGER64, one AS _BYTE
    IF LEFT$(what, LEN(tggMade)) = tggMade THEN
        ' from TgMakeFile: the name, a zero byte, the bytes
        p = INSTR(LEN(tggMade) + 1, what, CHR$(0))
        short = MID$(what, LEN(tggMade) + 1, p - LEN(tggMade) - 1)
        IF p = LEN(what) THEN tgWrong "no bytes for " + short: EXIT SUB
        tgAddField fname, "", 2
        tggFldVal(tggFldN) = MID$(what, p + 1): tggFldSize(tggFldN) = LEN(what) - p
        tggFldFile(tggFldN) = short
        EXIT SUB
    END IF
    IF tgIsUrl(what) THEN tgAddText fname, what: EXIT SUB
    IF NOT _FILEEXISTS(what) THEN tgAddText fname, what: EXIT SUB
    f = FREEFILE
    TRY
        OPEN what FOR BINARY ACCESS READ AS #f
        size = LOF(f)
        IF size > 0 THEN GET #f, 1, one ' another program may have locked it
    CATCH failed
    END TRY
    CLOSE #f
    IF failed THEN tgWrong "cannot read " + what + ": " + _ERRORMESSAGE$(failed): EXIT SUB
    IF size > 2000000000 THEN tgWrong what + " is too large to send": EXIT SUB
    tgAddField fname, what, 3
    tggFldSize(tggFldN) = size
    short = what
    p = _INSTRREV(short, "/"): IF p THEN short = MID$(short, p + 1)
    p = _INSTRREV(short, "\"): IF p THEN short = MID$(short, p + 1)
    tggFldFile(tggFldN) = short
END SUB

' A file of an album or of TgEditMedia as JSON; a file here goes along as the
' part called part.
FUNCTION tgMedia$ (kind AS STRING, file AS STRING, caption AS STRING, part AS STRING)
    DIM b AS STRING, n AS LONG
    n = tggFldN
    tgAddFile part, file
    b = wnJsonField$("type", kind) + ","
    IF tggFldN = n THEN tgMedia$ = "{}": EXIT FUNCTION ' the file cannot be read: nothing is sent
    IF tggFldKind(tggFldN) >= 2 THEN b = b + wnJsonField$("media", "attach://" + part) ELSE b = b + wnJsonField$("media", file): tggFldN = n
    IF kind = "photo" OR kind = "video" OR kind = "animation" THEN
        b = b + tgCaption$(caption)
        IF tggSpoiler THEN b = b + "," + wnJsonPair$("has_spoiler", "true")
    ELSEIF caption <> "" THEN
        b = b + "," + wnJsonField$("caption", caption)
        IF tggParse <> "" THEN b = b + "," + wnJsonField$("parse_mode", tggParse)
    END IF
    tgMedia$ = "{" + b + "}"
END FUNCTION

' ,"caption":... with its parse mode and place ("" for no caption).
FUNCTION tgCaption$ (caption AS STRING)
    DIM b AS STRING
    IF caption = "" THEN EXIT FUNCTION
    b = "," + wnJsonField$("caption", caption)
    IF tggParse <> "" THEN b = b + "," + wnJsonField$("parse_mode", tggParse)
    IF tggAbove THEN b = b + "," + wnJsonPair$("show_caption_above_media", "true")
    tgCaption$ = b
END FUNCTION

' Sends the fields: as JSON, or as multipart/form-data when a file is in them.
SUB tgSendFields (method AS STRING)
    DIM i AS LONG, b AS STRING, bd AS STRING, size AS DOUBLE, files AS LONG, failed AS LONG, r AS STRING
    FOR i = 1 TO tggFldN
        IF tggFldKind(i) >= 2 THEN files = files + 1: size = size + tggFldSize(i)
    NEXT
    tggFakeRich = -1
    IF files = 0 THEN
        FOR i = 1 TO tggFldN
            IF i > 1 THEN b = b + ","
            IF tggFldKind(i) = 1 THEN b = b + wnJsonField$(tggFldName(i), tggFldVal(i)) ELSE b = b + wnJsonPair$(tggFldName(i), tggFldVal(i))
        NEXT
        r = tgApi(method, "{" + b + "}")
    ELSEIF size > 2000000000 THEN
        tgFail "the files are too large to send"
    ELSE
        bd = "qbnex-telegram-" + tgNum$(size) + "-boundary"
        DO UNTIL tgMakeBody(bd, b, failed)
            bd = bd + "x" ' the boundary was in one of the files
        LOOP
        IF failed THEN tgFail "cannot read the file: " + _ERRORMESSAGE$(failed) ELSE tgCallRaw method, b, "Content-Type: multipart/form-data; boundary=" + bd, 120000
    END IF
    tggFakeRich = 0
    tgTakeSent
    FOR i = 1 TO tggFldN: tggFldVal(i) = "": NEXT
    tggFldN = 0
END SUB

' Puts the fields into one multipart/form-data body, files last. b gets its full
' length at once and files come in pieces, so that a large file is in memory only
' once. 0 when the boundary bd is in one of the fields.
FUNCTION tgMakeBody% (bd AS STRING, b AS STRING, failed AS LONG)
    DIM i AS LONG, k AS LONG, at AS LONG, all AS LONG, from AS LONG, size AS LONG, f AS LONG, crlf AS STRING, piece AS STRING
    REDIM part(1 TO tggFldN) AS STRING
    crlf = CHR$(13) + CHR$(10)
    tgMakeBody% = 0
    FOR i = 1 TO tggFldN
        IF tggFldKind(i) < 2 THEN
            IF INSTR(tggFldVal(i), bd) THEN EXIT FUNCTION
            part(i) = tgPart$(bd, tggFldName(i), tggFldVal(i))
            all = all + LEN(part(i))
        ELSE
            part(i) = "--" + bd + crlf + "Content-Disposition: form-data; name=" + CHR$(34) + tggFldName(i) + CHR$(34) + "; filename=" + CHR$(34) + tgPartName$(tggFldFile(i)) + CHR$(34) + crlf
            part(i) = part(i) + "Content-Type: application/octet-stream" + crlf + crlf
            all = all + LEN(part(i)) + tggFldSize(i) + 2
        END IF
    NEXT
    b = "" ' that of the try before
    b = SPACE$(all + LEN(bd) + 6)
    at = 1
    FOR k = 0 TO 1
        FOR i = 1 TO tggFldN
            IF (tggFldKind(i) >= 2) = -k THEN
                MID$(b, at) = part(i): at = at + LEN(part(i))
                IF k THEN
                    from = at
                    IF tggFldKind(i) = 2 THEN
                        MID$(b, at) = tggFldVal(i): at = at + tggFldSize(i)
                    ELSE
                        f = FREEFILE
                        TRY
                            OPEN tggFldVal(i) FOR BINARY ACCESS READ AS #f
                            DO WHILE at < from + tggFldSize(i)
                                size = from + tggFldSize(i) - at
                                IF size > 1048576 THEN size = 1048576
                                piece = SPACE$(size)
                                GET #f, , piece
                                MID$(b, at) = piece: at = at + LEN(piece)
                            LOOP
                        CATCH failed
                        END TRY
                        CLOSE #f
                        IF failed THEN tgMakeBody% = -1: EXIT FUNCTION
                    END IF
                    MID$(b, at) = crlf: at = at + 2
                    IF INSTR(from, b, bd) THEN EXIT FUNCTION
                END IF
            END IF
        NEXT
    NEXT
    MID$(b, at) = "--" + bd + "--" + crlf
    tgMakeBody% = -1
END FUNCTION

' A file name inside a header: no quotes or line breaks.
FUNCTION tgPartName$ (fname AS STRING)
    DIM r AS STRING, i AS LONG
    FOR i = 1 TO LEN(fname)
        SELECT CASE ASC(fname, i)
            CASE 34: r = r + "%22"
            CASE 13: r = r + "%0D"
            CASE 10: r = r + "%0A"
            CASE ELSE: r = r + MID$(fname, i, 1)
        END SELECT
    NEXT
    tgPartName$ = r
END FUNCTION

' Keeps a field of TgWith for the next message.
SUB tgAddWith (fname AS STRING, value AS STRING, kind AS LONG)
    DIM i AS LONG
    FOR i = 1 TO LEN(fname)
        IF INSTR("abcdefghijklmnopqrstuvwxyz_0123456789", MID$(fname, i, 1)) = 0 THEN tgWrong "there is no field " + fname: EXIT SUB
    NEXT
    IF fname = "" THEN tgWrong "TgWith needs the name of a field": EXIT SUB
    IF tggWithN >= 16 THEN tgWrong "a message takes 16 fields of TgWith": EXIT SUB
    tggWithN = tggWithN + 1
    tggWithName(tggWithN) = fname: tggWithVal(tggWithN) = value: tggWithKind(tggWithN) = kind
END SUB

' Forwards or copies one message, or many ("5,6,7").
SUB tgPass (method AS STRING, toChat AS STRING, fromChat AS STRING, messageId AS STRING, caption AS STRING)
    DIM ids AS STRING, n AS LONG, flags AS STRING
    ids = tgIdList$(messageId, n)
    tggFldN = 0
    tgAddChat toChat
    IF tgIsInt(fromChat) THEN tgAddJson "from_chat_id", fromChat ELSE tgAddText "from_chat_id", fromChat
    IF n > 1 THEN
        IF n > 100 THEN tgWrong "100 messages at once are the most"
        IF caption <> "" THEN tgWrong "a new caption is for one message"
        tgAddJson "message_ids", "[" + ids + "]"
        tgFinish method + "s", "F"
        EXIT SUB
    END IF
    tgAddJson "message_id", ids
    flags = "F"
    IF method = "copyMessage" THEN flags = "A M"
    IF caption <> "" THEN tgAddText "caption", caption: flags = "P A M"
    tgFinish method, flags
END SUB

' Message ids written as "5,6,7", in rising order without doubles, as
' Telegram wants them; n is how many. "0" when one is no number.
FUNCTION tgIdList$ (text AS STRING, n AS LONG)
    DIM rest AS STRING, one AS STRING, r AS STRING, i AS LONG, k AS LONG
    REDIM ids(1 TO 16) AS STRING
    n = 0
    tgIdList$ = "0"
    rest = text
    DO WHILE rest <> ""
        one = tgTakeWord$(rest)
        IF one <> "" THEN
            IF NOT tgIsInt(one) OR LEN(one) > 15 THEN n = 0: EXIT FUNCTION
            ' where it goes: most lists are in order already, so look from the end
            i = n
            DO WHILE i > 0
                IF VAL(ids(i)) <= VAL(one) THEN EXIT DO
                i = i - 1
            LOOP
            IF i > 0 THEN k = (VAL(ids(i)) = VAL(one)) ELSE k = 0
            IF NOT k THEN
                n = n + 1
                IF n > 1000 THEN EXIT FUNCTION
                IF n > UBOUND(ids) THEN REDIM _PRESERVE ids(1 TO n * 2) AS STRING
                FOR k = n TO i + 2 STEP -1: ids(k) = ids(k - 1): NEXT
                ids(i + 1) = one
            END IF
        END IF
    LOOP
    IF n = 0 THEN EXIT FUNCTION
    FOR i = 1 TO n
        IF i > 1 THEN r = r + ","
        r = r + ids(i)
    NEXT
    tgIdList$ = r
END FUNCTION

' Calls a method that makes no message; body is the members of its JSON.
SUB tgDo (method AS STRING, body AS STRING)
    DIM r AS STRING
    tggFakeRich = -1
    r = tgApi(method, "{" + body + "}")
    tggFakeRich = 0
END SUB

' The same for a chat, and for a user in a chat (more starts with a comma).
SUB tgChatDo (method AS STRING, chatId AS STRING, more AS STRING)
    IF more = "" THEN tgDo method, wnJsonPair$("chat_id", tgChatJson(chatId)) ELSE tgDo method, wnJsonPair$("chat_id", tgChatJson(chatId)) + "," + more
END SUB

' The scope and language of a list of commands, as ,"name":value pairs.
FUNCTION tgScope$ (scope AS STRING, language AS STRING, bad AS LONG)
    DIM r AS STRING, kind AS STRING, chat AS STRING, user AS STRING, p AS LONG
    bad = 0
    kind = tgTrim$(scope)
    p = INSTR(kind, ":")
    IF p THEN chat = MID$(kind, p + 1): kind = LEFT$(kind, p - 1)
    p = INSTR(chat, ":")
    IF p THEN user = MID$(chat, p + 1): chat = LEFT$(chat, p - 1)
    kind = LCASE$(kind)
    SELECT CASE kind
        CASE "": bad = (chat <> "")
        CASE "default", "all_private_chats", "all_group_chats", "all_chat_administrators": bad = (chat <> "")
        CASE "chat", "chat_administrators": bad = (chat = "" OR user <> "")
        CASE "chat_member": bad = (chat = "" OR NOT tgIsInt(user))
        CASE ELSE: bad = -1
    END SELECT
    IF bad THEN EXIT FUNCTION
    IF kind <> "" THEN
        r = wnJsonField$("type", kind)
        IF chat <> "" THEN r = r + "," + wnJsonPair$("chat_id", tgChatJson(chat))
        IF user <> "" THEN r = r + "," + wnJsonPair$("user_id", user)
        r = "," + wnJsonPair$("scope", "{" + r + "}")
    END IF
    IF language <> "" THEN r = r + "," + wnJsonField$("language_code", language)
    tgScope$ = r
END FUNCTION

' The Unix time (seconds, UTC) of now, and of so many seconds from now.
FUNCTION tgUnix#
    tgUnix# = INT(Date_Now / 1000)
END FUNCTION

' The answer options of a poll as JSON; n is how many.
FUNCTION tgOptions$ (options AS STRING, n AS LONG)
    DIM rest AS STRING, one AS STRING, r AS STRING
    n = 0
    rest = options
    DO WHILE rest <> ""
        one = tgTake$(rest)
        IF one <> "" THEN
            IF n THEN r = r + ","
            r = r + "{" + wnJsonField$("text", one) + "}"
            n = n + 1
        END IF
    LOOP
    tgOptions$ = "[" + r + "]"
END FUNCTION

' Where the steps and values of this turn belong: its chat and user.
FUNCTION tgNoteWho$
    DIM chat AS STRING, who AS STRING
    IF tggCur = 0 THEN EXIT FUNCTION
    IF tggWho = "" THEN
        chat = TgEventChat$: who = TgFrom$
        IF chat <> "" OR who <> "" THEN tggWho = chat + ":" + who
    END IF
    tgNoteWho$ = tggWho
END FUNCTION

' Which chain of tggNoteHead the notes of a user are in.
FUNCTION tgNoteChain& (who AS STRING)
    DIM i AS LONG, h AS LONG
    FOR i = 1 TO LEN(who): h = (h * 31 + ASC(who, i)) AND 1048575: NEXT
    tgNoteChain& = h MOD 1024
END FUNCTION

FUNCTION tgFindNote& (who AS STRING, note AS STRING)
    DIM i AS LONG
    i = tggNoteHead(tgNoteChain(who))
    DO WHILE i
        IF tggNoteName(i) = note THEN
            IF tggNoteKey(i) = who THEN tgFindNote& = i: EXIT FUNCTION
        END IF
        i = tggNoteNext(i)
    LOOP
END FUNCTION

FUNCTION tgNote$ (note AS STRING)
    DIM who AS STRING, i AS LONG
    who = tgNoteWho$
    IF who = "" THEN EXIT FUNCTION
    i = tgFindNote(who, note)
    IF i THEN tgNote$ = tggNoteVal(i)
END FUNCTION

SUB tgSetNote (note AS STRING, value AS STRING)
    DIM who AS STRING
    who = tgNoteWho$
    IF who = "" THEN tgFail "steps and values work in the turn of an update": EXIT SUB
    tgChangeNote who, note, value
END SUB

' Keeps a value under a name, or with "" forgets it.
SUB tgChangeNote (who AS STRING, note AS STRING, value AS STRING)
    DIM i AS LONG
    i = tgFindNote(who, note)
    IF i = 0 AND value = "" THEN EXIT SUB
    IF tggKeepFile <> "" THEN tgKeepNote who, note, value
    IF i = 0 THEN tgPutNote who, note, value: EXIT SUB
    IF value = "" THEN tgDropNote i ELSE tggNoteVal(i) = value
END SUB

' A new note; the oldest one goes when there are too many.
SUB tgPutNote (who AS STRING, note AS STRING, value AS STRING)
    DIM n AS LONG, c AS LONG
    IF tggNoteLive >= tggMaxNotes THEN
        n = 1
        DO WHILE tggNoteKey(n) = "": n = n + 1: LOOP
        tgDropNote n
    END IF
    n = UBOUND(tggNoteKey)
    IF tggNoteN = n THEN
        IF tggNoteLive * 2 > n THEN
            n = n * 2
            REDIM _PRESERVE tggNoteKey(1 TO n) AS STRING
            REDIM _PRESERVE tggNoteName(1 TO n) AS STRING
            REDIM _PRESERVE tggNoteVal(1 TO n) AS STRING
            REDIM _PRESERVE tggNoteNext(1 TO n) AS LONG
        ELSE
            tgPackNotes
        END IF
    END IF
    tggNoteN = tggNoteN + 1: tggNoteLive = tggNoteLive + 1
    tggNoteKey(tggNoteN) = who: tggNoteName(tggNoteN) = note: tggNoteVal(tggNoteN) = value
    c = tgNoteChain(who)
    tggNoteNext(tggNoteN) = tggNoteHead(c): tggNoteHead(c) = tggNoteN
END SUB

' Closes the free places between the notes; their order stays.
SUB tgPackNotes
    DIM i AS LONG, n AS LONG, c AS LONG
    FOR c = 0 TO 1023: tggNoteHead(c) = 0: NEXT
    FOR i = 1 TO tggNoteN
        IF tggNoteKey(i) <> "" THEN
            n = n + 1
            IF n < i THEN tggNoteKey(n) = tggNoteKey(i): tggNoteName(n) = tggNoteName(i): tggNoteVal(n) = tggNoteVal(i): tggNoteVal(i) = ""
            c = tgNoteChain(tggNoteKey(n))
            tggNoteNext(n) = tggNoteHead(c): tggNoteHead(c) = n
        END IF
    NEXT
    tggNoteN = n
END SUB

SUB tgDropNote (at AS LONG)
    tggNoteKey(at) = "": tggNoteName(at) = "": tggNoteVal(at) = ""
    tggNoteLive = tggNoteLive - 1
END SUB

' The number of the bot: the part of the token that is no secret.
FUNCTION tgBotId$
    DIM p AS LONG
    p = INSTR(tggToken, ":")
    IF p > 1 AND p < 22 THEN tgBotId$ = LEFT$(tggToken, p - 1)
END FUNCTION

' Reads the file of TgKeepState: the line "qbnex-telegram-state 1", a line of
' 80 characters with the bot, the next update and when, one line for every step
' and value, and then what has changed since: lines of the same kinds (the value
' "" is one that was forgotten), where the last one counts.
SUB tgKeepRead
    DIM t AS STRING, h AS INTEGER, p AS LONG, q AS LONG, failed AS LONG, from AS STRING, since AS DOUBLE, fresh AS LONG
    tggKeepRead = -1
    from = tggKeepFile
    IF NOT _FILEEXISTS(from) THEN from = from + ".tmp" ' the program ended between two steps of tgKeepWrite
    IF NOT _FILEEXISTS(from) THEN EXIT SUB
    tgReadFile from, 0, t, failed
    IF failed THEN
        PRINT "telegram: cannot read " + from + "; nothing is kept"
        tggKeepFile = "": EXIT SUB
    END IF
    p = INSTR(t, CHR$(10))
    IF LEFT$(t, p) <> "qbnex-telegram-state 1" + CHR$(10) THEN EXIT SUB
    fresh = (tggOffset = 0)
    DO WHILE p < LEN(t)
        q = INSTR(p + 1, t, CHR$(10))
        IF q = 0 THEN EXIT DO
        h = Json_Parse(MID$(t, p + 1, q - p - 1))
        IF h THEN
            IF Json_Type(h) = "object" THEN
                IF Json_Str(h, "bot") <> tgBotId$ THEN
                    Json_Free h
                    PRINT "telegram: " + from + " belongs to another bot; nothing is kept"
                    tggKeepFile = "": EXIT SUB
                END IF
                ' after a week without updates Telegram may count from anywhere
                since = tgUnix# - Json_Num(h, "time")
                IF fresh AND since >= 0 AND since < 6 * 86400# THEN tggOffset = Json_Num(h, "offset"): tggKeepOffset = tggOffset
            ELSEIF Json_Count(h) = 3 THEN
                IF Json_Str(h, "[0]") <> "" THEN tgChangeNote Json_Str(h, "[0]"), Json_Str(h, "[1]"), Json_Str(h, "[2]")
            END IF
            Json_Free h
        END IF
        p = q
    LOOP
    tggKeepLog = "": tggKeepNew = -1 ' the next time it is written without what is old
END SUB

' Writes what changed in the turn. Changed steps and values are added at the end
' of the file in one go with the number of the next update, which takes the same
' short time however many there are; now and then the file is written anew.
SUB tgKeepSave
    DIM failed AS LONG, f AS LONG, head AS STRING
    STATIC told AS LONG
    IF NOT tggKeepRead OR (tggOffset = tggKeepOffset AND tggKeepLog = "" AND (tggKeepMore = 0 OR NOT tggStop)) THEN EXIT SUB
    head = "{" + wnJsonField$("bot", tgBotId$) + "," + wnJsonPair$("offset", tgNum$(tggOffset)) + "," + wnJsonPair$("time", tgNum$(tgUnix#)) + "}"
    head = LEFT$(head + SPACE$(80), 80)
    tggKeepMore = tggKeepMore + LEN(tggKeepLog)
    IF tggKeepMore > 0 AND (tggRec OR tggStop OR tggKeepMore > 200000) THEN tggKeepNew = -1
    f = FREEFILE
    IF tggKeepNew OR NOT _FILEEXISTS(tggKeepFile) THEN
        tgKeepWrite f, head, failed
    ELSE
        TRY
            IF tggKeepMore = 0 THEN
                OPEN tggKeepFile FOR BINARY ACCESS WRITE AS #f
                PUT #f, 24, head
            ELSE
                OPEN tggKeepFile FOR APPEND AS #f
                PRINT #f, tggKeepLog + head + CHR$(10);
                tggKeepMore = tggKeepMore + 81
            END IF
        CATCH failed
        END TRY
        CLOSE #f
    END IF
    tggKeepLog = ""
    IF failed THEN
        IF NOT told THEN PRINT "telegram: cannot write " + tggKeepFile + ": " + _ERRORMESSAGE$(failed)
        told = -1
        tggKeepNew = -1 ' perhaps the next time, and then all of it
        EXIT SUB
    END IF
    tggKeepNew = 0: tggKeepOffset = tggOffset
END SUB

' Remembers a change for tgKeepSave; when there are very many, the whole file is
' written.
SUB tgKeepNote (who AS STRING, note AS STRING, value AS STRING)
    IF LEN(tggKeepLog) < 50000 THEN tggKeepLog = tggKeepLog + tgNoteLine$(who, note, value) ELSE tggKeepNew = -1
END SUB

' A step or value as a line of the state file.
FUNCTION tgNoteLine$ (who AS STRING, note AS STRING, value AS STRING)
    tgNoteLine$ = "[" + wnJsonText$(who) + "," + wnJsonText$(note) + "," + wnJsonText$(value) + "]" + CHR$(10)
END FUNCTION

' Writes the whole file under another name first, so that a program that ends
' in the middle loses nothing.
SUB tgKeepWrite (f AS LONG, head AS STRING, failed AS LONG)
    DIM i AS LONG, t AS STRING, one AS STRING, at AS LONG
    one = "qbnex-telegram-state 1" + CHR$(10) + head + CHR$(10)
    t = SPACE$(LEN(one) + tggNoteLive * 64)
    DO
        IF at + LEN(one) > LEN(t) THEN t = t + SPACE$(LEN(t) + LEN(one))
        MID$(t, at + 1) = one: at = at + LEN(one)
        DO
            i = i + 1
            IF i > tggNoteN THEN EXIT DO
        LOOP WHILE tggNoteKey(i) = ""
        IF i > tggNoteN THEN EXIT DO
        one = tgNoteLine$(tggNoteKey(i), tggNoteName(i), tggNoteVal(i))
    LOOP
    TRY
        OPEN tggKeepFile + ".tmp" FOR OUTPUT AS #f
        PRINT #f, LEFT$(t, at);
        CLOSE #f
        IF _FILEEXISTS(tggKeepFile) THEN KILL tggKeepFile
        NAME tggKeepFile + ".tmp" AS tggKeepFile
        tggKeepMore = 0
    CATCH failed
    END TRY
    CLOSE #f
END SUB

' Reads a file into bytes, all of it or the first ones (most 0: all); failed gets
' the error.
SUB tgReadFile (file AS STRING, most AS LONG, bytes AS STRING, failed AS LONG)
    DIM f AS LONG, size AS _INTEGER64
    failed = 0
    f = FREEFILE
    TRY
        OPEN file FOR BINARY ACCESS READ AS #f
        size = LOF(f)
        IF most > 0 AND size > most THEN size = most
        bytes = SPACE$(size)
        GET #f, , bytes
    CATCH failed
    END TRY
    CLOSE #f
    IF failed THEN bytes = ""
END SUB

' How many bytes of text, from start on, go into one message of limit
' characters: up to a line break, else a space, else a whole letter.
FUNCTION tgCut& (text AS STRING, start AS LONG, limit AS LONG)
    DIM i AS LONG, n AS LONG, c AS LONG, size AS LONG, all AS LONG, nl AS LONG, sp AS LONG
    i = start: all = LEN(text)
    DO WHILE i <= all
        c = ASC(text, i)
        size = 1: n = n + 1
        IF c >= 240 THEN
            size = 4: n = n + 1
        ELSEIF c >= 224 THEN
            size = 3
        ELSEIF c >= 192 THEN
            size = 2
        END IF
        IF n > limit THEN EXIT DO
        i = i + size
        IF c = 10 THEN nl = i - start
        IF c = 32 THEN sp = i - start
    LOOP
    IF i > all THEN tgCut& = all - start + 1: EXIT FUNCTION
    size = i - start
    ' a break near the start would make very small messages; inside tags only a
    ' line break is safe
    IF nl > 0 AND (nl > size \ 4 OR tggParse <> "") THEN tgCut& = nl: EXIT FUNCTION
    IF sp > size \ 4 THEN tgCut& = sp: EXIT FUNCTION
    ' back to where a letter starts; one that is longer than a message is cut
    DO WHILE i > start
        c = ASC(text, i)
        IF c < 128 OR c >= 192 THEN
            IF NOT tgJoins(text, i) THEN EXIT DO
        END IF
        i = i - 1
    LOOP
    IF i > start THEN tgCut& = i - start ELSE tgCut& = size
END FUNCTION

' -1 when what starts at byte i belongs to the letter before it: Thai vowels
' and tone marks above and below, sara am, combining accents, and the parts of
' joined emojis.
FUNCTION tgJoins% (text AS STRING, i AS LONG)
    DIM a AS LONG, b AS LONG, c AS LONG, three AS STRING
    IF i > 3 THEN
        IF MID$(text, i - 3, 3) = CHR$(226) + CHR$(128) + CHR$(141) THEN tgJoins% = -1: EXIT FUNCTION
    END IF
    three = MID$(text, i, 3) + STRING$(3, 0)
    a = ASC(three, 1): b = ASC(three, 2): c = ASC(three, 3)
    SELECT CASE a
        CASE 224
            IF b = 184 AND (c = 177 OR (c >= 179 AND c <= 186)) THEN tgJoins% = -1
            IF b = 185 AND c >= 135 AND c <= 142 THEN tgJoins% = -1
        CASE 204: tgJoins% = -1
        CASE 205: IF b <= 175 THEN tgJoins% = -1
        CASE 226: IF b = 128 AND c = 141 THEN tgJoins% = -1
        CASE 239: IF b = 184 AND c = 143 THEN tgJoins% = -1
        CASE 240: IF b = 159 AND c = 143 AND MID$(text, i + 3, 1) >= CHR$(187) THEN tgJoins% = -1
    END SELECT
END FUNCTION

' The byte where character number units starts, counted as Telegram counts
' (UTF-16: an emoji is 2); past the end when there are not so many.
FUNCTION tgUnitPos& (text AS STRING, units AS DOUBLE)
    DIM i AS LONG, n AS LONG, c AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c < 128 OR c >= 192 THEN
            IF n >= units THEN tgUnitPos& = i: EXIT FUNCTION
            n = n + 1
            IF c >= 240 THEN n = n + 1
        END IF
    NEXT
    tgUnitPos& = LEN(text) + 1
END FUNCTION

' The list of links and bold parts of the message: of its text or caption.
FUNCTION tgEntityList$
    IF Json_Has(tggCur, tggMsg + ".text") THEN tgEntityList$ = ".entities" ELSE tgEntityList$ = ".caption_entities"
END FUNCTION

FUNCTION tgIsFileKind% (kind AS STRING)
    SELECT CASE kind
        CASE "document", "audio", "voice", "video", "video_note", "animation", "sticker", "live_photo": tgIsFileKind% = -1
    END SELECT
END FUNCTION

FUNCTION tgIsUrl% (text AS STRING)
    tgIsUrl% = (LCASE$(LEFT$(text, 7)) = "http://" OR LCASE$(LEFT$(text, 8)) = "https://")
END FUNCTION

' {"url":...}
FUNCTION tgUrlJson$ (url AS STRING)
    tgUrlJson$ = "{" + wnJsonField$("url", url) + "}"
END FUNCTION

' Takes the part up to the next | off rest, without spaces around it.
FUNCTION tgTake$ (rest AS STRING)
    DIM p AS LONG
    p = INSTR(rest, "|")
    IF p = 0 THEN p = LEN(rest) + 1
    tgTake$ = tgTrim$(LEFT$(rest, p - 1))
    rest = MID$(rest, p + 1)
END FUNCTION

' Takes the next word off rest; words have spaces, commas or | between.
FUNCTION tgTakeWord$ (rest AS STRING)
    DIM i AS LONG
    FOR i = 1 TO LEN(rest)
        IF INSTR(" ,|" + CHR$(9), MID$(rest, i, 1)) THEN EXIT FOR
    NEXT
    tgTakeWord$ = LEFT$(rest, i - 1)
    rest = MID$(rest, i + 1)
END FUNCTION

' text with a \ before every one of signs.
FUNCTION tgSlash$ (text AS STRING, signs AS STRING)
    DIM r AS STRING, i AS LONG
    FOR i = 1 TO LEN(text)
        IF INSTR(signs, MID$(text, i, 1)) THEN r = r + "\"
        r = r + MID$(text, i, 1)
    NEXT
    tgSlash$ = r
END FUNCTION

' A place as JSON: up to 7 digits after the point (a centimetre), no exponent.
FUNCTION tgDecimal$ (n AS DOUBLE)
    DIM v AS _INTEGER64, t AS STRING, f AS STRING
    v = INT(ABS(n) * 10000000# + .5)
    f = RIGHT$("000000" + LTRIM$(STR$(v MOD 10000000)), 7)
    DO WHILE RIGHT$(f, 1) = "0": f = LEFT$(f, LEN(f) - 1): LOOP
    t = LTRIM$(STR$(v \ 10000000))
    IF f <> "" THEN t = t + "." + f
    IF n < 0 AND v > 0 THEN t = "-" + t
    tgDecimal$ = t
END FUNCTION

' The people and chats of the fakes.
FUNCTION tgFakeUser$ (userId AS STRING)
    tgFakeUser$ = "{" + wnJsonPair$("id", tgChatJson(userId)) + "," + wnJsonPair$("is_bot", "false") + "," + wnJsonField$("first_name", "Tester") + "}"
END FUNCTION

FUNCTION tgFakeChat$ (chatId AS STRING, kind AS STRING)
    DIM c AS STRING
    c = wnJsonPair$("id", tgChatJson(chatId)) + "," + wnJsonField$("type", kind)
    IF kind <> "private" THEN c = c + "," + wnJsonField$("title", "Test group")
    tgFakeChat$ = "{" + c + "}"
END FUNCTION

SUB tgFakeMade (chat AS STRING, userId AS STRING, members AS STRING)
    DIM m AS STRING
    m = wnJsonPair$("message_id", LTRIM$(STR$(tggFakeSeq + 1))) + "," + wnJsonPair$("from", tgFakeUser$(userId)) + "," + wnJsonPair$("chat", chat) + "," + wnJsonPair$("date", "0")
    TgFakeUpdate "{" + wnJsonPair$("message", "{" + m + "," + members + "}") + "}"
END SUB

' What record mode answers to the statements of the module ("": as for TgCall).
FUNCTION tgFakeRich$ (method AS STRING, body AS STRING)
    DIM h AS INTEGER, chat AS STRING, id AS STRING, i AS LONG, n AS LONG, r AS STRING, more AS STRING
    chat = "0"
    h = Json_Parse(body)
    IF h THEN
        IF Json_Has(h, "chat_id") THEN chat = Json_Str(h, "chat_id")
        id = Json_Str(h, "message_id")
        n = Json_Count(h, "message_ids") + Json_Count(h, "media")
        IF Json_Has(h, "inline_message_id") THEN r = "true"
        IF method = "getFile" THEN more = Json_Str(h, "file_id")
        IF method = "sendDice" THEN more = Json_Str(h, "emoji")
        Json_Free h
        IF r <> "" THEN tgFakeRich$ = r: EXIT FUNCTION
    ELSE
        FOR i = 1 TO tggFldN
            IF tggFldName(i) = "chat_id" THEN chat = tggFldVal(i)
            IF tggFldName(i) = "media" AND method = "sendMediaGroup" THEN h = Json_Parse(tggFldVal(i)): n = Json_Count(h): Json_Free h
        NEXT
    END IF
    chat = wnJsonPair$("chat", "{" + wnJsonPair$("id", tgChatJson(chat)) + "}") + "," + wnJsonPair$("date", "0")
    SELECT CASE method
        CASE "sendAudio", "sendVoice", "sendVideo", "sendAnimation", "sendVideoNote", "sendSticker", "sendLocation", "sendVenue", "sendContact", "sendPoll", "sendDice", "sendInvoice", "forwardMessage"
            tggFakeSeq = tggFakeSeq + 1
            IF method = "sendPoll" THEN chat = chat + "," + wnJsonPair$("poll", "{" + wnJsonField$("id", "poll" + LTRIM$(STR$(tggFakeSeq))) + "}")
            IF method = "sendDice" THEN chat = chat + "," + wnJsonPair$("dice", "{" + wnJsonField$("emoji", more) + "," + wnJsonPair$("value", "4") + "}")
            r = "{" + wnJsonPair$("message_id", LTRIM$(STR$(500 + tggFakeSeq))) + "," + chat + "}"
        CASE "copyMessage"
            tggFakeSeq = tggFakeSeq + 1
            r = "{" + wnJsonPair$("message_id", LTRIM$(STR$(500 + tggFakeSeq))) + "}"
        CASE "editMessageCaption", "editMessageMedia", "editMessageReplyMarkup", "editMessageLiveLocation", "stopMessageLiveLocation"
            IF id = "" THEN
                FOR i = 1 TO tggFldN
                    IF tggFldName(i) = "message_id" THEN id = tggFldVal(i)
                NEXT
            END IF
            r = "true"
            IF id <> "" THEN r = "{" + wnJsonPair$("message_id", id) + "," + chat + "}"
        CASE "sendMediaGroup", "forwardMessages", "copyMessages"
            FOR i = 1 TO n
                tggFakeSeq = tggFakeSeq + 1
                IF i > 1 THEN r = r + ","
                r = r + "{" + wnJsonPair$("message_id", LTRIM$(STR$(500 + tggFakeSeq))) + "}"
            NEXT
            r = "[" + r + "]"
        CASE "getFile": r = "{" + wnJsonField$("file_id", more) + "," + wnJsonField$("file_path", "files/file_1") + "}"
        CASE "getChat": r = tgJson$("{'id':1,'type':'supergroup','title':'Test group'}")
        CASE "getChatAdministrators": r = tgJson$("[{'status':'creator','user':{'id':1,'is_bot':false,'first_name':'Tester'}}]")
        CASE "getChatMemberCount": r = "2"
        CASE "getChatMember": r = tgJson$("{'status':'member'}")
        CASE "createChatInviteLink": r = tgJson$("{'invite_link':'https://t.me/+test'}")
        CASE "createForumTopic"
            tggFakeSeq = tggFakeSeq + 1
            r = "{" + wnJsonPair$("message_thread_id", LTRIM$(STR$(500 + tggFakeSeq))) + "}"
        CASE "getWebhookInfo": r = tgJson$("{'url':'','pending_update_count':0}")
    END SELECT
    tgFakeRich$ = r
END FUNCTION

' The reply_markup object of the buttons or keys made so far ("" when none).
FUNCTION tgMarkup$
    DIM rows AS STRING, m AS STRING
    SELECT CASE tggKbKind
        CASE 3
            m = wnJsonPair$("remove_keyboard", "true")
        CASE 4
            m = wnJsonPair$("force_reply", "true")
        CASE ELSE
            rows = tggRows
            IF tggRow <> "" THEN
                IF rows <> "" THEN rows = rows + ","
                rows = rows + "[" + tggRow + "]"
            END IF
            IF rows = "" THEN EXIT FUNCTION
            IF tggKbKind <> 2 THEN tgMarkup$ = "{" + wnJsonPair$("inline_keyboard", "[" + rows + "]") + "}": EXIT FUNCTION
            m = wnJsonPair$("keyboard", "[" + rows + "]")
            IF NOT tggKbFull THEN m = m + "," + wnJsonPair$("resize_keyboard", "true")
            IF tggKbOnce THEN m = m + "," + wnJsonPair$("one_time_keyboard", "true")
            IF tggKbPersist THEN m = m + "," + wnJsonPair$("is_persistent", "true")
    END SELECT
    IF tggKbHint <> "" AND tggKbKind <> 3 THEN m = m + "," + wnJsonField$("input_field_placeholder", tggKbHint)
    IF tggKbSelect THEN m = m + "," + wnJsonPair$("selective", "true")
    tgMarkup$ = "{" + m + "}"
END FUNCTION

' Adds a button (kind 1, inline) or a key (kind 2), its members in obj, to the
' row being made.
SUB tgAddButton (kind AS LONG, obj AS STRING)
    IF tggKbKind <> kind THEN
        IF tggKbKind <> 0 THEN tggRows = "": tggRow = ""
        tggKbKind = kind
    END IF
    IF tggRow <> "" THEN tggRow = tggRow + ","
    tggRow = tggRow + "{" + obj
    IF tggStyle <> "" THEN tggRow = tggRow + "," + wnJsonField$("style", tggStyle): tggStyle = ""
    tggRow = tggRow + "}"
END SUB

' A message that is not sent, and why; the buttons made for it are gone.
SUB tgNotSent (why AS STRING)
    tgClearNext
    tggSentId = "": tggSentIds = ""
    tgFail why
END SUB

' A request that is not made, and why.
SUB tgFail (why AS STRING)
    tgDropAnswer
    tggOk = 0: tggStatus = -1: tggAnswer = "": tggError = why: tggRetry = 0: tggMoved = ""
END SUB

' -1 when requests go to the network and there is no token for them.
FUNCTION tgNoToken%
    tgNoToken% = (tggToken = "" AND NOT tggRec)
END FUNCTION

' The ids of the messages the last request made.
SUB tgTakeSent
    DIM h AS INTEGER, i AS LONG
    tggSentId = "": tggSentIds = ""
    IF NOT tggOk THEN EXIT SUB
    h = tgAnswerJson
    IF Json_Type(h, "result") = "array" THEN
        ' an album, or many messages forwarded or copied at once
        FOR i = 0 TO Json_Count(h, "result") - 1
            IF i THEN tggSentIds = tggSentIds + ","
            tggSentIds = tggSentIds + Json_Str(h, "result[" + LTRIM$(STR$(i)) + "].message_id")
        NEXT
        tggSentId = Json_Str(h, "result[0].message_id")
    ELSE
        tggSentId = Json_Str(h, "result.message_id"): tggSentIds = tggSentId
    END IF
END SUB

' The last answer as JSON (0 when it is none). It is parsed once and kept until
' the next request; its member "tgNumber" tells that it is still there, for the
' program may call Json_FreeAll.
FUNCTION tgAnswerJson%
    DIM h AS INTEGER
    IF tggAnsJson THEN
        IF Json_Num(tggAnsJson, "tgNumber") = tggAnsNo THEN tgAnswerJson% = tggAnsJson: EXIT FUNCTION
        tggAnsJson = 0
    END IF
    h = Json_Parse(tggAnswer)
    IF Json_Type(h) <> "object" THEN Json_Free h: EXIT FUNCTION
    tggAnsNo = tggAnsNo + 1
    Json_SetNum h, "tgNumber", tggAnsNo
    IF NOT Json_Has(h, "tgNumber") THEN Json_Free h: EXIT FUNCTION ' no room
    tggAnsJson = h: tgAnswerJson% = h
END FUNCTION

SUB tgDropAnswer
    IF tggAnsJson THEN
        IF Json_Num(tggAnsJson, "tgNumber") = tggAnsNo THEN Json_Free tggAnsJson
        tggAnsJson = 0
    END IF
END SUB

FUNCTION tgResultPath$ (path AS STRING)
    IF path = "" THEN tgResultPath$ = "result" ELSE tgResultPath$ = "result." + path
END FUNCTION

' Calls a Bot API method with a JSON body ("" sends no body: GET).
FUNCTION tgApi$ (method AS STRING, body AS STRING, OPTIONAL timeoutMs AS LONG = 30000)
    DIM tries AS LONG, ra AS DOUBLE
    DO
        IF body = "" THEN
            tgCallRaw method, "", "", timeoutMs
        ELSE
            tgCallRaw method, body, "Content-Type: application/json", timeoutMs
        END IF
        ' tgFetch has a wait of its own for these, which does not stop TgCheck
        IF tggStatus <> 429 OR method = "getUpdates" OR (method = "getMe" AND NOT tggStarted) THEN EXIT DO
        tries = tries + 1
        IF tries > 3 THEN EXIT DO
        ra = tggRetry
        IF ra < 1 THEN ra = 1
        IF tggMaxWait >= 0 AND ra > tggMaxWait THEN EXIT DO
        tgSleep ra
    LOOP
    tgApi$ = tggAnswer
END FUNCTION

' One request and what came of it.
SUB tgCallRaw (method AS STRING, body AS STRING, headers AS STRING, timeoutMs AS LONG)
    tgRequest method, body, headers, timeoutMs
    IF tggStatus <> -1 THEN tgReadAnswer
END SUB

' Sends a request to the network, or keeps it in record mode. Sets tggStatus and
' tggAnswer; when no answer came, tggError says why.
SUB tgRequest (method AS STRING, body AS STRING, headers AS STRING, timeoutMs AS LONG)
    DIM url AS STRING, verb AS STRING, st AS LONG
    tgDropAnswer
    IF tgNoToken THEN tgFail "no bot token (TgToken token$)": EXIT SUB
    tggOk = 0: tggError = "": tggRetry = 0: tggMoved = "": tggAnswer = ""
    url = tggBase + "/bot" + tggToken + "/" + method
    IF body = "" THEN verb = "GET" ELSE verb = "POST"
    IF tggRec THEN
        tgKeepRequest verb, url, headers, body
        tggAnswer = tgFakeAnswer$(method, body, st)
        tggStatus = st
        IF st = -1 THEN tggError = "no answer"
    ELSE
        tggAnswer = Http_Request(verb, url, body, headers, timeoutMs)
        tggStatus = Http_Status
        IF tggStatus = -1 THEN tggError = "no answer: " + LastError
    END IF
END SUB

' Sets tggOk, tggError, tggRetry and tggMoved from the answer.
SUB tgReadAnswer
    DIM h AS INTEGER
    IF tggStatus = -1 THEN EXIT SUB
    h = tgAnswerJson
    IF h = 0 THEN tggError = "HTTP" + STR$(tggStatus) + ", not JSON": EXIT SUB
    IF Json_Bool(h, "ok") AND tggStatus = 200 THEN tggOk = -1: EXIT SUB
    tggError = Json_Str(h, "description")
    IF tggError = "" THEN tggError = "HTTP" + STR$(tggStatus)
    tggRetry = Json_Num(h, "parameters.retry_after")
    tggMoved = Json_Str(h, "parameters.migrate_to_chat_id")
END SUB

' Keeps one request of record mode.
SUB tgKeepRequest (verb AS STRING, url AS STRING, headers AS STRING, body AS STRING)
    tggRecN = tggRecN + 1
    IF tggRecN > tggMaxRec THEN EXIT SUB
    tggRecMethod(tggRecN) = verb: tggRecUrl(tggRecN) = url
    tggRecHead(tggRecN) = headers: tggRecBody(tggRecN) = body
END SUB

' The answer to a request in record mode; st gets its status.
FUNCTION tgFakeAnswer$ (method AS STRING, body AS STRING, st AS LONG)
    DIM i AS LONG, a AS STRING, h AS INTEGER, chat AS STRING
    IF tggFakeN > 0 THEN
        a = tggFake(1): st = tggFakeSt(1)
        FOR i = 1 TO tggFakeN - 1: tggFake(i) = tggFake(i + 1): tggFakeSt(i) = tggFakeSt(i + 1): NEXT
        tggFakeN = tggFakeN - 1
        IF st = 0 THEN
            st = 200
            h = Json_Parse(a)
            IF h THEN
                IF Json_Has(h, "error_code") THEN st = Json_Num(h, "error_code")
                Json_Free h
            END IF
        END IF
        tgFakeAnswer$ = a
        EXIT FUNCTION
    END IF
    st = 200
    IF tggFakeRich THEN a = tgFakeRich$(method, body)
    IF a <> "" THEN tgFakeAnswer$ = "{" + wnJsonPair$("ok", "true") + "," + wnJsonPair$("result", a) + "}": EXIT FUNCTION
    SELECT CASE method
        CASE "getMe"
            a = tgJson$("{'id':1,'is_bot':true,'first_name':'Test','username':'test_bot'}")
        CASE "getUpdates"
            a = "["
            FOR i = 1 TO tggFakeUpN
                IF i > 1 THEN a = a + ","
                a = a + tggFakeUp(i)
            NEXT
            a = a + "]"
            tggFakeUpN = 0
        CASE "sendMessage", "sendPhoto", "sendDocument", "editMessageText", "editMessageCaption", "sendSticker", "sendLocation"
            tggFakeSeq = tggFakeSeq + 1
            chat = "0"
            h = Json_Parse(body)
            IF h THEN
                IF Json_Has(h, "chat_id") THEN chat = Json_Str(h, "chat_id")
                IF method = "editMessageText" THEN a = Json_Str(h, "message_id")
                Json_Free h
            END IF
            IF a = "" THEN a = LTRIM$(STR$(500 + tggFakeSeq))
            a = "{" + wnJsonPair$("message_id", a) + "," + wnJsonPair$("chat", "{" + wnJsonPair$("id", tgChatJson(chat)) + "}") + "," + wnJsonPair$("date", "0") + "}"
        CASE ELSE
            a = "true"
    END SELECT
    tgFakeAnswer$ = "{" + wnJsonPair$("ok", "true") + "," + wnJsonPair$("result", a) + "}"
END FUNCTION

' The user of this turn: the sender, or who pressed the button.
FUNCTION tgWho$
    IF tggKind = "callback_query" THEN tgWho$ = "callback_query.from": EXIT FUNCTION
    IF tggMsg <> "" THEN tgWho$ = tggMsg + ".from": EXIT FUNCTION
    IF tggKind = "message_reaction" OR tggKind = "poll_answer" THEN tgWho$ = tggKind + ".user": EXIT FUNCTION
    IF tggKind <> "" THEN tgWho$ = tggKind + ".from"
END FUNCTION

' A field of the update of this turn as text.
FUNCTION tgGet$ (path AS STRING)
    IF tggCur = 0 THEN EXIT FUNCTION
    tgGet$ = Json_Str(tggCur, path)
END FUNCTION

' Where the first word of text ends (0 when it is all one word).
FUNCTION tgWordEnd& (text AS STRING)
    DIM i AS LONG, c AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 32 OR c = 10 OR c = 13 OR c = 9 THEN tgWordEnd& = i: EXIT FUNCTION
    NEXT
    tgWordEnd& = 0
END FUNCTION

' -1 when only spaces, tabs and line breaks come from byte start on.
FUNCTION tgBlankFrom% (text AS STRING, start AS LONG)
    DIM i AS LONG
    FOR i = start TO LEN(text)
        SELECT CASE ASC(text, i)
            CASE 32, 9, 10, 13
            CASE ELSE: EXIT FUNCTION
        END SELECT
    NEXT
    tgBlankFrom% = -1
END FUNCTION

' text without spaces, tabs and line breaks at both ends.
FUNCTION tgTrim$ (text AS STRING)
    DIM a AS LONG, b AS LONG
    a = 1: b = LEN(text)
    DO WHILE a <= b
        IF INSTR(" " + CHR$(9) + CHR$(10) + CHR$(13), MID$(text, a, 1)) = 0 THEN EXIT DO
        a = a + 1
    LOOP
    DO WHILE b >= a
        IF INSTR(" " + CHR$(9) + CHR$(10) + CHR$(13), MID$(text, b, 1)) = 0 THEN EXIT DO
        b = b - 1
    LOOP
    tgTrim$ = MID$(text, a, b - a + 1)
END FUNCTION

' A chat id as JSON: a number stays a number, "@name" becomes a string.
FUNCTION tgChatJson$ (chatId AS STRING)
    IF tgIsInt(chatId) THEN tgChatJson$ = chatId ELSE tgChatJson$ = wnJsonText$(chatId)
END FUNCTION

' A message id as JSON (a number; 0 when it is not one).
FUNCTION tgNumJson$ (n AS STRING)
    IF tgIsInt(n) THEN tgNumJson$ = n ELSE tgNumJson$ = "0"
END FUNCTION

' -1 when s is a whole number: digits, maybe with - in front.
FUNCTION tgIsInt% (s AS STRING)
    DIM i AS LONG, c AS LONG, start AS LONG
    tgIsInt% = 0
    start = 1
    IF LEFT$(s, 1) = "-" THEN start = 2
    IF LEN(s) < start THEN EXIT FUNCTION
    FOR i = start TO LEN(s)
        c = ASC(s, i)
        IF c < 48 OR c > 57 THEN EXIT FUNCTION
    NEXT
    tgIsInt% = -1
END FUNCTION

' A whole number as text, without spaces or an exponent.
FUNCTION tgNum$ (n AS DOUBLE)
    DIM v AS _INTEGER64
    v = n
    tgNum$ = LTRIM$(STR$(v))
END FUNCTION

' JSON text from the program. Text that starts with {' or [{' is JSON written
' with ' for " (\' for a ' inside a value); all other text stays as it is.
FUNCTION tgJson$ (text AS STRING)
    DIM r AS STRING, head AS STRING, i AS LONG, c AS LONG, q AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c > 32 THEN head = head + CHR$(c)
        IF LEN(head) = 3 OR (c > 32 AND c <> 91 AND c <> 123) THEN EXIT FOR
    NEXT
    IF head <> "{'" AND head <> "[{'" THEN tgJson$ = text: EXIT FUNCTION
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 92 AND q <> 0 THEN
            i = i + 1
            IF MID$(text, i, 1) <> "'" THEN r = r + "\"
            r = r + MID$(text, i, 1)
        ELSEIF q = 0 AND (c = 39 OR c = 34) THEN
            q = c: r = r + CHR$(34)
        ELSEIF q <> 0 AND c = q THEN
            q = 0: r = r + CHR$(34)
        ELSE
            IF q = 39 AND c = 34 THEN r = r + "\"
            r = r + CHR$(c)
        END IF
    NEXT
    tgJson$ = r
END FUNCTION

' Waits, except in record mode.
SUB tgSleep (seconds AS DOUBLE)
    IF NOT tggRec THEN _DELAY seconds
END SUB
