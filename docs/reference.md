# Reference

Every statement and function of telegram. `[...]` may be left out. Ids (chats, users, messages)
are text: `"42"`, `"-1001234567890"`. Names that start with `tg` are the module's own and may
change.

## The bot

| | |
|---|---|
| `TgToken token$` | the token BotFather gave the bot |
| `TgApiBase url$` | where the Bot API is; default `https://api.telegram.org`. Requests go to `url$/bot<token>/<method>` |
| `TgWait seconds` | how long one `getUpdates` may wait for an update (long polling), 0 to 50; default 25 |
| `TgPoll` | waits for the next update and gives -1; 0 after `TgStop`. In record mode: 0 when no fake update is left |
| `TgCheck` | -1 when an update is there now, else 0; asks Telegram at most once a second, and after a failure not before the wait below is over (it does not stop your loop for it) |
| `TgStop` | `TgPoll` gives 0 after this turn; Telegram is told which updates were handled |
| `TgBotName` | the bot's username without `@`, from `getMe` (known after the first `TgPoll` or `TgCheck`) |

Without a token the first `TgPoll` or `TgCheck` prints `telegram: no bot token (TgToken token$)` and
ends the program with exit code 1, and a send sets `TgError` (not in record mode).

The first `TgPoll` or `TgCheck` calls `getMe`. A token Telegram refuses (401 or 404) ends the
program with a message and exit code 1; so does a 409 from `getUpdates` (another copy of the bot
is polling, or a webhook is set: `TgCall("deleteWebhook", "{}")` removes it). Other failures (no
network, 5xx, 429) are waited out: 1, 2, 4 ... 30 seconds, or the `retry_after` Telegram gives. `TgPoll`
sleeps for that time; `TgCheck` gives 0 until it is over.

One `getUpdates` answer may hold many updates: they come one per turn, in order. The next
`getUpdates` gives `offset` = last update + 1, which tells Telegram the earlier ones are done.
An answer with more than 32,767 JSON values cannot be read at once: it is asked for again with a
smaller `limit` (50, 25 ... 1), and the next `getUpdates` has no `limit` again. One update that
cannot be read by itself is skipped with a line on the screen (`telegram: update 123 cannot be read
and is skipped`). An answer that is not from the Bot API (an error page of a proxy) skips nothing;
it is waited out like the failures above. The same goes when the program itself holds so many JSON
values that there is no room (`Json_Free` gives them back).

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
| `TgField(path$)` | any field of the update by its path: `TgField("message.location.latitude")`, `TgField("callback_query.message.text")`. Numbers and `true`/`false` come as their JSON text; `""` when missing |
| `TgUpdate` | the whole update, JSON text |

## Sending

| | |
|---|---|
| `TgReply text$` | `sendMessage` to the chat of this turn |
| `TgSend chat$, text$` | `sendMessage` to a chat id or `"@channelname"` |
| `TgSendPhoto chat$, photo$[, caption$]` | `sendPhoto`: a URL, a `file_id`, or a file on this computer (uploaded as `multipart/form-data`) |
| `TgSendDocument chat$, file$[, caption$]` | `sendDocument`, the same three ways |
| `TgEdit chat$, messageId$, text$` | `editMessageText`; buttons made before replace the message's buttons |
| `TgDelete chat$, messageId$` | `deleteMessage` |
| `TgAnswer [text$[, alert]]` | `answerCallbackQuery` for the button press of this turn: `text$` shows at the top of the chat, or in a box when `alert` is -1. A press the program does not answer is answered with no text at the start of the next turn, so the button stops its clock |
| `TgAction chat$, action$` | `sendChatAction`: `"typing"`, `"upload_photo"`, `"upload_document"`, ... |
| `TgParseMode mode$` | `"HTML"`, `"MarkdownV2"` or `""` (plain, the default) for the messages from now on |
| `TgSetCommands list$` | `setMyCommands`: `"start=Start the bot|help=What I do"` |
| `TgSentId` | the `message_id` of the message the last send or edit made; `""` when it failed |
| `TgCall(method$, json$)` | any Bot API method with a JSON object; gives the whole answer |
| `TgOk`, `TgError`, `TgStatus` | -1 when the last request worked; Telegram's `description` when not; the HTTP status (-1: no answer) |

A request that gets 429 (Too Many Requests) is sent again after `retry_after`, up to 3 times (an upload is not).
A file that cannot be read (another program has it locked) is a failed send: `TgOk` is 0, `TgStatus`
-1 and `TgError` says why. So is `TgAnswer text$` when the turn is no button press or was answered
already; nothing is sent then. `TgReply` outside the turn of an update has no chat to go to:
`TgError` is never `""` after it.
Text is sent as UTF-8; JSON escapes are made for you.

JSON given to `TgCall`, `TgFakeUpdate` and `TgFakeReply` may be written with `'` for `"` when it starts with `{'`
or `[{'` (spaces may stand between): `TgCall("getChat", "{'chat_id':42}")`. Write `\'` for a `'` inside a value; a `"`
inside one is escaped for you. Text a user typed does not belong in it as it is: a `'` ends the
value. All other text goes out byte for byte.

## Buttons and keyboards

They go with the next message (`TgReply`, `TgSend`, `TgSendPhoto`, `TgSendDocument`, `TgEdit`)
and are gone after it, also when it was not sent.

| | |
|---|---|
| `TgButton caption$, data$` | an inline button under the message; pressing it gives a turn where `TgCallback(data$)` is -1. Telegram allows 1 to 64 bytes of data |
| `TgUrlButton caption$, url$` | an inline button that opens a page |
| `TgButtonRow` | the next buttons or keys go on a new row |
| `TgKey caption$` | a key of a keyboard that replaces the phone's keyboard; pressing it sends `caption$` as a message |
| `TgKeyRemove` | the next message takes that keyboard away |

Buttons and keys do not mix in one message: when both are made, the kind made last is sent.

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

Without a `TgFakeReply`, `getMe` answers `@test_bot`, sends answer `{"ok":true,"result":{"message_id":...}}`
and everything else `{"ok":true,"result":true}`. Waits (backoff, 429) are skipped.
