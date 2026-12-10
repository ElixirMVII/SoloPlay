# Test checklist: P3a-M4 รางวัลดันเจียน (ให้ครั้งเดียว) และวัสดุที่บันทึกได้

> **ห้องสุ่ม (ตั้งแต่ P5-M4):** ดันเจียน D Rank สุ่มห้องและกลุ่มศัตรูทุกรอบ ถ้าจะให้ห้องตรงกับไฟล์นี้
> (Entry → Hall → Barracks → Boss Arena) รันใน Command Bar โหมด **Server** ก่อนเข้า Gate:
> `game.ServerStorage.DevCommands:Invoke("DungeonService", "SetFixedLayouts", true)` (ดู [P5-M4.md](P5-M4.md))

> **หมายเหตุ (คำสั่งช่วย):** คำสั่ง Command Bar ในไฟล์นี้เรียกผ่าน `game.ServerStorage.DevCommands` แล้ว
> (เดิมใช้ `require(...)` ซึ่งอาจได้สำเนาโมดูลแยก ไม่ถึงเกมที่กำลังรันอยู่) ผลขึ้นใน Output เป็นบรรทัด
> `[VOIDRA][Dev] ...` ดู [DEV_COMMANDS.md](DEV_COMMANDS.md)

ต้องผ่าน [P3a-M3.md](P3a-M3.md) ก่อน (ต้องชนะบอสได้)

**สิ่งที่เพิ่มมา**

- **ชนะดันเจียน (Cleared) = ได้รางวัลทันที** ทุกคนที่ยังอยู่ในรอบ สุ่มแยกกันคนละชุด (GDD §10):

| รางวัล (D Rank, `GrayboxD`) | จำนวน |
|---|---|
| Magic Stone | 2–4 ทุกครั้ง |
| Monster Remains | 1–3 ทุกครั้ง |
| อุปกรณ์ 1 ชิ้น | โอกาส 40%: Training Sword, Cloth Vest (บ่อยกว่า), Hunter Blade, Leather Coat |
| กระเป๋าเต็ม | ได้ Magic Stone เพิ่ม 2 แทนอุปกรณ์ |

- ใต้แถบดันเจียนมีการ์ด **Rewards** บอกของที่ได้ แสดงประมาณ 12 วินาที
- หน้าจอกระเป๋า (Bag, ปุ่ม B) มีบรรทัดใหม่ `Magic Stone N  ·  Monster Remains N`
- วัสดุและรายการรางวัลที่ให้แล้ว **บันทึกลงข้อมูลผู้เล่น** (profile เวอร์ชัน 2)
- **รอบที่ไม่สำเร็จ** (ตาย, ออกก่อนชนะ, หมดเวลา) **ไม่ได้รางวัล** แต่ EXP จากศัตรูที่ฆ่าไปแล้วยังอยู่

**ทำไมปลอดภัย:**

- อัตราดรอปอยู่ใน `ServerScriptService.ServerConfig.LootConfig` ซึ่ง **ไม่ถูกส่งไปที่ client** ผู้เล่นเปิดดูไม่ได้
- ไม่มี RemoteEvent สำหรับขอรางวัล server ให้เองตอนเคลียร์ client ขอเพิ่มไม่ได้
- ทุกรอบมีรหัส GUID ของตัวเอง server เขียน `Run:<GUID>` ลงข้อมูลผู้เล่น **พร้อมกับ** ของรางวัล
  (อยู่ในข้อมูลก้อนเดียวกัน บันทึกพร้อมกันเสมอ) ถ้าเจอรหัสนี้แล้วจะไม่ให้ซ้ำอีก

## เตรียม

เหมือน P3a-M1 (Pull, `rojo serve`, Connect, Play)

- [ ] Output ฝั่ง Server: บรรทัด `Init .../... RewardService` อยู่ในรายการ (จำนวนล่าสุดดู SETUP.md ส่วนที่ 3)
- [ ] Output **ไม่มี** บรรทัด `[VOIDRA][Reward] LootConfig: ...` (ถ้ามี แปลว่าตั้งค่ารางวัลผิด)
- [ ] Explorer: `ServerScriptService → ServerConfig → LootConfig` มีอยู่
- ทางลัด: ลด HP บอสชั่วคราวตามวิธีใน P3a-M3 (`MaxHealth = 70`) จะทดสอบได้เร็วขึ้น **อย่าลืมเปลี่ยนกลับ**

**คำสั่งช่วยดู** (Command Bar สลับเป็น **Server**):

```lua
-- วัสดุของผู้เล่นคนแรก และจำนวนรางวัลที่เคยให้ไปแล้ว
local D = game.ServerStorage.DevCommands
local p = game.Players:GetPlayers()[1]
local profile = D:Invoke("PlayerDataService", "GetProfile", p)
local n = 0
for _ in profile.Grants do n += 1 end
print("Stone", profile.Materials.MagicStone, "Remains", profile.Materials.MonsterRemains, "Grants", n)
```

## Test 1: ชนะดันเจียนแล้วได้รางวัล

1. ดูค่าด้วยคำสั่งช่วยดูก่อนเข้า (ผู้เล่นใหม่: `Stone nil Remains nil Grants 0`)
2. เข้าดันเจียน เคลียร์ทุกห้องและชนะบอส
   - [ ] ข้อความ `Dungeon cleared! Leave through the portal` เหมือนเดิม
   - [ ] ใต้แถบดันเจียนมีการ์ด **Rewards** สีทอง มีบรรทัด `Magic Stone x2`–`x4` และ `Monster Remains x1`–`x3`
         และบางครั้งมีอุปกรณ์ เช่น `Hunter Blade (Uncommon)`
   - [ ] การ์ดหายไปเองประมาณ 12 วินาทีต่อมา
   - [ ] Output: `[VOIDRA][Reward] <ชื่อ> got Magic Stone x3, Monster Remains x2` (ตัวเลขตามที่สุ่มได้)
         ถ้าได้อุปกรณ์จะมี `[VOIDRA][Inventory] <ชื่อ> got Hunter Blade` ด้วย
3. ใช้คำสั่งช่วยดูอีกครั้ง
   - [ ] จำนวนวัสดุเพิ่มตรงกับการ์ด และ `Grants 1`
4. เปิด Bag (ปุ่ม B)
   - [ ] บรรทัดสีฟ้าใต้ `Attack +.. · Defense +..` เป็น `Magic Stone N  ·  Monster Remains N` ตรงกับคำสั่งช่วยดู
     (โค้ดตั้งแต่ P6-M9 มี `Rift Crystal N` ต่อท้าย และ Gold ย้ายขึ้นไปอยู่บรรทัด `Attack +.. · Defense +..`)
   - [ ] ถ้าได้อุปกรณ์ มีชิ้นใหม่ในรายการ และกด Equip ได้ตามปกติ
5. ทำซ้ำ 3–5 รอบ
   - [ ] จำนวนวัสดุสะสมเพิ่มขึ้นทุกรอบ `Grants` เพิ่มรอบละ 1
   - [ ] บางรอบได้อุปกรณ์ บางรอบไม่ได้ (ประมาณ 4 ใน 10 รอบ)

## Test 2: รอบที่ไม่สำเร็จไม่ได้รางวัล

1. เข้าดันเจียน ฆ่า Grunt ห้อง Hall 1 ตัว แล้วกลับไปออกทางประตูห้องแรก (Left)
   - [ ] ไม่มีการ์ด Rewards และไม่มี `[VOIDRA][Reward]` ใน Output
   - [ ] คำสั่งช่วยดู: วัสดุและ `Grants` **เท่าเดิม** (แต่ EXP จาก Grunt ที่ฆ่าได้ยังอยู่)
2. เข้ารอบใหม่ ไปตายในห้องบอส (Failed)
   - [ ] เหมือนข้อ 1: ไม่มีรางวัล วัสดุเท่าเดิม

## Test 3: ให้ซ้ำไม่ได้ (exactly once)

1. เคลียร์ดันเจียนอีกรอบ แล้ว **อย่าเพิ่งออก** (มีเวลา 60 วินาที)
2. Command Bar โหมด **Server** วาง:

```lua
local D = game.ServerStorage.DevCommands
local p = game.Players:GetPlayers()[1]
local run = D:Invoke("DungeonService", "GetRun", p)
print(run.Id, run.RunId, run.State)
D:Invoke("RewardService", "GrantRunRewards", p, run.RunId, run.DungeonId)
```

   - [ ] บรรทัดแรกพิมพ์ `Dungeon.. <GUID ยาว ๆ> Cleared`
   - [ ] บรรทัดที่สองพิมพ์ `[VOIDRA][Dev] RewardService:GrantRunRewards -> AlreadyGranted nil`
   - [ ] Output สีส้ม: `[VOIDRA][Reward] <ชื่อ> already got the reward for run <GUID>; nothing given`
   - [ ] คำสั่งช่วยดู: วัสดุ **ไม่เพิ่ม**, `Grants` ไม่เพิ่ม, ไม่มีการ์ด Rewards ใหม่
3. วางคำสั่งเดิมซ้ำอีก 2–3 ครั้ง → [ ] ผลเหมือนเดิมทุกครั้ง

## Test 4: กระเป๋าเต็ม

1. Command Bar โหมด **Server** ทำให้กระเป๋าเต็ม (วิธีเดียวกับ P2-M4 Test 7):

```lua
local D = game.ServerStorage.DevCommands local p = game.Players:GetPlayers()[1] for i = 1, 60 do D:Invoke("InventoryService", "GrantItem", p, "ClothVest") end
```

2. เคลียร์ดันเจียนหลาย ๆ รอบจนรอบที่สุ่มได้อุปกรณ์ (ประมาณ 4 ใน 10 รอบ)
   - [ ] การ์ด Rewards มีบรรทัด `Bag full: materials instead of an item`
   - [ ] Magic Stone ในการ์ดเพิ่มอีก 2 จากปกติ (ได้ 4–6)
   - [ ] Output: `... (bag full: materials instead of an item)` และจำนวนไอเทมยังเป็น `60 / 60`
3. ล้างกระเป๋าหลังทดสอบ:
   `game.ServerStorage.DevCommands:Invoke("InventoryService", "ClearItems", game.Players:GetPlayers()[1])`

## Test 5: วัสดุถูกบันทึก (ต้องใช้ place ที่ publish แล้ว)

ใช้ place **VOIDRA Dev** ที่ publish และเปิด **Game Settings → Security → Enable Studio Access to API Services**
แล้ว (เหมือน [P2-M6.md](P2-M6.md)) ถ้า Output มี `nothing will be saved` แปลว่ายังไม่ได้บันทึกจริง ข้ามข้อนี้ไปก่อน

1. เคลียร์ดันเจียน 1 รอบ จดจำนวนวัสดุจาก Bag
2. กด Stop แล้ว Play ใหม่
   - [ ] Output: `[VOIDRA][Data] Loaded <ชื่อ>: saved profile ...` และ **ไม่มี** `Repaired ... profile`
   - [ ] Bag: จำนวนวัสดุเท่ากับที่จดไว้
   - [ ] คำสั่งช่วยดู: `Grants` เท่าเดิม (ไม่หาย)
3. **ข้อควรรู้:** หลังทดสอบข้อนี้ ข้อมูลผู้เล่นใน VOIDRA Dev เป็นเวอร์ชัน 2 แล้ว ถ้าย้อนไปเปิดโค้ดเก่า
   (ก่อน P3a-M4) server เก่าจะ **ไม่ยอมโหลด** และให้ rejoin (ตั้งใจไว้ เพื่อไม่ให้โค้ดเก่าเขียนทับข้อมูลใหม่)

## Test 6: สองคน สองรอบ (Test → Clients and Servers, 2 Players)

1. Player1 และ Player2 เข้า Gate คนละรอบ แล้วชนะทั้งคู่
   - [ ] แต่ละคนได้การ์ด Rewards ของตัวเอง ตัวเลขอาจต่างกัน (สุ่มแยกกัน)
   - [ ] Output `[VOIDRA][Reward]` ขึ้นแยกชื่อแต่ละคน
2. Player1 ชนะ แต่ Player2 ตาย → [ ] เฉพาะ Player1 ได้รางวัล

## Test 7: client โกงไม่ได้

Command Bar โหมด **Client** วาง:

```lua
print(game.ServerScriptService:FindFirstChild("ServerConfig"))
print(game.ReplicatedStorage.Remotes:FindFirstChild("RewardRequest"))
```

- [ ] พิมพ์ `nil` ทั้งสองบรรทัด (client มองไม่เห็นตารางดรอป และไม่มี remote ขอรางวัล)

## ส่งผลกลับ

บอกว่าข้อไหนผ่าน/ไม่ผ่าน พร้อม Output (`[VOIDRA][Reward]`, `[VOIDRA][Inventory]`, `[VOIDRA][Data]`)
และความรู้สึก: รางวัลน้อยไป/มากไปไหม, การ์ด Rewards อ่านทันไหม (ปรับได้ที่ `LootConfig.Runs.GrayboxD`)
