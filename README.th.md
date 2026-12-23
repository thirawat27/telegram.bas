# telegram

บอต Telegram สำหรับ [QBNex](https://github.com/thirawat27/QBNex) ด้วยคำสั่ง BASIC ธรรมดา
ทั้งคำสั่งบอต การตอบข้อความ รูปภาพ ไฟล์ ปุ่ม inline และแป้นพิมพ์ การกดปุ่ม การแก้ไขและลบข้อความ
เขียนด้วยภาษา QBNex ล้วนบน Telegram Bot API ไฟล์เดียว ไม่มีไลบรารีภายนอก ไม่ต้องมีเว็บเซิร์ฟเวอร์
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
| [offline](examples/offline.bas) | บอตตัวเดียวกันแบบไม่ใช้โทเค็น โหมดบันทึกแสดงว่าจะส่งอะไรออกไป |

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
TgAction TgChat, "typing"
TgSetCommands "start=ทักทาย|help=บอตทำอะไรได้บ้าง"
```

ปุ่มที่สร้างก่อนส่งข้อความจะไปกับข้อความนั้น: `TgButton caption$, data$`, `TgUrlButton caption$, url$`
และ `TgButtonRow` สำหรับปุ่ม inline ส่วน `TgKey caption$` คือแป้นพิมพ์ที่แทนแป้นพิมพ์ของโทรศัพท์
และ `TgKeyRemove` เอาออก การกดปุ่มคือรอบที่ `TgCallback(data$)` เป็น -1 และ `TgAnswer "บันทึกแล้ว"`
แสดงข้อความสั้น ๆ (การกดที่โปรแกรมไม่ได้ตอบ แพ็กเกจจะตอบให้เอง)

`TgCall(method$, json$)` เรียกเมธอดอื่นใดของ Bot API ส่วน `TgOk`, `TgError` และ `TgStatus`
บอกผลของคำขอล่าสุด

## ทดสอบและสาธิตด้วยโหมดบันทึก

```basic
TgRecord                            ' ไม่มีอะไรออกไปที่เครือข่าย
TgFakeMessage "42", "/start"        ' update ที่บอตจะได้รับ
DO WHILE TgPoll                     ' จบเมื่อ update ปลอมหมด
    IF TgCommand("start") THEN TgReply "ยินดีต้อนรับ!"
LOOP
PRINT TgRecordedUrl(3), TgRecordedBody(3)   ' .../sendMessage {"chat_id":42,"text":"ยินดีต้อนรับ!"}
```

ทุกคำขอถูกเก็บไว้พร้อมเมธอด URL เฮดเดอร์ และ body ส่วน `TgFakeReply` กำหนดคำตอบ (รวมถึงข้อผิดพลาดและ 429)
`TgApiBase` ชี้บอตไปยังเซิร์ฟเวอร์อื่น เทสต์ของแพ็กเกจนี้จึงรันบอตผ่าน HTTP จริงกับ Bot API ปลอมบน
`127.0.0.1` ด้วย

ทุกคำสั่งและฟังก์ชันอยู่ใน [docs/reference.md](docs/reference.md)

## สัญญาอนุญาต

MIT
