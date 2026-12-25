' A Bot API that breaks off, over real HTTP: answers cut in the middle,
' an update that is no JSON between good ones, a 429.
' No good update is lost and none comes twice. Then what the program does with
' its own JSON values, and a state file that is only added to.
'$IMPORT:'telegram'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
IF _FILEEXISTS("broken.state") THEN KILL "broken.state"
port = FsStart
TgApiBase "http://127.0.0.1:" + LTRIM$(STR$(port))
TgToken "123:NET"
TgWait 0
TgKeepState "broken.state"
DO WHILE TgPoll
    PRINT TgField("update_id"); " "; TgText; " step=["; TgStep; "] n=["; TgValue("n"); "]"
    TgSetStep "after " + TgText
    IF TgText = "u5" THEN TgSetValue "n", "five"
    IF TgText = "u6" THEN
        ' the update of the turn is gone with all other values, mine stays
        Json_FreeAll
        mine = Json_Parse("{" + CHR$(34) + "a" + CHR$(34) + ":[1,2,3]}")
    END IF
    IF TgText = "u7" THEN PRINT "mine: "; Json_Stringify(mine): PRINT "in the file:"; Lines
    IF TgText = "u8" THEN TgEndSteps: TgSetValue "n", "eight"
    IF TgCommand("stop") THEN TgStop
LOOP
r$ = Http_Get("http://127.0.0.1:" + LTRIM$(STR$(port)) + "/quit")
PRINT "at the end:"; Lines
OPEN "broken.state" FOR INPUT AS #1
DO WHILE NOT EOF(1)
    LINE INPUT #1, a$
    IF LEFT$(a$, 1) = "[" THEN PRINT a$
LOOP
CLOSE #1
KILL "broken.state"
SYSTEM

FUNCTION Lines
    DIM n AS LONG, a AS STRING
    OPEN "broken.state" FOR INPUT AS #1
    DO WHILE NOT EOF(1): LINE INPUT #1, a: n = n + 1: LOOP
    CLOSE #1
    Lines = n
END FUNCTION

' The fake Bot API: updates 1 to 9; the first 2 answers are cut after the
' chat of the first message, the third is a 429, and number 4 is no JSON.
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
                from = Json_Num(h, "offset"): IF from < 1 THEN from = 1
                most = Json_Num(h, "limit"): IF most = 0 THEN most = 100
                Json_Free h
                a = ""
                FOR i = from TO 9
                    IF i - from >= most THEN EXIT FOR
                    IF a <> "" THEN a = a + ","
                    a = a + "{" + q + "update_id" + q + ":" + LTRIM$(STR$(i)) + "," + q + "message" + q + ":{" + q + "message_id" + q + ":1," + q + "chat" + q + ":{" + q + "id" + q + ":7}"
                    IF i = 4 THEN a = a + ",oops"
                    a = a + "," + q + "text" + q + ":" + q
                    IF i = 9 THEN a = a + "/stop" ELSE a = a + "u" + LTRIM$(STR$(i))
                    a = a + q + "}}"
                NEXT
                a = "{" + q + "ok" + q + ":true," + q + "result" + q + ":[" + a + "]}"
                SELECT CASE polls
                    CASE 1, 2: a = LEFT$(a, INSTR(a, "}")): FsReply 200, a
                    CASE 3: FsReply 429, "{" + q + "ok" + q + ":false," + q + "parameters" + q + ":{" + q + "retry_after" + q + ":1}}"
                    CASE ELSE: FsReply 200, a
                END SELECT
            ELSE
                FsReply 200, "{" + q + "ok" + q + ":true," + q + "result" + q + ":{" + q + "username" + q + ":" + q + "net_bot" + q + "}}"
            END IF
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB
'$INCLUDE:'fakeserver.bm'
