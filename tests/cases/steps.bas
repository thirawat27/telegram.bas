' Conversations: steps and values for every user and chat apart, and a state
' file that a bot started again reads: it goes on in the middle of an order
' and does not ask for updates that are done.
'$IMPORT:'telegram'
$CONSOLE:ONLY
TgRecord
SELECT CASE COMMAND$
    CASE "": Parent
    CASE "first"
        TgToken "77:SECRET"
        TgKeepState "bot.state"
        TgFakeMessage "1", "/order": TgFakeMessage "2", "/order": TgFakeMessage "1", "สม" + CHR$(34) + "ชาย\" + CHR$(10) + "x": TgFakeGroup "-9", "1", "same user, other chat"
        TgSetStep "x": PRINT "outside a turn:"; TgOk; " "; TgError
        Loops
    CASE "second"
        TgToken "77:NEW-SECRET"
        TgKeepState "bot.state"
        TgFakeMessage "1", "large": TgFakeMessage "2", "Bob"
        Loops
        PRINT "asked "; TgRecordedBody(2)
    CASE "other"
        TgToken "78:X": TgKeepState "bot.state"
        TgFakeMessage "1", "hi": Loops
    CASE "wrong"
        TgKeepState "mine.txt": PRINT TgOk; TgError
        TgFakeMessage "1", "/order": Loops
        OPEN "mine.txt" FOR INPUT AS #1: LINE INPUT #1, a$: CLOSE #1: PRINT "mine.txt: "; a$
    CASE "old"
        TgToken "77:X": TgKeepState "old.state"
        TgFakeMessage "1", "/show": Loops
        PRINT "asked "; TgRecordedBody(2)
    CASE "many": Many
END SELECT
SYSTEM

SUB Loops
    DO WHILE TgPoll
        PRINT TgEventChat; " step=["; TgStep; "] name=["; TgValue("name"); "] < "; TgText
        IF TgCommand("order") THEN
            TgSetStep "name"
        ELSEIF TgStep = "name" THEN
            TgSetValue "name", TgText: TgSetStep "size"
        ELSEIF TgStep = "size" THEN
            PRINT "   order: "; TgText; " for "; TgValue("name"): TgEndSteps
            PRINT "   after: ["; TgStep; TgValue("name"); "]"
        END IF
        TgSetValue "", "x"
    LOOP
END SUB

SUB Parent
    DIM a AS STRING, t AS STRING
    Clean
    Again "first"
    Again "second"
    OPEN "bot.state" FOR INPUT AS #1
    LINE INPUT #1, a: PRINT a
    LINE INPUT #1, a: PRINT LEFT$(a, INSTR(a, "time") + 5); LEN(a)
    DO WHILE NOT EOF(1): LINE INPUT #1, a: PRINT a: LOOP
    CLOSE #1
    Again "other"
    OPEN "mine.txt" FOR OUTPUT AS #1: PRINT #1, "a letter of mine, longer than the first line": CLOSE #1
    Again "wrong"
    ' a week old: the values count, the update number does not; bad lines are left out
    t = "{" + CHR$(34) + "bot" + CHR$(34) + ":" + CHR$(34) + "77" + CHR$(34) + "," + CHR$(34) + "offset" + CHR$(34) + ":5000," + CHR$(34) + "time" + CHR$(34) + ":1700000000}"
    OPEN "old.state" FOR OUTPUT AS #1
    PRINT #1, "qbnex-telegram-state 1" + CHR$(10) + LEFT$(t + SPACE$(80), 80) + CHR$(10);
    t = CHR$(34) + "," + CHR$(34)
    PRINT #1, "[" + CHR$(34) + "1:1" + t + "name" + t + "Ann" + CHR$(34) + "]" + CHR$(10) + "garbage" + CHR$(10) + "[1,2]" + CHR$(10) + "[" + CHR$(34) + "1:1" + t + "cut";
    CLOSE #1
    Again "old"
    ' a program that ended while it wrote the file: the new one is there as .tmp
    NAME "old.state" AS "old.state.tmp"
    Again "old"
    Again "many"
    IF _FILEEXISTS("bot.state.tmp") THEN PRINT "a .tmp file is left"
    Clean
END SUB

SUB Clean
    DIM i AS LONG, f AS STRING
    FOR i = 1 TO 5
        READ f: IF _FILEEXISTS(f) THEN KILL f
    NEXT
    RESTORE
    DATA bot.state,bot.state.tmp,mine.txt,old.state,old.state.tmp
END SUB

' More values than there is room for: the oldest go, the rest stays right.
SUB Many
    DIM i AS LONG, t AS DOUBLE
    TgFakeMessage "1", "x"
    t = TIMER(.001)
    IF TgPoll THEN
        FOR i = 1 TO 10003: TgSetValue "v" + LTRIM$(STR$(i)), STR$(i): NEXT
        PRINT "["; TgValue("v3"); "] ["; TgValue("v4"); "] ["; TgValue("v10003"); "]"
        TgSetValue "v4", "": TgSetValue "v5", "five": PRINT "["; TgValue("v4"); "] ["; TgValue("v5"); "] ["; TgValue("v6"); "]"
        TgEndSteps: PRINT "["; TgValue("v10003"); "]"
    END IF
    IF TIMER(.001) - t > 60 THEN PRINT "slow:"; TIMER(.001) - t
END SUB

SUB Again (what AS STRING)
    DIM a AS STRING
    a = CHR$(34) + COMMAND$(0) + CHR$(34) + " " + what + " > out.txt"
    IF INSTR(_OS$, "[WINDOWS]") THEN a = CHR$(34) + a + CHR$(34)
    SHELL a
    PRINT "-- "; what
    OPEN "out.txt" FOR INPUT AS #2
    DO WHILE NOT EOF(2): LINE INPUT #2, a: PRINT a: LOOP
    CLOSE #2
    KILL "out.txt"
END SUB
