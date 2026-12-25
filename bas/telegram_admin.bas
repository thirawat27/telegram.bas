'===============================================================================
' telegram_admin ('$IMPORT:'telegram_admin')
'===============================================================================
' For bots that run a group or channel: ask about it, its members and
' administrators, ban, mute and promote users, pins, invite links, requests to
' join, the topics of a forum; and how the bot itself looks. All of telegram
' comes with it:
'
'   '$IMPORT:'telegram_admin'
'   TgToken Sys_Env("TELEGRAM_TOKEN")
'   DO WHILE TgPoll
'       IF TgCommand("mute") AND TgReplyFrom <> "" THEN
'           IF TgIsAdmin(TgChat, TgFrom) THEN TgRestrict TgChat, TgReplyFrom, "", 600
'       END IF
'   LOOP
'
' The bot must be an administrator of the group with the right for it.
'
' Names that start with tg are the module's own and may change.
'===============================================================================

'$IMPORT:'telegram'

'-------------------------------------------------------------------------------
' Chats and their members
'-------------------------------------------------------------------------------

' Asks about a chat: then TgResult("title"), TgResult("description"),
' TgResult("username"), TgResult("invite_link"), ...
SUB TgGetChat (chatId AS STRING)
    tgChatDo "getChat", chatId, ""
END SUB

' Asks for the administrators: then TgResults is how many, and
' TgResult("[0].user.first_name"), TgResult("[0].status") the first one.
SUB TgGetAdmins (chatId AS STRING)
    tgChatDo "getChatAdministrators", chatId, ""
END SUB

' How many members a chat has (0 when it did not work).
FUNCTION TgMemberCount& (chatId AS STRING)
    tgChatDo "getChatMemberCount", chatId, ""
    IF tggOk THEN TgMemberCount& = VAL(TgResult$)
END FUNCTION

' What a user is in a chat: "creator", "administrator", "member",
' "restricted", "left" or "kicked" ("" when it did not work).
FUNCTION TgMemberStatus$ (chatId AS STRING, userId AS STRING)
    tgUserDo "getChatMember", chatId, userId, ""
    IF tggOk THEN TgMemberStatus$ = TgResult$("status")
END FUNCTION

' -1 when a user is an administrator or the owner of a chat.
FUNCTION TgIsAdmin% (chatId AS STRING, userId AS STRING)
    DIM s AS STRING
    s = TgMemberStatus$(chatId, userId)
    TgIsAdmin% = (s = "creator" OR s = "administrator")
END FUNCTION

' Bans a user for so many seconds (0, less than 30 or more than 366 days is
' for ever); deleteAll -1 deletes all messages of the user too.
SUB TgBan (chatId AS STRING, userId AS STRING, OPTIONAL seconds AS LONG = 0, OPTIONAL deleteAll AS LONG = 0)
    DIM b AS STRING
    IF seconds > 0 THEN b = "," + wnJsonPair$("until_date", tgLater$(seconds))
    IF deleteAll THEN b = b + "," + wnJsonPair$("revoke_messages", "true")
    tgUserDo "banChatMember", chatId, userId, b
END SUB

' Lifts a ban; nothing happens to a user who is not banned.
SUB TgUnban (chatId AS STRING, userId AS STRING)
    tgUserDo "unbanChatMember", chatId, userId, "," + wnJsonPair$("only_if_banned", "true")
END SUB

' Puts a user out of a supergroup or channel, who may come back: a ban that is
' lifted at once.
SUB TgKick (chatId AS STRING, userId AS STRING)
    TgBan chatId, userId
    IF tggOk THEN TgUnban chatId, userId
END SUB

' What a user may do in a supergroup from now on, for so many seconds (0: until
' it is changed): "" nothing (mute), "all" everything, or words such as
' "send_messages send_photos" (the names of ChatPermissions in the Bot API
' without can_). The user may do nothing that is not in the list.
SUB TgRestrict (chatId AS STRING, userId AS STRING, allowed AS STRING, OPTIONAL seconds AS LONG = 0)
    DIM b AS STRING, bad AS STRING
    b = tgRights$(allowed, tgUserRights$, bad)
    IF bad <> "" THEN tgFail "there is no permission " + bad: EXIT SUB
    b = "," + wnJsonPair$("permissions", "{" + b + "}") + "," + wnJsonPair$("use_independent_chat_permissions", "true")
    IF seconds > 0 THEN b = b + "," + wnJsonPair$("until_date", tgLater$(seconds))
    tgUserDo "restrictChatMember", chatId, userId, b
END SUB

' What every member may do in a group, written as in TgRestrict.
SUB TgChatPermissions (chatId AS STRING, allowed AS STRING)
    DIM b AS STRING, bad AS STRING
    b = tgRights$(allowed, tgUserRights$, bad)
    IF bad <> "" THEN tgFail "there is no permission " + bad: EXIT SUB
    tgChatDo "setChatPermissions", chatId, wnJsonPair$("permissions", "{" + b + "}") + "," + wnJsonPair$("use_independent_chat_permissions", "true")
END SUB

' Makes a user an administrator with these rights, "delete_messages
' pin_messages" (the names of promoteChatMember without can_); "" takes all
' rights away.
SUB TgPromote (chatId AS STRING, userId AS STRING, rights AS STRING)
    DIM b AS STRING, bad AS STRING, list AS STRING
    list = "manage_chat delete_messages manage_video_chats restrict_members promote_members change_info invite_users post_stories edit_stories delete_stories "
    list = list + "post_messages edit_messages pin_messages manage_topics manage_direct_messages manage_tags send_welcome_messages "
    b = tgRights$(rights, list, bad)
    IF bad <> "" THEN tgFail "there is no administrator right " + bad: EXIT SUB
    tgUserDo "promoteChatMember", chatId, userId, "," + b
END SUB

' Pins a message; quiet -1 tells nobody.
SUB TgPin (chatId AS STRING, messageId AS STRING, OPTIONAL quiet AS LONG = 0)
    DIM b AS STRING
    b = wnJsonPair$("message_id", tgNumJson(messageId))
    IF quiet THEN b = b + "," + wnJsonPair$("disable_notification", "true")
    tgChatDo "pinChatMessage", chatId, b
END SUB

' Unpins a message ("" is the one pinned last).
SUB TgUnpin (chatId AS STRING, OPTIONAL messageId AS STRING = "")
    DIM b AS STRING
    IF messageId <> "" THEN b = wnJsonPair$("message_id", tgNumJson(messageId))
    tgChatDo "unpinChatMessage", chatId, b
END SUB

SUB TgUnpinAll (chatId AS STRING)
    tgChatDo "unpinAllChatMessages", chatId, ""
END SUB

SUB TgSetChatTitle (chatId AS STRING, title AS STRING)
    tgChatDo "setChatTitle", chatId, wnJsonField$("title", title)
END SUB

SUB TgSetChatDescription (chatId AS STRING, description AS STRING)
    tgChatDo "setChatDescription", chatId, wnJsonField$("description", description)
END SUB

' The bot leaves a group or channel.
SUB TgLeave (chatId AS STRING)
    tgChatDo "leaveChat", chatId, ""
END SUB

' Makes a link that lets people into a chat ("" when it did not work). seconds
' is how long it works, limit how many members it lets in (0: no end); ask -1
' makes joining a "chat_join_request" update, and then limit must be 0.
FUNCTION TgInvite$ (chatId AS STRING, OPTIONAL linkName AS STRING = "", OPTIONAL seconds AS LONG = 0, OPTIONAL limit AS LONG = 0, OPTIONAL ask AS LONG = 0)
    DIM b AS STRING
    IF ask <> 0 AND limit <> 0 THEN tgFail "a link that asks has no limit of members": EXIT FUNCTION
    IF linkName <> "" THEN b = "," + wnJsonField$("name", linkName)
    IF seconds > 0 THEN b = b + "," + wnJsonPair$("expire_date", tgLater$(seconds))
    IF limit > 0 THEN b = b + "," + wnJsonPair$("member_limit", LTRIM$(STR$(limit)))
    IF ask THEN b = b + "," + wnJsonPair$("creates_join_request", "true")
    tgChatDo "createChatInviteLink", chatId, MID$(b, 2)
    IF tggOk THEN TgInvite$ = TgResult$("invite_link")
END FUNCTION

' An invite link of the bot lets nobody in any more.
SUB TgRevokeInvite (chatId AS STRING, link AS STRING)
    tgChatDo "revokeChatInviteLink", chatId, wnJsonField$("invite_link", link)
END SUB

' Lets in, or turns down, a user who asks to join: the one of this
' "chat_join_request" turn, or another.
SUB TgApproveJoin (OPTIONAL chatId AS STRING = "", OPTIONAL userId AS STRING = "")
    tgJoin "approveChatJoinRequest", chatId, userId
END SUB

SUB TgDeclineJoin (OPTIONAL chatId AS STRING = "", OPTIONAL userId AS STRING = "")
    tgJoin "declineChatJoinRequest", chatId, userId
END SUB

' Makes a topic in a forum and gives its id for TgThread ("" when it did not
' work).
FUNCTION TgNewTopic$ (chatId AS STRING, topicName AS STRING)
    tgChatDo "createForumTopic", chatId, wnJsonField$("name", topicName)
    IF tggOk THEN TgNewTopic$ = TgResult$("message_thread_id")
END FUNCTION

SUB TgRenameTopic (chatId AS STRING, threadId AS STRING, topicName AS STRING)
    tgChatDo "editForumTopic", chatId, wnJsonPair$("message_thread_id", tgNumJson(threadId)) + "," + wnJsonField$("name", topicName)
END SUB

SUB TgCloseTopic (chatId AS STRING, threadId AS STRING)
    tgChatDo "closeForumTopic", chatId, wnJsonPair$("message_thread_id", tgNumJson(threadId))
END SUB

SUB TgReopenTopic (chatId AS STRING, threadId AS STRING)
    tgChatDo "reopenForumTopic", chatId, wnJsonPair$("message_thread_id", tgNumJson(threadId))
END SUB

' Deletes a topic with all its messages.
SUB TgDeleteTopic (chatId AS STRING, threadId AS STRING)
    tgChatDo "deleteForumTopic", chatId, wnJsonPair$("message_thread_id", tgNumJson(threadId))
END SUB

'-------------------------------------------------------------------------------
' How the bot looks
'-------------------------------------------------------------------------------

' Takes the commands of TgSetCommands away again (the same scope, language).
SUB TgDeleteCommands (OPTIONAL scope AS STRING = "", OPTIONAL language AS STRING = "")
    DIM more AS STRING, bad AS LONG
    more = tgScope$(scope, language, bad)
    IF bad THEN tgFail "there is no command scope " + scope: EXIT SUB
    tgDo "deleteMyCommands", MID$(more, 2)
END SUB

' The button next to the field where the user types: without arguments the
' list of commands, else a button that opens a web app (https). chatId is one
' private chat; "" is every chat.
SUB TgMenuButton (OPTIONAL caption AS STRING = "", OPTIONAL url AS STRING = "", OPTIONAL chatId AS STRING = "")
    DIM b AS STRING
    IF caption = "" THEN
        b = wnJsonField$("type", "commands")
    ELSE
        b = wnJsonField$("type", "web_app") + "," + wnJsonField$("text", caption) + "," + wnJsonPair$("web_app", tgUrlJson$(url))
    END IF
    b = wnJsonPair$("menu_button", "{" + b + "}")
    IF chatId <> "" THEN b = wnJsonPair$("chat_id", tgChatJson(chatId)) + "," + b
    tgDo "setChatMenuButton", b
END SUB

' The name of the bot (up to 64 characters), the text in an empty chat with it
' (up to 512), and the short text on its profile (up to 120), for everybody or
' for one language ("th").
SUB TgSetName (botName AS STRING, OPTIONAL language AS STRING = "")
    tgLook "setMyName", "name", botName, language
END SUB

SUB TgSetDescription (description AS STRING, OPTIONAL language AS STRING = "")
    tgLook "setMyDescription", "description", description, language
END SUB

SUB TgSetAbout (about AS STRING, OPTIONAL language AS STRING = "")
    tgLook "setMyShortDescription", "short_description", about, language
END SUB

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

SUB tgUserDo (method AS STRING, chatId AS STRING, userId AS STRING, more AS STRING)
    IF NOT tgIsInt(userId) THEN tgFail "a user is given by the id (TgFrom), not " + CHR$(34) + userId + CHR$(34): EXIT SUB
    tgChatDo method, chatId, wnJsonPair$("user_id", userId) + more
END SUB

' A join request: of this turn when no user is given.
SUB tgJoin (method AS STRING, chatId AS STRING, userId AS STRING)
    IF userId <> "" THEN tgUserDo method, chatId, userId, "": EXIT SUB
    IF tggKind <> "chat_join_request" THEN tgFail "this turn is not a join request": EXIT SUB
    tgUserDo method, TgEventChat$, TgFrom$, ""
END SUB

' A name or description of the bot.
SUB tgLook (method AS STRING, field AS STRING, text AS STRING, language AS STRING)
    DIM b AS STRING
    b = wnJsonField$(field, text)
    IF language <> "" THEN b = b + "," + wnJsonField$("language_code", language)
    tgDo method, b
END SUB

' The permissions of ChatPermissions, without can_.
FUNCTION tgUserRights$
    tgUserRights$ = "send_messages send_audios send_documents send_photos send_videos send_video_notes send_voice_notes send_polls send_other_messages add_web_page_previews react_to_messages edit_tag change_info invite_users pin_messages manage_topics "
END FUNCTION

' "can_...":true or false for every right in list: true for those in words (or
' for all of them). bad gets a word that is not in list.
FUNCTION tgRights$ (words AS STRING, list AS STRING, bad AS STRING)
    DIM rest AS STRING, one AS STRING, given AS STRING, r AS STRING, everything AS LONG
    bad = ""
    rest = LCASE$(words)
    given = " "
    DO WHILE rest <> ""
        one = tgTakeWord$(rest)
        IF LEFT$(one, 4) = "can_" THEN one = MID$(one, 5)
        IF one = "all" THEN
            everything = -1
        ELSEIF one <> "" THEN
            IF INSTR(" " + list, " " + one + " ") = 0 THEN bad = one: EXIT FUNCTION
            given = given + one + " "
        END IF
    LOOP
    rest = list
    DO WHILE rest <> ""
        one = tgTakeWord$(rest)
        IF one <> "" THEN
            IF r <> "" THEN r = r + ","
            IF everything <> 0 OR INSTR(given, " " + one + " ") > 0 THEN r = r + wnJsonPair$("can_" + one, "true") ELSE r = r + wnJsonPair$("can_" + one, "false")
        END IF
    LOOP
    tgRights$ = r
END FUNCTION

FUNCTION tgLater$ (seconds AS LONG)
    tgLater$ = tgNum$(tgUnix# + seconds)
END FUNCTION
