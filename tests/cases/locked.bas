' A file that cannot be read (another program has it locked): the send fails
' like any other, and its buttons do not go with the next message.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
TgSend "1", "before"
OPEN "locked.txt" FOR OUTPUT AS #1: PRINT #1, "data": CLOSE #1
OPEN "locked.txt" FOR BINARY LOCK READ WRITE AS #1
TgButton "Yes", "yes"
TgSendDocument "1", "locked.txt", "a file"
PRINT "locked:"; TgOk; TgStatus; " id=["; TgSentId; "] "; LEFT$(TgError, 23)
CLOSE #1
TgSend "2", "next"
PRINT "next:"; TgOk; " error=["; TgError; "] "; TgRecordedBody(TgRecorded)
TgSendDocument "1", "locked.txt"
PRINT "free again:"; TgOk; TgStatus; TgRecorded
KILL "locked.txt"
SYSTEM
