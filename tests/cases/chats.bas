' Members, rights, invite links, topics, pins, the look of the bot, webhook
' and payments, in record mode. The dates in the requests are checked against
' the clock and shown as "+seconds".
'$IMPORT:'telegram_admin'
'$IMPORT:'json'
'$IMPORT:'datetime'
$CONSOLE:ONLY
DIM SHARED shownN AS LONG
TgRecord
PRINT "-- asking"
TgFakeReply "{'ok':true,'result':{'id':-5,'title':'My \'group\'','permissions':{'can_send_messages':true}}}"
TgGetChat "-5": Show
PRINT "title "; TgResult("title"); " may write "; TgResult("permissions.can_send_messages"); " nothing ["; TgResult("nothing"); "]"; TgResults
TgFakeReply "{'ok':true,'result':[{'status':'creator','user':{'id':1,'first_name':'Ann'}},{'status':'administrator','user':{'id':2}}]}"
TgGetAdmins "@club": Show
PRINT TgResults; TgResult("[0].user.first_name"); " "; TgResult("[1].status")
TgFakeReply "{'ok':true,'result':1234}": PRINT TgMemberCount("-5"): Show
TgFakeReply "{'ok':false,'error_code':400,'description':'Bad Request'}": PRINT TgMemberCount("-5"); TgError: Show
TgFakeReply "{'ok':true,'result':{'status':'administrator'}}": PRINT TgIsAdmin("-5", "7"): Show
PRINT TgIsAdmin("-5", "7"); TgMemberStatus("-5", "@name"); " "; TgError: Show

PRINT "-- members"
TgBan "-5", "7": Show
TgBan "-5", "7", 86400, -1: Show
TgUnban "-5", "7": Show
TgKick "-5", "7": Show
TgBan "-5", "@ann": Show
TgRestrict "-5", "7", "", 60: Show
TgRestrict "-5", "7", "all": Show
TgRestrict "-5", "7", "send_messages, CAN_send_photos": Show
TgRestrict "-5", "7", "send_messages fly": Show
TgChatPermissions "-5", "send_messages": Show
TgPromote "-5", "7", "delete_messages pin_messages": Show
TgPromote "-5", "7", "": Show
TgPromote "-5", "7", "send_messages": Show

PRINT "-- the chat"
TgPin "-5", "9": Show
TgPin "-5", "9", -1: Show
TgUnpin "-5": Show
TgUnpin "-5", "9": Show
TgUnpinAll "-5": Show
TgSetChatTitle "-5", "กลุ่ม": Show
TgSetChatDescription "-5", "": Show
TgLeave "@club": Show
PRINT TgInvite("-5"): Show
PRINT TgInvite("-5", "Party", 3600, 10): Show
PRINT TgInvite("-5", "", 0, 0, -1): Show
PRINT TgInvite("-5", "", 0, 10, -1); "none": Show
TgRevokeInvite "-5", "https://t.me/+x": Show
TgApproveJoin "-5", "7": Show
TgDeclineJoin: Show
t$ = TgNewTopic("-5", "News"): PRINT "topic "; t$: Show
TgRenameTopic "-5", t$, "Old news": TgCloseTopic "-5", t$: TgReopenTopic "-5", t$: TgDeleteTopic "-5", t$: Show

PRINT "-- the look of the bot"
TgSetCommands "start=เริ่ม", "all_group_chats", "th": Show
TgSetCommands "start=Go", "chat_member:-5:7": Show
TgSetCommands "start=Go", "chat:@club": Show
TgSetCommands "start=Go", "everywhere": Show
TgSetCommands "start=Go", "chat_member:-5": Show
TgDeleteCommands: Show
TgDeleteCommands "chat_administrators:-5", "th": Show
TgMenuButton: Show
TgMenuButton "Shop", "https://example.com/app", "42": Show
TgSetName "Bot": TgSetDescription "บอต", "th": TgSetAbout "": Show
PRINT "webhook ["; TgWebhook; "]"; TgOk; " "; TgResult("pending_update_count"): Show
TgDeleteWebhook: TgDeleteWebhook -1: Show

PRINT "-- payments"
TgSendInvoice "42", "Coffee", "A cup", "order-7", "THB", "Coffee = 6500|Tax=455", "PROVIDER:TEST": Show
TgPayButton "Pay": TgSendInvoice "42", "Star", "One", "s1", "XTR", "a=b=1": Show
TgSendInvoice "42", "Star", "Two", "s1", "XTR", "a=1|b=2": Show
TgSendInvoice "42", "x", "x", "x", "THB", "Coffee=65.00": Show
TgSendInvoice "42", "x", "x", "x", "THB", "": Show
TgAnswerCheckout: Show
TgFakeUpdate "{'pre_checkout_query':{'id':'pc1','from':{'id':42},'currency':'THB','total_amount':6955,'invoice_payload':'order-7'}}"
TgFakeUpdate "{'pre_checkout_query':{'id':'pc2','from':{'id':42},'currency':'THB','total_amount':1,'invoice_payload':'x'}}"
TgFakeUpdate "{'chat_join_request':{'chat':{'id':-5,'type':'supergroup'},'from':{'id':8,'first_name':'Bo'},'user_chat_id':8,'date':1}}"
TgFakeUpdate "{'message':{'message_id':1,'from':{'id':42},'chat':{'id':42,'type':'private'},'successful_payment':{'currency':'THB','total_amount':6955,'telegram_payment_charge_id':'ch1'}}}"
DO WHILE TgPoll
    shownN = TgRecorded
    IF TgKind = "pre_checkout_query" THEN
        IF TgField("pre_checkout_query.invoice_payload") <> "order-7" THEN why$ = "Sold out"
        TgAnswerCheckout why$
    END IF
    IF TgKind = "chat_join_request" THEN TgApproveJoin
    IF TgContent = "successful_payment" THEN PRINT "paid "; TgMessage("successful_payment.total_amount")
    Show
LOOP

PRINT "-- waiting"
TgMaxWait 5
TgFakeReply "{'ok':false,'error_code':429,'description':'Too Many Requests','parameters':{'retry_after':60}}"
TgSend "42", "x": PRINT TgOk; TgStatus; TgRetryAfter: Show
TgFakeReply "{'ok':false,'error_code':429,'description':'Too Many Requests','parameters':{'retry_after':5}}"
TgSend "42", "x": PRINT TgOk; TgStatus; TgRetryAfter: Show
TgFakeReply "{'ok':false,'error_code':400,'description':'Bad Request','parameters':{'migrate_to_chat_id':-1001234567890}}"
TgSend "-5", "x": PRINT TgOk; " moved to "; TgMovedTo: Show
TgSend "-5", "x": PRINT TgOk; " ["; TgMovedTo; "]": Show
SYSTEM

' The requests since the last Show, or why there is none.
SUB Show
    DIM h AS INTEGER, b AS STRING, i AS LONG, f AS STRING, d AS DOUBLE, p AS LONG
    IF shownN = TgRecorded THEN PRINT "nothing sent: "; TgError
    DO WHILE shownN < TgRecorded
        shownN = shownN + 1
        b = TgRecordedBody(shownN)
        h = Json_Parse(b)
        IF h THEN Json_Free h ELSE PRINT "NOT JSON: ";
        FOR i = 1 TO 2
            f = MID$("until_date expire_date", i * 11 - 10, 11)
            IF TgRecordedField(shownN, RTRIM$(f)) <> "" THEN
                d = VAL(TgRecordedField(shownN, RTRIM$(f))) - Date_Now / 1000
                p = INSTR(b, TgRecordedField(shownN, RTRIM$(f)))
                b = LEFT$(b, p - 1) + "+" + LTRIM$(STR$(INT(d / 10 + .5) * 10)) + MID$(b, p + 10)
            END IF
        NEXT
        PRINT TgRecordedName(shownN); " "; b
    LOOP
END SUB
