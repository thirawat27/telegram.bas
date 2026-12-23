# telegram

Telegram bots for [QBNex](https://github.com/thirawat27/QBNex), as plain BASIC statements:
commands, replies, photos, files, inline buttons and keyboards, button presses, edits and
deletes. Written entirely in QBNex BASIC on the Telegram Bot API: one file, no native library,
no web server, the same on Windows, Linux and macOS.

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
| [offline](examples/offline.bas) | the same bot without a token: record mode shows what it would send |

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
TgAction TgChat, "typing"
TgSetCommands "start=Say hello|help=What I can do"
```

Buttons made before a message go with it: `TgButton caption$, data$`, `TgUrlButton caption$, url$`
and `TgButtonRow` for inline buttons; `TgKey caption$` for a keyboard that replaces the phone's
keyboard, and `TgKeyRemove` to take it away. A press of a button is a turn where
`TgCallback(data$)` is -1; `TgAnswer "Saved"` shows a note (a press that is not answered is
answered for you).

`TgCall(method$, json$)` calls any other method of the Bot API. `TgOk`, `TgError` and `TgStatus`
tell how the last request went.

## Tests and demos: record mode

```basic
TgRecord                            ' nothing goes to the network
TgFakeMessage "42", "/start"        ' the updates the bot will get
DO WHILE TgPoll                     ' ends when the fake updates are used up
    IF TgCommand("start") THEN TgReply "Welcome!"
LOOP
PRINT TgRecordedUrl(3), TgRecordedBody(3)   ' .../sendMessage {"chat_id":42,"text":"Welcome!"}
```

Every request is kept with its method, URL, headers and body, and `TgFakeReply` gives the answers
(errors and 429 too). `TgApiBase` points the bot at another server: this package's tests also run
the bot over real HTTP against a fake Bot API on `127.0.0.1`.

[docs/reference.md](docs/reference.md) has every statement and function.

## License

MIT
