' A bot that reminds: /in 10 Drink water, /every 09:00 Stand up, /list, /pay 50.
' The jobs come from clockwork, the PromptPay text from
' siamtext, the QR code from codemark; the picture is sent without a file.
' Without a token it plays a minute of its own.
'   qbit install clockwork codemark siamtext
'   set TELEGRAM_TOKEN=123456:ABC...
'   qb run examples/reminder.bas
'$IMPORT:'telegram'
'$IMPORT:'clockwork'
'$IMPORT:'codemark'
'$IMPORT:'siamtext'
'$IMPORT:'webnest_text' ' NumberOf; it is installed with telegram
'$IMPORT:'sys'
$CONSOLE:ONLY
DIM SHARED made AS LONG ' how many reminders so far

token$ = Sys_Env("TELEGRAM_TOKEN")
TgToken token$
demo = (token$ = "")
IF demo THEN
    TgRecord
    ClockSetTime "2026-12-25 08:00:00"
    TgFakeMessage "1001", "/in 10 Drink water"
    TgFakeMessage "1001", "/every 08:01 Stand up"
    TgFakeMessage "1001", "/every noon Eat"
    TgFakeMessage "1001", "/list"
    TgFakeMessage "-1002", "/list"
    TgFakeMessage "1001", "/pay 50"
END IF

DO
    IF TgCheck THEN Commands
    IF demo THEN ClockAdvance 1: seconds = seconds + 1
    DO WHILE ClockPoll
        TgSend JobTags(DueJob), "Reminder: " + JobText(DueJob)
        IF NextRun(DueJob) = "" THEN JobRemove DueJob ' it was for once
    LOOP
    IF NOT demo THEN _DELAY 0.05
LOOP UNTIL demo AND seconds > 60

FOR i = 1 TO TgRecorded
    IF TgRecordedName(i) = "sendMessage" THEN PRINT TgRecordedField(i, "text")
    IF TgRecordedName(i) = "sendPhoto" THEN PRINT "a photo,"; LEN(TgRecordedBody(i)); "bytes"
NEXT
SYSTEM

SUB Commands
    DIM p AS LONG, first AS STRING, rest AS STRING, i AS LONG, t AS STRING, baht AS DOUBLE
    p = INSTR(TgArgs + " ", " ")
    first = LEFT$(TgArgs, p - 1): rest = LTRIM$(MID$(TgArgs, p))
    IF TgCommand("in") THEN
        Remind "in " + first + "s", rest
    ELSEIF TgCommand("every") THEN
        Remind "daily " + first, rest
    ELSEIF TgCommand("list") THEN
        t = ClockText(ClockNow, "long")
        FOR i = 1 TO JobCount
            IF JobHasTag(JobName(i), TgChat) THEN t = t + CHR$(10) + NextRun(JobName(i)) + " " + JobText(JobName(i))
        NEXT
        TgReply t
    ELSEIF TgCommand("pay") THEN
        baht = NumberOf(first, 0, 0, 100000) ' 0 lets the payer choose
        TgSendPhoto TgChat, TgMakeFile("promptpay.png", QrPng(PromptPayPayload("081-234-5678", baht))), ThaiMoney(baht)
    ELSEIF TgCommandName <> "" THEN
        TgReply "/in seconds text, /every 09:00 text, /list, /pay baht"
    END IF
END SUB

' Makes a job: its text is what to say, its tag is the chat to say it in.
SUB Remind (rule AS STRING, text AS STRING)
    DIM title AS STRING
    IF text = "" THEN TgReply "Like this: /in 10 Drink water, /every 09:00 Stand up": EXIT SUB
    made = made + 1
    title = "reminder" + STR$(made)
    IF NOT JobAdd(title, rule, text) THEN TgReply "That does not work: " + JobRuleError: EXIT SUB
    JobTag title, TgChat
    TgReply "I will: " + NextRun(title)
END SUB
