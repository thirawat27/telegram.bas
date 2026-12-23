' Without a token nothing is asked: a send says so in TgError, and the loop
' ends the program with a message and exit code 1.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgApiBase "http://127.0.0.1:9"
TgButton "Yes", "yes"
TgSend "42", "hello"
PRINT "send:"; TgOk; TgStatus; " "; TgError
r$ = TgCall("getMe", "")
PRINT "call:"; TgOk; " "; TgError; " ["; r$; "]"
DO WHILE TgPoll
    PRINT TgText
LOOP
PRINT "not reached"
