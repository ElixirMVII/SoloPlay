# Test checklist: P3a-M5 ทบทวน Phase 3a (แยกรอบ, เก็บกวาด, รางวัลซ้ำ)

> **ห้องสุ่ม (ตั้งแต่ P5-M4):** ดันเจียน D Rank สุ่มห้องและกลุ่มศัตรูทุกรอบ ถ้าจะให้ห้องตรงกับไฟล์นี้
> (Entry → Hall → Barracks → Boss Arena) รันใน Command Bar โหมด **Server** ก่อนเข้า Gate:
> `game.ServerStorage.DevCommands:Invoke("DungeonService", "SetFixedLayouts", true)` (ดู [P5-M4.md](P5-M4.md))

ทำหลังผ่าน [P3a-M1.md](P3a-M1.md) ถึง [P3a-M4.md](P3a-M4.md) แล้ว
ข้อเหล่านี้ทดสอบเรื่องที่ต้องดูหลายระบบพร้อมกัน ผลไปเติมใน [../PHASE3A_REVIEW.md](../PHASE3A_REVIEW.md)

**คำสั่งช่วยดู** (Command Bar โหมด **Server**, เหมือน P3a-M1):

```lua
print("runs", #workspace.Runtime.DungeonSessions:GetChildren(), "enemies", #workspace.Runtime.Enemies:GetChildren())
```

## Test 1: เข้าออกหลายรอบ ไม่มีของค้าง

ทำตามลำดับ แล้วใช้คำสั่งช่วยดูหลังแต่ละข้อ (รอประมาณ 7 วินาทีหลังข้อที่ตาย):

1. เข้า แล้วออกทันที (Left)
2. เข้า ตายในห้อง Hall (Failed)
3. เข้า ชนะทั้งดันเจียน แล้วออกทางประตูสีฟ้า (Cleared → Left)
4. เข้า ชนะ แล้วรอจนเวลาหมด 60 วินาที (Cleared → Closed)
5. เข้า แล้วรีเซ็ตตัวละคร (Esc → Reset Character) ในห้อง Entry (Failed)

- [ ] หลังทุกข้อ: `runs 0 enemies 5` (สนามมี 5 ตัวเสมอ)
- [ ] เลข `Dungeon..` ใน Output เพิ่มทีละ 1 ทุกรอบ ไม่มี error สีแดง
- [ ] ได้รางวัลเฉพาะข้อ 3 และ 4 (ดู Output `[VOIDRA][Reward]`)

## Test 2: ผู้เล่นนอกรอบเข้ามายุ่งไม่ได้ (Test → Clients and Servers, 2 Players)

1. Player1 เข้าดันเจียน อยู่ในห้อง Hall (ยังไม่ต้องสู้)
2. Command Bar โหมด **Server** ย้าย Player2 (อยู่ในสนาม) ไปยืนข้าง Player1:

```lua
local p1, p2 = game.Players:GetPlayers()[1], game.Players:GetPlayers()[2]
game.ServerStorage.DevCommands:Invoke("MovementService", "Teleport", p2, p1.Character:GetPivot() * CFrame.new(6, 0, 0))
```

   (ตั้งแต่ P5-M6 ใช้ `MovementService.Teleport` ผ่าน DevCommands ถ้าใช้ `PivotTo` ตรง ๆ ระบบตรวจการเคลื่อนที่จะดึงตัวกลับ)

   - [ ] Grunt ในห้อง **ไม่สนใจ** Player2 (ไม่วิ่งเข้าหา ไม่ตี)
   - [ ] Player2 ตี / Spin Slash ใส่ Grunt → **ไม่มีดาเมจ** และล็อกเป้า Grunt ไม่ได้
   - [ ] Player2 ไม่เห็นแถบดันเจียนด้านบน
3. ย้าย Player2 ไปที่ประตูทางออกสีฟ้าในห้อง Entry ของ Player1 แล้วกด F ค้าง
   - [ ] ไม่มีอะไรเกิดขึ้นกับ Player1; Output `Refused Player2: NotInThisRun`
4. Player1 ฆ่า Grunt → [ ] เฉพาะ Player1 ได้ EXP

## Test 3: ผังดันเจียนเสียต้องไม่ให้รางวัลฟรี

1. เปิด `src/shared/Config/DungeonConfig.luau` หาห้อง `Hall` เปลี่ยน `Type = "Grunt"` ตัวแรกเป็น `Type = "Nope"`
   → Save → Play ใหม่
2. เข้า Gate
   - [ ] ไม่ได้เข้า ข้อความ `The Gate could not open. Try again`
   - [ ] Output: `SpawnEnemy: unknown enemy type "Nope"` และ `Dungeon1: 6 of 7 enemies spawned; run cancelled`
   - [ ] ไม่มี `[VOIDRA][Reward]`; คำสั่งช่วยดู: `runs 0 enemies 5`
3. **เปลี่ยนกลับเป็น `"Grunt"`** แล้ว Save

## Test 4: ออกจากเกมหลังชนะ รางวัลยังอยู่และไม่ซ้ำ (ต้องใช้ place ที่ publish แล้ว)

ใช้ VOIDRA Dev ที่บันทึกได้จริง (เหมือน P3a-M4 Test 5)

1. ชนะดันเจียน จดวัสดุจากการ์ด Rewards แล้ว **กด Stop ทันที** (ภายใน 60 วินาที ก่อนออกจากดันเจียน)
2. Play ใหม่
   - [ ] วัสดุใน Bag = ก่อนเข้ารอบ + ที่ได้จากการ์ด (ไม่หาย ไม่ได้ซ้ำ)
   - [ ] ตัวละครเกิดในสนามตามปกติ ไม่ติดอยู่ในดันเจียน

## ส่งผลกลับ

บอกว่าข้อไหนผ่าน/ไม่ผ่าน พร้อม Output และภาพหน้าจอถ้ามีอะไรแปลก
