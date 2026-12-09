# Test checklist: P3b-M2 ปาร์ตี้เข้าดันเจียนด้วยกัน

> **ห้องสุ่ม (ตั้งแต่ P5-M4):** ดันเจียน D Rank สุ่มห้องและกลุ่มศัตรูทุกรอบ ถ้าจะให้ห้องตรงกับไฟล์นี้
> (Entry → Hall → Barracks → Boss Arena) รันใน Command Bar โหมด **Server** ก่อนเข้า Gate:
> `game.ServerStorage.DevCommands:Invoke("DungeonService", "SetFixedLayouts", true)` (ดู [P5-M4.md](P5-M4.md))

ทำหลังผ่าน [P3b-M1.md](P3b-M1.md) แล้ว

**สิ่งที่เพิ่มมา**

- ถ้าอยู่ในปาร์ตี้ **หัวหน้าเท่านั้น** ที่กด Enter ที่ Gate ได้
- หัวหน้ากด Enter แล้ว สมาชิกที่ยืนห่าง Gate **ไม่เกิน 40 studs** และผ่านเงื่อนไขเดียวกับหัวหน้า
  (มีชีวิต, ข้อมูลโหลดแล้ว, Power ถึง, ไม่ได้อยู่ในรอบอื่น) เข้ารอบเดียวกันหมด
  คนที่ไม่ผ่านจะอยู่ข้างนอกและได้ข้อความบอกเหตุผล
- เข้ากลางรอบไม่ได้ (รอบเปิดแล้วไม่มีใครเพิ่มเข้าไปได้)
- คนที่ตาย / ออกทางประตูสีฟ้า / ออกจากเกม ออกจากรอบคนเดียว คนที่เหลือเล่นต่อ
  รอบจบเมื่อคนสุดท้ายออก (ระบบล้มแล้วชุบชีวิตมาใน P3b-M3)
- ตอนบอสตื่นและปิดทาง เพื่อนที่ยังอยู่นอกห้องบอสจะถูกพาเข้าไปในห้องบอสด้วย
- เคลียร์แล้ว ทุกคนที่ยังอยู่ในรอบได้รางวัลของตัวเอง คนละ 1 ครั้ง

## เตรียม

1. GitHub Desktop → **Fetch origin** → **Pull origin**, แล้ว `rojo serve` และ **Connect** ใน Studio
2. แท็บ **Test** → **Clients and Servers** → **Local Server**, ผู้เล่น **3** → **Start**
3. ตั้งปาร์ตี้: Player1 กด **P** → **Invite** ที่ Player2 และ Player3 → ทั้งสองคนกด **Accept**
   (ดูวิธีใน [P3b-M1.md](P3b-M1.md) Test 2)
4. เดินตัวละครทั้งสามไปยืนใกล้ Gate สีม่วง (X 55, Z 5) หรือใช้ Command Bar โหมด **Server**:

   ```lua
   for i, p in game.Players:GetPlayers() do game.ServerStorage.DevCommands:Invoke("MovementService", "Teleport", p, CFrame.new(45, 5, 5 + i * 4)) end
   ```

   (ตั้งแต่ P5-M6 ย้ายผู้เล่นผ่าน DevCommands ถ้าใช้ `PivotTo` ตรง ๆ ระบบตรวจการเคลื่อนที่จะดึงตัวกลับ)

**คำสั่งช่วยดู** (Command Bar โหมด **Server**):

```lua
-- ใครอยู่ปาร์ตี้ไหน และอยู่ที่ไหน (TestArena = สนาม, DungeonN = ในรอบ)
for _, p in game.Players:GetPlayers() do print(p.Name, p:GetAttribute("PartyId"), p:GetAttribute("ContextId")) end
-- จำนวนรอบที่เปิดอยู่ และศัตรูทั้งหมด (สนามมี 5 ตัวเสมอ)
print("runs", #workspace.Runtime.DungeonSessions:GetChildren(), "enemies", #workspace.Runtime.Enemies:GetChildren())
```

## Test 1: สมาชิกที่ไม่ใช่หัวหน้าเปิด Gate ไม่ได้

1. Player2 กด **F** ค้างที่ Gate
   - [ ] ข้อความ `Only your party leader can open the Gate` และไม่ได้เข้า
   - [ ] Output Server: `[VOIDRA][Dungeon] Refused Player2: NotLeader`

## Test 2: หัวหน้าพาทั้งปาร์ตี้เข้ารอบเดียวกัน

1. ทั้งสามยืนใกล้ Gate → Player1 กด **F** ค้าง
   - [ ] Output: `Player1, Player2, Player3 opened Dungeon1 (GrayboxD, area 1, enemy HP x2.20, damage x1.20)` (ตัวคูณมาใน P3b-M4)
   - [ ] ตามด้วย `Player1 entered Dungeon1`, `Player2 entered Dungeon1`, `Player3 entered Dungeon1`
     (ลำดับอาจสลับกันได้)
   - [ ] ทั้งสามจอเห็นแถบ `D Rank · Graybox Gate` และเห็นตัวละครของกันและกันในห้องแรก
   - [ ] คำสั่งช่วยดู: ทั้งสามคนเป็น `Party1 Dungeon1`
   - [ ] `runs 1` (รอบเดียว ไม่ใช่ 3 รอบ)
2. เดินไปห้อง Hall แล้วช่วยกันตี Grunt
   - [ ] Grunt ไล่ตีได้ทุกคน และทุกคนตี Grunt ได้
   - [ ] `Enemies left` ลดลงพร้อมกันในทุกจอ
   - [ ] ฆ่าครบแล้ว ทุกคนเห็น `The door is open`
   - [ ] รายชื่อเพื่อนทางซ้ายแสดงเลือดของเพื่อนที่โดนตี

## Test 3: คนหนึ่งตาย คนที่เหลือเล่นต่อ

ต่อจาก Test 2:

1. Command Bar โหมด Server: `game.Players.Player3.Character.Humanoid.Health = 0`
   - [ ] Player3 เห็น `You were defeated. Your party fights on` และเกิดใหม่ในสนามประมาณ 5 วินาทีต่อมา
   - [ ] Player1 และ Player2 เห็น `Player3 was defeated`
   - [ ] Output: `Player3 left Dungeon1: Defeated (2 still in)`
   - [ ] แถบรอบของ Player1 และ Player2 ยังอยู่ (รอบไม่จบ) และ `runs 1`
   - [ ] คำสั่งช่วยดู: Player3 เป็น `Party1 TestArena`
2. **เข้ากลางรอบไม่ได้:** Player3 ที่เกิดใหม่เดินไปกด Gate
   - [ ] ได้ `Only your party leader can open the Gate` (ยังอยู่ในปาร์ตี้)
   - [ ] Player3 กด **Leave party** แล้วกด Gate อีกครั้ง → Output `Player3 opened Dungeon2 ...`
     (ได้รอบใหม่ของตัวเอง **ไม่ได้** เข้าไปใน Dungeon1) จากนั้นออกจาก Dungeon2 ทางประตูสีฟ้า

## Test 4: เพื่อนถูกพาเข้าห้องบอส

ต่อจาก Test 3 (Player1 และ Player2 ยังอยู่ใน Dungeon1):

1. เคลียร์ห้องที่เหลือจนประตูห้องบอสเปิด
2. ให้ Player2 **รออยู่ในห้องก่อนห้องบอส** แล้ว Player1 เดินเข้าห้องบอสคนเดียวจนบอสตื่น
   - [ ] ทั้งสองเห็น `The boss awakens! The way back is sealed` และทางเข้าห้องบอสปิด
   - [ ] Player2 ถูกย้ายมายืนในห้องบอส ข้างทางเข้า หันหน้าเข้าห้อง
   - [ ] Output: `Player2 brought into the boss arena of Dungeon1`
   - [ ] Player1 ที่อยู่ในห้องอยู่แล้ว **ไม่ถูกย้าย**

## Test 5: เคลียร์แล้วได้รางวัลคนละครั้ง

ต่อจาก Test 4:

1. ช่วยกันฆ่าบอส
   - [ ] ทั้งสองเห็น `Dungeon cleared! Leave through the portal` และการ์ด Rewards ของตัวเอง
   - [ ] Output มี `[VOIDRA][Reward] Player1 got ...` และ `[VOIDRA][Reward] Player2 got ...` คนละ 1 บรรทัด
   - [ ] **ไม่มี** บรรทัด Reward ของ Player3 (ตายออกไปก่อนเคลียร์)
2. Player1 ออกทางประตูสีฟ้าในห้องบอส
   - [ ] Player1 เห็น `You left the dungeon` กลับมาที่ Gate
   - [ ] Player2 เห็น `Player1 left the dungeon` และยังอยู่ในรอบ
   - [ ] Output: `Player1 left Dungeon1: Left (1 still in)`
3. Player2 ออกทางประตูสีฟ้า (หรือรอ 60 วินาทีให้ Gate ปิด)
   - [ ] Output: `Dungeon1 ended: Left` (หรือ `Closed`)
   - [ ] คำสั่งช่วยดู: `runs 0 enemies 5`

## Test 6: คนที่ไม่ผ่านอยู่ข้างนอก

เริ่ม Test ใหม่ (3 คน) และตั้งปาร์ตี้ 3 คนอีกครั้ง

1. **ไกลเกินไป:** Player1 และ Player2 ยืนที่ Gate ส่วน Player3 อยู่ที่จุดเกิด (ห่างประมาณ 55 studs)
   → Player1 กด Enter
   - [ ] Player3 เห็น `Your party entered without you: you were too far from the Gate`
   - [ ] Player1 เห็น `1 teammate could not come along`
   - [ ] Output: `Player3 stayed behind: TooFar` และ `Player1, Player2 opened Dungeon1 ...`
   - [ ] Player3 ยังอยู่ในสนาม (`Party1 TestArena`)
2. ออกจากรอบ (ทั้งสองคนออกทางประตูสีฟ้า) แล้วยืนที่ Gate ทั้งสามคน
3. **ตายอยู่:** Command Bar โหมด Server: `game.Players.Player2.Character.Humanoid.Health = 0`
   แล้ว Player1 กด Enter ทันที (ภายใน 5 วินาที ก่อน Player2 เกิดใหม่)
   - [ ] Player2 เห็น `Your party entered without you: you were defeated`
   - [ ] Output: `Player2 stayed behind: Dead`
   - [ ] Player1 และ Player3 เข้ารอบได้ตามปกติ
4. ออกจากรอบให้หมด แล้วรอ Player2 เกิดใหม่

## Test 7: ออกจากเกมกลางรอบ

1. ทั้งสามเข้ารอบด้วยกัน แล้วปิดหน้าต่าง Player3 (กด X)
   - [ ] Player1 และ Player2 เห็น `Player3 left the dungeon` และเล่นต่อได้
   - [ ] Output: `Player3 left Dungeon..: Disconnected (2 still in)`
2. ปิดหน้าต่าง Player2
   - [ ] Output: `Player2 left Dungeon..: Disconnected (1 still in)`
3. Player1 ออกทางประตูสีฟ้า
   - [ ] Output: `Dungeon.. ended: Left`
   - [ ] คำสั่งช่วยดู: `runs 0 enemies 5`

## Test 8: เปลี่ยนปาร์ตี้กลางรอบไม่กระทบรอบ

เริ่ม Test ใหม่ (2 คน) ตั้งปาร์ตี้ Player1 + Player2 แล้วเข้ารอบด้วยกัน

1. ในดันเจียน Player1 เปิด Party (P) → **Remove** ที่ Player2
   - [ ] ปาร์ตี้จบ (`The party ended`) แต่ **ทั้งสองยังอยู่ในรอบเดิม** (`nil Dungeon1` ทั้งคู่)
   - [ ] ยังตีศัตรูด้วยกันได้ และเคลียร์แล้วได้รางวัลทั้งสองคน
2. คนที่ไม่อยู่ปาร์ตี้ยังเข้าดันเจียนคนเดียวได้เหมือน Phase 3a
   - [ ] ตายในรอบคนเดียว → `Run failed. You can try again at the Gate` และ `ended: Failed` เหมือนเดิม

## จดผล

ส่งผลมาพร้อมกับ Output ของหน้าต่าง Server ถ้ามีข้อไหนไม่ผ่าน
