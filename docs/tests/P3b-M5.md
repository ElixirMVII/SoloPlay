# Test checklist: P3b-M5 ทบทวน Phase 3b (แยกปาร์ตี้, เก็บกวาด, รางวัลคนละครั้ง)

> **หมายเหตุ (คำสั่งช่วย):** คำสั่ง Command Bar ในไฟล์นี้เรียกผ่าน `game.ServerStorage.DevCommands` แล้ว
> (เดิมใช้ `require(...)` ซึ่งอาจได้สำเนาโมดูลแยก ไม่ถึงเกมที่กำลังรันอยู่) ผลขึ้นใน Output เป็นบรรทัด
> `[VOIDRA][Dev] ...` ดู [DEV_COMMANDS.md](DEV_COMMANDS.md)

ทำหลังผ่าน [P3b-M1.md](P3b-M1.md) ถึง [P3b-M4.md](P3b-M4.md) แล้ว
ข้อเหล่านี้ทดสอบเรื่องที่ต้องดูหลายระบบพร้อมกัน ผลไปเติมใน [../PHASE3B_REVIEW.md](../PHASE3B_REVIEW.md)

ใช้ **Test → Clients and Servers → Local Server** ผู้เล่น **3** คน (Test 1 ใช้ 4 คนถ้าเครื่องไหว)

**คำสั่งช่วยดู** (Command Bar โหมด **Server**):

```lua
print("runs", #workspace.Runtime.DungeonSessions:GetChildren(), "enemies", #workspace.Runtime.Enemies:GetChildren())
for _, p in game.Players:GetPlayers() do print(p.Name, p:GetAttribute("PartyId"), p:GetAttribute("ContextId"), "Downed", p:GetAttribute("Downed")) end
```

## Test 1: สองกลุ่มเล่นพร้อมกัน ไม่ปนกัน

แบบ 3 คน: ปาร์ตี้ A = Player1 + Player2, Player3 เล่นคนเดียว
(แบบ 4 คน: ปาร์ตี้ B = Player3 + Player4)

1. ปาร์ตี้ A เข้า Gate (Player1 กด) แล้ว Player3 เข้า Gate ทันทีหลังจากนั้น
   - [ ] Output: ปาร์ตี้ A ได้ `Dungeon1 ... area 1` และ Player3 ได้ `Dungeon2 ... area 2`
   - [ ] คำสั่งช่วยดู: `runs 2`, Player1/Player2 เป็น `Dungeon1`, Player3 เป็น `Dungeon2`
   - [ ] Grunt ของ Dungeon1 แสดงเลือด `192` (2 คน) และของ Dungeon2 แสดง `120` (1 คน)
2. ทั้งสองกลุ่มเล่นไปพร้อมกัน
   - [ ] การฆ่าศัตรูและประตูที่เปิดในรอบหนึ่ง ไม่ทำให้อีกรอบเปลี่ยน (`Enemies left` ของแต่ละรอบนับแยก)
   - [ ] ข้อความของปาร์ตี้ A (เช่น `Player2 is down!`) ไม่ขึ้นที่จอ Player3
3. ให้ Player2 ล้ม (ลดเลือดเหลือ 5 แล้วให้ Grunt ตี)
   - [ ] Player3 อยู่คนละรอบ **ไม่เห็น** ปุ่ม Revive ของ Player2 และไม่ได้ข้อความ
   - [ ] Player1 ชุบ Player2 ได้ตามปกติ
4. ให้ Player3 ตายในรอบของตัวเอง (`Run failed`)
   - [ ] Dungeon1 ของปาร์ตี้ A ยังเล่นต่อได้ตามปกติ

## Test 2: เข้าออกหลายแบบ ไม่มีของค้าง

ตั้งปาร์ตี้ Player1 + Player2 แล้วทำทีละข้อ ใช้คำสั่งช่วยดูหลังแต่ละข้อ (รอประมาณ 7 วินาทีหลังข้อที่ล้มเหลว):

1. เข้า แล้วออกทางประตูห้องแรกทั้งสองคน (Left)
2. เข้า แล้วให้ล้มหมดทุกคน (Failed: [P3b-M3.md](P3b-M3.md) Test 5)
3. เข้า Player2 ล้มแล้วหมดเวลา 20 วินาที จากนั้น Player1 ออกทางประตู
4. เข้า ชนะทั้งดันเจียน แล้วรอให้ Gate ปิดเอง 60 วินาที (Closed)
5. เข้า แล้วปิดหน้าต่าง Player2 จากนั้น Player1 ออกทางประตู (เริ่ม Test ใหม่หลังข้อนี้)

- [ ] หลังทุกข้อ: `runs 0 enemies 5`
- [ ] หลังทุกข้อ: ไม่มีใคร `Downed true` และทุกคนเป็น `TestArena`
- [ ] หลังทุกข้อ: เดินและกระโดดได้ปกติ (ความเร็วไม่ค้างเป็น 0)
- [ ] ปาร์ตี้ยังอยู่ครบ (`Party1`) หลังจบรอบ ยกเว้นข้อ 5 ที่มีคนออกจากเกม
- [ ] ไม่มี error สีแดงตลอดการทดสอบ

## Test 3: รางวัลคนละครั้ง

1. ปาร์ตี้ 2 คนเคลียร์ดันเจียน แล้ว **อย่าเพิ่งออก**
   - [ ] Output มี `[VOIDRA][Reward] Player1 got ...` และ `[VOIDRA][Reward] Player2 got ...` อย่างละบรรทัด
   - [ ] การ์ด Rewards ของแต่ละคนแสดงของของตัวเอง (สุ่มแยกกัน อาจไม่เหมือนกัน)
2. Command Bar โหมด **Server** ลองให้รางวัลรอบเดิมซ้ำทั้งสองคน:

```lua
local D = game.ServerStorage.DevCommands
for _, p in game.Players:GetPlayers() do
	local run = D:Invoke("DungeonService", "GetRun", p)
	if run then print(p.Name, D:Invoke("RewardService", "GrantRunRewards", p, run.RunId, run.DungeonId)) end
end
```

   - [ ] Output มี `[VOIDRA][Dev] RewardService:GrantRunRewards -> AlreadyGranted nil` สองบรรทัด (คนละคน) และวัสดุไม่เพิ่ม
3. รอบใหม่: Player2 ตาย (ไม่ใช่ล้ม: `Health = 0`) ก่อนเคลียร์ แล้ว Player1 เคลียร์คนเดียว
   - [ ] มีบรรทัด Reward ของ Player1 เท่านั้น
4. รอบใหม่: Player2 **ล้มอยู่** ตอนที่ Player1 ฆ่าบอส
   - [ ] Player2 ลุกขึ้น (`Dungeon cleared: you are back up`) และได้รางวัลด้วย

## Test 4: ส่งค่าแปลก ๆ ระหว่างอยู่ในรอบ

ในรอบปาร์ตี้ Command Bar โหมด **Client** ของ Player2 (สมาชิก ไม่ใช่หัวหน้า):

1. `game.ReplicatedStorage.Remotes.PartyRequest:FireServer("Kick", -1)`
   - [ ] Output `Refused Player2: NotLeader kick=-1` และไม่มีใครถูกเตะ
2. ตอน Player2 **ล้มอยู่** (ส่งตรงไปที่ remote ข้ามการกดปุ่ม):
   `game.ReplicatedStorage.Remotes.CombatAction:FireServer("BasicAttack")`
   - [ ] Output `[VOIDRA][Combat] Rejected Player2: Downed` และศัตรูไม่โดน
3. `game.Players.LocalPlayer:SetAttribute("Downed", nil)` ตอนล้มอยู่
   - [ ] คำสั่งช่วยดู (Server) ยังเห็น Player2 `Downed true` (server ไม่สนค่าที่ client ตั้งเอง)
   - [ ] กดโจมตีแล้วตัวละครอาจขยับท่า แต่ศัตรูไม่โดน และ Output มี `Rejected Player2: Downed`

## จดผล

ส่งผลมาพร้อมกับ Output ของหน้าต่าง Server ถ้ามีข้อไหนไม่ผ่าน
