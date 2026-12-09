# Test checklist: P3a-M1 ประตู (Gate) และรอบดันเจียน (session)

> **ห้องสุ่ม (ตั้งแต่ P5-M4):** ดันเจียน D Rank สุ่มห้องและกลุ่มศัตรูทุกรอบ ถ้าจะให้ห้องตรงกับไฟล์นี้
> (Entry → Hall → Barracks → Boss Arena) รันใน Command Bar โหมด **Server** ก่อนเข้า Gate:
> `game.ServerStorage.DevCommands:Invoke("DungeonService", "SetFixedLayouts", true)` (ดู [P5-M4.md](P5-M4.md))

ต้องผ่าน [P2-M5.md](P2-M5.md) ก่อน (ต้องมีค่า Power)

**สิ่งที่เพิ่มมา**

- ในสนามทดสอบมี **ประตูสีม่วง** (D Rank Gate) ห่างจากจุดเกิดประมาณ 55 studs ไปทางฝั่งเดียวกับทางเดินแคบ
  (Corridor) ตำแหน่ง X 55, Z 5
- เดินเข้าใกล้ จะมีปุ่ม **Enter** ขึ้นมา (กด **F** ค้าง / จอย **D-pad ซ้าย** / มือถือแตะปุ่มค้าง)
  พร้อมการ์ดบอก **Power ที่ต้องใช้** กับ **Power ของเรา**
- เข้าแล้ว server สร้าง **พื้นที่ดันเจียนแยก** ให้เราคนเดียว อยู่ไกลจากสนาม (X = 3000)
  มีห้องแรก (ปลอดภัย มีประตูทางออกสีฟ้า) ทางเดิน และห้องต่อ ๆ ไป (ห้อง Hall มี Grunt 2 ตัว;
  ห้องอื่นและประตูทดสอบใน [P3a-M2.md](P3a-M2.md))
- ด้านบนจอมีแถบ `D Rank · Graybox Gate` + `Hall (2/4) · Enemies left 2 · 14:59`
  (ห้องที่ต้องเคลียร์, ศัตรูที่เหลือในห้องนั้น และเวลาที่เหลือ)
- รอบจบได้ 4 แบบ: เดินไปที่ทางออกแล้วกด **Leave** ค้าง / **ตาย** (รอบล้มเหลว) /
  **ออกจากเกม** / **หมดเวลา 15 นาที**
- รอบจบแล้ว server ลบพื้นที่และศัตรูทั้งหมดของรอบนั้น

**ทำไมปลอดภัย:** ปุ่ม Enter/Leave เป็น ProximityPrompt ที่ server รู้เองว่าใครกด (ไม่มี RemoteEvent
ใหม่ให้โกง) แล้ว server ตรวจเองทุกข้อ: กดถี่เกินไหม, ข้อมูลโหลดแล้วไหม, อยู่ในรอบอื่นอยู่ไหม, ยังมีชีวิตไหม,
ยืนใกล้ประตูจริงไหม, เพิ่งเข้าไปเมื่อกี้ไหม (รอ 3 วินาที), Power ถึงไหม, พื้นที่ว่างไหม

## เตรียม

1. GitHub Desktop → **Fetch origin** → **Pull origin**
2. `rojo serve` แล้ว Studio → **Plugins → Rojo → Connect**
3. กด Play → Output ต้องมี:
   - `Ready: ... module(s)` ฝั่ง Server และในรายการมี `DungeonService` (จำนวนล่าสุดดู SETUP.md ส่วนที่ 3)
   - `Ready: ... module(s)` ฝั่ง Client และในรายการมี `DungeonController`
   - `[VOIDRA][Dungeon] Built 1 Gate(s)`
4. ใน Explorer (ตอน Play): `Workspace → Runtime` มีโฟลเดอร์ `Enemies`, `DungeonSessions`, `Gates`

**คำสั่งช่วยดู** (Command Bar โหมด **Server**):

```lua
-- จำนวนรอบที่เปิดอยู่ (พื้นที่ดันเจียน)
print(#workspace.Runtime.DungeonSessions:GetChildren())
-- context ของผู้เล่นคนแรก ("TestArena" หรือ "Dungeon1", "Dungeon2", ...)
print(game.Players:GetPlayers()[1]:GetAttribute("ContextId"))
-- จำนวนศัตรูทั้งหมดในเกม (สนามมี 5 ตัว: หุ่น 3 + หุ่นสีม่วง 1 + Grunt 1)
print(#workspace.Runtime.Enemies:GetChildren())
```

## Test 1: ประตูและการ์ด

- [ ] เห็นประตูสีม่วง หันหน้าเข้าหากลางสนาม มีป้าย `D Rank Gate · Power 100+`
- [ ] เดินเข้าใกล้ (ประมาณ 10 studs) → มีปุ่ม `Enter` / `D Rank Gate` ปุ่มกดคือ **F** (ไม่ใช่ E เพราะ E คือสกิล)
- [ ] ตรงกลางจอด้านล่าง (เหนือแถบ HP) มีการ์ด: `D Rank Gate`, `Graybox Gate`,
      `Required Power: 100`, `Your Power: 100  (enough)` สีเขียว
- [ ] เดินออกห่าง → ปุ่มและการ์ดหายไป
- [ ] กด E ใกล้ประตู → ใช้ Spin Slash ตามปกติ ไม่เข้าประตู

## Test 2: เข้าดันเจียน

1. ยืนใกล้ประตู กด **F ค้าง** ครึ่งวินาที
   - [ ] Output: `[VOIDRA][Dungeon] <ชื่อ> opened Dungeon1 (GrayboxD, area 1, enemy HP x1.00, damage x1.00)` (ตัวคูณมาใน P3b-M4) แล้ว
         `<ชื่อ> entered Dungeon1`
   - [ ] ตัวละครย้ายไปห้องสีเทา หันหน้าเข้าด้านใน มีประตูทางออกสีฟ้า (ป้าย `Exit`) อยู่ข้างหลัง
   - [ ] HP และมานาเต็ม
   - [ ] ด้านบนจอ: `D Rank · Graybox Gate` และ `Hall (2/4) · Enemies left 2 · 14:5x` (เวลาลดลงทุกวินาที)
   - [ ] คำสั่งดู context พิมพ์ `Dungeon1`
2. เดินผ่านทางเดินเข้าห้อง Hall
   - [ ] มี Grunt 2 ตัว ชื่อ `Grunt  E6` / `Grunt  E7` (เลขอาจต่างกัน) เห็นเราแล้วเข้ามาตี
   - [ ] สู้ได้ตามปกติ: ตี, ล็อกเป้า (Z / ปุ่ม Lock), Spin Slash, หลบ; Grunt ตีเราโดน
3. ฆ่า Grunt 1 ตัว
   - [ ] ได้ EXP ตามปกติ (`+40 EXP`)
   - [ ] แถบด้านบนเป็น `Enemies left 1`
   - [ ] Grunt ที่ตายเป็นสีเทาโปร่งประมาณ 2 วินาที แล้วหายไป (ไม่เกิดใหม่)
4. ฆ่าตัวที่สอง → [ ] ประตูสีแดงท้ายห้อง Hall เปิด แถบเป็น `Barracks (3/4) · Enemies left 4`
   (ห้องและประตูทดสอบละเอียดใน P3a-M2.md; ข้อนี้ไม่ต้องสู้ต่อ)

## Test 3: ออกทางประตูทางออก

1. เดินกลับไปห้องแรก ยืนหน้าประตูสีฟ้า → มีปุ่ม `Leave` / `Leave dungeon`
2. กด **F ค้าง 1 วินาที**
   - [ ] กลับมายืนหน้าประตูสีม่วงในสนาม หันหน้าเข้ากลางสนาม
   - [ ] ข้อความด้านบน `You left the dungeon` และแถบดันเจียนหายไป
   - [ ] Output: `[VOIDRA][Dungeon] Dungeon1 ended: Left (5 enemies removed)`
         (ตัวเลขคือศัตรูที่ยังเหลือตอนออก: Grunt 4 ตัวในห้อง Barracks + บอส 1 ตัว)
   - [ ] คำสั่งดู context พิมพ์ `TestArena`; จำนวนรอบที่เปิดอยู่ = `0`
   - [ ] ตีหุ่นในสนามได้ตามปกติ; Grunt ในสนามยังสู้กับเราได้

## Test 4: ออกกลางทาง ศัตรูถูกลบครบ

1. เข้าดันเจียนอีกครั้ง (รอบนี้ชื่อ `Dungeon2`) → [ ] จำนวนศัตรูทั้งหมด = 12 (สนาม 5 + Grunt 6 + บอส 1)
2. ไม่ต้องสู้ กลับไปที่ทางออก กด Leave
   - [ ] Output: `Dungeon2 ended: Left (7 enemies removed)`
   - [ ] จำนวนศัตรูทั้งหมดกลับเป็น 5, จำนวนรอบ = 0

## Test 5: ตายในดันเจียน = รอบล้มเหลว (GDD §9.1)

1. เข้าดันเจียน ไปห้อง Hall ยืนให้ Grunt ตีจนตาย (หรือ Command Bar โหมด Server:
   `game.Players:GetPlayers()[1].Character.Humanoid.Health = 0`)
   - [ ] ข้อความ `Run failed. You can try again at the Gate`
   - [ ] Output: `ended: Failed (... enemies removed)`
   - [ ] เกิดใหม่ที่จุดเกิดในสนาม (ใกล้ประตู) ประมาณ 5 วินาทีต่อมา
   - [ ] context เป็น `TestArena`; ประมาณ 6 วินาทีหลังตาย จำนวนรอบ = 0
2. เข้าใหม่ได้ทันที → [ ] ได้รอบใหม่ ศัตรูเต็มอีกครั้ง

## Test 6: ประตูปฏิเสธ

การรอ 3 วินาทีระหว่างการเข้าสองครั้ง (Cooldown) ทดสอบด้วยมือได้ยาก เพราะการออกจากดันเจียนใช้เวลานานกว่า 3 วินาที
unit test (`tests/DungeonRules.spec.luau`) ตรวจข้อนี้แล้ว

1. **Power ไม่พอ** (ทดสอบชั่วคราว): เปิดไฟล์ `src/shared/Config/RankConfig.luau`
   เปลี่ยน `D = ... MinPower = 100` เป็น `MinPower = 9999` → Save (Rojo ซิงก์ให้) → Play ใหม่
   - [ ] การ์ดขึ้น `Required Power: 9999` และ `Your Power: 100  (need 9899 more)` สีแดง
   - [ ] กด Enter → ข้อความ `Not enough Power: 100 / 9999` และ **ไม่ได้เข้า**
   - [ ] Output: `[VOIDRA][Dungeon] Refused <ชื่อ>: LowPower power=100 need=9999`
   - [ ] **เปลี่ยนกลับเป็น 100** แล้ว Save (ใน GitHub Desktop ไฟล์นี้ต้องไม่อยู่ใน Changes)
2. **ตายแล้วกด:** ทำได้ยาก ข้ามได้

## Test 7: client โกงไม่ได้

Command Bar โหมด **Client** ตอนอยู่ในสนาม:

```lua
game.Players.LocalPlayer:SetAttribute("ContextId", "Dungeon1")
```

- [ ] ยังตีหุ่นในสนามได้ (server ใช้ค่าของ server ไม่ใช่ค่าที่ client แก้)
- [ ] เข้า Gate ได้ตามปกติ

```lua
game.Players.LocalPlayer:SetAttribute("Power", 0)
```

- [ ] การ์ดอาจแสดง `Your Power: 0` (แค่หน้าจอ client) แต่กด Enter แล้ว **ยังเข้าได้**
      เพราะ server คำนวณ Power เอง

## Test 8: ผู้เล่น 2 คน (แยกกันจริง)

Studio → **Test → Clients and Servers** → 2 Players → Start

1. Player1 เข้าดันเจียน → [ ] ได้ `Dungeon1` (area 1)
2. Player2 เข้าดันเจียน → [ ] ได้ `Dungeon2` (area 2 ห่างออกไป 800 studs) ไม่เจอ Player1
   - [ ] จำนวนรอบ = 2; ศัตรูทั้งหมด = 19 (สนาม 5 + รอบละ 7)
3. Player1 ตี Grunt ของตัวเองได้ Grunt ของ Player2 ไม่สนใจ Player1 (คนละพื้นที่และคนละ context)
4. ปิดหน้าต่าง Player2 (ออกจากเกม) ตอนอยู่ในดันเจียน
   - [ ] Output: `Dungeon2 ended: Disconnected (...)`; จำนวนรอบ = 1
5. Player1 ออกทางประตู → [ ] จำนวนรอบ = 0, ศัตรู = 5

## Test 9 (ไม่บังคับ): หมดเวลา

1. เปิด `src/shared/Config/DungeonConfig.luau` เปลี่ยน `MaxRunSeconds = 15 * 60` เป็น `MaxRunSeconds = 20` → Save
2. Play → เข้าดันเจียน รอ 20 วินาที
   - [ ] เวลาบนแถบลดถึง `0:00` แล้วกลับมาหน้าประตู ข้อความ `Time is up. You were sent back`
   - [ ] Output: `ended: TimedOut`
3. **เปลี่ยนกลับเป็น `15 * 60`** แล้ว Save

## ส่งผลกลับ

บอกว่าข้อไหนผ่าน/ไม่ผ่าน พร้อม Output (ข้อความ `[VOIDRA][Dungeon]` และ error สีแดงถ้ามี)
และภาพหน้าจอดันเจียน ถ้าตัวละครตกพื้นหรือย้ายไปแล้วมองไม่เห็นพื้น ให้บอกด้วย (อาจเป็นเรื่อง streaming)
