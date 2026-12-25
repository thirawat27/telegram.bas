' Files over real HTTP from a fake Bot API: bytes as they are, a file that is
' written over only when the new one came, no token in the errors; an upload
' arrives whole. In record mode TgFakeFile gives the bytes.
'$IMPORT:'telegram'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
port = FsStart
TgApiBase "http://127.0.0.1:" + LTRIM$(STR$(port))
TgToken "123:SECRET"
TgDownload "good", "got.bin": PRINT "good:"; TgOk; LEN(TgFileData("good")); Same("got.bin")
OPEN "keep.txt" FOR OUTPUT AS #1: PRINT #1, "a long text that was here before, longer than the file": CLOSE #1
TgDownload "missing", "keep.txt": PRINT "missing:"; TgOk; TgStatus; " "; TgError
TgDownload "nofile", "keep.txt": PRINT "nofile:"; TgOk; TgStatus; " "; TgError
TgDownload "nopath", "keep.txt": PRINT "nopath:"; TgOk; " "; TgError
OPEN "keep.txt" FOR INPUT AS #1: LINE INPUT #1, a$: CLOSE #1: PRINT "still: "; a$
TgDownload "good", "keep.txt": PRINT "over it:"; TgOk; Same("keep.txt")
TgDownload "good", "no/such/folder/x.bin": PRINT "no folder:"; TgOk; " "; LEFT$(TgError, 34)
TgSendVoice "42", "got.bin": PRINT "upload:"; TgOk; " id "; TgSentId
r$ = Http_Get("http://127.0.0.1:" + LTRIM$(STR$(port)) + "/quit")
OPEN "requests.log" FOR INPUT AS #1
DO WHILE NOT EOF(1)
    LINE INPUT #1, a$
    IF INSTR(a$, "->") THEN PRINT a$
LOOP
CLOSE #1
TgDownload "good", "keep.txt": PRINT "server gone:"; TgOk; TgStatus; " token in it:"; INSTR(TgError, "SECRET")

TgRecord
TgFakeFile "fake " + CHR$(0) + " bytes"
PRINT "record:"; LEN(TgFileData("AbC")); TgOk; " "; TgRecordedBody(1); " "; TgRecordedMethod(2); " "; MID$(TgRecordedUrl(2), INSTR(TgRecordedUrl(2), "/file"))
KILL "got.bin": KILL "keep.txt"
SYSTEM

FUNCTION Bytes$
    DIM i AS LONG, r AS STRING
    FOR i = 0 TO 255: r = r + CHR$(i): NEXT
    Bytes$ = r
END FUNCTION

FUNCTION Same$ (file AS STRING)
    DIM b AS STRING
    OPEN file FOR BINARY AS #1: b = SPACE$(LOF(1)): GET #1, , b: CLOSE #1
    IF b = Bytes$ THEN Same$ = " same bytes" ELSE Same$ = " DIFFERENT"
END FUNCTION

SUB Serve
    DIM idle AS DOUBLE, q AS STRING, p AS STRING
    q = CHR$(34)
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            IF FsPath = "/quit" THEN FsReply 200, "{}": EXIT DO
            IF INSTR(FsPath, "/getFile") THEN
                IF INSTR(FsBody, "good") THEN p = "," + q + "file_path" + q + ":" + q + "documents/a b#1.bin" + q
                IF INSTR(FsBody, "missing") THEN p = "," + q + "file_path" + q + ":" + q + "gone.bin" + q
                IF INSTR(FsBody, "nopath") THEN p = ""
                IF INSTR(FsBody, "nofile") THEN
                    FsReply 400, "{" + q + "ok" + q + ":false," + q + "description" + q + ":" + q + "Bad Request: invalid file_id" + q + "}"
                ELSE
                    FsReply 200, "{" + q + "ok" + q + ":true," + q + "result" + q + ":{" + q + "file_id" + q + ":" + q + "x" + q + p + "}}"
                END IF
            ELSEIF INSTR(FsPath, "a%20b%231.bin") THEN
                FsReply 200, Bytes$
            ELSEIF INSTR(FsPath, "/sendVoice") THEN
                IF INSTR(FsBody, Bytes$) > 0 AND LEN(FsBody) = VAL(FsHeader$("content-length")) THEN p = "88" ELSE p = "0"
                FsReply 200, "{" + q + "ok" + q + ":true," + q + "result" + q + ":{" + q + "message_id" + q + ":" + p + "}}"
            ELSE
                FsReply 404, "not here"
            END IF
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB
'$INCLUDE:'fakeserver.bm'
