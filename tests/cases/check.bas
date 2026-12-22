' TgCheck does not stop the program's own loop while Telegram fails: 429 with
' a retry_after of 30 s is waited out by giving 0. And the seconds
' of TgWait may be a variable.
'$IMPORT:'telegram'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
w& = 99: TgWait w&: PRINT "TgWait left"; w&
port = FsStart
TgApiBase "http://127.0.0.1:" + LTRIM$(STR$(port))
TgToken "123:NET"
t# = TIMER(.001)
FOR i = 1 TO 1000
    IF TgCheck THEN PRINT "unexpected"
NEXT
PRINT "1000 checks did not wait 30 s:"; TIMER(.001) - t# < 20; " last answer"; TgStatus
r$ = Http_Get("http://127.0.0.1:" + LTRIM$(STR$(port)) + "/quit")
FsShowLog
SYSTEM

SUB Serve
    DIM idle AS DOUBLE, q AS STRING
    q = CHR$(34)
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            IF FsPath = "/quit" THEN FsReply 200, "{}": EXIT DO
            FsReply 429, "{" + q + "ok" + q + ":false," + q + "parameters" + q + ":{" + q + "retry_after" + q + ":30}}"
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB
'$INCLUDE:'fakeserver.bm'
