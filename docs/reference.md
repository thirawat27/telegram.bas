# Reference

Every statement and function of telegram. `[...]` may be left out. Ids (chats, users, messages)
are text: `"42"`, `"-1001234567890"`. Names that start with `tg` are the module's own and may
change.

For the JSON of `TgCall`, webnest's module `webnest_text` has `JsonText$`, `JsonField$`, `JsonPair$`,
`JsonList$` and more: `'$IMPORT:'webnest_text'`. It is installed with telegram.

The package has four modules. `telegram` is all most bots need; the others bring it with them, and a
program may import several:

| | |
|---|---|
| `'$IMPORT:'telegram'` | the loop, messages, files, buttons, conversations, payments, record mode |
| `'$IMPORT:'telegram_admin'` | [chats and members](#chats-and-members), and [how the bot looks](#how-the-bot-looks) |
| `'$IMPORT:'telegram_inline'` | the results of [inline mode](#inline-mode) |
| `'$IMPORT:'telegram_webhook'` | [Telegram calls the bot](#webhook-telegram-calls-the-bot) |

## The bot

| | |
|---|---|
| `TgToken token$` | the token BotFather gave the bot |
| `TgApiBase url$` | where the Bot API is; default `https://api.telegram.org`. Requests go to `url$/bot<token>/<method>` |
| `TgWait seconds` | how long one `getUpdates` may wait for an update (long polling), 0 to 50; default 25 |
| `TgAllowUpdates list$` | the kinds of update to ask for: `"message callback_query message_reaction"`; `""` is Telegram's default again (all but `chat_member`, `message_reaction` and `message_reaction_count`). Telegram remembers the last choice |
| `TgPoll` | waits for the next update and gives -1; 0 after `TgStop`. In record mode: 0 when no fake update is left |
| `TgCheck` | -1 when an update is there now, else 0; asks Telegram at most once a second, and after a failure not before the wait below is over (it does not stop your loop for it) |
| `TgStop` | `TgPoll` gives 0 after this turn; Telegram is told which updates were handled |
| `TgBotName` | the bot's username without `@`, from `getMe` (known after the first `TgPoll` or `TgCheck`) |

Without a token the first `TgPoll` or `TgCheck` prints `telegram: no bot token (TgToken token$)` and
ends the program with exit code 1, and a send sets `TgError` (not in record mode).

The first `TgPoll` or `TgCheck` calls `getMe`. A token Telegram refuses (401 or 404) ends the
program with a message and exit code 1; so does a 409 from `getUpdates` (another copy of the bot
is polling, or a webhook is set: `TgDeleteWebhook` removes it). Other failures (no
network, 5xx, 429) are waited out: 1, 2, 4 ... 30 seconds, or the `retry_after` Telegram gives. `TgPoll`
sleeps for that time; `TgCheck` gives 0 until it is over.

One `getUpdates` answer may hold many updates: they come one per turn, in order. The next
`getUpdates` gives `offset` = last update + 1, which tells Telegram the earlier ones are done.
An answer with more than about 32,000 JSON values cannot be read at once: it is asked for again with a
smaller `limit` (50, 25 ... 1), and the next `getUpdates` has no `limit` again. One update that
cannot be read by itself is skipped with a line on the screen (`telegram: update 123 cannot be read
and is skipped`). An answer that is not from the Bot API (an error page of a proxy) skips nothing;
it is waited out like the failures above. The same goes when the program itself holds so many JSON
values that there is no room (`Json_Free` gives them back). `Json_FreeAll` in the loop also frees the
update of the turn, so its fields are `""` from then on.

## The update of this turn

| | |
|---|---|
| `TgKind` | `"message"`, `"edited_message"`, `"callback_query"`, `"channel_post"`, `"edited_channel_post"`, `"my_chat_member"`, ... |
| `TgText` | the text of the message, or the caption of a photo or file; `""` for a button press |
| `TgChat` | the chat to answer in (also for a button press: the chat of its message) |
| `TgChatType` | `"private"`, `"group"`, `"supergroup"`, `"channel"` |
| `TgMessageId` | the message (for a button press: the message with the button) |
| `TgFrom`, `TgFirstName`, `TgUserName` | the user who sent it or pressed the button; `TgUserName` has no `@` and may be `""` |
| `TgCommand(name$)` | -1 when the text is `/name`, `/name@this_bot` or `/name words...`. Letters may be in any case; `name$` may start with `/`. `/name@other_bot` is not a command for this bot |
| `TgCommandName` | the command in lower case, without `/` and `@bot`; `""` when the text is not a command |
| `TgArgs` | the text after the command, trimmed; `""` when the text is not a command |
| `TgCallback(data$)` | -1 when this turn is a press of an inline button with that data; `""` takes any button |
| `TgData` | the data of the pressed button |
| `TgPhoto` | the `file_id` of the largest size of a photo |
| `TgDocument`, `TgDocumentName` | the `file_id` and name of a file |
| `TgContent` | what the message is: `"text"`, `"photo"`, `"audio"`, `"voice"`, `"video"`, `"video_note"`, `"animation"`, `"sticker"`, `"document"`, `"location"`, `"venue"`, `"contact"`, `"poll"`, `"dice"`, `"new_chat_members"`, `"left_chat_member"`, `"pinned_message"`, `"successful_payment"`, `"web_app_data"`, ...; `"other"` for the rest; `""` when the turn is no message |
| `TgFile`, `TgFileName`, `TgFileSize` | the `file_id`, name and bytes of whatever file is in the message (photo, document, audio, voice, video, video note, animation, sticker) |
| `TgLatitude`, `TgLongitude` | the place of a location or venue |
| `TgPhone` | the phone number of a contact |
| `TgDate` | when the message was sent, seconds since 1970 (UTC) |
| `TgLastName`, `TgLanguage` | the user's last name, and the language of the user's Telegram (`"th"`); may be `""` |
| `TgChatTitle` | the title of a group or channel |
| `TgThreadId` | the topic (message thread) of the message; `""` when it is in none |
| `TgReplyId`, `TgReplyText`, `TgReplyFrom` | the message this one answers: its id, its text or caption, its sender |
| `TgQuote` | the part of that message that was quoted |
| `TgEntities`, `TgEntityType(n)`, `TgEntityText(n)`, `TgEntityUrl(n)` | the links, `#hashtags`, `@mentions`, bold parts ... of the text: how many, and the type, text and page of number n (1 is the first) |
| `TgNewMembers`, `TgNewMember(n[, field$])` | who joined in a `"new_chat_members"` message: how many, and the first name (or `"id"`, `"username"`, ...) of number n |
| `TgCallbackLike(start$)`, `TgDataAfter(start$)` | -1 when the data of the pressed button starts with `start$`, and the rest of it: `TgDataAfter("buy:")` is `"7"` for `"buy:7"` |
| `TgMessage(path$)` | a field of the message, in whatever kind of update it came: `TgMessage("dice.value")`; for a button press, of the message with the button |
| `TgField(path$)` | any field of the update by its path: `TgField("message.location.latitude")`, `TgField("callback_query.message.text")`. Numbers and `true`/`false` come as their JSON text; `""` when missing |
| `TgUpdate` | the whole update, JSON text |

### Other kinds of update

`TgFrom`, `TgFirstName`, ... work in these too. `TgChat` is only the chat of a message or a button
press; `TgEventChat` is the chat of any update that has one.

| `TgKind` | |
|---|---|
| `"my_chat_member"`, `"chat_member"` | the place of the bot, or of somebody else, in a chat changed: `TgMember` (the user's id), `TgMemberWas`, `TgMemberNow` (`"creator"`, `"administrator"`, `"member"`, `"restricted"`, `"left"`, `"kicked"`). `chat_member` needs `TgAllowUpdates` and a bot that is an administrator |
| `"chat_join_request"` | a user asks to join: `TgApproveJoin` or `TgDeclineJoin` (module `telegram_admin`) |
| `"message_reaction"` | a reaction changed: `TgReaction` (the emoji, `""` when it was taken away) on message `TgReactionId`. Needs `TgAllowUpdates` and a bot that is an administrator |
| `"poll_answer"` | a vote in a poll that is not anonymous: `TgPollId`, `TgVotes` (`"1,3"`: the first and third option; `""` when it was taken back) |
| `"poll"` | a poll was closed or changed: `TgPollId`, `TgField("poll.total_voter_count")` |
| `"inline_query"` | see [Inline mode](#inline-mode): `TgQuery`, `TgQueryOffset` |
| `"chosen_inline_result"` | the result a user sent: `TgChosen` (its id), `TgQuery`, `TgInlineMessage` |
| `"pre_checkout_query"` | see [Payments](#payments) |

## Sending

| | |
|---|---|
| `TgReply text$` | `sendMessage` to the chat of this turn |
| `TgSend chat$, text$` | `sendMessage` to a chat id or `"@channelname"` |
| `TgSendPhoto chat$, photo$[, caption$]` | `sendPhoto`: a URL, a `file_id`, or a file on this computer (uploaded as `multipart/form-data`) |
| `TgSendDocument chat$, file$[, caption$]` | `sendDocument`, the same three ways |
| `TgSendLong chat$, text$` | a text of any length in as many messages as it needs (4096 characters each), cut at line breaks, else spaces, never inside a letter or before a Thai vowel or tone mark. Buttons go with the last message, `TgReplyTo` with the first. With a parse mode no tag may go over a line break. `TgSentIds` has the ids; when one fails the rest is not sent |
| `TgSendAudio`, `TgSendVoice`, `TgSendVideo`, `TgSendAnimation` `chat$, file$[, caption$]` | music (MP3, M4A), a voice message (OGG with OPUS, MP3, M4A), a video (MPEG4), a GIF or silent MPEG4; `file$` as in `TgSendPhoto` |
| `TgSendVideoNote chat$, file$`, `TgSendSticker chat$, file$` | a round video (no URL), a sticker (WEBP, TGS, WEBM); they have no caption |
| `TgAlbum kind$, file$[, caption$]`, `TgSendAlbum chat$` | 2 to 10 `"photo"`, `"video"`, `"document"` or `"audio"` in one album; documents and audio only with their own kind. An album takes no buttons |
| `TgSendLocation chat$, latitude, longitude[, liveSeconds]` | a point on the map; `liveSeconds` (60 to 86400) makes it live |
| `TgMoveLocation chat$, messageId$, latitude, longitude`, `TgStopLocation chat$, messageId$` | moves and ends a live location |
| `TgSendVenue chat$, latitude, longitude, title$, address$` | a place with its name |
| `TgSendContact chat$, phone$, firstName$[, lastName$]` | a contact |
| `TgSendPoll chat$, question$, options$[, multiple[, shown]]` | a poll: `"Rice\|Noodles\|Salad"`. `multiple` -1 lets people choose more than one; `shown` -1 shows who voted what and gives `poll_answer` updates. `TgResult("poll.id")` is its id |
| `TgSendQuiz chat$, question$, options$, correct[, explanation$[, shown]]` | a poll with one right option; 1 is the first |
| `TgStopPoll chat$, messageId$` | closes a poll; `TgResult("options[0].voter_count")` tells how it ended |
| `TgSendDice chat$[, emoji$]` | a die (or 🎯 🏀 ⚽ 🎳 🎰) thrown by Telegram; `TgResult("dice.value")` |
| `TgEdit chat$, messageId$, text$` | `editMessageText`; buttons made before replace the message's buttons |
| `TgEditCaption chat$, messageId$, caption$` | the caption of a photo or file |
| `TgEditMedia chat$, messageId$, kind$, file$[, caption$]` | another `"photo"`, `"video"`, `"animation"`, `"audio"` or `"document"` in the same message |
| `TgEditButtons chat$, messageId$` | only the buttons: those made before, or none |
| `TgForward toChat$, fromChat$, messageId$` | forwards a message, or up to 100: `"5,6,7"` |
| `TgCopy toChat$, fromChat$, messageId$[, caption$]` | the same without the name of the sender; a new caption only for one message |
| `TgReact chat$, messageId$[, emoji$[, big]]` | puts a reaction on a message; `""` takes it away |
| `TgDelete chat$, messageId$` | `deleteMessage`; up to 100 with `"5,6,7"` |
| `TgAnswer [text$[, alert]]` | `answerCallbackQuery` for the button press of this turn: `text$` shows at the top of the chat, or in a box when `alert` is -1. A press the program does not answer is answered with no text at the start of the next turn, so the button stops its clock |
| `TgAction chat$, action$[, threadId$]` | `sendChatAction`: `"typing"`, `"upload_photo"`, `"upload_document"`, ... |
| `TgParseMode mode$` | `"HTML"`, `"MarkdownV2"` or `""` (plain, the default) for the messages from now on |
| `TgSetCommands list$[, scope$[, language$]]` | `setMyCommands`: `"start=Start the bot\|help=What I do"`; for `scope$` and `language$` see [How the bot looks](#how-the-bot-looks) |
| `TgSentId` | the `message_id` of the message the last send or edit made; `""` when it failed |
| `TgSentIds` | the ids of all the messages it made: `"12,13"` (`TgSendLong`, `TgSendAlbum`, `TgForward`, `TgCopy`) |
| `TgCall(method$, json$)` | any Bot API method with a JSON object; gives the whole answer |
| `TgResult([path$])`, `TgResults([path$])` | a field of the result of the last request, and how many elements a list in it has: after `TgGetChat`, `TgResult("title")`; after `TgGetAdmins`, `TgResults` and `TgResult("[0].user.id")` |
| `TgOk`, `TgError`, `TgStatus` | -1 when the last request worked; Telegram's `description` when not; the HTTP status (-1: no answer) |

`chat$` `""` in the edits (`TgEdit`, `TgEditCaption`, `TgEditMedia`, `TgEditButtons`, `TgMoveLocation`,
`TgStopLocation`) takes `messageId$` as the id of a message sent in inline mode; in a turn of such a
message `TgEdit TgChat, TgMessageId, text$` finds it by itself.

A file on this computer is uploaded when `file$` is the name of one, so never pass text a user typed
as `file$`. Telegram takes uploads of up to 10 MB for photos and 50 MB for the rest.

A request that gets 429 (Too Many Requests) is sent again after `retry_after`, up to 3 times (an upload is not).
`TgMaxWait seconds` is the longest such wait: when Telegram asks for more, the send fails at once
(-1, the default, waits as long as Telegram asks). `TgRetryAfter` is what it asked for after the last
request, `TgMovedTo` the new chat id when a group has become a supergroup.
A file that cannot be read (another program has it locked) is a failed send: `TgOk` is 0, `TgStatus`
-1 and `TgError` says why. So is `TgAnswer text$` when the turn is no button press or was answered
already; nothing is sent then. `TgReply` outside the turn of an update has no chat to go to:
`TgError` is never `""` after it.
Text is sent as UTF-8; JSON escapes are made for you.

JSON given to `TgCall`, `TgFakeUpdate` and `TgFakeReply` may be written with `'` for `"` when it starts with `{'`
or `[{'` (spaces may stand between): `TgCall("getChat", "{'chat_id':42}")`. Write `\'` for a `'` inside a value; a `"`
inside one is escaped for you. Text a user typed does not belong in it as it is: a `'` ends the
value. All other text goes out byte for byte.

### What goes with the next message

Like buttons, these belong to the next message and are gone after it. An edit takes only the
preview, `TgCaptionAbove`, `TgSpoiler` (in `TgEditMedia`) and `TgWith`.

| | |
|---|---|
| `TgReplyTo messageId$[, quote$[, fromChat$]]` | it answers that message; `quote$` is a part of its text, exactly as it is there. It is sent all the same when the message is gone (not with `fromChat$`, for a message of another chat) |
| `TgThread threadId$` | it goes into a topic: `TgThread TgThreadId` answers in the topic of this turn |
| `TgSilent`, `TgProtect` | no sound; no forwarding and saving |
| `TgPreview [url$[, size$[, above]]]`, `TgNoPreview` | the link preview of a text: of this page, `"small"` or `"large"`, above the text; or none |
| `TgSpoiler`, `TgCaptionAbove` | a photo, video or animation is covered until it is tapped; its caption is above it |
| `TgWith field$, text$`, `TgWithJson field$, json$` | any other field of the Bot API, as text or as JSON: `TgWithJson "duration", "215"` before `TgSendAudio` |

A message made wrong (a bad id, an 11th file in an album, ...) is not sent: `TgOk` is 0 and `TgError` tells
the first thing that was wrong.

### Text helpers

| | |
|---|---|
| `TgHtml(text$)` | text for the inside of an HTML message: `<`, `>`, `&` and `"` are no tags then |
| `TgMarkdown(text$)`, `TgMarkdownCode(text$)` | the same for MarkdownV2, and for text between `` ` `` signs |
| `TgLength(text$)` | how long a text is for Telegram's limits (4096 in a message, 1024 in a caption); an emoji may count 2 |

## Files

| | |
|---|---|
| `TgMakeFile(name$, bytes$)` | a file the program made, without a disk: give it where `file$` or `photo$` is asked for (not in inline results): `TgSendPhoto TgChat, TgMakeFile("qr.png", QrPng("hello"))` with the package codemark |
| `TgDownload fileId$, saveAs$` | saves a file a user sent: `TgDownload TgFile, "photo.jpg"`. A file of that name is written over once the new one has come |
| `TgFileData(fileId$)` | its bytes; `""` when it did not work |

Telegram gives bots files of up to 20 MB. `TgFileName` is chosen by the user: do not save under it as
it is.

## Buttons and keyboards

They go with the next message (`TgReply`, `TgSend`, `TgSendPhoto`, `TgSendDocument`, `TgEdit`)
and are gone after it, also when it was not sent.

| | |
|---|---|
| `TgButton caption$, data$` | an inline button under the message; pressing it gives a turn where `TgCallback(data$)` is -1. Telegram allows 1 to 64 bytes of data |
| `TgUrlButton caption$, url$` | an inline button that opens a page |
| `TgWebAppButton caption$, url$`, `TgLoginButton caption$, url$` | opens a web app, or a page that is told who the user is (https) |
| `TgCopyButton caption$, text$` | copies text (up to 256 characters) |
| `TgSwitchButton caption$, query$[, where$]` | types `@this_bot query$` in a chat the user picks, `"here"`, or in a chat of the kinds `"users bots groups channels"` |
| `TgPayButton caption$` | the Pay button of an invoice; it must be the first button |
| `TgButtonStyle style$` | the colour of the next button or key: `"danger"` (red), `"success"` (green), `"primary"` (blue) |
| `TgButtonRow` | the next buttons or keys go on a new row |
| `TgKey caption$` | a key of a keyboard that replaces the phone's keyboard; pressing it sends `caption$` as a message |
| `TgContactKey caption$`, `TgLocationKey caption$` | keys that send the user's phone number (`TgPhone`) and place (`TgLatitude`, `TgLongitude`) |
| `TgPollKey caption$[, kind$]` | a key that lets the user make a poll (`"quiz"`, `"regular"`) |
| `TgWebAppKey caption$, url$` | a key that opens a web app; what it sends comes as `TgMessage("web_app_data.data")` |
| `TgUsersKey caption$, requestId[, most]`, `TgChatKey caption$, requestId[, channel]` | keys that let the user pick users, or a group (`channel` -1: a channel): `TgMessage("users_shared.users[0].user_id")`, `TgMessage("chat_shared.chat_id")` |
| `TgKeyboard [hint$[, once[, stay[, chosen[, full]]]]]` | how the keys of the next message behave: grey text in the typing field (up to 64 characters), gone after a press, always in view, only for the user who is answered or named, as high as the phone's keyboard |
| `TgKeyRemove` | the next message takes that keyboard away |
| `TgForceReply [hint$[, chosen]]` | the next message asks for an answer, as if the user had tapped Reply |

The keys that ask for something work in private chats only.

Buttons and keys do not mix in one message: when both are made, the kind made last is sent.

## Conversations

| | |
|---|---|
| `TgSetStep step$`, `TgStep` | the step of the conversation with this user in this chat; `""` at first |
| `TgSetValue name$, value$`, `TgValue(name$)` | what was said so far; `""` forgets a value |
| `TgEndSteps` | forgets the step and the values of this user in this chat |
| `TgKeepState file$` | keeps them in a file, with the last update that was done, so that a bot that is started again goes on where it was. Call it before the loop |

```basic
IF TgCommand("order") THEN
    TgSetStep "name": TgReply "Your name?"
ELSEIF TgStep = "name" THEN
    TgSetValue "name", TgText: TgSetStep "size": TgReply "What size?"
ELSEIF TgStep = "size" THEN
    TgReply TgValue("name") + ": " + TgText: TgEndSteps
END IF
```

The program keeps up to 10,000 steps and values for all chats; then the oldest one goes. The state
file holds what users wrote, not the token. It is written when a turn is over: a turn the program did
not finish comes again. Changes are added at the end of the file, so what was forgotten stays in it until
it is written anew: when the bot stops or starts, and whenever 200 KB have been added. A file that is not a state file, or belongs to another bot, is not touched:
a line on the screen says so and nothing is kept.

## Inline mode

A user types `@your_bot words` in any chat and picks one of the results. Turn it on in @BotFather
first (`/setinline`). The statements that make and send results are in the module `telegram_inline`;
`TgQuery`, `TgQueryOffset`, `TgChosen` and `TgInlineMessage` are in `telegram`.

```basic
'$IMPORT:'telegram_inline'
...
IF TgKind = "inline_query" THEN
    TgInlineArticle "1", "Louder", UCASE$(TgQuery)
    TgAnswerInline
END IF
```

| | |
|---|---|
| `TgQuery`, `TgQueryOffset` | the words, and what `TgAnswerInline` gave as `next$` when the user scrolls on |
| `TgInlineArticle id$, title$, text$[, description$[, thumbUrl$]]` | a result that sends text |
| `TgInlinePhoto id$, photo$[, caption$[, title$[, thumbUrl$]]]`, `TgInlineGif ...` | a photo (JPEG) or GIF: a URL or a `file_id` |
| `TgInlineDocument id$, title$, file$[, caption$[, description$]]` | a URL of a `.pdf` or `.zip`, or a `file_id` of any document |
| `TgInlineLocation id$, title$, latitude, longitude` | a point on the map |
| `TgInlineStart caption$, start$` | a button above the results that opens the chat with the bot: `/start start$` |
| `TgAnswerInline [cacheSeconds[, personal[, next$]]]` | sends the results, up to 50. Telegram keeps them 300 seconds for everybody, or `personal` -1 for this user |

`id$` has 1 to 64 bytes and is different for every result. Inline buttons made before a result go with
its message, and `TgParseMode` holds for it.

## Chats and members

These are in the module `telegram_admin`: `'$IMPORT:'telegram_admin'`. The bot must be an administrator
for most of them.

| | |
|---|---|
| `TgGetChat chat$` | asks about a chat: `TgResult("title")`, `TgResult("description")`, ... |
| `TgGetAdmins chat$` | its administrators: `TgResults`, `TgResult("[0].user.first_name")` |
| `TgMemberCount(chat$)`, `TgMemberStatus(chat$, user$)`, `TgIsAdmin(chat$, user$)` | how many members, what a user is (`"member"`, `"left"`, ...), -1 for an administrator or the owner |
| `TgBan chat$, user$[, seconds[, deleteAll]]`, `TgUnban chat$, user$` | bans (0 seconds: for ever; so are less than 30 seconds or more than 366 days), lifts a ban |
| `TgKick chat$, user$` | puts a user out of a supergroup or channel, who may come back |
| `TgRestrict chat$, user$, allowed$[, seconds]` | what a user may do in a supergroup: `""` nothing, `"all"`, or words: `send_messages`, `send_audios`, `send_documents`, `send_photos`, `send_videos`, `send_video_notes`, `send_voice_notes`, `send_polls`, `send_other_messages`, `add_web_page_previews`, `react_to_messages`, `edit_tag`, `change_info`, `invite_users`, `pin_messages`, `manage_topics` |
| `TgChatPermissions chat$, allowed$` | the same for every member |
| `TgPromote chat$, user$, rights$` | makes an administrator with these rights (`""` takes them all): `manage_chat`, `delete_messages`, `manage_video_chats`, `restrict_members`, `promote_members`, `change_info`, `invite_users`, `post_stories`, `edit_stories`, `delete_stories`, `post_messages`, `edit_messages`, `pin_messages`, `manage_topics`, `manage_direct_messages`, `manage_tags`, `send_welcome_messages` |
| `TgPin chat$, messageId$[, quiet]`, `TgUnpin chat$[, messageId$]`, `TgUnpinAll chat$` | pinned messages; `TgUnpin` alone takes the last one |
| `TgInvite(chat$[, name$[, seconds[, limit[, ask]]]])` | makes an invite link that ends after so many seconds or members; `ask` -1 gives a `chat_join_request` update for everyone who uses it |
| `TgRevokeInvite chat$, link$` | the link lets nobody in any more |
| `TgApproveJoin [chat$, user$]`, `TgDeclineJoin [chat$, user$]` | answers the join request of this turn, or of a user |
| `TgSetChatTitle chat$, title$`, `TgSetChatDescription chat$, text$`, `TgLeave chat$` | |
| `TgNewTopic(chat$, name$)` | makes a topic in a forum and gives its id for `TgThread` |
| `TgRenameTopic chat$, threadId$, name$`, `TgCloseTopic`, `TgReopenTopic`, `TgDeleteTopic` `chat$, threadId$` | `TgDeleteTopic` deletes its messages too |

Users are given by their id, not by `@name`.

## How the bot looks

| | |
|---|---|
| `TgSetCommands list$[, scope$[, language$]]` | the commands in the menu. `scope$`: `""` everybody, `"all_private_chats"`, `"all_group_chats"`, `"all_chat_administrators"`, `"chat:<id>"`, `"chat_administrators:<id>"`, `"chat_member:<chat id>:<user id>"`. `language$`: `"th"`, `"en"`, ... |

The rest is in the module `telegram_admin`:

| | |
|---|---|
| `TgDeleteCommands [scope$[, language$]]` | takes the commands of that scope and language away again |
| `TgMenuButton [caption$, url$[, chat$]]` | the button next to the typing field opens a web app; without arguments it shows the commands |
| `TgSetName name$[, language$]` | the name of the bot, up to 64 characters |
| `TgSetDescription text$[, language$]` | the text in an empty chat with the bot, up to 512 |
| `TgSetAbout text$[, language$]` | the text on its profile, up to 120 |

## Webhook: Telegram calls the bot

| | |
|---|---|
| `TgWebhook` | the address of the webhook; `""`: none, so `TgPoll` works. `TgResult("pending_update_count")` and `TgResult("last_error_message")` tell more |
| `TgDeleteWebhook [dropAll]` | removes it; `dropAll` -1 forgets the updates that wait |

These two are in `telegram`; the rest is in a module of its own.

`'$IMPORT:'telegram_webhook'` in place of `'$IMPORT:'telegram'` brings all of telegram, the package
webnest (the web server) and these. Bots that use `TgPoll` do not need it and stay as small.

```basic
'$IMPORT:'telegram_webhook'
'$IMPORT:'sys'
TgToken Sys_Env("TELEGRAM_TOKEN")
TgWebhookStart 8080
TgSetWebhook "https://bot.example.com/telegram"
DO WHILE TgWebhookPoll
    IF TgCommand("start") THEN TgReply "Hello, " + TgFirstName + "!"
LOOP
```

| | |
|---|---|
| `TgWebhookStart port[, path$]` | starts the web server for requests to `path$` (`"/telegram"`); other paths are answered 404 |
| `TgSetWebhook url$[, secret$[, dropAll[, certificate$[, connections]]]]` | `setWebhook`. `secret$` is 1 to 256 letters, digits, `_` and `-`; without it the one of `TgWebhookSecret` is used, or a new random one. `dropAll` -1 forgets the updates that wait. `certificate$` is the file of a self-signed certificate's public key. `connections` is how many requests may come at once, 1 to 100 (Telegram's default is 40); the updates come one per turn, in the order in which their requests arrived. `TgAllowUpdates` counts here too |
| `TgWebhookSecret secret$` | the secret, when another program set the webhook |
| `TgWebhookPoll`, `TgWebhookCheck` | like `TgPoll` and `TgCheck`: the first waits, the second does not. After `TgStop` they give 0 and the server closes; the webhook stays set |
| `TgWebhookRequest([path$])` | for a web site and a bot in one program: -1 in the loop of `WebOpen` when this web request is an update. The turn ends with the next request, so answer button presses with `TgAnswer` |
| `TgWebhookRefused` | how many requests had no or a wrong secret (they are answered 401) |

Telegram sends to `https` addresses only, on the ports 443, 80, 88 and 8443. webnest speaks `http`: put
a web server with a certificate (Caddy, nginx) or a tunnel in front that passes the requests on. A Bot
API server of your own (`TgApiBase`) takes `http` addresses too.

Each update is answered before its turn begins, so one that comes while the program crashes is lost.
Telegram sends an update again when it got no answer; the last 256 are remembered and taken once. While
a webhook is set `TgPoll` is refused; `TgDeleteWebhook` brings it back.

## Payments

| | |
|---|---|
| `TgSendInvoice chat$, title$, description$, payload$, currency$, prices$[, providerToken$]` | `prices$` is `"Coffee=6500\|Delivery=2000"` in the smallest unit (satang, cents). Currency `"XTR"` is Telegram Stars: one price, no `providerToken$`. `payload$` is yours and comes back |
| `TgAnswerCheckout [reason$]` | answers a `"pre_checkout_query"`: go on, or stop with a reason. Check `TgField("pre_checkout_query.invoice_payload")` and `TgField("pre_checkout_query.total_amount")` first |

After the payment comes a message with `TgContent` `"successful_payment"`; deliver only then.
`TgMessage("successful_payment.telegram_payment_charge_id")` is needed for a refund. These statements
are tested in record mode only, not with real payments.

## Record mode

| | |
|---|---|
| `TgRecord` | no request goes to the network from now on; each one is kept and answered |
| `TgRecorded` | how many requests were kept (the first 512 are kept whole) |
| `TgRecordedMethod(n)`, `TgRecordedUrl(n)`, `TgRecordedHeaders(n)`, `TgRecordedBody(n)` | request n, 1 is the first |
| `TgRecordClear` | forgets them |
| `TgFakeReply json$[, status]` | the answer of the next request; status 0 takes `error_code` from the JSON, else 200; -1 is no answer |
| `TgFakeUpdate json$` | an update the next `getUpdates` gives; `update_id` is added when missing |
| `TgFakeMessage chat$, text$` | a text message from user `chat$` (first name `Tester`) in a private chat |
| `TgFakeGroup chat$, user$, text$[, threadId$]` | a text message in a supergroup |
| `TgFakeCallback chat$, data$[, messageId$]` | a press of an inline button |
| `TgFakeMedia chat$, kind$, fileId$[, caption$]` | a message with a `"photo"`, `"document"`, `"audio"`, `"voice"`, `"video"`, `"video_note"`, `"animation"` or `"sticker"` |
| `TgFakeLocation chat$, latitude, longitude` | a message with a location |
| `TgFakeQuery user$, query$` | an inline query |
| `TgFakeFile bytes$` | what `TgDownload` and `TgFileData` get from now on |
| `TgRecordedName(n)`, `TgRecordedField(n, path$)` | the Bot API method of request n, and a field of its JSON body: `TgRecordedField(3, "reply_markup.inline_keyboard[0][0].text")` |

Without a `TgFakeReply`, `getMe` answers `@test_bot`, sends answer `{"ok":true,"result":{"message_id":...}}`
and everything else `{"ok":true,"result":true}`; the statements that need more get a made-up answer
(`TgMemberStatus` `"member"`, a die 4, an invite link). Waits (backoff, 429) are skipped.
