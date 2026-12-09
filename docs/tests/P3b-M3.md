# Test checklist: P3b-M3 ล้ม (Downed) และชุบชีวิต (Revive)

> **ห้องสุ่ม (ตั้งแต่ P5-M4):** ดันเจียน D Rank สุ่มห้องและกลุ่มศัตรูทุกรอบ ถ้าจะให้ห้องตรงกับไฟล์นี้
> (Entry → Hall → Barracks → Boss Arena) รันใน Command Bar โหมด **Server** ก่อนเข้า Gate:
> `game.ServerStorage.DevCommands:Invoke("DungeonService", "SetFixedLayouts", true)` (ดู [P5-M4.md](P5-M4.md))

ทำหลังผ่าน [P3b-M2.md](P3b-M2.md) แล้ว

**สิ่งที่เพิ่มมา**

- ในรอบที่มี **2 คนขึ้นไป** ถ้าโดนศัตรูตีจนเลือดจะหมด จะ **ล้ม (Downed)** แทนการตาย:
  เหลือเลือด 1, เดิน/กระโดด/โจมตีไม่ได้, ศัตรูไม่สนใจ, มีป้าย **DOWNED** สีแดงบนหัว
  และกลางจอมีกล่อง `YOU ARE DOWN` นับถอยหลัง **20 วินาที**
- เพื่อนเดินไปใกล้ (ไม่เกิน 6 studs) แล้ว **กด F ค้าง 3 วินาที** (จอย D-pad ซ้าย) เพื่อชุบชีวิต
  ใช้มานา **30% ของมานาสูงสุดของคนชุบ** (มานาสูงสุด 100 → ใช้ 30) ตรวจตอนเริ่มกดและตอนกดครบ
  หักมานาเฉพาะตอนสำเร็จ ถ้าปล่อยก่อนครบไม่เสียอะไร คนที่ฟื้นได้เลือดคืน 30% ของเลือดสูงสุด
- ไม่มีใครช่วยภายใน 20 วินาที → ออกจากรอบเหมือนตาย (คนที่เหลือเล่นต่อ)
- **ทุกคนที่ยังอยู่ในรอบล้มหมด → รอบล้มเหลว**
- เคลียร์ดันเจียนได้ → คนที่ล้มอยู่ลุกขึ้นทันที
- เล่นคนเดียว: เลือดหมด = รอบล้มเหลวเหมือนเดิม

**ทำไมปลอดภัย:** ปุ่มชุบเป็น ProximityPrompt ที่ server รู้เองว่าใครกด และ server **จับเวลาการกดค้างเอง**
(client ที่ข้ามการกดค้างจะถูกปฏิเสธ) ตรวจระยะ, มานา, อยู่รอบเดียวกันไหม ทั้งตอนเริ่มและตอนจบ
และหักมานาเฉพาะเมื่อสำเร็จ สถานะล้มอยู่ที่ server เท่านั้น

## เตรียม

1. Pull และ `rojo serve` + **Connect** เหมือนทุกครั้ง
2. **Test → Clients and Servers → Local Server**, ผู้เล่น **2** → **Start**
   - Output Server: `Init 9/10 ReviveService` และ `Ready: 10 module(s)` (โค้ดล่าสุดตั้งแต่ P3c-M1 เป็น `Init 10/11 ReviveService` และ `Ready: 11 module(s)` เพราะเพิ่ม `BotService`)
   - Output Player: `Init 12/12 ReviveController` และ `Ready: 12 module(s)`
3. ตั้งปาร์ตี้ Player1 + Player2 แล้วเข้าดันเจียนด้วยกัน ([P3b-M2.md](P3b-M2.md) Test 2)
4. เดินไปห้อง Hall (มี Grunt) ทั้งสองคน

ตัวเลขมานาในเช็กลิสต์นี้คิดจากมานาสูงสุด 100 (เลเวล 1) ถ้าเลเวลสูงกว่านั้นค่าชุบจะมากขึ้น เช่น มานาสูงสุด 110 → 33

**คำสั่งช่วยดู** (Command Bar โหมด **Server**):

```lua
for _, p in game.Players:GetPlayers() do local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid") print(p.Name, "Downed", p:GetAttribute("Downed"), "HP", h and h.Health, "Mana", p:GetAttribute("Mana")) end
```

**ทำให้ล้มง่าย ๆ:** ลดเลือดก่อน แล้วไปยืนให้ Grunt ตี (Grunt ตีครั้งละ 15)

```lua
game.Players.Player2.Character.Humanoid.Health = 5
```

> ห้ามใช้ `Health = 0` เพื่อทดสอบการล้ม: แบบนั้นคือตายจริง (ไม่ได้มาจากการโดนศัตรูตี) จึงออกจากรอบทันที

## Test 1: ล้ม

1. ลดเลือด Player2 เหลือ 5 แล้วให้ Grunt ตี Player2
   - [ ] Player2 **ไม่ตาย**: กลางจอขึ้น `YOU ARE DOWN` และ `A teammate can revive you · 20 s` นับลง
   - [ ] Player2 เดินไม่ได้ กระโดดไม่ได้ กดโจมตี/หลบ/สกิลแล้วไม่มีอะไรเกิดขึ้น
   - [ ] มีป้าย **DOWNED** สีแดงเหนือหัว Player2 (ทั้งสองจอเห็น)
   - [ ] Output: `[VOIDRA][Revive] Player2 is down in Dungeon1`
   - [ ] Player1 เห็น `Player2 is down! Hold F near them to revive`
   - [ ] รายชื่อเพื่อนทางซ้ายของ Player1 แสดง `Downed` ที่ Player2
   - [ ] Grunt เลิกตี Player2 แล้วหันไปหา Player1
   - [ ] คำสั่งช่วยดู: Player2 `Downed true HP 1`
   - [ ] จอ Player2 **ไม่มี** ปุ่ม Revive ของตัวเอง

## Test 2: ชุบชีวิต

ต่อจาก Test 1 (ทำภายใน 20 วินาที):

1. Player1 เดินไปข้าง Player2
   - [ ] ขึ้นปุ่ม `Revive (30 mana)` พร้อมชื่อ Player2
2. **ปล่อยก่อนครบ:** กด F ค้างประมาณ 1 วินาทีแล้วปล่อย
   - [ ] Player2 ยังล้มอยู่ และมานาของ Player1 **ไม่ลด**
3. กด F ค้างจนครบ 3 วินาที
   - [ ] Player2 ลุกขึ้น เดินและโจมตีได้อีก เลือดประมาณ 30
   - [ ] Player2 เห็น `Player1 revived you`, Player1 เห็น `You revived Player2`
   - [ ] มานาของ Player1 ลดลง 30
   - [ ] Output: `[VOIDRA][Revive] Player1 revived Player2 in Dungeon1`
   - [ ] ป้าย DOWNED หาย และในรายชื่อเพื่อนกลับมาแสดงเลือด

## Test 3: มานาไม่พอ

1. ทำให้ Player2 ล้มอีกครั้ง (Test 1)
2. Command Bar โหมด Server: `game.Players.Player1:SetAttribute("Mana", 0)`
   แล้วรีบเดินไปหา Player2 (มานาฟื้นวินาทีละ 5 จึงมีเวลาประมาณ 5 วินาที)
   - [ ] ปุ่มขึ้น `Need 30 mana to revive`
   - [ ] กด F ค้าง → ข้อความ `Not enough mana to revive: ... / 30` และ Player2 **ไม่ลุก**
   - [ ] Output: `[VOIDRA][Revive] Refused Player1: LowMana mana=... need=30`
3. รอให้มานาถึง 30 แล้วชุบใหม่ (เดินออกแล้วเข้ามาใหม่ให้ปุ่มขึ้นอีกครั้ง)
   - [ ] ชุบได้ตามปกติ

## Test 4: ไม่มีใครช่วยทัน (หมดเวลา)

1. ทำให้ Player2 ล้ม แล้ว **ไม่ต้องช่วย** รอ 20 วินาที
   - [ ] Player2 เห็น `You were defeated. Your party fights on` แล้วเกิดใหม่ในสนาม
   - [ ] Output: `Player2 bled out in Dungeon1` ตามด้วย `Player2 left Dungeon1: Defeated (1 still in)`
   - [ ] Player1 เห็น `Player2 was defeated` และยังเล่นต่อได้

## Test 5: ล้มหมดทุกคน = รอบล้มเหลว

เริ่มรอบใหม่ด้วย 2 คน แล้วไปห้อง Hall

1. ลดเลือดทั้งสองคนเหลือ 5:

   ```lua
   for _, p in game.Players:GetPlayers() do p.Character.Humanoid.Health = 5 end
   ```

2. ให้ Grunt ตีจนทั้งสองคนล้ม
   - [ ] คนแรกล้มตามปกติ (Test 1)
   - [ ] พอคนที่สองล้ม: Output `Everyone is down in Dungeon..; the run fails` และ `Dungeon.. ended: Failed`
   - [ ] ทั้งสองเห็น `Run failed. You can try again at the Gate` แล้วเกิดใหม่ในสนาม
   - [ ] คำสั่งช่วยดู: ไม่มีใคร `Downed true` เหลืออยู่
   - [ ] คำสั่งช่วยดูของ P3b-M2: `runs 0 enemies 5` (รอประมาณ 7 วินาที)

## Test 6: เล่นคนเดียวเหมือนเดิม

1. ออกจากปาร์ตี้ (Leave party) แล้ว Player1 เข้าดันเจียนคนเดียว ลดเลือดเหลือ 5 ให้ Grunt ตี
   - [ ] **ตายจริง** ไม่ล้ม: `Run failed. You can try again at the Gate` และ `ended: Failed`

## Test 7: กรณีอื่น ๆ

1. **รีเซ็ตตัวตอนล้ม:** Player2 ล้มอยู่ → Esc → **Reset Character**
   - [ ] Player2 ออกจากรอบ (`left Dungeon..: Defeated`) Player1 เล่นต่อ
2. **ออกจากเกมตอนล้ม:** Player2 ล้มอยู่ → ปิดหน้าต่าง Player2
   - [ ] Output: `Player2 left Dungeon..: Disconnected (1 still in)` และไม่มี error สีแดง
3. **ล้มตอนเพื่อนออกไปแล้ว:** 2 คนในรอบ Player2 ล้ม แล้ว Player1 ออกทางประตูสีฟ้า
   - [ ] Player1 ออกได้ จากนั้น Output `Everyone is down in Dungeon..; the run fails`
     (เหลือแต่คนที่ล้ม) และ Player2 เกิดใหม่ในสนาม
4. **เคลียร์ตอนมีคนล้ม** (ถ้าทำได้): ให้ Player2 ล้มในห้องบอสแล้ว Player1 ฆ่าบอสภายใน 20 วินาที
   - [ ] Player2 ลุกขึ้นพร้อมข้อความ `Dungeon cleared: you are back up` และได้รางวัลด้วย

## จดผล

ส่งผลมาพร้อมกับ Output ของหน้าต่าง Server ถ้ามีข้อไหนไม่ผ่าน
