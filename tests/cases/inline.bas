' Inline mode: results of all kinds with buttons and parse mode, paging, the
' button above them, and answers that are wrong.
'$IMPORT:'telegram_inline'
'$IMPORT:'json'
$CONSOLE:ONLY
TgRecord
TgAnswerInline: PRINT "outside:"; TgOk; " "; TgError
TgFakeQuery "42", "first": TgFakeQuery "42", "empty": TgFakeQuery "42", "long id": TgFakeQuery "42", "place": TgFakeQuery "42", "many": TgFakeQuery "42", "after"
DO WHILE TgPoll
    PRINT TgQuery; " ["; TgQueryOffset; "]"
    n = TgRecorded
    SELECT CASE TgQuery
        CASE "first"
            TgParseMode "HTML": TgNoPreview: TgButton "Go", "go"
            TgInlineArticle "1", "Bold", "<b>x</b>", "What it is", "https://example.com/t.jpg"
            TgParseMode ""
            TgInlineArticle "2", "ไทย", "ข้อความ"
            TgInlinePhoto "3", "https://example.com/p.jpg", "cap", "Title"
            TgCaptionAbove: TgInlinePhoto "4", "file-id", "above"
            TgInlineGif "5", "https://example.com/g.gif", "", "", "https://example.com/t.jpg"
            TgInlineGif "6", "gif-id"
            TgInlineDocument "7", "Zip", "https://example.com/a.ZIP"
            TgInlineDocument "8", "Pdf", "https://example.com/a.pdf", "cap", "desc"
            TgInlineDocument "9", "Doc", "doc-id"
            TgInlineLocation "10", "Here", 13.75, 100.5
            TgInlineStart "Settings", "set"
            TgAnswerInline 0, -1, "50"
        CASE "empty": TgAnswerInline
        CASE "long id": TgInlineArticle STRING$(65, "x"), "t", "t": TgInlineArticle "ok", "t", "t": TgAnswerInline
        CASE "place": TgInlineLocation "1", "t", 91, 0: TgAnswerInline
        CASE "many"
            FOR i = 1 TO 51: TgInlineArticle LTRIM$(STR$(i)), "t", "t": NEXT
            TgAnswerInline
        CASE "after": TgInlineArticle "1", "t", "t": TgAnswerInline
    END SELECT
    PRINT "   "; TgOk; TgError
    IF TgRecorded > n THEN
        h = Json_Parse(TgRecordedBody(n + 1))
        PRINT TgRecordedName(n + 1); " "; Json_Stringify(h, 1)
        Json_Free h
    END IF
LOOP
SYSTEM
