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
' router or firewall.
'
' TgRecord turns the network off: every request is kept (TgRecorded...) and
' answered by TgFakeReply, TgFakeMessage or TgFakeUpdate. Tests and demos
' run without a token and without Telegram.
'
' Names that start with tg are the module's own and may change.
'===============================================================================

'$IMPORT:'http'
'$IMPORT:'json'

CONST tggMaxQueue = 128 ' updates kept from one getUpdates answer
CONST tggMaxRec = 512 ' requests kept in record mode

' the bot: token, API address, long polling, stop, the bot's own username
DIM SHARED tggToken AS STRING, tggBase AS STRING, tggWait AS LONG, tggStop AS LONG
DIM SHARED tggStarted AS LONG, tggUser AS STRING, tggLastCheck AS DOUBLE, tggOffset AS DOUBLE
DIM SHARED tggPauseFrom AS DOUBLE, tggPause AS DOUBLE ' after a failure: when, and how long to wait

' the updates of the last getUpdates answer, and the update of this turn
DIM SHARED tggQN AS LONG, tggQ(1 TO 128) AS STRING
DIM SHARED tggUpd AS STRING, tggCur AS INTEGER, tggKind AS STRING, tggMsg AS STRING
DIM SHARED tggAnswered AS LONG

' the last answer of the API
DIM SHARED tggOk AS LONG, tggError AS STRING, tggStatus AS LONG, tggAnswer AS STRING, tggSentId AS STRING

' what the next message carries: parse mode, buttons, keyboard
DIM SHARED tggParse AS STRING, tggRows AS STRING, tggRow AS STRING, tggKbKind AS LONG

' record mode: the requests, the answers to give, the updates to give
DIM SHARED tggRec AS LONG, tggRecN AS LONG
DIM SHARED tggRecMethod(1 TO 512) AS STRING, tggRecUrl(1 TO 512) AS STRING
DIM SHARED tggRecHead(1 TO 512) AS STRING, tggRecBody(1 TO 512) AS STRING
DIM SHARED tggFakeN AS LONG, tggFake(1 TO 128) AS STRING, tggFakeSt(1 TO 128) AS LONG
DIM SHARED tggFakeUpN AS LONG, tggFakeUp(1 TO 128) AS STRING, tggFakeSeq AS LONG

tggBase = "https://api.telegram.org"
tggWait = 25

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
    IF want <> "" AND TgCommandName$ = want THEN TgCommand% = -1
END FUNCTION

' The command without / and @bot, in lower case ("" when the message is not
' a command).
FUNCTION TgCommandName$
    DIM w AS STRING, at AS LONG
    w = tgFirstWord$(TgText$)
    IF LEFT$(w, 1) <> "/" THEN EXIT FUNCTION
    w = LCASE$(MID$(w, 2))
    at = INSTR(w, "@")
    IF at THEN
        IF tggUser <> "" AND MID$(w, at + 1) <> LCASE$(tggUser) THEN EXIT FUNCTION
        w = LEFT$(w, at - 1)
    END IF
    TgCommandName$ = w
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
    IF cbData = "" OR tgGet("callback_query.data") = cbData THEN TgCallback% = -1
END FUNCTION

' The data of the pressed button ("" when this turn is not a button press).
FUNCTION TgData$
    IF tggKind = "callback_query" THEN TgData$ = tgGet("callback_query.data")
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

' Any field of the update, by its path in the Bot API:
' TgField("message.location.latitude"). "" when it is not there.
FUNCTION TgField$ (path AS STRING)
    TgField$ = tgGet(path)
END FUNCTION

' The whole update as JSON text.
FUNCTION TgUpdate$
    TgUpdate$ = tggUpd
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
    DIM b AS STRING
    b = "{" + tgPair("chat_id", tgChatJson(chatId)) + "," + tgPair("text", tgStr(text))
    b = b + tgExtras$ + "}"
    tgCallSent "sendMessage", b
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
' its buttons.
SUB TgEdit (chatId AS STRING, messageId AS STRING, text AS STRING)
    DIM b AS STRING
    b = "{" + tgPair("chat_id", tgChatJson(chatId)) + "," + tgPair("message_id", tgNumJson(messageId))
    b = b + "," + tgPair("text", tgStr(text)) + tgExtras$ + "}"
    tgCallSent "editMessageText", b
END SUB

' Deletes a message.
SUB TgDelete (chatId AS STRING, messageId AS STRING)
    DIM r AS STRING
    r = tgApi("deleteMessage", "{" + tgPair("chat_id", tgChatJson(chatId)) + "," + tgPair("message_id", tgNumJson(messageId)) + "}")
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
    b = "{" + tgPair("callback_query_id", tgStr(tgGet("callback_query.id")))
    IF text <> "" THEN b = b + "," + tgPair("text", tgStr(text))
    IF alert THEN b = b + "," + tgPair("show_alert", "true")
    r = tgApi("answerCallbackQuery", b + "}")
END SUB

' Shows "typing..." (or "upload_photo", "upload_document", ...) in a chat
' for a few seconds.
SUB TgAction (chatId AS STRING, action AS STRING)
    DIM r AS STRING
    r = tgApi("sendChatAction", "{" + tgPair("chat_id", tgChatJson(chatId)) + "," + tgPair("action", tgStr(action)) + "}")
END SUB

' How the text of the next messages is read: "HTML", "MarkdownV2" or ""
' (plain text, the default).
SUB TgParseMode (mode AS STRING)
    tggParse = mode
END SUB

' The commands in the menu of the bot: "start=Start the bot|help=What I do".
SUB TgSetCommands (list AS STRING)
    DIM b AS STRING, rest AS STRING, one AS STRING, p AS LONG, e AS LONG, n AS LONG, r AS STRING
    rest = list
    b = "{" + tgPair("commands", "[")
    DO WHILE LEN(rest)
        p = INSTR(rest, "|")
        IF p THEN one = LEFT$(rest, p - 1): rest = MID$(rest, p + 1) ELSE one = rest: rest = ""
        e = INSTR(one, "=")
        IF e > 1 THEN
            IF n THEN b = b + ","
            b = b + "{" + tgPair("command", tgStr(LCASE$(tgTrim$(LEFT$(one, e - 1))))) + "," + tgPair("description", tgStr(tgTrim$(MID$(one, e + 1)))) + "}"
            n = n + 1
        END IF
    LOOP
    r = tgApi("setMyCommands", b + "]}")
END SUB

' The id of the message the last TgSend, TgReply, TgSendPhoto,
' TgSendDocument or TgEdit made.
FUNCTION TgSentId$
    TgSentId$ = tggSentId
END FUNCTION

' Calls any Bot API method with a JSON object and gives the whole answer
' (JSON text): TgCall("getChat", "{...}"). TgOk and TgError tell how it went.
FUNCTION TgCall$ (method AS STRING, json AS STRING)
    TgCall$ = tgApi(method, tgJson$(json))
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
' Buttons and keyboards (they go with the next message, then are gone)
'-------------------------------------------------------------------------------

' An inline button under the next message; pressing it gives a turn where
' TgCallback(data$) is -1. data$ is up to 64 bytes.
SUB TgButton (caption AS STRING, cbData AS STRING)
    tgAddButton 1, "{" + tgPair("text", tgStr(caption)) + "," + tgPair("callback_data", tgStr(cbData)) + "}"
END SUB

' An inline button that opens a web page.
SUB TgUrlButton (caption AS STRING, url AS STRING)
    tgAddButton 1, "{" + tgPair("text", tgStr(caption)) + "," + tgPair("url", tgStr(url)) + "}"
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
    tgAddButton 2, "{" + tgPair("text", tgStr(caption)) + "}"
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
    DIM m AS STRING, id AS STRING, who AS STRING, chat AS STRING
    id = LTRIM$(STR$(tggFakeSeq + 1))
    who = "{" + tgPair("id", tgChatJson(chatId)) + "," + tgPair("is_bot", "false") + "," + tgPair("first_name", tgStr("Tester")) + "}"
    chat = "{" + tgPair("id", tgChatJson(chatId)) + "," + tgPair("type", tgStr("private")) + "}"
    m = "{" + tgPair("message_id", id) + "," + tgPair("from", who) + "," + tgPair("chat", chat) + "," + tgPair("date", "0") + "," + tgPair("text", tgStr(text)) + "}"
    TgFakeUpdate "{" + tgPair("message", m) + "}"
END SUB

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

' Takes the next update of the queue as the update of this turn.
FUNCTION tgNext%
    DIM i AS LONG
    tgNext% = 0
    IF tggKind = "callback_query" AND NOT tggAnswered AND tggCur <> 0 THEN TgAnswer
    IF tggCur THEN Json_Free tggCur: tggCur = 0
    tggUpd = "": tggKind = "": tggMsg = "": tggAnswered = 0
    IF tggQN = 0 OR tggStop THEN EXIT FUNCTION
    tggUpd = tggQ(1)
    FOR i = 1 TO tggQN - 1: tggQ(i) = tggQ(i + 1): NEXT
    tggQN = tggQN - 1
    tggCur = Json_Parse(tggUpd)
    IF tggCur = 0 THEN EXIT FUNCTION
    tggOffset = VAL(Json_Str(tggCur, "update_id")) + 1
    FOR i = 0 TO Json_Count(tggCur) - 1
        IF Json_Key(tggCur, i) <> "update_id" THEN tggKind = Json_Key(tggCur, i): EXIT FOR
    NEXT
    SELECT CASE tggKind
        CASE "callback_query"
            IF Json_Has(tggCur, "callback_query.message") THEN tggMsg = "callback_query.message"
        CASE "message", "edited_message", "channel_post", "edited_channel_post", "business_message", "edited_business_message"
            tggMsg = tggKind
    END SELECT
    tgNext% = -1
END FUNCTION

' Asks for updates (getUpdates) and puts them in the queue.
SUB tgFetch (waitSeconds AS LONG)
    STATIC pause AS DOUBLE
    DIM b AS STRING, r AS STRING, h AS INTEGER, n AS LONG, i AS LONG, limit AS LONG
    IF NOT tggStarted THEN
        IF tgNoToken THEN PRINT "telegram: no bot token (TgToken token$)": SYSTEM 1
        r = tgApi("getMe", "")
        IF tggStatus = 401 OR tggStatus = 404 THEN PRINT "telegram: the bot token was refused (" + tggError + ")": SYSTEM 1
        IF NOT tggOk THEN tgBackoff pause: EXIT SUB
        tggStarted = -1
        h = Json_Parse(r)
        IF h THEN tggUser = Json_Str(h, "result.username"): Json_Free h
    END IF
    DO
        b = "{" + tgPair("timeout", LTRIM$(STR$(waitSeconds)))
        IF tggOffset > 0 THEN b = b + "," + tgPair("offset", tgNum$(tggOffset))
        IF limit THEN b = b + "," + tgPair("limit", LTRIM$(STR$(limit)))
        b = b + "}"
        r = tgApi("getUpdates", b, (waitSeconds + 15) * 1000)
        IF tggOk THEN EXIT DO
        IF tggStatus = 401 OR tggStatus = 404 THEN PRINT "telegram: the bot token was refused (" + tggError + ")": SYSTEM 1
        IF tggStatus = 409 THEN PRINT "telegram: getUpdates was refused (" + tggError + "); another copy of the bot runs, or a webhook is set (TgCall " + CHR$(34) + "deleteWebhook" + CHR$(34) + ", " + CHR$(34) + "{}" + CHR$(34) + ")": SYSTEM 1
        ' updates that cannot be parsed (Json_Parse has room for 32767 values):
        ' ask for fewer, down to one, and step past that one
        IF tggStatus <> 200 OR tgUnread(r, limit) < tggOffset THEN tgBackoff pause: EXIT SUB
        IF limit = 1 THEN
            IF NOT tgJsonRoom THEN tgBackoff pause: EXIT SUB
            tggOffset = tgUnread(r, 1) + 1
            tggError = "update " + tgNum$(tggOffset - 1) + " cannot be read"
            PRINT "telegram: " + tggError + " and is skipped"
            pause = 0
            EXIT SUB
        END IF
        IF limit = 0 THEN limit = 50 ELSE limit = limit \ 2
    LOOP
    pause = 0
    h = Json_Parse(r)
    IF h = 0 THEN EXIT SUB
    n = Json_Count(h, "result")
    FOR i = 0 TO n - 1
        IF tggQN < tggMaxQueue THEN
            tggQN = tggQN + 1
            tggQ(tggQN) = Json_Stringify(Json_Get(h, "result[" + LTRIM$(STR$(i)) + "]"))
        END IF
    NEXT
    Json_Free h
END SUB

' The update_id of the first update in an answer that Json_Parse did not take;
' -1 when the text is no whole getUpdates answer (an error page of a proxy) or
' holds more updates than the limit asked for (0: no limit).
FUNCTION tgUnread# (answer AS STRING, limit AS LONG)
    DIM i AS LONG, start AS LONG, depth AS LONG, c AS LONG, rest AS STRING, id AS DOUBLE, n AS LONG
    tgUnread# = -1
    IF LEFT$(tgTrim$(LEFT$(answer, 100)), 1) <> "{" OR RIGHT$(tgTrim$(RIGHT$(answer, 100)), 1) <> "}" THEN EXIT FUNCTION
    id = -1
    FOR i = 1 TO LEN(answer)
        c = ASC(answer, i)
        SELECT CASE c
            CASE 123, 91: depth = depth + 1
            CASE 125, 93: depth = depth - 1
            CASE 44: IF depth = 2 THEN n = n + 1
            CASE 34
                start = i
                DO
                    i = i + 1
                    IF i > LEN(answer) THEN EXIT FUNCTION
                    c = ASC(answer, i)
                    IF c = 92 THEN i = i + 1
                LOOP UNTIL c = 34
                ' {"result":[{"update_id": is three deep
                IF depth = 3 AND i - start = 10 AND id < 0 THEN
                    rest = tgTrim$(MID$(answer, i + 1, 40))
                    IF MID$(answer, start, 11) = tgStr("update_id") AND LEFT$(rest, 1) = ":" THEN id = VAL(MID$(rest, 2))
                END IF
        END SELECT
    NEXT
    IF limit = 0 OR n < limit THEN tgUnread# = id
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
    DIM h AS INTEGER, ra AS DOUBLE
    IF pause = 0 THEN pause = 1 ELSE pause = pause * 2
    IF pause > 30 THEN pause = 30
    ra = 0
    h = Json_Parse(tggAnswer)
    IF h THEN ra = Json_Num(h, "parameters.retry_after"): Json_Free h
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
    r = tgApi("getUpdates", "{" + tgPair("offset", tgNum$(tggOffset)) + "," + tgPair("limit", "1") + "," + tgPair("timeout", "0") + "}")
END SUB

' Sends a photo or document: by URL or file_id in JSON, or a file uploaded
' as multipart/form-data.
SUB tgSendFile (method AS STRING, field AS STRING, chatId AS STRING, what AS STRING, caption AS STRING)
    DIM b AS STRING, bd AS STRING, crlf AS STRING, f AS LONG, bytes AS STRING, fname AS STRING, p AS LONG, failed AS LONG
    IF _FILEEXISTS(what) AND LCASE$(LEFT$(what, 7)) <> "http://" AND LCASE$(LEFT$(what, 8)) <> "https://" THEN
        crlf = CHR$(13) + CHR$(10)
        f = FREEFILE
        TRY
            OPEN what FOR BINARY ACCESS READ AS #f
            bytes = SPACE$(LOF(f))
            GET #f, , bytes
        CATCH failed
        END TRY
        CLOSE #f
        IF failed THEN
            tgNotSent "cannot read " + what + ": " + _ERRORMESSAGE$(failed)
            EXIT SUB
        END IF
        fname = what
        p = _INSTRREV(fname, "/"): IF p THEN fname = MID$(fname, p + 1)
        p = _INSTRREV(fname, "\"): IF p THEN fname = MID$(fname, p + 1)
        bd = "qbnex-telegram-" + LTRIM$(STR$(LEN(bytes))) + "-boundary"
        DO WHILE INSTR(bytes, bd)
            bd = bd + "x"
        LOOP
        b = tgPart$(bd, "chat_id", chatId)
        IF caption <> "" THEN b = b + tgPart$(bd, "caption", caption)
        IF tggParse <> "" AND caption <> "" THEN b = b + tgPart$(bd, "parse_mode", tggParse)
        IF tgMarkup$ <> "" THEN b = b + tgPart$(bd, "reply_markup", tgMarkup$)
        b = b + "--" + bd + crlf + "Content-Disposition: form-data; name=" + CHR$(34) + field + CHR$(34) + "; filename=" + CHR$(34) + fname + CHR$(34) + crlf
        b = b + "Content-Type: application/octet-stream" + crlf + crlf + bytes + crlf + "--" + bd + "--" + crlf
        tggRows = "": tggRow = "": tggKbKind = 0
        tgCallRaw method, b, "Content-Type: multipart/form-data; boundary=" + bd, 120000
        tgTakeSent
    ELSE
        b = "{" + tgPair("chat_id", tgChatJson(chatId)) + "," + tgPair(field, tgStr(what))
        IF caption <> "" THEN b = b + "," + tgPair("caption", tgStr(caption))
        b = b + tgExtras$ + "}"
        tgCallSent method, b
    END IF
END SUB

' One field of a multipart/form-data body.
FUNCTION tgPart$ (bd AS STRING, field AS STRING, value AS STRING)
    DIM crlf AS STRING
    crlf = CHR$(13) + CHR$(10)
    tgPart$ = "--" + bd + crlf + "Content-Disposition: form-data; name=" + CHR$(34) + field + CHR$(34) + crlf + crlf + value + crlf
END FUNCTION

' parse_mode and reply_markup of the next message, as ,"name":value pairs;
' the buttons are gone after this.
FUNCTION tgExtras$
    DIM e AS STRING, m AS STRING
    IF tggParse <> "" THEN e = "," + tgPair("parse_mode", tgStr(tggParse))
    m = tgMarkup$
    IF m <> "" THEN e = e + "," + tgPair("reply_markup", m)
    tggRows = "": tggRow = "": tggKbKind = 0
    tgExtras$ = e
END FUNCTION

' The reply_markup object of the buttons or keys made so far ("" when none).
FUNCTION tgMarkup$
    DIM rows AS STRING
    IF tggKbKind = 3 THEN tgMarkup$ = "{" + tgPair("remove_keyboard", "true") + "}": EXIT FUNCTION
    rows = tggRows
    IF tggRow <> "" THEN
        IF rows <> "" THEN rows = rows + ","
        rows = rows + "[" + tggRow + "]"
    END IF
    IF rows = "" THEN EXIT FUNCTION
    IF tggKbKind = 2 THEN
        tgMarkup$ = "{" + tgPair("keyboard", "[" + rows + "]") + "," + tgPair("resize_keyboard", "true") + "}"
    ELSE
        tgMarkup$ = "{" + tgPair("inline_keyboard", "[" + rows + "]") + "}"
    END IF
END FUNCTION

' Adds a button (kind 1, inline) or a key (kind 2) to the row being made.
SUB tgAddButton (kind AS LONG, obj AS STRING)
    IF tggKbKind <> kind THEN
        IF tggKbKind <> 0 THEN tggRows = "": tggRow = ""
        tggKbKind = kind
    END IF
    IF tggRow <> "" THEN tggRow = tggRow + ","
    tggRow = tggRow + obj
END SUB

' Calls method and keeps the id of the message it made (TgSentId).
SUB tgCallSent (method AS STRING, body AS STRING)
    DIM r AS STRING
    r = tgApi(method, body)
    tgTakeSent
END SUB

' A message that is not sent, and why; the buttons made for it are gone.
SUB tgNotSent (why AS STRING)
    tggRows = "": tggRow = "": tggKbKind = 0: tggSentId = ""
    tgFail why
END SUB

' A request that is not made, and why.
SUB tgFail (why AS STRING)
    tggOk = 0: tggStatus = -1: tggAnswer = "": tggError = why
END SUB

' -1 when requests go to the network and there is no token for them.
FUNCTION tgNoToken%
    tgNoToken% = (tggToken = "" AND NOT tggRec)
END FUNCTION

SUB tgTakeSent
    DIM h AS INTEGER
    tggSentId = ""
    IF NOT tggOk THEN EXIT SUB
    h = Json_Parse(tggAnswer)
    IF h THEN tggSentId = Json_Str(h, "result.message_id"): Json_Free h
END SUB

' Calls a Bot API method with a JSON body ("" sends no body: GET).
FUNCTION tgApi$ (method AS STRING, body AS STRING, OPTIONAL timeoutMs AS LONG = 30000)
    DIM tries AS LONG, h AS INTEGER, ra AS DOUBLE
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
        ra = 1
        h = Json_Parse(tggAnswer)
        IF h THEN ra = Json_Num(h, "parameters.retry_after"): Json_Free h
        IF ra < 1 THEN ra = 1
        tgSleep ra
    LOOP
    tgApi$ = tggAnswer
END FUNCTION

' One request: to the network, or kept in record mode. Sets tggOk,
' tggError, tggStatus and tggAnswer.
SUB tgCallRaw (method AS STRING, body AS STRING, headers AS STRING, timeoutMs AS LONG)
    DIM url AS STRING, verb AS STRING, h AS INTEGER, st AS LONG
    IF tgNoToken THEN tgFail "no bot token (TgToken token$)": EXIT SUB
    url = tggBase + "/bot" + tggToken + "/" + method
    IF body = "" THEN verb = "GET" ELSE verb = "POST"
    IF tggRec THEN
        tggRecN = tggRecN + 1
        IF tggRecN <= tggMaxRec THEN
            tggRecMethod(tggRecN) = verb: tggRecUrl(tggRecN) = url
            tggRecHead(tggRecN) = headers: tggRecBody(tggRecN) = body
        END IF
        tggAnswer = tgFakeAnswer$(method, body, st)
        tggStatus = st
    ELSE
        tggAnswer = Http_Request(verb, url, body, headers, timeoutMs)
        tggStatus = Http_Status
    END IF
    tggOk = 0: tggError = ""
    IF tggStatus = -1 THEN
        IF tggRec THEN tggError = "no answer" ELSE tggError = "no answer: " + LastError
        EXIT SUB
    END IF
    h = Json_Parse(tggAnswer)
    IF h = 0 THEN tggError = "HTTP" + STR$(tggStatus) + ", not JSON": EXIT SUB
    IF Json_Bool(h, "ok") AND tggStatus = 200 THEN
        tggOk = -1
    ELSE
        tggError = Json_Str(h, "description")
        IF tggError = "" THEN tggError = "HTTP" + STR$(tggStatus)
    END IF
    Json_Free h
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
    SELECT CASE method
        CASE "getMe"
            a = "{" + tgPair("id", "1") + "," + tgPair("is_bot", "true") + "," + tgPair("first_name", tgStr("Test")) + "," + tgPair("username", tgStr("test_bot")) + "}"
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
            a = "{" + tgPair("message_id", a) + "," + tgPair("chat", "{" + tgPair("id", tgChatJson(chat)) + "}") + "," + tgPair("date", "0") + "}"
        CASE ELSE
            a = "true"
    END SELECT
    tgFakeAnswer$ = "{" + tgPair("ok", "true") + "," + tgPair("result", a) + "}"
END FUNCTION

' The user of this turn: the sender, or who pressed the button.
FUNCTION tgWho$
    IF tggKind = "callback_query" THEN tgWho$ = "callback_query.from": EXIT FUNCTION
    IF tggMsg <> "" THEN tgWho$ = tggMsg + ".from": EXIT FUNCTION
    IF tggKind <> "" THEN tgWho$ = tggKind + ".from"
END FUNCTION

' A field of the update of this turn as text.
FUNCTION tgGet$ (path AS STRING)
    IF tggCur = 0 THEN EXIT FUNCTION
    tgGet$ = Json_Str(tggCur, path)
END FUNCTION

' The first word of text (up to a space or line break).
FUNCTION tgFirstWord$ (text AS STRING)
    DIM p AS LONG
    p = tgWordEnd(text)
    IF p = 0 THEN tgFirstWord$ = text ELSE tgFirstWord$ = LEFT$(text, p - 1)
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
    IF tgIsInt(chatId) THEN tgChatJson$ = chatId ELSE tgChatJson$ = tgStr(chatId)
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

' "name":value
FUNCTION tgPair$ (pname AS STRING, value AS STRING)
    tgPair$ = tgStr(pname) + ":" + value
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

' text as a JSON string, with its quotes.
FUNCTION tgStr$ (text AS STRING)
    DIM r AS STRING, i AS LONG, a AS LONG, start AS LONG
    r = CHR$(34)
    start = 1
    FOR i = 1 TO LEN(text)
        a = ASC(text, i)
        IF a < 32 OR a = 34 OR a = 92 THEN
            r = r + MID$(text, start, i - start)
            SELECT CASE a
                CASE 34: r = r + "\" + CHR$(34)
                CASE 92: r = r + "\\"
                CASE 10: r = r + "\n"
                CASE 13: r = r + "\r"
                CASE 9: r = r + "\t"
                CASE ELSE: r = r + "\u00" + RIGHT$("0" + LCASE$(HEX$(a)), 2)
            END SELECT
            start = i + 1
        END IF
    NEXT
    tgStr$ = r + MID$(text, start) + CHR$(34)
END FUNCTION

' Waits, except in record mode.
SUB tgSleep (seconds AS DOUBLE)
    IF NOT tggRec THEN _DELAY seconds
END SUB
