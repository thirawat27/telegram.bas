' Inline buttons: /order shows a menu under the message, a press changes the
' message in place, and Cancel deletes it.
'   set TELEGRAM_TOKEN=123456:ABC...
'   qb run examples/menu.bas
'$IMPORT:'telegram'
'$IMPORT:'sys'
$CONSOLE:ONLY

TgToken Sys_Env("TELEGRAM_TOKEN")
IF Sys_Env("TELEGRAM_TOKEN") = "" THEN PRINT "Set TELEGRAM_TOKEN first.": SYSTEM 1
TgParseMode "HTML"

DO WHILE TgPoll
    IF TgCommand("order") OR TgCommand("start") THEN
        TgButton "Coffee", "coffee": TgButton "Tea", "tea"
        TgButtonRow
        TgButton "Cancel", "cancel"
        TgReply "What would you like?"
    END IF
    IF TgCallback("coffee") OR TgCallback("tea") THEN
        TgAnswer "Coming up!"
        TgButton "Cancel", "cancel"
        TgEdit TgChat, TgMessageId, "One <b>" + TgData + "</b> for " + TgHtml(TgFirstName) + "."
    END IF
    IF TgCallback("cancel") THEN
        TgAnswer "Cancelled"
        TgDelete TgChat, TgMessageId
    END IF
LOOP
