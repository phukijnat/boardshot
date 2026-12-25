<div align="center">
  <img src="../../Resources/AppIcon-preview.png" width="128" alt="ไอคอน Boardshot">
  <h1>Boardshot</h1>
  <p><strong>screenshot ล่าสุด เรียกใช้ได้ด้วยคีย์ลัดเดียว</strong></p>

  <a href="https://github.com/phukijnat/boardshot/releases/latest/download/Boardshot.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-Boardshot.dmg-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="ดาวน์โหลด Boardshot สำหรับ macOS" height="44"></a>

  [![Latest version](https://img.shields.io/github/v/release/phukijnat/boardshot?include_prereleases&label=version)](https://github.com/phukijnat/boardshot/releases)
  ![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
  [![License: MIT](https://img.shields.io/github/license/phukijnat/boardshot)](../../LICENSE)

  [English](../../README.md) · ภาษาไทย
</div>

<p align="center"><img src="../demo.gif" width="800" alt="ถ่ายจอสามภาพ กด Shift-Command-Space เลือกทั้งสามภาพ แล้วลากไปวางในแชต"></p>

ถ่ายจอแบบที่ทำอยู่ทุกวัน กด `⇧⌘Space` แล้วลากภาพไปวางใน Slack, Figma, แชต หรือ issue ได้เลย ไม่ต้องเปิด Finder หาไฟล์ และไม่มีภาพกองอยู่บน Desktop

> [!NOTE]
> **Beta** Boardshot ยังใหม่และอยู่ระหว่างทดสอบ อาจมีบั๊กได้ เจออะไร[แจ้งได้ที่นี่](https://github.com/phukijnat/boardshot/issues/new/choose)

## ความสามารถ

- **ทุกภาพในหน้าต่างเดียว** กด `⇧⌘Space` เพื่อเปิด ชี้เพื่อดูภาพใหญ่ ลากไปวางในแอปไหนก็ได้ คัดลอก หรือลบ
- **คีย์ลัดเดิมที่คุ้นมือ** `⌘⇧3`, `⌘⇧4` และ `⌘⇧5` ใช้ได้เหมือนเดิม แค่บันทึกไปที่ `~/Pictures/Boardshot` แทน Desktop หรือจะแตะแทร็กแพดด้วย 4 นิ้วเพื่อแคปก็ได้
- **ไฟล์มาทันที** ไม่ต้องรอให้รูปเล็กมุมจอหายไปก่อนแบบของ Mac คลิกรูปเล็กเพื่อเปิดภาพใน Preview หรือตัดวิดีโอ คลิกขวาเพื่อใช้ Markup และตัวเลือกอื่น
- **ดึงภาพเก่าเข้ามา** ย้ายภาพแคปที่ค้างอยู่บน Desktop เข้า Boardshot ได้ด้วยปุ่มเดียว
- **คืนค่าเดิมได้ง่าย** ปิดแอปหรือปิดสวิตช์เดียว ค่าแคปหน้าจอเดิมของ Mac จะกลับมา
- **เป็นส่วนตัว** ไม่ต้องสมัครบัญชี ไม่เก็บสถิติ ออกอินเทอร์เน็ตแค่ตอนเช็กอัปเดต

ใช้ได้กับ macOS 14 ขึ้นไป ทั้งเครื่อง Apple Silicon และ Intel หน้าจอแอปเป็นภาษาอังกฤษ

## ติดตั้ง

1. [ดาวน์โหลด **Boardshot.dmg**](https://github.com/phukijnat/boardshot/releases/latest/download/Boardshot.dmg) เปิดไฟล์ แล้วลาก **Boardshot** ไปใส่ **Applications**
2. เปิด Boardshot จาก Applications จะมีหน้าต้อนรับพาตั้งค่า และถามก่อนเปลี่ยนอะไรทุกครั้ง

### ถ้าขึ้นว่า "Boardshot" Not Opened

Boardshot ยังไม่ได้ผ่านการตรวจ (notarize) ของ Apple เพราะต้องสมัครบัญชีนักพัฒนาแบบเสียเงิน macOS เลยบล็อกตอนเปิดครั้งแรก ทำแค่ครั้งเดียว อัปเดตจากในแอปไม่ต้องทำอีก

- **macOS 15 ขึ้นไป:** กด **Done** (อย่ากด Move to Trash) เปิด **System Settings → Privacy & Security** เลื่อนลงล่างสุด กด **Open Anyway** แล้วยืนยัน ไอคอน **Open Anyway** ในหน้าต่างติดตั้งจะพาไปหน้านี้ให้
- **macOS 14:** คลิกขวาที่ Boardshot ใน Applications เลือก **Open** แล้วกด **Open** อีกครั้ง

## วิธีใช้

| ทำอะไร | ทำยังไง |
|---|---|
| เปิด / ปิดหน้าต่าง | `⇧⌘Space` (เปลี่ยนได้ในหน้าตั้งค่า) หรือคลิกไอคอน Boardshot บนแถบเมนู |
| แคปจอจากแทร็กแพด | แตะด้วย 4 นิ้ว (เปิดใช้ในหน้าตั้งค่า) |
| ดูภาพใหญ่ | ชี้เมาส์ค้างบนรูป (ปิดได้ในหน้าตั้งค่า) |
| เลือกหลายรูป | `⌘`+คลิก, `⇧`+คลิก, `⌘A` หรือลากคลุมพื้นที่ว่าง |
| ยกเลิกการเลือก | ปุ่ม **✕** บนแถบหัว |
| ใช้รูป | ลากออกไปวาง หน้าต่างจะหายไปเอง |
| คัดลอก | `⌘C` หรือปุ่ม **Copy** บนแถบหัว |
| เปิดด้วย Preview | ดับเบิลคลิก หรือ `Return` |
| ลบ (ย้ายไปถังขยะ) | `⌫` หรือปุ่มถังขยะ → **Delete Selected** (ไม่ถามยืนยัน) |
| ลบทั้งหมด | ปุ่มถังขยะ → **Delete All…** (ถามยืนยันก่อน) |
| ดึงภาพจาก Desktop เข้ามา | ปุ่ม **Import N from Desktop** บนแถบหัว ขึ้นเมื่อมีภาพให้นำเข้า (ถามยืนยันก่อน) |
| ปรับขนาดรูป | ปุ่มแว่นขยายบนแถบหัว |
| เรียงจากเก่าหรือใหม่ก่อน | ปุ่มลูกศรบนแถบหัว |
| ย้ายหน้าต่าง | ลากที่แถบหัว |
| ปิด | `Esc` หรือคลิกที่อื่น (ถ้าเปิดหน้าตั้งค่าอยู่ `Esc` จะพากลับไปหน้ารูปก่อน) |

รูปเล็กที่มุมจอหลังแคป:

| ทำอะไร | ทำยังไง |
|---|---|
| ใช้รูป | ลากไปวางในแอปอื่น |
| เปิดภาพใน Preview | คลิก |
| ขีดเขียนบนภาพ | คลิกขวา → **Markup** (กด **Done** แล้วบันทึกทับไฟล์เดิม) |
| ตัดวิดีโอ | คลิก ลากแถบสีเหลือง แล้วกด **Trim** |
| อื่น ๆ (บันทึกสำเนา, เปิดในแอปอื่น, แสดงใน Finder, ลบ…) | คลิกขวา |
| ปิด | ปัดไปทางขวา หรือรอ 5 วินาที |

## ตั้งค่า

หน้าตั้งค่าเปิดในหน้าต่าง Boardshot เลย กดปุ่มเฟือง กด `⌘,` ตอนหน้าต่างเปิดอยู่ หรือเลือก **Settings…** จากไอคอนบนแถบเมนู กดเฟืองอีกครั้งหรือกด `Esc` เพื่อกลับ

- **Open shortcut**: คีย์ลัดเปิดหน้าต่าง ใช้ชุดไหนก็ได้ที่มี `⌘`, `⌃` หรือ `⌥`
- **Four-finger tap**: ปิด (ค่าเริ่มต้น) หรือใช้แทน `⌘⇧3`, `⌘⇧4` หรือ `⌘⇧5` สองแบบแรกต้องอนุญาต Screen Recording และ macOS อาจถามใหม่หลังอัปเดต
- **Keep screenshots in Boardshot**: เปิดหรือปิด
- **Thumbnail after capture**: รูปเล็กของ Boardshot, ของ Mac (ไฟล์เข้าหลังรูปเล็กหายไป และอาจไม่ขึ้นบนจอที่สอง) หรือไม่แสดง
- ภาพใหญ่เมื่อชี้เมาส์, เปิดตอนเข้าเครื่อง, ไอคอนบนแถบเมนู และเช็กอัปเดตอัตโนมัติ
- **Show Welcome Again**: หน้าต้อนรับที่ขึ้นตอนเปิดครั้งแรก

## Boardshot เปลี่ยนอะไรในเครื่อง

Boardshot ถามก่อนเสมอ ถ้าคุณตกลง แอปจะเปลี่ยนค่าเดียวกับที่อยู่ใน **Options** ของ `⇧⌘5` คือบันทึกภาพเป็นไฟล์ไว้ที่ `~/Pictures/Boardshot` และใช้รูปเล็กมุมจอของ Boardshot แทนของระบบ (ถ้าไม่ได้เลือกใช้ของ Mac)

ค่าเดิมของคุณถูกจำไว้ และคืนให้ทุกครั้งที่ปิดแอป Boardshot หรือปิดสวิตช์ **Keep screenshots in Boardshot** แอปไม่แตะอย่างอื่นในเครื่อง

<details>
<summary>ค่าที่เปลี่ยนทั้งหมด</summary>

Boardshot เขียนค่าเหล่านี้ใน `com.apple.screencapture`:

| ค่า | ตั้งเป็น | เพื่ออะไร |
|---|---|---|
| `location`, `location-screenshot`, `location-screenrecording` | `~/Pictures/Boardshot` | โฟลเดอร์เก็บภาพ คาดว่า macOS 27 จะใช้สองตัวหลัง |
| `target`, `target-screenshot`, `target-screenrecording` | `file` | ภาพที่ส่งไป clipboard หรือ Preview จะไม่กลายเป็นไฟล์ Boardshot จึงมองไม่เห็น |
| `show-thumbnail` | ปิด หรือเปิดถ้าคุณเลือกใช้รูปเล็กของ Mac | รูปเล็กลอยมุมจอ |

ไม่ต้องรีสตาร์ตอะไร แคปจอได้ตลอดระหว่างเปลี่ยน ถ้า Boardshot ปิดหรือ crash ค่าเดิมจะกลับมา ระหว่างที่แอปปิดอยู่ Mac จึงเก็บภาพแบบที่เคยตั้งไว้

</details>

## คำถามที่พบบ่อย

**ภาพที่อยู่บน Desktop อยู่แล้วจะถูกย้ายไหม?**
ย้ายเฉพาะเมื่อคุณสั่ง ถ้าโฟลเดอร์เก็บภาพเดิม (ปกติคือ Desktop) มีภาพหรือวิดีโอที่แคปไว้ หน้าต้อนรับจะถามว่าจะนำเข้าไหม และหน้าต่าง Boardshot จะขึ้นปุ่ม **Import N from Desktop** การนำเข้าคือย้ายไฟล์ไปไว้ที่ `~/Pictures/Boardshot` ย้ายเฉพาะไฟล์ที่ Mac สร้างจากการแคปหน้าจอ ไฟล์อื่นอยู่ที่เดิม

**ถ้าเคยตั้งโฟลเดอร์เก็บ screenshot เองไว้ จะเป็นยังไง?**
Boardshot จำค่านั้นไว้ และคืนให้เมื่อปิดสวิตช์ **Keep screenshots in Boardshot**

**Boardshot ส่งอะไรออกอินเทอร์เน็ตไหม?**
มีแค่การเช็กอัปเดต ซึ่งอ่านไฟล์ [`appcast.xml`](../../appcast.xml) จาก repo นี้ ปิดการเช็กอัตโนมัติได้ในหน้าตั้งค่า

**ทำไมยังไม่ผ่าน notarize?**
ต้องใช้บัญชีนักพัฒนา Apple แบบเสียเงิน แอปนี้เป็นโอเพนซอร์ส [build เองได้](#แจ้งปัญหาและร่วมพัฒนา) (ดูหัวข้อ **Build เอง**)

## ลบแอป

1. ออกจาก Boardshot ค่า screenshot จะกลับเป็นแบบเดิมเอง
2. ย้าย `/Applications/Boardshot.app` ไปถังขยะ

รูปที่ถ่ายไว้ยังอยู่ที่ `~/Pictures/Boardshot`

ลบแอปไปตอนที่ยังเปิดอยู่? วางคำสั่งนี้ใน Terminal เพื่อกลับไปใช้ค่าตั้งต้นของ Mac:

```bash
for k in location location-screenshot location-screenrecording target target-screenshot target-screenrecording show-thumbnail; do defaults delete com.apple.screencapture $k; done
```

## แจ้งปัญหาและร่วมพัฒนา

เจอบั๊กหรือมีไอเดีย [เปิด issue ได้เลย](https://github.com/phukijnat/boardshot/issues/new/choose) ส่ง Pull Request ได้เช่นกัน

<details>
<summary>Build เอง</summary>

ต้องมี Xcode Command Line Tools (`xcode-select --install`) ไม่จำเป็นต้องมี Xcode

```bash
git clone https://github.com/phukijnat/boardshot.git
cd boardshot
./tools/build.sh
open build/Boardshot.app
```

ครั้งแรก `build.sh` จะโหลด Sparkle (ระบบอัปเดต) มาไว้ที่ `vendor/` แล้ว build แอปไว้ที่ `build/` ถ้าอยากให้ติดตั้งทับตัวใน Applications เลย ใช้ `./tools/build.sh --install`

แอปที่ build เองเซ็นแบบ ad hoc ทุกครั้งที่ build ใหม่ macOS อาจถามสิทธิ์ซ้ำ เช่น สิทธิ์เข้าถึง Desktop ตอนนำเข้าภาพ

โครงสร้างโค้ดและวิธีปล่อยเวอร์ชันดูใน [CONTRIBUTING.md](../../CONTRIBUTING.md)

</details>

ถ้า Boardshot ทำให้ส่ง screenshot ได้ไวขึ้น กด ⭐ ให้ repo จะช่วยให้คนอื่นเจอแอปนี้ง่ายขึ้น

## ขอบคุณ

- [Sparkle](https://sparkle-project.org) สำหรับระบบอัปเดตในแอป

## License

Boardshot เป็นซอฟต์แวร์ฟรีและโอเพนซอร์ส ภายใต้ [MIT License](../../LICENSE) © 2026 phukijnat

ใครจะ fork แก้ไข หรือแจกต่อก็ได้ตามเงื่อนไขของ MIT แต่ถ้าเผยแพร่เวอร์ชันของตัวเอง รวมถึงลงใน Mac App Store ขอให้ใช้ชื่อและไอคอนอื่น คนจะได้แยกออกว่าตัวไหนเป็นตัวจริง ชื่อ Boardshot และไอคอนสงวนไว้สำหรับแอปทางการ ซึ่งปล่อยที่ [หน้า Releases ของ repo นี้](https://github.com/phukijnat/boardshot/releases) ที่เดียวเท่านั้น
