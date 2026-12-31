# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the package follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] - 2026-12-31

### Fixed

- The webhook example in the README and the reference imports `sys`, which it needs.

## [1.0.0] - 2026-12-26

### Added

- Reading: `TgContent` says what a message is, `TgFile` with `TgFileName` and `TgFileSize` is whatever file is in it. Places, phone numbers, dates, topics, the message that is answered, quotes, links and other entities, new members, reactions, votes, changes of members and `TgMessage(path$)` for any other field of the message. `TgEventChat` is the chat of any kind of update.
- Sending: long texts in several messages (`TgSendLong`), audio, voice, video, animations, video notes, stickers, albums, places, contacts, polls, quizzes, dice, invoices. Forwarding, copying, reactions, and edits of captions, media and buttons. `TgDelete` takes up to 100 messages.
- For the next message only: `TgReplyTo`, `TgThread`, `TgSilent`, `TgProtect`, `TgPreview`, `TgNoPreview`, `TgSpoiler`, `TgCaptionAbove`, and `TgWith` and `TgWithJson` for any other field.
- Buttons and keys for web apps, logins, copying text, inline mode, payments, contacts, places, polls, users and chats; `TgKeyboard`, `TgForceReply`, `TgButtonStyle`. `TgCallbackLike` and `TgDataAfter` read data such as `buy:7`.
- Conversations: `TgSetStep`, `TgStep`, `TgSetValue`, `TgValue`, `TgEndSteps`, and `TgKeepState` for a file that keeps them when the bot is started again.
- `TgDownload` and `TgFileData` fetch a file a user sent; `TgMakeFile` sends one the program made, without a disk.
- `TgResult` and `TgResults` read the result of the last request, `TgSentIds` all the messages it made.
- `TgAllowUpdates` chooses the kinds of update. `TgMaxWait`, `TgRetryAfter` and `TgMovedTo` deal with 429 and with groups that became supergroups.
- `TgHtml`, `TgMarkdown`, `TgMarkdownCode` and `TgLength` for texts.
- `TgSetCommands` takes a scope and a language, `TgAction` a topic. `TgWebhook` and `TgDeleteWebhook`.
- Module `telegram_admin`: chats, members, rights, bans, pins, invite links, join requests, topics, and how the bot looks.
- Module `telegram_inline`: the results of inline mode.
- Module `telegram_webhook`: Telegram calls the bot, on a webnest server, alone or in a web site.
- Record mode: `TgFakeCallback`, `TgFakeGroup`, `TgFakeMedia`, `TgFakeLocation`, `TgFakeQuery`, `TgFakeFile`, `TgRecordedName` and `TgRecordedField`.
- Examples `group`, `pizza`, `reminder` and `webhook`.

### Changed

- Updates that come many at a time are read about twice as fast, and testing a turn for a command or a button takes a fraction of the time, so bots with hundreds of commands answer sooner.
- An upload needs less memory: 162 MB instead of 262 MB for a file of 50 MB.
- An update that cannot be read no longer makes the bot ask again for the ones before it.
- The package needs webnest, which `qbit` installs with it. Only `telegram_webhook` puts its web server into a program.

### Fixed

- JSON handles are `LONG`, for QBNex 3.0.0, which has room for 16,777,215 values: with more than 32,767 of them an `INTEGER` named the wrong one.
- After `Json_FreeAll` in the loop, the next turn could free a JSON value of the program.
- An answer to `getUpdates` that broke off in the middle could, when it came again and again, make the bot skip an update.

### Upgrading

- Programs written for 0.1 need no change.
- There are many new names that start with `Tg`. A program with a procedure of its own called, for example, `TgHtml` or `TgStep` has to rename it.

## [0.1.1] - 2026-12-23

### Added

- JSON for `TgCall`, `TgFakeUpdate` and `TgFakeReply` may be written with `'` for `"`.

### Fixed

- An answer of `getUpdates` with more JSON values than there is room for is asked for in smaller parts; one update that is too large by itself is skipped with a message.
- `TgCheck` keeps to the wait after a failure and does not stop the program for it.
- `TgStop` and replies outside the turn of an update, a missing token and files that cannot be read give clear errors.

## [0.1.0] - 2026-12-14

- First release: commands, replies, photos, files, inline buttons, keyboards, edits and deletes with long polling, and record mode.
