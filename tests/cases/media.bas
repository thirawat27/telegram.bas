' Every kind of message, what goes with it (topic, silent, reply, preview,
' TgWith), albums, uploads, edits, forwards and copies, in record mode. A
' message that is made wrong is not sent, and what was made for it is gone.
'$IMPORT:'telegram'
'$IMPORT:'json'
$CONSOLE:ONLY
DIM SHARED shownN AS LONG
q$ = CHR$(34)
TgRecord
TgToken "1:T"
OPEN "a.bin" FOR OUTPUT AS #1: PRINT #1, "AAA";: CLOSE #1
OPEN "b.bin" FOR OUTPUT AS #1: PRINT #1, "BB qbnex-telegram-29-boundary";: CLOSE #1

PRINT "-- kinds"
TgSendAudio "42", "https://example.com/a.mp3", "เพลง": Show
TgWith "performer", "Ann " + q$ + "A" + q$: TgWithJson "duration", "215": TgSendAudio "42", "AwFile": Show
TgSendVoice "42", "a.bin", "voice": Show
TgSendVoice "42", "b.bin": Show
TgParseMode "HTML": TgSpoiler: TgCaptionAbove: TgSendVideo "42", "vid1", "<b>v</b>": Show
TgSendAnimation "42", "gif1": Show
TgParseMode ""
TgSendVideoNote "42", "note1": Show
TgSendSticker "@chan", "stick1": Show
TgSendLocation "42", 13.7563309, -100.5: Show
TgSendLocation "42", -.00000004, 1E-5, 3600: Show
TgMoveLocation "42", "7", 90, 180: Show
TgStopLocation "42", "7": Show
TgSendVenue "42", 13.75, 100.5, "วัดพระแก้ว", "Na Phra Lan Rd": Show
TgSendContact "42", "+66800000000", "Somchai": Show
TgSendContact "42", "+66800000000", "Somchai", "Jai": Show
TgSendPoll "42", "Lunch?", " Rice | Noodles||Salad ", -1, -1: Show
PRINT "poll id "; TgResult("poll.id"); TgResults("nothing")
TgSendQuiz "42", "1+1?", "1|2|3", 2, "Count.": Show
TgStopPoll "42", "9": Show
TgSendDice "42": Show
TgSendDice "42", CHR$(240) + CHR$(159) + CHR$(142) + CHR$(175): Show
PRINT "dice "; TgResult("dice.value"); " id "; TgSentId; " chat "; TgResult("chat.id")

PRINT "-- what goes with a message"
TgThread "77": TgSilent: TgProtect: TgReplyTo "5", "part of it": TgPreview "https://example.com", "large", -1
TgSend "42", "all of it": Show
TgSend "42", "nothing of it": Show
TgNoPreview: TgReplyTo "5", "", "@other": TgSend "42", "https://example.com": Show
TgPreview: TgThread "": TgReplyTo "": TgSend "42", "plain again": Show
TgWith "text", "a field of the same name wins": TgSend "42", "x": Show
TgSilent: TgThread "3": TgEdit "42", "5", "an edit takes no topic": Show
TgSilent: TgAction "42", "typing", "77": Show
TgSend "42", "silent: made before the action": Show

PRINT "-- albums"
TgAlbum "photo", "p1", "One": TgAlbum "video", "https://example.com/v.mp4": TgSilent
TgSendAlbum "42": Show
PRINT "ids "; TgSentIds; " first "; TgSentId; " list"; TgResults
TgAlbum "document", "a.bin", "A": TgAlbum "document", "doc9": TgAlbum "document", "b.bin"
TgReplyTo "5": TgSendAlbum "-100200": Show
PRINT "ids "; TgSentIds
TgAlbum "photo", "p1": TgSendAlbum "42": Failed
TgAlbum "sticker", "s": TgAlbum "photo", "1": TgAlbum "photo", "2": TgSendAlbum "42": Failed
FOR i = 1 TO 11: TgAlbum "photo", "x": NEXT: TgSendAlbum "42": Failed
TgSendAlbum "42": Failed

PRINT "-- edits"
TgButton "Go", "go": TgEditCaption "42", "5", "new": Show
TgEditCaption "42", "5", "": Show
TgParseMode "MarkdownV2": TgEditMedia "42", "5", "photo", "p2", "*c*": Show: TgParseMode ""
TgEditMedia "42", "5", "document", "a.bin": Show
TgButton "Go", "go": TgEditButtons "42", "5": Show
TgEditButtons "42", "5": Show
TgEdit "", "inline7", "in a chat of others": Show
PRINT "ok"; TgOk; " id ["; TgSentId; "]"
TgEditMedia "42", "5", "sticker", "s": Failed

PRINT "-- forwards, copies, deletes"
TgSilent: TgForward "42", "@from", "5": Show
TgForward "42", "-100", "9, 5,7,5": Show
PRINT "ids "; TgSentIds
TgCopy "42", "-100", "5": Show
TgButton "Go", "go": TgReplyTo "1": TgCopy "42", "-100", "5", "caption": Show
TgCopy "42", "-100", "5,6": Show
TgCopy "42", "-100", "5,6", "caption": Failed
TgDelete "42", "8,6": Show
TgDelete "42", "8": Show
TgDelete "42", "8,x": Show
many$ = "1": FOR i = 2 TO 101: many$ = many$ + "," + LTRIM$(STR$(i)): NEXT
TgDelete "42", many$: Failed
TgForward "42", "1", many$: Failed

PRINT "-- reactions"
TgReact "42", "5", CHR$(240) + CHR$(159) + CHR$(145) + CHR$(141): Show
TgReact "42", "5", "", -1: Show

PRINT "-- wrong"
TgSendLocation "42", 90.1, 0: Failed
TgSendPoll "42", "Q", " | ": Failed
TgSendQuiz "42", "Q", "a|b", 3: Failed
TgWithJson "duration", "12,": TgSend "42", "x": Failed
TgWith "Bad field", "1": TgSend "42", "x": Failed
TgWith "", "1": TgSend "42", "x": Failed
FOR i = 1 TO 17: TgWith "f" + LTRIM$(STR$(i)), "1": NEXT: TgSend "42", "x": Failed
TgThread "abc": TgSend "42", "x": Failed
TgReplyTo "abc": TgSend "42", "x": Failed
TgPreview "", "huge": TgButton "lost", "x": TgSend "42", "x": Failed
TgSend "42", "clean": Show
KILL "a.bin": KILL "b.bin"
SYSTEM

' The requests since the last Show; the JSON must be JSON.
SUB Show
    DIM h AS INTEGER, b AS STRING, c AS STRING, i AS LONG
    DO WHILE shownN < TgRecorded
        shownN = shownN + 1
        b = TgRecordedBody(shownN)
        IF LEFT$(b, 1) = "{" THEN
            h = Json_Parse(b)
            IF h THEN Json_Free h ELSE PRINT "NOT JSON: ";
            c = b
        ELSE
            c = ""
            FOR i = 1 TO LEN(b)
                IF ASC(b, i) = 10 THEN c = c + "|" ELSE IF ASC(b, i) <> 13 THEN c = c + MID$(b, i, 1)
            NEXT
        END IF
        PRINT TgRecordedName(shownN); " "; c
        IF NOT TgOk THEN PRINT "   failed: "; TgError
    LOOP
END SUB

SUB Failed
    IF TgRecorded <> shownN THEN PRINT "SENT ANYWAY": Show
    PRINT "not sent:"; TgOk; TgStatus; " "; TgError; " ["; TgSentId; TgSentIds; "]"
END SUB
