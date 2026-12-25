' A conversation: /order asks for the pizza, the size, the phone number and
' the place, one step after the other, for many users at the same time. The
' steps are kept in pizza.state, so the bot may be started again in between.
'   set TELEGRAM_TOKEN=123456:ABC...
'   qb run examples/pizza.bas
' Without a token it plays one order by itself and shows both sides.
'$IMPORT:'telegram'
'$IMPORT:'sys'
$CONSOLE:ONLY
DIM SHARED demo AS LONG, shown AS LONG

IF Sys_Env("TELEGRAM_TOKEN") <> "" THEN
    TgToken Sys_Env("TELEGRAM_TOKEN")
    TgKeepState "pizza.state"
    TgSetCommands "order=Order a pizza|cancel=Forget the order"
    PRINT "The bot is on. Ctrl+C ends it."
ELSE
    demo = -1
    TgRecord
    TgFakeMessage "1001", "/order"
    TgFakeCallback "1001", "pizza:Margherita", "501"
    TgFakeMessage "1001", "huge"
    TgFakeMessage "1001", "Large"
    TgFakeUpdate "{'message':{'from':{'id':1001},'chat':{'id':1001,'type':'private'},'contact':{'phone_number':'+66800000000','user_id':1001}}}"
    TgFakeLocation "1001", 13.7563, 100.5018
END IF

DO WHILE TgPoll
    IF demo THEN
        IF TgContent = "location" THEN PRINT "user: (a location)" ELSE PRINT "user: "; TgText; TgData; TgPhone
    END IF
    IF TgCommand("order") THEN
        TgEndSteps
        TgSetStep "pizza"
        TgButton "Margherita", "pizza:Margherita": TgButton "Hawaiian", "pizza:Hawaiian"
        TgReply "Which pizza?"
    ELSEIF TgCommand("cancel") THEN
        TgEndSteps
        TgKeyRemove
        TgReply "Forgotten."
    ELSEIF TgStep = "pizza" AND TgCallbackLike("pizza:") THEN
        TgSetValue "pizza", TgDataAfter("pizza:")
        TgSetStep "size"
        TgEdit TgChat, TgMessageId, "Pizza: " + TgValue("pizza")
        TgKeyboard "Small or Large", -1
        TgKey "Small": TgKey "Large"
        TgReply "What size?"
    ELSEIF TgStep = "size" THEN
        IF TgText = "Small" OR TgText = "Large" THEN
            TgSetValue "size", TgText
            TgSetStep "phone"
            TgContactKey "Send my phone number"
            TgReply "How can we call you?"
        ELSE
            TgReplyTo TgMessageId
            TgReply "Small or Large, please."
        END IF
    ELSEIF TgStep = "phone" AND TgPhone <> "" THEN
        TgSetValue "phone", TgPhone
        TgSetStep "place"
        TgLocationKey "Send where I am"
        TgReply "Where to?"
    ELSEIF TgStep = "place" AND TgContent = "location" THEN
        TgKeyRemove
        TgParseMode "HTML"
        TgReply "<b>" + TgHtml(TgValue("size") + " " + TgValue("pizza")) + "</b> is on its way. We call " + TgHtml(TgValue("phone")) + "."
        TgParseMode ""
        TgEndSteps
    END IF
    IF demo THEN ShowSent
LOOP

' What the bot sent in this turn.
SUB ShowSent
    DO WHILE shown < TgRecorded
        shown = shown + 1
        IF TgRecordedField(shown, "text") <> "" THEN PRINT "bot:  "; TgRecordedField(shown, "text")
    LOOP
END SUB
