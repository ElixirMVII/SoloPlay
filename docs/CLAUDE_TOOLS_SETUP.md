# เครื่องมือที่ Claude อยากให้เตรียม และวิธีติดตั้งแบบละเอียด

> เขียนเมื่อธันวาคม 2026 สำหรับ **Windows** เมนูของแต่ละโปรแกรมอาจเปลี่ยนชื่อได้
> ถ้าหน้าจอไม่ตรงกับที่เขียน ให้ดูลิงก์ทางการท้ายแต่ละส่วน อย่าทำตามคำสั่งจากเว็บอื่นที่ไม่รู้ที่มา
> แล้วส่งภาพหน้าจอมาให้ Claude ดูได้

## สรุป: ต้องเตรียมอะไรบ้าง

| # | เครื่องมือ | ได้อะไร | ความสำคัญ | เวลาโดยประมาณ |
|---|---|---|---|---|
| 1 | **Claude Code บน PC ของคุณ** | Claude ทำงานในโฟลเดอร์โปรเจกต์บนเครื่องคุณได้ (จำเป็นสำหรับข้อ 2) | สูงสุด | 15–20 นาที |
| 2 | **Roblox Studio MCP** (มีในตัว Studio) | Claude กด Play, รันคำสั่งทดสอบ, อ่าน Output ใน Studio เองได้ | สูงสุด | 10 นาที |
| 3 | **เปิดเว็บเอกสาร Roblox ให้ cloud session** | Claude ตรวจ API จากเอกสารทางการได้เอง | สูง | 3 นาที |
| 4 | **luau-lsp ใน VS Code** | เห็นจุดที่โค้ดผิด type เป็นเส้นแดง แล้วส่งให้ Claude แก้ | กลาง | 10 นาที |
| 5 | **Blender MCP** | Claude ช่วยทำโมเดล 3D แบบง่าย (low-poly) | กลาง: ทำได้เลยถ้าอยากเริ่มทำโมเดล | 20 นาที |
| 6 | Figma | ออกแบบหน้าจอ UI | เชื่อมไว้แล้ว ไม่ต้องทำอะไร | – |
| 7 | Roblox Open Cloud API key | อัปโหลดหรือ publish อัตโนมัติ | **ยังไม่ต้องทำ** | – |
| 8 | **กติกาใช้ AI หลายตัว** | ไม่ให้ AI แก้ไฟล์ชนกัน และไม่ให้ข้อมูลหลุด | **อ่านก่อนข้อ 9–10** | 5 นาที |
| 9 | **Codex** (ฟรี) | AI ตัวที่สองช่วยตรวจโค้ด (review) และตอบคำถาม | กลาง | 15 นาที |
| 10 | **Antigravity** (ฟรี) | AI ตัวที่สามช่วยตรวจโค้ดและตอบคำถาม | กลาง | 15 นาที |

**ลำดับที่แนะนำ:** ข้อ 3 (ง่ายสุด) → ข้อ 1 → ข้อ 2 → ข้อ 4 แล้วค่อยทำข้อ 8 → 9 → 10 และข้อ 5 ตามต้องการ

Skill หรือปลั๊กอินที่ต้องซื้อเพิ่ม: **ไม่มี** กฎการทำงานทั้งหมดอยู่ใน [CLAUDE.md](../CLAUDE.md) แล้ว
Claude Code บนเครื่องคุณจะอ่านไฟล์นี้เองทุกครั้ง

---

## ก่อนเริ่ม: กฎความปลอดภัย (ใช้กับทุกข้อ)

1. **ใช้เครื่องส่วนตัว ไม่ใช้เครื่องหรือบัญชีของบริษัท** โปรเจกต์นี้เป็นงานส่วนตัว ควรแยกจากงานบริษัทให้ขาด
2. **ดาวน์โหลดจากเว็บทางการเท่านั้น** (ลิงก์อยู่ในแต่ละส่วน)
3. **เปิด 2-Step Verification** ในบัญชี Roblox, Claude และ GitHub
4. **ห้ามวางสิ่งเหล่านี้ในแชทกับ Claude หรือในไฟล์โปรเจกต์:** รหัสผ่าน, cookie ของ Roblox
   (`.ROBLOSECURITY`), API key, token, อีเมล, ชื่อ Roblox และ UserId (repo นี้เป็น **public**)
   เครื่องมือทุกตัวในไฟล์นี้ไม่ต้องใช้ข้อมูลพวกนี้เลย ถ้ามีอะไรขอ ให้หยุดแล้วถาม Claude ก่อน
5. **ใช้ place ทดสอบ (VOIDRA Dev) เท่านั้น** ห้ามเปิด place ที่เปิดให้คนเล่นจริงตอนเชื่อม AI
6. **อ่านก่อนกดอนุมัติทุกครั้ง** Claude Code จะถามก่อนรันคำสั่ง ถ้าไม่เข้าใจให้กด No แล้วถาม
   ห้ามเปิดโหมดข้ามการขออนุญาต (`--dangerously-skip-permissions` หรือ "bypass permissions")
7. **ปิดการเชื่อมต่อเมื่อเลิกใช้** (Studio MCP, Blender MCP และสวิตช์ Quick connect ของ Codex และ Antigravity)
8. **ให้ AI แก้ไฟล์ทีละตัว** และให้ commit หรือ push แค่ Claude (ส่วนที่ 8)

---

## ส่วนที่ 1: Claude Code บน PC ของคุณ

**ได้อะไร:** ตอนนี้ Claude ทำงานใน cloud ซึ่งเข้าเครื่องคุณไม่ได้ ถ้าติดตั้ง Claude Code บนเครื่อง
Claude จะทำงานในโฟลเดอร์โปรเจกต์บนเครื่องคุณได้ และต่อกับ Roblox Studio ได้ (ส่วนที่ 2)

**ต้องมี:**

- Windows 10 เวอร์ชัน 1809 ขึ้นไป (หรือ Windows 11) RAM 4 GB ขึ้นไป
- บัญชี Claude แบบเสียเงิน (Pro, Max หรือสูงกว่า) **แพ็กเกจฟรีใช้ Claude Code ไม่ได้**
- โฟลเดอร์โปรเจกต์ที่ clone ด้วย GitHub Desktop ไว้แล้ว (ทำไปแล้วใน [SETUP.md](SETUP.md))

### 1.1 ติดตั้ง Git for Windows (แนะนำ)

ให้ Claude Code มี Git Bash ไว้รันคำสั่ง (ไม่มีก็ใช้ได้ แต่จะใช้ PowerShell แทน ซึ่งสคริปต์บางตัวของโปรเจกต์
เช่น `tools/check.sh` ต้องใช้ Bash)

1. เปิด <https://git-scm.com/download/win> แล้วดาวน์โหลดตัวติดตั้งสำหรับ Windows
2. เปิดไฟล์ที่โหลดมา กด **Next** ไปเรื่อยๆ ตามค่าเริ่มต้น แล้วกด **Install**
3. เสร็จแล้วกด **Finish**

### 1.2 ติดตั้ง Claude Code

1. กดปุ่ม Start พิมพ์ `PowerShell` แล้วเปิด **Windows PowerShell** (**ไม่ต้อง** Run as Administrator)
2. วางคำสั่งนี้แล้วกด Enter:

   ```powershell
   irm https://claude.ai/install.ps1 | iex
   ```

3. รอจนเสร็จ แล้ว **ปิด PowerShell แล้วเปิดใหม่** (ให้ Windows รู้จักคำสั่ง `claude`)

### 1.3 ตรวจว่าติดตั้งสำเร็จ

ใน PowerShell หน้าต่างใหม่ รัน:

```powershell
claude --version
claude doctor
```

- [ ] `claude --version` แสดงเลขเวอร์ชัน เช่น `2.x.x (Claude Code)`
- [ ] `claude doctor` ไม่มีข้อความสีแดง (มีสีเหลืองให้ถ่ายรูปส่งมาดูได้)

### 1.4 เปิดในโฟลเดอร์โปรเจกต์และล็อกอิน

1. เปิด **GitHub Desktop** ดูว่าช่อง **Current branch** ด้านบนเป็น `claude/new-session-vbv0uq`
   (ถ้าไม่ใช่ ให้คลิกแล้วเลือก branch นี้) แล้วกด **Fetch origin** → **Pull origin**
2. เมนู **Repository → Open in Command Prompt** (หรือ *Open in PowerShell*) หน้าต่างที่เปิดขึ้นจะอยู่ในโฟลเดอร์โปรเจกต์
3. พิมพ์ `claude` แล้วกด Enter
4. ครั้งแรกจะเปิดเบราว์เซอร์ให้ล็อกอินบัญชี Claude ทำตามขั้นตอนในเบราว์เซอร์จนเสร็จ แล้วกลับมาที่หน้าต่างคำสั่ง
5. ถ้าถามว่าเชื่อถือโฟลเดอร์นี้ไหม ให้ตอบ Yes **เฉพาะโฟลเดอร์โปรเจกต์นี้เท่านั้น**

### 1.5 ข้อความแรกที่ควรพิมพ์

Claude Code บนเครื่องคุณ **จำแชทใน cloud นี้ไม่ได้** แต่จะอ่าน `CLAUDE.md` เองอัตโนมัติ
ให้พิมพ์ประโยคนี้เพื่อให้รู้สถานะงาน:

```text
อ่าน CLAUDE.md, docs/TASKS.md และ docs/CLAUDE_TOOLS_SETUP.md แล้วสรุปสถานะโปรเจกต์เป็นภาษาไทย
```

### 1.6 เรื่องการอนุมัติคำสั่ง

- ทุกครั้งที่ Claude จะรันคำสั่งหรือแก้ไฟล์ จะมีคำถามให้เลือก Yes / No อ่านก่อนทุกครั้ง
- ตัวเลือกแบบ "อนุญาตตลอด" ใช้ได้กับคำสั่งที่อ่านอย่างเดียว เช่นดู Output ไม่ควรใช้กับคำสั่งที่รันโค้ดหรือลบไฟล์
- ออกจาก Claude Code: พิมพ์ `/exit`

### 1.7 ทำงานสองที่พร้อมกัน (cloud กับเครื่องคุณ)

- **อย่าให้สองที่แก้โค้ดพร้อมกัน** ทำทีละที่ (รวมถึง Codex และ Antigravity ดูส่วนที่ 8)
- ก่อนเริ่มงานที่ไหน ให้ **Pull** ก่อนเสมอ เลิกงานแล้วให้ commit และ push (Claude ทำให้ได้ ต้องอนุมัติก่อน)
- ทั้งสองที่ใช้ branch `claude/new-session-vbv0uq` เหมือนกัน

### ถ้ามีปัญหา

| อาการ | วิธีแก้ |
|---|---|
| `'claude' is not recognized` และตอนติดตั้งมีข้อความ `...\.local\bin is not in your PATH` | ตัวติดตั้งไม่ได้เพิ่ม PATH ให้: Start → พิมพ์ `environment` → **Edit environment variables for your account** → เลือก **Path** (กล่องบน) → **Edit** → **New** → วาง `C:\Users\<ชื่อผู้ใช้ Windows>\.local\bin` → OK → OK แล้วปิด terminal ทั้งโปรแกรม (Windows Terminal หรือ VS Code) แล้วเปิดใหม่ |
| `'claude' is not recognized` (ไม่มีข้อความเรื่อง PATH) | ปิด PowerShell แล้วเปิดใหม่ ถ้ายังไม่หายให้รีสตาร์ตเครื่อง |
| `/mcp` ไม่มี Roblox_Studio ทั้งที่รัน `claude mcp add` แล้ว | ดูบรรทัด `[project: ...]` ตอนเพิ่ม ถ้าไม่ใช่โฟลเดอร์โปรเจกต์ ให้รัน `claude mcp remove Roblox_Studio` ในโฟลเดอร์นั้น แล้วเพิ่มใหม่ในโฟลเดอร์โปรเจกต์ (ข้อ 2.3) |
| Claude Code บอกว่าหา Git Bash ไม่เจอ | ตรวจว่าติดตั้ง Git for Windows แล้ว (ข้อ 1.1) ถ้ายังไม่หาย ส่งข้อความ error มาให้ Claude ดู |
| ล็อกอินแล้วบอกว่าใช้ไม่ได้ | ตรวจว่าบัญชีเป็นแบบเสียเงิน แพ็กเกจฟรีใช้ Claude Code ไม่ได้ |

ลิงก์ทางการ: <https://code.claude.com/docs/en/setup>

---

## ส่วนที่ 2: Roblox Studio MCP

**ได้อะไร:** MCP คือช่องทางที่ให้ AI ใช้งานโปรแกรมได้ Roblox Studio รุ่นปี 2026 มีตัวนี้ **ในตัวแล้ว
ไม่ต้องดาวน์โหลดเพิ่ม** พอเชื่อมกับ Claude Code (ส่วนที่ 1) Claude จะทำสิ่งเหล่านี้ได้:

- กด Play / Stop เอง
- รันโค้ด Luau ใน Studio เช่นคำสั่ง `game.ServerStorage.DevCommands:Invoke("status")` จาก
  [tests/DEV_COMMANDS.md](tests/DEV_COMMANDS.md)
- อ่าน Output เอง แล้วเทียบกับเช็กลิสต์ใน `docs/tests/`

**ที่ยังต้องให้คุณทำ:** ความรู้สึกตอนเล่น (คุมง่ายไหม สนุกไหม), เล่นบนมือถือจริง, ทดสอบหลายคนพร้อมกัน
และตัดสินว่าภาพดูดีไหม

**ต้องมี:** ทำส่วนที่ 1 เสร็จแล้ว และ Roblox Studio รุ่นล่าสุด

### 2.1 เตรียม place

1. เปิด Roblox Studio (Studio อัปเดตตัวเองตอนเปิด ถ้าขึ้นหน้าอัปเดตให้รอจนเสร็จ)
2. เปิด place **VOIDRA Dev** เท่านั้น ถ้ามี place อื่นเปิดอยู่ให้ปิดก่อน
3. **File → Publish to Roblox** หนึ่งครั้ง เพื่อให้มีจุดย้อนกลับ ถ้ามีอะไรเสีย
   ย้อนเวอร์ชันได้จากหน้า Creator Dashboard ของ place (Version History)
4. เปิด `rojo serve` แล้วกด **Connect** ใน Rojo เหมือนทุกครั้ง

### 2.2 เปิด Studio เป็น MCP server

1. เปิดหน้าต่าง **Assistant** ใน Studio (ถ้าหาปุ่มไม่เจอ ดูหน้าทางการท้ายส่วนนี้ หรือส่งภาพหน้าจอมาให้ Claude ดู)
2. ในหน้าต่าง Assistant กดปุ่ม **⋯** (สามจุด) → **Manage MCP Servers**
   (บางรุ่นอาจชื่อ **Settings → MCP Servers**)
3. เปิดสวิตช์ **Enable Studio as MCP server**

### 2.3 เชื่อม Claude Code

1. ในหน้าเดียวกัน กดขยายหัวข้อ **Quick connect**
2. **ปิดสวิตช์ของ AI ตัวอื่นที่ไม่ได้ใช้** (เช่น Antigravity, ChatGPT (codex), Visual Studio Code) ให้เหลือแค่ Claude Code
   (ถ้าวันไหนจะให้ Codex หรือ Antigravity เทสแทน ดูข้อ 9.4 และ 10.4)
3. แถว **Claude Code CLI ›** ไม่มีสวิตช์ ให้กดเข้าไป Studio จะแสดงคำสั่ง `claude mcp add ...` ให้คัดลอก
   (ตอนเขียนเป็นแบบนี้ แต่ให้ใช้ตามที่หน้าจอ Studio ของคุณแสดง):

   ```powershell
   claude mcp add --transport stdio Roblox_Studio -- "cmd.exe" "/c" "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"
   ```

4. **รันในโฟลเดอร์โปรเจกต์เท่านั้น** (คำสั่งนี้เพิ่มให้เฉพาะโฟลเดอร์ที่รัน) และไม่ต้องใช้ Administrator:
   GitHub Desktop → **Repository → Open in Command Prompt** → พิมพ์ `powershell` → วางคำสั่ง
   - [ ] บรรทัด `File modified: ... [project: ...]` ต้องเป็นโฟลเดอร์โปรเจกต์ ไม่ใช่ `C:/WINDOWS/system32`
5. ถ้า Claude Code เปิดอยู่ ให้ปิด (`/exit`) แล้วพิมพ์ `claude` เปิดใหม่ในโฟลเดอร์โปรเจกต์

**ถ้าไม่มีปุ่ม Quick connect:** ให้ทำตามหน้าทางการ <https://create.roblox.com/docs/studio/mcp>
ห้ามใช้คำสั่งจากเว็บอื่น

### 2.4 ตรวจว่าเชื่อมแล้ว

ในหน้าต่างคำสั่ง (นอก Claude Code) รัน:

```powershell
claude mcp list
```

- [ ] มีรายการของ Roblox Studio และสถานะ `✔ Connected`

หรือใน Claude Code พิมพ์ `/mcp` จะเห็นรายการ server และสถานะ

### 2.5 ลองใช้ครั้งแรก

ใน Claude Code พิมพ์:

```text
ใช้ Roblox Studio MCP: กด Play แล้วรัน game.ServerStorage.DevCommands:Invoke("status") ใน server
จากนั้นอ่าน Output แล้วสรุปเป็นภาษาไทย แล้วกด Stop
```

- [ ] Claude ขออนุญาตก่อนใช้เครื่องมือของ Studio (อ่านแล้วกด Yes)
- [ ] Claude สรุปผลได้ เช่นเลเวล ยศ และเควสปัจจุบัน

ถ้าทำได้ ขั้นต่อไปคือให้ Claude เดินตาม `docs/tests/DEV_COMMANDS.md` แล้วไล่เช็กลิสต์อื่นต่อ

### 2.6 ความปลอดภัยของ Studio MCP

- AI **แก้ place ได้จริง** และตามเอกสารของ Roblox เข้าถึงได้ **ทุก place ที่บัญชีคุณเปิดใน Studio ได้**
  ไม่ใช่แค่ place ที่เปิดอยู่ จึงต้องใช้แค่ VOIDRA Dev, publish เก็บไว้ก่อนเริ่ม (ข้อ 2.1)
  และให้ AI ใช้ Studio **ทีละตัว** (ตัวที่ไม่ได้เทสให้ปิดสวิตช์ Quick connect ไว้)
- ปิด **auto mode** ใน Claude Code (Shift+Tab) ให้ถามก่อนใช้เครื่องมือของ Studio ทุกครั้ง
- ระหว่างที่เปิด MCP อยู่ **อย่าเปิด place ของคนอื่น** หรือ place ที่เปิดให้คนเล่นจริง
- เลิกใช้แล้วให้ **ปิดสวิตช์ Enable Studio as MCP server**
- ถ้าเปิด DataStore (Enable Studio Access to API Services) ไว้ การเทสจะบันทึกข้อมูลลง DataStore ของ VOIDRA Dev
  ซึ่งไม่เป็นไร เพราะเป็น place ทดสอบ
- ไม่ต้องให้รหัสผ่านหรือ cookie ใดๆ เลย ถ้ามีอะไรขอ แปลว่าผิดปกติ ให้หยุดทันที

ลิงก์ทางการ: <https://create.roblox.com/docs/studio/mcp>

---

## ส่วนที่ 3: เปิดเว็บเอกสาร Roblox ให้ cloud session (session นี้)

**ได้อะไร:** ตอนนี้ cloud session ถูกบล็อกจากเว็บเอกสาร Roblox ทำให้ Claude ตรวจ API จากหน้าทางการไม่ได้
(ตัวอย่างล่าสุด: ยืนยันเรื่อง Command Bar โหลดโมดูลแยกไม่ได้) ขอแค่ **อ่านเอกสาร** ไม่ได้ส่งข้อมูลอะไรออกไป

**โดเมนที่ขอ (2 ตัว):**

```text
create.roblox.com
devforum.roblox.com
```

### วิธี A: ง่ายสุด (แนะนำ)

ตอบในแชทว่า **"อนุญาตเพิ่มโดเมนเอกสาร Roblox"** แล้ว Claude จะส่งคำขอขึ้นมาเป็นการ์ดให้กดอนุมัติ
การ์ดจะแสดงโดเมนที่จะเพิ่มทั้งหมดให้ตรวจก่อนกด

### วิธี B: ตั้งค่าเอง

1. เปิด <https://claude.ai/code>
2. ในหน้าเริ่ม session ใหม่ คลิกปุ่มแรกในแถวใต้ช่องพิมพ์ข้อความ (ตัวเลือก environment)
3. หา environment ที่ใช้อยู่ในหัวข้อ **Cloud** (ถ้าไม่เห็นให้กด **More**) เอาเมาส์ไปวางที่แถวนั้น
   แล้วกดไอคอนตั้งค่าทางขวา
4. กดแถว **Network access**
5. ตรวจว่าเลือก **Limited** อยู่ (**อย่าเลือก Full** เพราะจะเปิดทุกเว็บ)
6. ในช่อง **Allowed domains** พิมพ์โดเมนข้างบนบรรทัดละตัว
7. **ติ๊ก Allow package managers ไว้เหมือนเดิม** (ห้ามเอาออก ไม่งั้นเครื่องมือของโปรเจกต์จะดาวน์โหลดไม่ได้)
8. กด **Save changes**

มีผลภายในประมาณ 1 นาที ถ้ายังถูกบล็อก ให้เริ่ม session ใหม่

ลิงก์ทางการ: <https://code.claude.com/docs/en/cloud-environments>

---

## ส่วนที่ 4: luau-lsp ใน VS Code (ตัวตรวจ type ของ Luau)

**ได้อะไร:** ใน cloud ผมรันตัวตรวจ type ไม่ได้ (ดาวน์โหลดไม่ได้) ถ้าคุณเปิดโปรเจกต์ใน VS Code
ที่มี luau-lsp จะเห็นเส้นแดงตรงโค้ดที่ผิด แล้วส่งรายการ error มาให้ผมแก้ได้

1. ติดตั้ง VS Code จาก <https://code.visualstudio.com> (ถ้ายังไม่มี)
2. เปิด VS Code → กด `Ctrl+Shift+X` (Extensions) → ค้นหา **Luau Language Server**
   ผู้สร้างต้องเป็น **JohnnyMorganz** → กด **Install**
3. **File → Open Folder…** แล้วเลือกโฟลเดอร์โปรเจกต์
4. extension จะสร้างไฟล์ `sourcemap.json` จาก Rojo เอง (ใช้ `rojo` ที่ติดตั้งด้วย Rokit ไว้แล้ว)
   ไฟล์นี้อยู่ใน `.gitignore` แล้ว จะไม่ถูก commit
5. เปิดไฟล์ใน `src/` สักไฟล์ แล้วดูแท็บ **Problems** (`Ctrl+Shift+M`)
   - [ ] มีรายการปัญหาขึ้น (หรือไม่มีเลยก็ได้) และไม่มีข้อความว่า extension เริ่มทำงานไม่ได้
6. ถ้ามีปัญหาขึ้น: คลิกขวาในแท็บ Problems → **Copy** แล้ววางให้ Claude

ไม่ต้องติดตั้งปลั๊กอิน Studio ตัวเสริม (Luau Language Server Companion) ตอนนี้ยังไม่จำเป็น

ลิงก์ทางการ: <https://github.com/JohnnyMorganz/luau-lsp>

---

## ส่วนที่ 5: Blender MCP (ทำได้เมื่อพร้อมเริ่มทำโมเดล)

**ได้อะไร:** Claude สั่ง Blender สร้างโมเดลได้ **บอกตรงๆ ว่า** ผมทำโมเดลง่ายๆ แบบ low-poly ได้ดี
เช่นตึก graybox, ลังไม้, อาวุธทรงง่าย แต่ตัวละครหรืองานอาร์ตละเอียดยังทำได้ไม่ดีเท่าคนทำ

**ระวัง:** เป็นโปรแกรมของบุคคลที่สาม (ไม่ใช่ของ Blender หรือ Anthropic) และ **รันโค้ด Python ใน Blender ได้ทุกอย่าง**

**ต้องมี:** Blender 3.0 ขึ้นไป, Python 3.10 ขึ้นไป, โปรแกรม uv และ Claude Code (ส่วนที่ 1)

### 5.1 ติดตั้ง

1. ติดตั้ง Blender จาก <https://www.blender.org/download/> เท่านั้น
2. ติดตั้ง uv: เปิด PowerShell แล้วรัน (ห้ามใช้ `pip install uv`)

   ```powershell
   winget install --id=astral-sh.uv -e
   ```

   แล้วปิด PowerShell **และ Claude Code** แล้วเปิดใหม่ (ไม่งั้นจะยังหา `uvx` ไม่เจอ)
3. เพิ่ม Blender MCP ให้ Claude Code พร้อมเปิดโหมดปลอดภัยและปิดการส่งข้อมูลการใช้งาน
   **รันในโฟลเดอร์โปรเจกต์** แบบเดียวกับข้อ 2.3 (GitHub Desktop → Open in Command Prompt → `powershell`):

   ```powershell
   claude mcp add blender --env BLENDER_MCP_SAFE_MODE=1 --env DISABLE_TELEMETRY=true -- uvx mcp-for-blender
   ```

   ชื่อ server (`blender`) ต้องอยู่**หน้า** `--env` เพราะ `--env` รับได้หลายค่า ถ้าเขียนไว้ข้างหลัง
   จะขึ้น `Invalid environment variable format: blender`

4. **ปิด Blender ก่อน** แล้วติดตั้ง add-on:

   ```powershell
   uvx mcp-for-blender install-addon
   ```

5. เปิด Blender → **Edit → Preferences → Add-ons** → ติ๊กเปิด **Interface: MCP for Blender**
   (ถ้าไม่เห็น หรือขึ้น `Add-on not loaded: "blender_mcp", cause: No module named 'blender_mcp'` ให้ปิด Blender
   ทั้งโปรแกรมแล้วเปิดใหม่ เพราะ Blender หาโฟลเดอร์ add-on แค่ตอนเปิดโปรแกรม)

### 5.2 เชื่อมต่อ

1. ใน Blender กด `N` ในช่องมุมมอง 3D เพื่อเปิดแถบด้านข้าง → แท็บ **MCP for Blender**
2. กด **Connect to Claude** (ถ้ามีปุ่ม **Start MCP Server** ให้กดก่อน)
3. ใน Claude Code พิมพ์ `/mcp` ต้องเห็น `blender` และสถานะเชื่อมต่อแล้ว

**ถ้า `/mcp` ขึ้น `spawn uvx ENOENT` หรือเชื่อมไม่ได้:** Windows บางเครื่องต้องรันผ่าน `cmd /c`
ให้รันในโฟลเดอร์โปรเจกต์:

```powershell
claude mcp remove blender
claude mcp add blender --env BLENDER_MCP_SAFE_MODE=1 --env DISABLE_TELEMETRY=true -- cmd /c uvx mcp-for-blender
```

แล้วปิด Claude Code (`/exit`) แล้วเปิดใหม่

### 5.3 ความปลอดภัยของ Blender MCP

- **Save งานก่อนทุกครั้ง** และใช้ไฟล์สำเนา เพราะ AI รันโค้ดที่แก้หรือลบของในไฟล์ได้
- ช่องเชื่อมต่อของ add-on **ไม่มีรหัสผ่านและไม่เข้ารหัส** ถ้า Windows Firewall ถาม ให้อนุญาตแค่
  **Private network** หรือไม่อนุญาตเลย (ใช้ในเครื่องเดียวกันได้อยู่แล้ว)
- อย่าเปิดไฟล์ `.blend` จากคนที่ไม่รู้จักระหว่างที่เปิด add-on
- ถ้า Windows ขึ้น error 4551 (Smart App Control บล็อก) ให้ส่งข้อความ error มาให้ Claude ดู อย่าปิด Smart App Control เอง
- เลิกใช้แล้วให้ปิด Blender หรือกดหยุด server ในแท็บ MCP for Blender
- เชื่อม Blender กับ **Claude Code ตัวเดียว** ไม่ต้องเชื่อมกับ Codex หรือ Antigravity

### 5.4 เอาโมเดลเข้า Roblox

Export จาก Blender เป็น `.fbx` → ใน Studio ใช้ **3D Importer** (ปุ่ม **Import 3D**)
โมเดลที่อัปโหลดจะผ่านการตรวจของ Roblox ก่อนใช้ได้

ลิงก์: <https://github.com/ahujasid/mcp-for-blender>

---

## ส่วนที่ 6: Figma

เชื่อมไว้กับ session นี้แล้ว ไม่ต้องทำอะไร ใช้ตอนออกแบบหน้าจอ เช่น HUD, กระเป๋า, หน้า Core

---

## ส่วนที่ 7: Roblox Open Cloud API key (ยังไม่ต้องทำ)

**ตอนนี้ไม่ต้องสร้าง** เพราะยังไม่มีงานที่ต้องใช้ ในอนาคตอาจใช้อัปโหลด asset หรือ publish อัตโนมัติ
ถ้าถึงตอนนั้น Claude จะบอกก่อน และต้องทำตามกฎนี้:

- สร้างให้ใช้ได้ **เฉพาะเกมทดสอบ** และให้สิทธิ์ **น้อยที่สุด** เท่าที่งานนั้นต้องใช้
- ตั้ง **วันหมดอายุ** และจำกัด IP ถ้าทำได้
- **ห้ามวางในแชทหรือใส่ในไฟล์โปรเจกต์** Claude จะขอผ่านฟอร์มลับของระบบ (คีย์ไปเก็บใน environment
  และ Claude มองไม่เห็นค่าของคีย์)
- ถ้าสงสัยว่าหลุด ให้ **ลบ (revoke) คีย์ทันที** ในหน้า Creator Dashboard แล้วสร้างใหม่

---

## ส่วนที่ 8: กติกาใช้ AI หลายตัวในโปรเจกต์เดียว

AI ทุกตัวทำงานในโฟลเดอร์ `C:\Dev\SoloPlay` เดียวกัน ถ้าแก้ไฟล์พร้อมกัน งานจะชนกันหรือหาย จึงแบ่งหน้าที่แบบนี้:

| AI | หน้าที่ | แก้ไฟล์ได้ไหม |
|---|---|---|
| Claude Code (เครื่องคุณ) | ตัวหลัก: เขียน milestone, เทสใน Studio, commit และ push | ได้ |
| Claude (cloud session) | เขียน milestone ตอนที่ Claude Code ในเครื่องไม่ได้ทำงาน | ได้ (ทีละที่) |
| Codex (ฟรี) | ตรวจโค้ด (review), อธิบายโค้ด, ความเห็นที่สอง | **อ่านอย่างเดียว** เว้นแต่คุณสั่ง |
| Antigravity (ฟรี) | ตรวจโค้ด, ตอบคำถาม, ความเห็นที่สาม | **อ่านอย่างเดียว** เว้นแต่คุณสั่ง |
| Blender MCP | ให้ Claude Code ทำโมเดล 3D low-poly | ไม่แตะโค้ด |

### 8.1 กติกา

1. **แก้ไฟล์ได้ทีละตัว** ก่อนให้ตัวไหนแก้ ให้ดูใน GitHub Desktop ว่าแท็บ **Changes เป็น 0** (ไม่มีงานค้างของตัวอื่น)
2. **Codex และ Antigravity ไม่ commit และไม่ push** ถ้าสั่งให้มันแก้ไฟล์ ให้ Claude Code ตรวจ
   และรัน `tools/check.sh` ก่อน แล้วให้ Claude Code เป็นคน commit
3. **ใช้ Studio ทีละตัว** ตัวที่ไม่ได้เทสให้ปิดสวิตช์ Quick connect ของมัน งานตรวจโค้ดไม่ต้องใช้ Studio
4. Codex และ Antigravity ไม่อ่าน `CLAUDE.md` เอง จึงมีไฟล์ [AGENTS.md](../AGENTS.md) ที่บอกให้ทำตามกฎเดียวกัน
   (ทั้งสองตัวอ่านไฟล์นี้เองเมื่อเปิดโฟลเดอร์โปรเจกต์) ส่วน Gemini CLI อ่าน `GEMINI.md` ซึ่งดึง `AGENTS.md` มาให้
   (Gemini ในเว็บหรือแอปแชทไม่อ่านไฟล์ในเครื่อง ใช้ถามคำถามทั่วไปได้ แต่ห้ามวางข้อมูลลับ)
5. แพ็กเกจฟรีมีโควตาจำกัด และ OpenAI กับ Google เปลี่ยนเงื่อนไขได้ตลอด ใช้กับงานตรวจและคำถาม
   **ไม่ต้องจ่ายเงินเพิ่ม** ถ้าขึ้นว่าต้องอัปเกรด ให้หยุดใช้ตัวนั้นไปก่อน

### 8.2 ความปลอดภัยของข้อมูล

- ใช้ **บัญชีส่วนตัว** (ChatGPT, Google) ห้ามใช้บัญชีบริษัทหรือ Google Workspace ของบริษัท และเปิด 2-Step Verification
- **ล็อกอินด้วยบัญชีเท่านั้น ไม่ใช้ API key** ถ้ามีตัวเลือก API key ให้ข้าม
- **ไม่ต้องให้สิทธิ์ GitHub** กับ Codex หรือ Antigravity ถ้ามันขอเชื่อม GitHub ให้กดข้าม
  (Claude Code และ GitHub Desktop ทำเรื่อง push ให้อยู่แล้ว)
- **เปิดแค่โฟลเดอร์ `C:\Dev\SoloPlay`** ห้ามเปิดทั้งไดรฟ์ `C:\` หรือโฟลเดอร์ผู้ใช้ทั้งหมด
- repo นี้เป็น public อยู่แล้ว การให้ AI อ่านโค้ดจึงไม่ทำให้ข้อมูลหลุดเพิ่ม แต่ **ห้ามวาง** รหัสผ่าน, cookie,
  API key, อีเมล, ชื่อ Roblox หรือ UserId ในแชทของ AI ทุกตัว
- ChatGPT: **Settings → Data Controls** → ปิด **Improve the model for everyone** ถ้าไม่อยากให้นำแชทไปฝึกโมเดล
- Antigravity: ดูในหน้า Settings ว่ามีตัวเลือกส่งข้อมูลการใช้งาน (telemetry) หรือให้นำข้อมูลไปปรับปรุงโมเดลไหม ถ้ามีให้ปิด
- **ห้ามเปิดโหมดที่ข้ามการขออนุมัติ:** Codex ห้ามเลือก **Full access**, Antigravity ห้ามเลือก **Turbo**

### 8.3 ตัวอย่างคำสั่งสำหรับ Codex หรือ Antigravity

```text
อ่าน AGENTS.md และ CLAUDE.md ก่อน แล้ว review commit ล่าสุด (git show HEAD)
หา bug, จุดที่ไม่ตรวจ payload ของ remote และจุดที่ผิดกฎใน CLAUDE.md
ห้ามแก้ไฟล์ ตอบเป็นภาษาไทย บอกชื่อไฟล์และบรรทัด
```

แล้วคัดลอกผลไปให้ Claude Code พิจารณาแก้ (AI แต่ละตัวอาจชี้ผิดได้ ให้ Claude Code ตรวจซ้ำก่อนแก้)

---

## ส่วนที่ 9: Codex (ฟรี)

**ได้อะไร:** AI ของ OpenAI ช่วยตรวจโค้ดและอธิบายโค้ด ตามหน้าราคาทางการ Codex มีให้ใน ChatGPT Free และ Go
แต่ **Codex Cloud** (ทำงานบน cloud และเชื่อม GitHub) ไม่มีในแพ็กเกจฟรี ซึ่งเราไม่ต้องใช้อยู่แล้ว
โควตาของแพ็กเกจฟรีไม่ได้ประกาศเป็นตัวเลข

### 9.1 ติดตั้ง

1. เปิดหน้าทางการ <https://developers.openai.com/codex/app/windows> แล้วกดดาวน์โหลดจาก **Microsoft Store**
   (ตรวจว่าผู้พัฒนาเป็น **OpenAI**) ห้ามโหลดจากเว็บอื่น
2. เปิดแอป → **Sign in with ChatGPT** → ล็อกอินบัญชีส่วนตัว
3. เลือกโฟลเดอร์โปรเจกต์ `C:\Dev\SoloPlay` เท่านั้น

ถ้าอยากใช้ใน VS Code แทน: แท็บ Extensions → ค้นหา **Codex** → ตรวจว่าผู้พัฒนาเป็น **OpenAI** → Install
→ Sign in with ChatGPT → **File → Open Folder** → `C:\Dev\SoloPlay`

### 9.2 ตั้งค่าความปลอดภัย

1. ใต้ช่องพิมพ์ของ Codex เลือก **Ask for approval** (Codex ต้องถามก่อนทำสิ่งที่อยู่นอกขอบเขตที่อนุญาต)
2. **ห้ามเลือก Full access** เอกสารของ OpenAI เตือนว่าโหมดนี้ไม่ได้จำกัดอยู่แค่โฟลเดอร์โปรเจกต์
3. (แนะนำ) ให้ Codex อ่านอย่างเดียวเป็นค่าเริ่มต้น: เปิด Notepad แล้วเปิดไฟล์
   `%USERPROFILE%\.codex\config.toml` (ถ้าไม่มีให้สร้างใหม่) ใส่สองบรรทัดนี้แล้ว Save:

   ```toml
   sandbox_mode = "read-only"
   approval_policy = "on-request"
   ```

   Codex จะอ่านไฟล์ได้ แต่ต้องขออนุมัติก่อนแก้ไฟล์หรือรันคำสั่ง (อ่านก่อนกดทุกครั้ง)

### 9.3 ตรวจว่า Codex อ่านกฎแล้ว

พิมพ์ใน Codex: `สรุปกฎใน AGENTS.md เป็นภาษาไทย 5 ข้อ ห้ามแก้ไฟล์`
- [ ] Codex ตอบได้ว่าเป็นตัวช่วยตรวจโค้ด, อ่านอย่างเดียว, ไม่ commit และไม่ push

### 9.4 ให้ Codex ใช้ Studio (ไม่จำเป็น)

ใช้เฉพาะวันที่อยากให้ Codex เทสแทน Claude Code และ Claude Code ไม่ได้เทสอยู่:
Studio → Assistant → **⋯ → Manage MCP Servers** → **Quick connect** → เปิดสวิตช์ **ChatGPT (codex)**
แล้วปิดและเปิด Codex ใหม่ เลิกใช้แล้ว **ปิดสวิตช์** ทุกครั้ง กฎข้อ 2.6 ใช้กับ Codex ด้วย

ลิงก์ทางการ: <https://developers.openai.com/codex/pricing>,
<https://developers.openai.com/codex/agent-approvals-security>

---

## ส่วนที่ 10: Antigravity (ฟรี)

**ได้อะไร:** โปรแกรมเขียนโค้ดของ Google ที่มี AI (Gemini) ในตัว ใช้ช่วยตรวจโค้ดและตอบคำถาม
แพ็กเกจส่วนตัวใช้ฟรีแต่มีโควตา

### 10.1 ติดตั้ง

1. เปิดเว็บทางการ <https://antigravity.google> แล้วกด **Download** (ห้ามโหลดจากเว็บอื่น) ติดตั้งตามค่าเริ่มต้น
2. เปิดโปรแกรม → ล็อกอิน **บัญชี Google ส่วนตัว** (ถ้าถามว่าจะ import ค่าจาก VS Code ให้ข้ามได้)
3. **File → Open Folder** → `C:\Dev\SoloPlay` เท่านั้น

### 10.2 ตั้งค่าความปลอดภัย

1. **Settings → General → Global Permissions → Permission Preset** เลือก **Request Review**
   (ค่าเริ่มต้นและปลอดภัยที่สุด: คำสั่งรันใน sandbox ที่เห็นแค่โฟลเดอร์โปรเจกต์ ถ้าจะทำนอกนั้นต้องถามก่อน)
2. **ห้ามเลือก Turbo** เพราะปิด sandbox เข้าถึงไฟล์ทั้งเครื่อง และใช้เว็บกับ MCP ได้โดยไม่ถาม
3. ปล่อยให้การเปิดเว็บและ MCP เป็น **Ask** (ค่าเริ่มต้น) อย่าเปลี่ยนเป็น Allow
4. มีคนรายงานในฟอรัมของ Google ว่ารายการ allow list ของคำสั่งบางครั้งทำงานไม่ตรงที่ตั้งไว้
   จึงไม่ต้องตั้ง allow list ให้อ่านแล้วกดอนุมัติเองทีละครั้ง
5. ถ้ามันชวนให้ติดตั้ง extension ของ Chrome เพื่อให้ AI คุมเบราว์เซอร์ ให้ข้ามไป งานนี้ไม่ต้องใช้

### 10.3 ตรวจว่า Antigravity อ่านกฎแล้ว

Antigravity อ่าน `AGENTS.md` ในโฟลเดอร์ที่เปิดเอง พิมพ์ในช่องแชทของ agent:
`สรุปกฎใน AGENTS.md เป็นภาษาไทย 5 ข้อ ห้ามแก้ไฟล์`
- [ ] ตอบได้ว่าเป็นตัวช่วยตรวจโค้ด, อ่านอย่างเดียว, ไม่ commit และไม่ push

### 10.4 ให้ Antigravity ใช้ Studio (ไม่จำเป็น)

เหมือนข้อ 9.4 แต่เปิดสวิตช์ **Antigravity** ใน Quick connect แล้วเปิด Antigravity ใหม่
เลิกใช้แล้ว **ปิดสวิตช์** ทุกครั้ง

ลิงก์ทางการ: <https://antigravity.google/docs/permissions>, <https://antigravity.google/docs/rules>

---

## สิ่งที่ไม่ต้องทำ และห้ามทำ

- ไม่ต้องซื้อปลั๊กอิน, skill หรือบริการเสริมใดๆ
- ห้ามติดตั้งปลั๊กอิน "Roblox AI" จาก Toolbox หรือเว็บที่ไม่รู้ที่มา ใช้ MCP ที่มากับ Studio เท่านั้น
- ห้ามให้ AI เชื่อมกับ place ที่เปิดให้คนเล่นจริง หรือบัญชีที่มีเกมจริง
- ห้ามส่ง cookie, รหัสผ่าน หรือรหัส 2FA ให้ใคร รวมถึง Claude, Codex และ Antigravity
- ห้ามเปิดโหมดข้ามการขออนุมัติของ AI ทุกตัว (Claude Code: bypass permissions, Codex: Full access, Antigravity: Turbo)

---

## เช็กลิสต์รายงานกลับ

คัดลอกส่วนนี้ ใส่ผล แล้วส่งมาในแชท (ห้ามใส่ชื่อ Roblox, อีเมล หรือข้อมูลส่วนตัว):

```text
ส่วนที่ 3 เปิดโดเมนเอกสาร: ทำแล้ว (วิธี A / B) / ยังไม่ทำ
ส่วนที่ 1 Claude Code: claude --version = ______  claude doctor: ผ่าน / มีปัญหา (ข้อความ: ______)
ส่วนที่ 2 Studio MCP: claude mcp list ขึ้น Connected: ใช่ / ไม่ใช่
          ลองให้ Claude รัน status แล้ว: ได้ / ไม่ได้ (ข้อความ: ______)
ส่วนที่ 4 luau-lsp: ติดตั้งแล้ว / ยังไม่ทำ  จำนวน Problems: ______
ส่วนที่ 5 Blender MCP: ทำแล้ว / ยังไม่ทำ  /mcp ขึ้น blender เชื่อมแล้ว: ใช่ / ไม่ใช่
ส่วนที่ 9 Codex: ติดตั้งแล้ว (แอป / VS Code) / ยังไม่ทำ  เลือก Ask for approval แล้ว: ใช่ / ไม่ใช่
          สรุปกฎใน AGENTS.md ได้: ใช่ / ไม่ใช่
ส่วนที่ 10 Antigravity: ติดตั้งแล้ว / ยังไม่ทำ  Permission Preset = Request Review: ใช่ / ไม่ใช่
          สรุปกฎใน AGENTS.md ได้: ใช่ / ไม่ใช่
```

## แหล่งอ้างอิง

- Claude Code ติดตั้ง: <https://code.claude.com/docs/en/setup>
- Claude Code กับ MCP: <https://code.claude.com/docs/en/mcp>
- ตั้งค่า network ของ cloud environment: <https://code.claude.com/docs/en/cloud-environments>
- Roblox Studio MCP (ทางการ): <https://create.roblox.com/docs/studio/mcp>
- ประกาศ Studio MCP ในตัว: <https://devforum.roblox.com/t/assistant-updates-studio-built-in-mcp-server-and-playtest-automation/4474643>
- luau-lsp: <https://github.com/JohnnyMorganz/luau-lsp>
- Blender MCP: <https://github.com/ahujasid/mcp-for-blender>
- Codex บน Windows: <https://developers.openai.com/codex/app/windows>
- ราคาและแพ็กเกจของ Codex: <https://developers.openai.com/codex/pricing>
- Codex การอนุมัติและความปลอดภัย: <https://developers.openai.com/codex/agent-approvals-security>
- Codex ไฟล์ตั้งค่า: <https://developers.openai.com/codex/config-basic>
- Antigravity สิทธิ์ของ agent: <https://antigravity.google/docs/permissions>
- Antigravity ไฟล์กฎ (AGENTS.md): <https://antigravity.google/docs/rules>
