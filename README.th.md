# telegram

บอต Telegram สำหรับ [QBNex](https://github.com/thirawat27/QBNex) ด้วยคำสั่ง BASIC ธรรมดา
ทั้งคำสั่งบอต การตอบข้อความ รูปภาพ ไฟล์ อัลบั้ม โพล ปุ่มและแป้นพิมพ์ บทสนทนาหลายขั้น โหมด inline
รวมถึงกลุ่มและสมาชิก
เขียนด้วยภาษา QBNex ล้วนบน Telegram Bot API ไม่มีไลบรารีภายนอก ไม่ต้องมีเว็บเซิร์ฟเวอร์ (ถ้าอยากใช้ webhook ก็มีให้ บน webnest)
ใช้ได้เหมือนกันบน Windows, Linux และ macOS

[English](README.md)

```basic
'$IMPORT:'telegram'
'$IMPORT:'sys'
$CONSOLE:ONLY

TgToken Sys_Env("TELEGRAM_TOKEN")

DO WHILE TgPoll
    IF TgCommand("start") THEN TgReply "สวัสดี " + TgFirstName + "!"
    IF TgCommand("order") THEN
        TgButton "กาแฟ", "coffee": TgButton "ชา", "tea"
        TgReply "รับอะไรดี?"
    END IF
    IF TgCallback("coffee") THEN TgAnswer "กำลังชง!": TgEdit TgChat, TgMessageId, "กาแฟหนึ่งแก้ว"
LOOP
```

`TgPoll` รอ update ถัดไป แล้วลูปทำงานหนึ่งรอบต่อหนึ่ง update ไม่ว่าจะเป็นข้อความ ข้อความที่ถูกแก้ไข
หรือการกดปุ่ม `TgCommand`, `TgCallback`, `TgText` และฟังก์ชันอื่น ๆ บอกว่าเป็นอะไร
ไม่มี callback ไม่มี thread ไม่ต้องตั้งค่าอะไรก่อน

บอตเป็นฝ่ายถาม Telegram เอง (`getUpdates` แบบ long polling) จึงไม่ต้องมีที่อยู่สาธารณะ
รันบนโน้ตบุ๊กหลังเราเตอร์ใดก็ได้

## ติดตั้ง

```sh
qbit install telegram           # จากทะเบียนกลาง
qbit install ./telegram         # หรือจากสำเนาของ repo นี้
```

## โทเค็น

คุยกับ [@BotFather](https://t.me/BotFather) ใน Telegram ส่ง `/newbot` แล้วเก็บโทเค็นที่ได้
(`123456789:AA...`) ไว้นอกซอร์สโค้ด เช่นในตัวแปรสภาพแวดล้อม แล้วอ่านด้วย `Sys_Env` อย่างตัวอย่างข้างบน

## Showcase

ผลที่ [`offline`](examples/offline.bas) พิมพ์ออกมา ไม่ต้องมีโทเค็น โหมดบันทึกจะสร้างข้อความเข้าให้ และแสดงสิ่งที่บอตจะส่ง

```text
> /start
> /roll
> Hello there

What the bot sent:
GET getMe
POST getUpdates {"timeout":25}
POST sendMessage {"chat_id":1001,"text":"Hello, Tester!","reply_markup":{"inline_keyboard":[[{"text":"Roll a die","callback_data":"roll"}]]}}
POST sendMessage {"chat_id":1001,"text":"You rolled 4."}
POST sendMessage {"chat_id":1001,"text":"Hello there"}
```

## ตัวอย่าง

| | |
|---|---|
| [echo](examples/echo.bas) | `/start`, `/help`, `/roll` ส่งรูปกลับ และพูดตามทุกข้อความ |
| [menu](examples/menu.bas) | เมนูปุ่ม inline กดแล้วข้อความเปลี่ยน กดยกเลิกแล้วข้อความถูกลบ |
| [pizza](examples/pizza.bas) | บทสนทนา `/order` ถามพิซซ่า ขนาด เบอร์โทร และสถานที่ทีละขั้น ถ้าไม่มีโทเค็นจะเล่นการสั่งหนึ่งครั้งให้ดูเอง |
| [group](examples/group.bas) | ผู้ช่วยในกลุ่ม ต้อนรับสมาชิก ทำโพล มี `/mute` กับ `/pin` ให้ผู้ดูแล ตอบในหัวข้อ และโหมด inline |
| [offline](examples/offline.bas) | บอตของ `echo` แบบไม่ใช้โทเค็น โหมดบันทึกแสดงว่าจะส่งอะไรออกไป |
| [reminder](examples/reminder.bas) | `/in 10 ดื่มน้ำ`, `/every 09:00 ลุกยืน`, `/list`, `/pay 50` ใช้แพ็กเกจ clockwork, codemark และ siamtext ถ้าไม่มีโทเค็นจะเล่นให้ดูเอง |
| [webhook](examples/webhook.bas) | บอตพูดตามที่ Telegram เป็นฝ่ายเรียก มีหน้าเว็บอยู่ในโปรแกรมเดียวกัน |

## ลูป

| | |
|---|---|
| `DO WHILE TgPoll` ... `LOOP` | หนึ่งรอบต่อหนึ่ง update จบหลัง `TgStop` |
| `TgCheck` | -1 เมื่อมี update อยู่ตอนนี้ ไม่อย่างนั้นได้ 0 ทันที สำหรับลูปที่ทำอย่างอื่นด้วย |
| `TgStop` | จบลูป และแจ้ง Telegram ว่า update ถึงอันนี้จัดการแล้ว |

ใช้ร่วมกับ clockwork:

```basic
DO
    IF TgCheck THEN
        IF TgCommand("status") THEN TgReply "ปกติดี"
    END IF
    IF ClockPoll THEN
        IF Due("report") THEN TgSend adminChat$, "รายงานประจำวัน: ..."
    END IF
    _LIMIT 20
LOOP
```

## ข้อมูลของ update

`TgKind`, `TgText`, `TgChat`, `TgChatType`, `TgMessageId`, `TgFrom`, `TgFirstName`, `TgUserName`,
`TgCommand(name$)`, `TgCommandName`, `TgArgs`, `TgCallback(data$)`, `TgData`, `TgPhoto`,
`TgDocument`, `TgDocumentName` และ `TgField(path$)` สำหรับฟิลด์อื่นใด
(`TgField("message.location.latitude")`)

`TgContent` บอกว่าข้อความเป็นอะไร (`"photo"`, `"voice"`, `"location"`, `"contact"`, `"new_chat_members"`, ...)
และ `TgFile` คือ `file_id` ของไฟล์ในข้อความไม่ว่าชนิดใด ส่วน `TgLatitude`, `TgLongitude`, `TgPhone`,
`TgReplyId`, `TgThreadId` และ `TgEntityUrl(n)` อ่านข้อมูลที่เหลือ รีแอ็กชัน การโหวต คำขอเข้ากลุ่ม
และการเข้าออกของสมาชิก ก็เป็น update ที่มีฟังก์ชันของตัวเองเช่นกัน

`TgCommand("start")` รับ `/start`, `/START`, `/start@your_bot` และ `/start ตามด้วยคำ` โดย `TgArgs`
คือคำที่ตามมา ในกลุ่ม `/start@another_bot` เป็นของบอตตัวนั้น บอตนี้จะไม่รับ

## การส่ง

```basic
TgReply "สวัสดี"                              ' ไปยังแชตของรอบนี้
TgSend "-1001234567890", "ส่งเข้ากลุ่ม"          ' หรือ "@yourchannel"
TgSendPhoto TgChat, "cat.jpg", "แมวของฉัน"      ' ไฟล์ในเครื่อง (อัปโหลด) URL หรือ file_id
TgSendDocument TgChat, "report.pdf"
TgParseMode "HTML": TgReply "<b>ตัวหนา</b>"
TgEdit TgChat, TgSentId, "แก้แล้ว"
TgDelete TgChat, TgMessageId
TgSendLong TgChat, story$                     ' แบ่งเป็นหลายข้อความเท่าที่ต้องใช้
TgSendVoice TgChat, "hello.ogg"               ' TgSendVideo, TgSendAudio, TgSendAnimation ...
TgAlbum "photo", "a.jpg": TgAlbum "photo", "b.jpg", "รูปที่สอง": TgSendAlbum TgChat
TgSendLocation TgChat, 13.7563, 100.5018
TgSendPoll TgChat, "กลางวันกินอะไร?", "ข้าว|ก๋วยเตี๋ยว|สลัด"
TgForward TgChat, from$, id$: TgCopy TgChat, from$, id$: TgReact TgChat, TgMessageId, "👍"
TgDownload TgFile, "photo.jpg"                ' บันทึกไฟล์ที่ผู้ใช้ส่งมา
TgAction TgChat, "typing"
TgSetCommands "start=ทักทาย|help=บอตทำอะไรได้บ้าง"
```

ปุ่มที่สร้างก่อนส่งข้อความจะไปกับข้อความนั้น: `TgButton caption$, data$`, `TgUrlButton caption$, url$`
และ `TgButtonRow` สำหรับปุ่ม inline ส่วน `TgKey caption$` คือแป้นพิมพ์ที่แทนแป้นพิมพ์ของโทรศัพท์
และ `TgKeyRemove` เอาออก การกดปุ่มคือรอบที่ `TgCallback(data$)` เป็น -1 และ `TgAnswer "บันทึกแล้ว"`
แสดงข้อความสั้น ๆ (การกดที่โปรแกรมไม่ได้ตอบ แพ็กเกจจะตอบให้เอง)

`TgWebAppButton`, `TgCopyButton`, `TgSwitchButton` และ `TgLoginButton` สร้างปุ่ม inline แบบอื่น ส่วน
`TgContactKey`, `TgLocationKey` และ `TgPollKey` คือแป้นที่ขอเบอร์โทร ตำแหน่ง หรือโพลจากผู้ใช้
และ `TgKeyboard` กำหนดว่าแป้นพิมพ์จะแสดงอย่างไร

`TgReplyTo id$`, `TgThread id$`, `TgSilent`, `TgProtect`, `TgNoPreview` และ `TgSpoiler` มีผลกับข้อความถัดไป
เช่นเดียวกับปุ่ม และ `TgWith field$, text$` เพิ่มฟิลด์อื่นใดของ Bot API ได้ ส่วน `TgHtml(text$)` และ
`TgMarkdown(text$)` ทำให้ข้อความจากผู้ใช้ใส่ในข้อความที่จัดรูปแบบได้อย่างปลอดภัย

`TgCall(method$, json$)` เรียกเมธอดอื่นใดของ Bot API ส่วน `TgOk`, `TgError` และ `TgStatus`
บอกผลของคำขอล่าสุด

## บทสนทนาหลายขั้น

```basic
TgKeepState "bot.state"                       ' เรียกก่อนเข้าลูป เปิดบอตใหม่แล้วคุยต่อจากเดิม
...
IF TgCommand("order") THEN
    TgSetStep "name": TgReply "ชื่ออะไร?"
ELSEIF TgStep = "name" THEN
    TgSetValue "name", TgText: TgSetStep "size": TgReply "ขนาดไหน?"
ELSEIF TgStep = "size" THEN
    TgReply TgValue("name") + ": " + TgText: TgEndSteps
END IF
```

ผู้ใช้แต่ละคนมีขั้นและค่าของตัวเอง แยกกันในแต่ละแชต

## กลุ่มและโหมด inline

```basic
'$IMPORT:'telegram_admin'
'$IMPORT:'telegram_inline'
...
IF TgIsAdmin(TgChat, TgFrom) THEN TgRestrict TgChat, TgReplyFrom, "", 600   ' ห้ามพิมพ์ 10 นาที
link$ = TgInvite(TgChat, "เพื่อน ๆ", 86400, 10)                              ' หนึ่งวัน 10 คน
IF TgKind = "inline_query" THEN                                             ' @your_bot ตามด้วยคำ
    TgInlineArticle "1", "ตัวใหญ่", UCASE$(TgQuery)
    TgAnswerInline
END IF
```

คำสั่งเหล่านี้แยกเป็นโมดูลของตัวเอง บอตที่ไม่ได้ใช้จึงคอมไพล์เร็วขึ้น ทั้งสองโมดูลมีทุกอย่างของ `telegram` มาด้วยแล้ว
ใน `telegram_admin` ยังมี `TgBan`, `TgKick`, `TgPromote`, `TgPin`, `TgApproveJoin` หัวข้อในกลุ่ม (`TgNewTopic`)
ปุ่มเมนูและคำอธิบายของบอต (`TgMenuButton`, `TgSetDescription`)

## ใช้ร่วมกับแพ็กเกจอื่น

`TgMakeFile(name$, bytes$)` ส่งรูปหรือไฟล์ที่โปรแกรมสร้างขึ้นได้เลย ไม่ต้องบันทึกลงดิสก์ก่อน

```basic
TgSendPhoto TgChat, TgMakeFile("qr.png", QrPng("https://example.com"))   ' codemark
```

[examples/reminder.bas](examples/reminder.bas) ตั้งเตือนด้วย clockwork
และส่ง QR พร้อมเพย์ที่สร้างด้วย siamtext กับ codemark

## Webhook

`TgPoll` ใช้ได้ทุกที่ แต่ถ้าบอตมีที่อยู่ `https` ที่เข้าถึงได้จากอินเทอร์เน็ต จะให้ Telegram เรียกมาหาบอตแทนก็ได้
โดยใช้เซิร์ฟเวอร์ของ [webnest](https://github.com/thirawat27/webnest)

```basic
'$IMPORT:'telegram_webhook'
'$IMPORT:'sys'
TgToken Sys_Env("TELEGRAM_TOKEN")
TgWebhookStart 8080
TgSetWebhook "https://bot.example.com/telegram"
DO WHILE TgWebhookPoll
    IF TgCommand("start") THEN TgReply "สวัสดี " + TgFirstName
LOOP
```

บอตรับเฉพาะคำขอที่มีรหัสลับของ `TgSetWebhook` ส่วน [examples/webhook.bas](examples/webhook.bas)
มีหน้าเว็บอยู่ในโปรแกรมเดียวกันด้วย

## ทดสอบและสาธิตด้วยโหมดบันทึก

```basic
TgRecord                            ' ไม่มีอะไรออกไปที่เครือข่าย
TgFakeMessage "42", "/start"        ' update ที่บอตจะได้รับ
DO WHILE TgPoll                     ' จบเมื่อ update ปลอมหมด
    IF TgCommand("start") THEN TgReply "ยินดีต้อนรับ!"
LOOP
PRINT TgRecordedUrl(3), TgRecordedBody(3)   ' .../sendMessage {"chat_id":42,"text":"ยินดีต้อนรับ!"}
```

`TgFakeCallback`, `TgFakeGroup`, `TgFakeMedia`, `TgFakeLocation` และ `TgFakeQuery` สร้าง update แบบอื่น ส่วน
`TgRecordedField(n, path$)` อ่านฟิลด์เดียวจากคำขอ

ทุกคำขอถูกเก็บไว้พร้อมเมธอด URL เฮดเดอร์ และ body ส่วน `TgFakeReply` กำหนดคำตอบ (รวมถึงข้อผิดพลาดและ 429)
`TgApiBase` ชี้บอตไปยังเซิร์ฟเวอร์อื่น เทสต์ของแพ็กเกจนี้จึงรันบอตผ่าน HTTP จริงกับ Bot API ปลอมบน
`127.0.0.1` ด้วย

## ข้อจำกัด

- บอตหนึ่งตัวรันได้ทีละโปรแกรม ถ้าสองโปรแกรมใช้โทเค็นเดียวกันจะแย่งกันจนหยุด (409)
- โปรแกรมทำทีละอย่าง ระหว่างที่การส่งกำลังรอ (รอเครือข่าย หรือ Telegram บอกว่าส่งถี่เกินไป)
  จะยังไม่จัดการ update อื่น ใช้ `TgMaxWait` จำกัดเวลารอแบบหลังได้
- Telegram ให้บอตรับไฟล์ได้ไม่เกิน 20 MB และอัปโหลดได้ไม่เกิน 50 MB (รูปภาพ 10 MB) ไฟล์จะอยู่ในหน่วยความจำ
  ระหว่างส่งหรือรับ
- คำตอบหรือ update ที่มีค่า JSON มากกว่าราว 32,000 ค่าจะอ่านไม่ได้
- บทสนทนาเก็บขั้นและค่าได้รวมกันทุกแชตไม่เกิน 10,000 รายการ
- Passport เกม ชุดสติกเกอร์ บัญชีธุรกิจ สตอรี และของขวัญ ไม่มีคำสั่งเฉพาะ ให้ใช้ `TgCall`
- การชำระเงินทดสอบในโหมดบันทึกเท่านั้น

ทุกคำสั่งและฟังก์ชันอยู่ใน [docs/reference.md](docs/reference.md) ส่วนสิ่งที่เปลี่ยนในแต่ละรุ่นอยู่ใน
[CHANGELOG.md](CHANGELOG.md)

## สัญญาอนุญาต

MIT
