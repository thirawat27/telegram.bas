# telegram

Telegram bots for [QBNex](https://github.com/thirawat27/QBNex), as plain BASIC statements:
commands, replies, photos, files, albums, polls, buttons and keyboards, conversations, inline
mode, groups and their members. Written entirely in QBNex BASIC on the Telegram Bot API: no native library,
no web server needed (a webhook on webnest if you want one), the same on Windows, Linux and macOS.

[ภาษาไทย](README.th.md)

```basic
'$IMPORT:'telegram'
'$IMPORT:'sys'
$CONSOLE:ONLY

TgToken Sys_Env("TELEGRAM_TOKEN")

DO WHILE TgPoll
    IF TgCommand("start") THEN TgReply "Hello, " + TgFirstName + "!"
    IF TgCommand("order") THEN
        TgButton "Coffee", "coffee": TgButton "Tea", "tea"
        TgReply "What would you like?"
    END IF
    IF TgCallback("coffee") THEN TgAnswer "Coming up!": TgEdit TgChat, TgMessageId, "One coffee."
LOOP
```

`TgPoll` waits for the next update and the loop runs once for every update: a message, an
edited message, a press of a button. `TgCommand`, `TgCallback`, `TgText` and the others say
what it is. There are no callbacks, no threads and nothing to set up.

The bot asks Telegram for updates (`getUpdates` with long polling), so it needs no public
address: it works on a laptop behind any router.

## Install

```sh
qbit install telegram           # from the registry
qbit install ./telegram         # or from a copy of this repository
```

## A token

Talk to [@BotFather](https://t.me/BotFather) in Telegram, send `/newbot`, and keep the token it
gives (`123456789:AA...`) out of your source: put it in an environment variable and read it with
`Sys_Env`, as above.

## Showcase

What [`offline`](examples/offline.bas) prints. It needs no token: record mode makes up the messages and shows
what the bot would send.

```text
> /start
> /roll
> Hello there

What the bot sent:
GET getMe
POST getUpdates {"timeout":25}
POST sendMessage {"chat_id":1001,"text":"Hello, Tester!","reply_markup":{"inline_keyboard":[[{"text":"Roll a die","callback_data":"roll"}]]}}
POST sendMessage {"chat_id":1001,"text":"You rolled 4."}
POST sendMessage {"chat_id":1001,"text":"Hello there"}
```

## Examples

| | |
|---|---|
| [echo](examples/echo.bas) | `/start`, `/help`, `/roll`, photos back, and everything else said back |
| [menu](examples/menu.bas) | a menu of inline buttons; a press changes the message, Cancel deletes it |
| [pizza](examples/pizza.bas) | a conversation: `/order` asks for pizza, size, phone number and place, step by step; plays one order by itself without a token |
| [group](examples/group.bas) | a helper for groups: welcomes, polls, `/mute` and `/pin` for administrators, topics, inline mode |
| [offline](examples/offline.bas) | the bot of `echo` without a token: record mode shows what it would send |
| [reminder](examples/reminder.bas) | `/in 10 Drink water`, `/every 09:00 Stand up`, `/list`, `/pay 50` with the packages clockwork, codemark and siamtext; plays by itself without a token |
| [webhook](examples/webhook.bas) | the echo bot called by Telegram, with a web page in the same program |

## The loop

| | |
|---|---|
| `DO WHILE TgPoll` ... `LOOP` | one turn for every update; ends after `TgStop` |
| `TgCheck` | -1 when an update is there now, else 0 at once: for a loop that does other things too |
| `TgStop` | ends the loop; Telegram is told the updates up to this one are done |

With clockwork:

```basic
DO
    IF TgCheck THEN
        IF TgCommand("status") THEN TgReply "All good."
    END IF
    IF ClockPoll THEN
        IF Due("report") THEN TgSend adminChat$, "Daily report: ..."
    END IF
    _LIMIT 20
LOOP
```

## The update

`TgKind`, `TgText`, `TgChat`, `TgChatType`, `TgMessageId`, `TgFrom`, `TgFirstName`, `TgUserName`,
`TgCommand(name$)`, `TgCommandName`, `TgArgs`, `TgCallback(data$)`, `TgData`, `TgPhoto`,
`TgDocument`, `TgDocumentName`, and `TgField(path$)` for any other field
(`TgField("message.location.latitude")`).

`TgContent` says what a message is (`"photo"`, `"voice"`, `"location"`, `"contact"`, `"new_chat_members"`, ...) and
`TgFile` is the `file_id` of whatever file is in it; `TgLatitude`, `TgLongitude`, `TgPhone`, `TgReplyId`,
`TgThreadId` and `TgEntityUrl(n)` read the rest. Reactions, votes, join requests and members who come
and go are updates with functions of their own too.

`TgCommand("start")` takes `/start`, `/START`, `/start@your_bot` and `/start with words`; `TgArgs`
is the words. In a group, `/start@another_bot` is left to that bot.

## Sending

```basic
TgReply "Hi"                                   ' to the chat of this turn
TgSend "-1001234567890", "To a group"          ' or "@yourchannel"
TgSendPhoto TgChat, "cat.jpg", "My cat"        ' a file here (uploaded), a URL or a file_id
TgSendDocument TgChat, "report.pdf"
TgParseMode "HTML": TgReply "<b>bold</b>"
TgEdit TgChat, TgSentId, "Changed"
TgDelete TgChat, TgMessageId
TgSendLong TgChat, story$                      ' as many messages as it needs
TgSendVoice TgChat, "hello.ogg"                ' TgSendVideo, TgSendAudio, TgSendAnimation ...
TgAlbum "photo", "a.jpg": TgAlbum "photo", "b.jpg", "Two": TgSendAlbum TgChat
TgSendLocation TgChat, 13.7563, 100.5018
TgSendPoll TgChat, "Lunch?", "Rice|Noodles|Salad"
TgForward TgChat, from$, id$: TgCopy TgChat, from$, id$: TgReact TgChat, TgMessageId, "👍"
TgDownload TgFile, "photo.jpg"                 ' saves what the user sent
TgAction TgChat, "typing"
TgSetCommands "start=Say hello|help=What I can do"
```

Buttons made before a message go with it: `TgButton caption$, data$`, `TgUrlButton caption$, url$`
and `TgButtonRow` for inline buttons; `TgKey caption$` for a keyboard that replaces the phone's
keyboard, and `TgKeyRemove` to take it away. A press of a button is a turn where
`TgCallback(data$)` is -1; `TgAnswer "Saved"` shows a note (a press that is not answered is
answered for you).

`TgWebAppButton`, `TgCopyButton`, `TgSwitchButton` and `TgLoginButton` make other inline buttons;
`TgContactKey`, `TgLocationKey` and `TgPollKey` make keys that ask for a phone number, a place or a poll,
and `TgKeyboard` says how the keys behave.

`TgReplyTo id$`, `TgThread id$`, `TgSilent`, `TgProtect`, `TgNoPreview` and `TgSpoiler` belong to the next
message too, and `TgWith field$, text$` adds any other field of the Bot API. `TgHtml(text$)` and
`TgMarkdown(text$)` make text of a user safe inside a formatted message.

`TgCall(method$, json$)` calls any other method of the Bot API. `TgOk`, `TgError` and `TgStatus`
tell how the last request went.

## Conversations

```basic
TgKeepState "bot.state"                        ' before the loop: goes on after a restart
...
IF TgCommand("order") THEN
    TgSetStep "name": TgReply "Your name?"
ELSEIF TgStep = "name" THEN
    TgSetValue "name", TgText: TgSetStep "size": TgReply "What size?"
ELSEIF TgStep = "size" THEN
    TgReply TgValue("name") + ": " + TgText: TgEndSteps
END IF
```

Every user has a step and values of their own in every chat.

## Groups and inline mode

```basic
'$IMPORT:'telegram_admin'
'$IMPORT:'telegram_inline'
...
IF TgIsAdmin(TgChat, TgFrom) THEN TgRestrict TgChat, TgReplyFrom, "", 600   ' mute for 10 minutes
link$ = TgInvite(TgChat, "Friends", 86400, 10)                              ' one day, 10 people
IF TgKind = "inline_query" THEN                                             ' @your_bot words
    TgInlineArticle "1", "Louder", UCASE$(TgQuery)
    TgAnswerInline
END IF
```

These statements are in modules of their own, so that other bots compile faster; both bring all of
`telegram` with them. `telegram_admin` also has `TgBan`, `TgKick`, `TgPromote`, `TgPin`, `TgApproveJoin`, topics
(`TgNewTopic`), and the menu button and description of the bot (`TgMenuButton`, `TgSetDescription`).

## With other packages

`TgMakeFile(name$, bytes$)` sends a picture or file the program made, without a disk:

```basic
TgSendPhoto TgChat, TgMakeFile("qr.png", QrPng("https://example.com"))   ' codemark
```

[examples/reminder.bas](examples/reminder.bas) keeps reminders with clockwork and
sends PromptPay codes with siamtext and codemark.

## Webhook

`TgPoll` works anywhere. When the bot has a public `https` address, Telegram can call it instead, on a
[webnest](https://github.com/thirawat27/webnest) server:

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

Only requests with the secret of `TgSetWebhook` are read. [examples/webhook.bas](examples/webhook.bas)
has a web page in the same program.

## Tests and demos: record mode

```basic
TgRecord                            ' nothing goes to the network
TgFakeMessage "42", "/start"        ' the updates the bot will get
DO WHILE TgPoll                     ' ends when the fake updates are used up
    IF TgCommand("start") THEN TgReply "Welcome!"
LOOP
PRINT TgRecordedUrl(3), TgRecordedBody(3)   ' .../sendMessage {"chat_id":42,"text":"Welcome!"}
```

`TgFakeCallback`, `TgFakeGroup`, `TgFakeMedia`, `TgFakeLocation` and `TgFakeQuery` make other updates, and
`TgRecordedField(n, path$)` reads one field of a request.

Every request is kept with its method, URL, headers and body, and `TgFakeReply` gives the answers
(errors and 429 too). `TgApiBase` points the bot at another server: this package's tests also run
the bot over real HTTP against a fake Bot API on `127.0.0.1`.

## Limits

- One bot runs once: two programs that poll with the same token stop each other (409).
- A program does one thing at a time: while a send waits (for the network, or because Telegram said
  "too many requests"), no other update is handled. `TgMaxWait` limits the second kind of wait.
- Telegram gives bots files of up to 20 MB and takes uploads of up to 50 MB (photos 10 MB). A file is
  held in memory while it is sent or received.
- An answer or update with more than about 32,000 JSON values cannot be read.
- Conversations keep up to 10,000 steps and values, for all chats together.
- Passport, games, sticker sets, business accounts, stories and gifts have no statements: use `TgCall`.
- Payments are tested in record mode only.

[docs/reference.md](docs/reference.md) has every statement and function; [CHANGELOG.md](CHANGELOG.md) what
is new.

## License

MIT
