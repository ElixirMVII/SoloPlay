# คำสั่งช่วยทดสอบใน Studio (DevCommands)

คำสั่งช่วยทดสอบทุกตัวในไฟล์ `docs/tests/` เรียกผ่าน **`game.ServerStorage.DevCommands`**
ใช้ได้ **เฉพาะใน Roblox Studio** เท่านั้น

## ทำไมต้องมี

เดิมเอกสารเทสใช้คำสั่งแบบ `require(game.ServerScriptService.Services.RankService):ResetRank(p)` ใน Command Bar
แต่ Command Bar ของ Studio อาจโหลด ModuleScript เป็น **สำเนาแยกของตัวเอง** ไม่ใช่ตัวเดียวกับที่เกมกำลังรันอยู่
ถ้าเป็นแบบนั้น คำสั่งจะไปเรียก service ที่ยังไม่ได้เริ่มทำงาน แล้วไม่มีผลกับเกมเลย (เช่นพิมพ์ `false` หรือขึ้น error)

**DevCommands** แก้เรื่องนี้ เพราะเป็น **BindableFunction** ซึ่งเป็น object ในเกม (อยู่ใน ServerStorage)
ทั้ง Command Bar และสคริปต์ของเกมเห็นเป็นตัวเดียวกัน คำสั่งจึงถึงเกมที่กำลังรันอยู่จริงทุกครั้ง

- สคริปต์: `ServerScriptService.Services.DevService` (ไฟล์ `src/server/Services/DevService.luau`)
- เริ่มตอนกด Play และสร้าง `ServerStorage.DevCommands` เฉพาะใน Studio

## วิธีใช้

1. กด **Play**
   - [ ] Output มี `[VOIDRA][Dev] Studio test commands ready: game.ServerStorage.DevCommands:Invoke("help")`
2. สลับ Command Bar เป็นโหมด **Server** (ดูตาราง "Studio หน้าตาใหม่" ใน [SETUP.md](../SETUP.md))
3. วางคำสั่งแล้วกด Enter ผลขึ้นใน Output เป็นบรรทัดที่ขึ้นต้นด้วย `[VOIDRA][Dev]`

### คำสั่งหลัก

| คำสั่ง | ทำอะไร |
|---|---|
| `game.ServerStorage.DevCommands:Invoke("help")` | แสดงรายการคำสั่ง |
| `game.ServerStorage.DevCommands:Invoke("status")` | ดูเลเวล, EXP, แต้ม, ยศ, อาชีพ (P6-M1), Power, Gold, เควส, Core (พร้อมคุณภาพ), วัสดุ, flag และบอกว่าบันทึกจริงหรือไม่ |
| `game.ServerStorage.DevCommands:Invoke("fresh")` | ล้างข้อมูลเป็น **ผู้เล่นใหม่ทั้งหมด** แล้วเตะออก จากนั้นกด **Stop** แล้ว **Play** ใหม่ |
| `game.ServerStorage.DevCommands:Invoke("stats")` | (P5-M7) ภาระของ server: ผู้เล่น, ดันเจียน, ศัตรู, บอท, FPS, หน่วยความจำ, เน็ต ใส่ `10` ต่อท้าย = พิมพ์ซ้ำทุก 10 วินาที (5–120), `0` = หยุด ดู [P5-M7.md](P5-M7.md) |

- `status` และ `fresh` ใช้กับผู้เล่นคนแรก ถ้าจะใช้กับคนอื่นให้ใส่ชื่อ เช่น `Invoke("status", "Player2")`
- `fresh` ถ้าเปิด DataStore อยู่ ข้อมูลใหม่จะถูก **บันทึกทับ** ข้อมูลเดิมของคุณใน place ทดสอบ
  (ใช้กับ place **VOIDRA Dev** เท่านั้น)

### เรียกฟังก์ชันของ service

รูปแบบ: `game.ServerStorage.DevCommands:Invoke("<ชื่อ Service>", "<ชื่อฟังก์ชัน>", ค่าที่ส่ง...)`
ได้ผลเหมือนเรียก `Service:ฟังก์ชัน(ค่าที่ส่ง...)` ในเกม แล้ว Output ขึ้น `[VOIDRA][Dev] Service:ฟังก์ชัน -> ผลลัพธ์`

ตัวอย่างที่เอกสารเทสใช้บ่อย (`p` = `game.Players:GetPlayers()[1]` ต้องประกาศในบรรทัดเดียวกัน):

| ทำอะไร | Service, ฟังก์ชัน, ค่าที่ส่ง |
|---|---|
| ให้ EXP 500 | `"ProgressionService", "GrantExp", p, 500, "test"` |
| คืนแต้มค่าพลังทั้งหมด | `"ProgressionService", "ResetAttributes", p` |
| ให้ไอเทม | `"InventoryService", "GrantItem", p, "HunterBlade"` |
| ล้างกระเป๋า | `"InventoryService", "ClearItems", p` |
| ให้ Core | `"InventoryService", "GrantCore", p, "EchoCore"` |
| เลื่อนเป็น F Rank | `"RankService", "Promote", p, "F", "test"` |
| กลับเป็น Rank Zero | `"RankService", "ResetRank", p` |
| เริ่ม tutorial ใหม่ | `"RewardService", "ResetTutorial", p` |
| ล้างเควส | `"QuestService", "ResetQuests", p` |
| ดูเควสปัจจุบัน | `"QuestService", "GetState", p` |
| ดู Power | `"PowerService", "GetPower", p` |
| ดูข้อมูลทั้งหมด (profile) | `"PlayerDataService", "GetProfile", p` |
| ดันเจียน D Rank ได้ผังแบบเดิมทุกรอบ (P5-M4; `false` = กลับไปสุ่ม) | `"DungeonService", "SetFixedLayouts", true` |
| Gate D Rank เป็น Frenzy ค้างไว้ (P5-M5; `nil` แทน `"Frenzy"` = กลับไปสุ่ม) | `"DungeonService", "SetGateRule", "GrayboxD", "Frenzy"` |
| วาร์ปผู้เล่น (P5-M6; ห้ามใช้ `PivotTo` ตรง ๆ ระบบจะดึงตัวกลับ) | `"MovementService", "Teleport", p, CFrame.new(0, 5, 0)` |
| ดูว่าโดนดึงตัวกลับกี่ครั้ง (P5-M6; ไม่ใส่ `p` = ทุกคนรวมกัน) | `"MovementService", "GetPullBacks", p` |
| เปิดดันเจียน D Rank ให้ผู้เล่นทันที พร้อมบอท 2 ตัว (P5-M7; ไม่เช็ค Power/ระยะ) | `"DungeonService", "DevOpenRun", p, "GrayboxD", 2` |
| ปลดล็อกอาชีพ Duelist (P6-M1) | `"ClassService", "UnlockClass", p, "Duelist", "test"` |
| ดูอาชีพปัจจุบัน (P6-M1) | `"ClassService", "GetClass", p` |
| กลับเป็น Hunter และล็อกอาชีพอื่นทั้งหมด (P6-M1) | `"ClassService", "ResetClasses", p` |
| ล้าง flag ของ Class Trial ให้เคลียร์ "ครั้งแรก" ได้อีก (P6-M5; อาชีพยังปลดล็อกอยู่ ใช้ `ResetClasses` ด้วย) | `"RewardService", "ResetClassTrial", p` |
| ให้การบันทึก/โหลด DataStore **ล้มเหลว** n ครั้งถัดไป (P7-M1; 0–100, บันทึก 1 ครั้งลองสูงสุด 3 ครั้ง; `0` = ยกเลิก) | `"PlayerDataService", "DevFailRequests", 3` |
| ดูว่า server เก็บข้อมูลของผู้เล่นที่ออกไปแล้วแต่ยังบันทึกไม่สำเร็จไว้กี่คน (P7-M1) | `"PlayerDataService", "GetPendingSaveCount"` |

ตัวอย่างเต็ม:

```lua
local p = game.Players:GetPlayers()[1] game.ServerStorage.DevCommands:Invoke("ProgressionService", "GrantExp", p, 500, "test")
```

- ค่าที่คืนกลับมา (`local x = ...:Invoke(...)`) เป็น **สำเนา** แก้แล้วไม่มีผลกับเกม
- ถ้าผลลัพธ์ส่งกลับมาไม่ได้ (เช่นมีฟังก์ชันอยู่ข้างใน) จะได้ข้อความ `(the result cannot be returned; it is printed in the Output)`
  แต่ผลจริงยังพิมพ์ใน Output
- `Init` และ `Start` เรียกไม่ได้ (ระบบเริ่มทำงานไปแล้วตอนกด Play)

## ความปลอดภัย

- เกมจริง (server บน Roblox) **ไม่สร้าง** `DevCommands` เลย เพราะ `DevService` เช็ก `RunService:IsStudio()` ก่อน
- `ServerStorage` เป็นที่ที่ client มองไม่เห็น และไม่มี RemoteEvent ไหนเรียกคำสั่งเหล่านี้ได้

## Test: DevCommands

1. กด Play แล้วดู Output
   - [ ] มีบรรทัด `[VOIDRA][Dev] Studio test commands ready: ...`
   - [ ] ไม่มี warning `DevService is in Services but not in the start list`
2. Command Bar โหมด **Server**: `game.ServerStorage.DevCommands:Invoke("help")`
   - [ ] Output แสดงรายการคำสั่ง 6 บรรทัด
3. `game.ServerStorage.DevCommands:Invoke("status")`
   - [ ] Output แสดง 6 บรรทัด: เลเวล/ยศ/Power/Gold, Quest, Cores, Materials, Flags, Saving
4. `local p = game.Players:GetPlayers()[1] game.ServerStorage.DevCommands:Invoke("ProgressionService", "GrantExp", p, 500, "test")`
   - [ ] Output มี `[VOIDRA][Dev] ProgressionService:GrantExp -> true` และเลเวลบน HUD ขึ้น
5. `game.ServerStorage.DevCommands:Invoke("RankService", "Start")`
   - [ ] ขึ้น warning `Start runs once at startup and cannot be called again` และเกมยังเล่นได้ปกติ
6. สลับ Command Bar เป็นโหมด **Client**: `print(game:GetService("ServerStorage"):FindFirstChild("DevCommands"))`
   - [ ] พิมพ์ `nil` (client มองไม่เห็น)
7. กลับโหมด **Server**: `game.ServerStorage.DevCommands:Invoke("fresh")`
   - [ ] โดนเตะออกพร้อมข้อความ `Studio test: your profile was reset to a new player. Press Stop, then Play.`
   - [ ] กด Stop แล้ว Play ใหม่ → `Invoke("status")` ขึ้น `level 1 (0 EXP, 0 stat point(s)), rank Zero` และ `Cores: none`
8. (ถ้า publish แล้ว) เข้าเกมจริงจากเว็บ Roblox แล้วกด **F9** → แท็บ **Server**
   - [ ] ไม่มีบรรทัด `[VOIDRA][Dev]` เลย

ผลที่ได้:

```text
Test 1–8: ผ่าน / ไม่ผ่าน (ข้อไหน, Output ที่เห็น)
```
