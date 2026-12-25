' All kinds of inline buttons and keys, how a keyboard behaves, and asking for
' an answer, in record mode.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
TgWebAppButton "Shop", "https://example.com/app": TgLoginButton "Log in", "https://example.com/login"
TgButtonRow
TgCopyButton "Copy", "CODE-7": TgPayButton "Pay"
Sent
TgSwitchButton "Share", "cats": TgSwitchButton "Here", "", "here": TgSwitchButton "Some", "q", "users, Groups"
Sent
TgSwitchButton "Bad", "q", "users friends"
Sent
TgButtonStyle "danger": TgButton "Delete", "del": TgButton "Keep", "keep": TgButtonStyle "Success": TgUrlButton "Open", "https://example.com"
Sent
TgButtonStyle "pink": TgButton "x", "x"
Sent
TgContactKey "เบอร์โทร": TgLocationKey "Where I am": TgButtonRow
TgPollKey "Any poll": TgPollKey "Quiz", "quiz": TgWebAppKey "App", "https://example.com/app": TgButtonRow
TgUsersKey "A friend", 1: TgUsersKey "Friends", 2, 5: TgChatKey "A group", 3: TgChatKey "A channel", 4, -1
Sent
TgPollKey "Bad", "exam"
Sent
TgKeyboard "Pick one", -1, -1, -1, -1: TgKey "Yes": TgKey "No"
Sent
TgKeyboard "gone after the message": TgSend "42", "no keys: nothing to show": PRINT TgRecordedBody(TgRecorded)
TgKey "Yes"
Sent
TgForceReply "Your name", -1
Sent
TgForceReply
Sent
TgKey "lost": TgForceReply: TgButton "last kind wins", "x"
Sent
TgKeyRemove
Sent
SYSTEM

SUB Sent
    DIM n AS LONG
    n = TgRecorded
    TgSend "42", "t"
    IF TgRecorded > n THEN PRINT TgRecordedField(n + 1, "reply_markup") ELSE PRINT "not sent: "; TgError
END SUB
