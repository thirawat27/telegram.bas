'===============================================================================
' telegram_inline ('$IMPORT:'telegram_inline')
'===============================================================================
' Inline mode: a user types "@your_bot something" in any chat and picks one of
' the results of the bot. Turn it on in @BotFather (/setinline). All of telegram
' comes with it:
'
'   '$IMPORT:'telegram_inline'
'   TgToken Sys_Env("TELEGRAM_TOKEN")
'   DO WHILE TgPoll
'       IF TgKind = "inline_query" THEN
'           TgInlineArticle "1", "Shout", UCASE$(TgQuery)
'           TgAnswerInline
'       END IF
'   LOOP
'
' Names that start with tg are the module's own and may change.
'===============================================================================

'$IMPORT:'telegram'

' the results made so far, and the button above them
DIM SHARED tggInlN AS LONG, tggInl AS STRING, tggInlButton AS STRING

'-------------------------------------------------------------------------------
' The results
'-------------------------------------------------------------------------------

' A result with a title that sends text. id tells results apart (1 to 64
' bytes); buttons made before go with the message, and TgParseMode holds.
'   IF TgKind = "inline_query" THEN
'       TgInlineArticle "1", "Shout", UCASE$(TgQuery)
'       TgAnswerInline
'   END IF
SUB TgInlineArticle (id AS STRING, title AS STRING, text AS STRING, OPTIONAL description AS STRING = "", OPTIONAL thumbUrl AS STRING = "")
    DIM b AS STRING
    b = wnJsonField$("message_text", text)
    IF tggParse <> "" THEN b = b + "," + wnJsonField$("parse_mode", tggParse)
    IF tggPreview <> "" THEN b = b + "," + wnJsonPair$("link_preview_options", tggPreview)
    b = wnJsonField$("title", title) + "," + wnJsonPair$("input_message_content", "{" + b + "}")
    IF description <> "" THEN b = b + "," + wnJsonField$("description", description)
    IF thumbUrl <> "" THEN b = b + "," + wnJsonField$("thumbnail_url", thumbUrl)
    tgAddResult "article", id, b
END SUB

' A photo: the URL of a JPEG (thumbUrl is its small picture, the same one when
' left out) or a file_id.
SUB TgInlinePhoto (id AS STRING, photo AS STRING, OPTIONAL caption AS STRING = "", OPTIONAL title AS STRING = "", OPTIONAL thumbUrl AS STRING = "")
    tgAddPicture "photo", id, photo, caption, title, thumbUrl
END SUB

' An animated GIF: a URL or a file_id.
SUB TgInlineGif (id AS STRING, gif AS STRING, OPTIONAL caption AS STRING = "", OPTIONAL title AS STRING = "", OPTIONAL thumbUrl AS STRING = "")
    tgAddPicture "gif", id, gif, caption, title, thumbUrl
END SUB

' A file: the URL of a .pdf or .zip, or a file_id of any kind of document.
SUB TgInlineDocument (id AS STRING, title AS STRING, document AS STRING, OPTIONAL caption AS STRING = "", OPTIONAL description AS STRING = "")
    DIM b AS STRING, mime AS STRING
    b = wnJsonField$("title", title)
    IF tgIsUrl(document) THEN
        mime = "application/pdf"
        IF LCASE$(RIGHT$(document, 4)) = ".zip" THEN mime = "application/zip"
        b = b + "," + wnJsonField$("document_url", document) + "," + wnJsonField$("mime_type", mime)
    ELSE
        b = b + "," + wnJsonField$("document_file_id", document)
    END IF
    IF description <> "" THEN b = b + "," + wnJsonField$("description", description)
    tgAddResult "document", id, b + tgCaption$(caption)
END SUB

' A point on the map.
SUB TgInlineLocation (id AS STRING, title AS STRING, latitude AS DOUBLE, longitude AS DOUBLE)
    IF tgBadPlace(latitude, longitude) THEN EXIT SUB
    tgAddResult "location", id, wnJsonField$("title", title) + "," + wnJsonPair$("latitude", tgDecimal$(latitude)) + "," + wnJsonPair$("longitude", tgDecimal$(longitude))
END SUB

' A button above the results that opens the chat with the bot and sends it
' "/start start$" (letters, digits, _ and -, up to 64).
SUB TgInlineStart (caption AS STRING, start AS STRING)
    tggInlButton = "{" + wnJsonField$("text", caption) + "," + wnJsonField$("start_parameter", start) + "}"
END SUB

' Answers the inline query of this turn with the results made so far, up to 50
' (none is an answer too). Telegram keeps them cacheSeconds for the same words
' of anybody, or with personal -1 of this user only. next is given back in
' TgQueryOffset when the user scrolls on ("" when there is no more).
SUB TgAnswerInline (OPTIONAL cacheSeconds AS LONG = 300, OPTIONAL personal AS LONG = 0, OPTIONAL nextOffset AS STRING = "")
    DIM b AS STRING, why AS STRING
    IF tggKind <> "inline_query" THEN tgWrong "this turn is not an inline query"
    IF tggInlN > 50 THEN tgWrong "an inline query takes 50 results"
    why = tggWrong
    b = wnJsonField$("inline_query_id", tgGet("inline_query.id")) + "," + wnJsonPair$("results", "[" + tggInl + "]")
    b = b + "," + wnJsonPair$("cache_time", LTRIM$(STR$(cacheSeconds)))
    IF personal THEN b = b + "," + wnJsonPair$("is_personal", "true")
    IF nextOffset <> "" THEN b = b + "," + wnJsonField$("next_offset", nextOffset)
    IF tggInlButton <> "" THEN b = b + "," + wnJsonPair$("button", tggInlButton)
    tggInl = "": tggInlN = 0: tggInlButton = ""
    tgClearNext
    IF why <> "" THEN tgFail why: EXIT SUB
    tgDo "answerInlineQuery", b
END SUB

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

' Puts one result into the answer to an inline query.
SUB tgAddResult (kind AS STRING, id AS STRING, members AS STRING)
    DIM b AS STRING, why AS STRING
    IF LEN(id) < 1 OR LEN(id) > 64 THEN tgWrong "the id of an inline result has 1 to 64 bytes"
    why = tggWrong
    b = wnJsonField$("type", kind) + "," + wnJsonField$("id", id) + "," + members
    IF tggKbKind = 1 THEN b = b + "," + wnJsonPair$("reply_markup", tgMarkup$)
    tgClearNext
    tggWrong = why ' TgAnswerInline tells it
    tggInlN = tggInlN + 1
    IF tggInlN > 50 THEN EXIT SUB
    IF tggInl <> "" THEN tggInl = tggInl + ","
    tggInl = tggInl + "{" + b + "}"
END SUB

' A photo or GIF as an inline result, by URL or file_id.
SUB tgAddPicture (kind AS STRING, id AS STRING, what AS STRING, caption AS STRING, title AS STRING, thumbUrl AS STRING)
    DIM b AS STRING
    IF tgIsUrl(what) THEN
        b = wnJsonField$(kind + "_url", what) + ","
        IF thumbUrl <> "" THEN b = b + wnJsonField$("thumbnail_url", thumbUrl) ELSE b = b + wnJsonField$("thumbnail_url", what)
    ELSE
        b = wnJsonField$(kind + "_file_id", what)
    END IF
    IF title <> "" THEN b = b + "," + wnJsonField$("title", title)
    tgAddResult kind, id, b + tgCaption$(caption)
END SUB
