' Answers to getUpdates that Json_Parse has no room for (32767 values): the
' bot asks for fewer updates, reads them all in order, and steps past one
' update that is too big by itself. The error page of a proxy skips nothing,
' and neither does a program that holds nearly all the values itself.
'$IMPORT:'telegram'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
JsonPoolLimit& = 32767 ' QBNex after 2.7.0 has room for more: hold it to this
port = FsStart
TgApiBase "http://127.0.0.1:" + LTRIM$(STR$(port))
TgToken "123:NET"
TgWait 0
' the program holds 32400 values: no update can be read, none is skipped
full = Json_Parse("[" + Zeros(32400) + "]")
FOR i = 1 TO 3: IF TgCheck THEN PRINT "unexpected"
NEXT
PRINT "no room:"; TgOk; " "; TgError
Json_Free full
last = 100
DO WHILE TgPoll
    n = n + 1
    IF VAL(TgField("update_id")) <> last + 1 THEN PRINT "after"; last; "came "; TgField("update_id")
    last = VAL(TgField("update_id"))
    IF TgCommand("stop") THEN PRINT "stop:"; last: TgStop
LOOP
PRINT "turns:"; n
r$ = Http_Get("http://127.0.0.1:" + LTRIM$(STR$(port)) + "/quit")
OPEN "requests.log" FOR INPUT AS #1
DO WHILE NOT EOF(1)
    LINE INPUT #1, a$
    IF INSTR(a$, "timeout") THEN PRINT LTRIM$(a$)
LOOP
CLOSE #1
SYSTEM

' The fake Bot API: updates 101 to 190 with 400 numbers each, 191 with
' 40000, and 192. The second getUpdates that is not from the full program
' gets an error page with status 200.
SUB Serve
    DIM idle AS DOUBLE, q AS STRING, a AS STRING, h AS INTEGER, from AS LONG, most AS LONG, i AS LONG, polls AS LONG
    q = CHR$(34)
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            IF FsPath = "/quit" THEN FsReply 200, "{}": EXIT DO
            IF INSTR(FsPath, "getUpdates") THEN
                polls = polls + 1
                h = Json_Parse(FsBody)
                from = Json_Num(h, "offset"): IF from < 101 THEN from = 101
                most = Json_Num(h, "limit"): IF most = 0 THEN most = 100
                Json_Free h
                a = ""
                FOR i = from TO 192
                    IF i - from >= most THEN EXIT FOR
                    IF a <> "" THEN a = a + ","
                    a = a + "{" + q + "update_id" + q + ":" + LTRIM$(STR$(i)) + "," + q + "message" + q + ":{" + q + "text" + q + ":" + q
                    IF i = 192 THEN a = a + "/stop" ELSE a = a + "\" + q + "update_id\" + q + ":7 [{"
                    a = a + q + "," + q + "n" + q + ":["
                    IF i < 191 THEN a = a + Zeros(400)
                    IF i = 191 THEN a = a + Zeros(40000)
                    a = a + "]}}"
                NEXT
                a = "{" + q + "ok" + q + ":true," + q + "result" + q + ":[" + a + "]}"
                IF polls = 8 THEN a = "<html>502 for {" + q + "result" + q + ":[{" + q + "update_id" + q + ":500}]}</html>"
                FsReply 200, a
            ELSE
                FsReply 200, "{" + q + "ok" + q + ":true," + q + "result" + q + ":{" + q + "username" + q + ":" + q + "net_bot" + q + "}}"
            END IF
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB

' n zeros with commas between.
FUNCTION Zeros$ (n AS LONG)
    DIM t AS STRING, i AS LONG
    t = STRING$(n * 2 - 1, "0")
    FOR i = 2 TO n * 2 - 2 STEP 2: ASC(t, i) = 44: NEXT
    Zeros$ = t
END FUNCTION
'$INCLUDE:'fakeserver.bm'
