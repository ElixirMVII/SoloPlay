# Test checklist: P3b-M1 ปาร์ตี้ (ชวน, รับ, ออก, เตะ)

ทำหลังผ่าน [P3a-M5.md](P3a-M5.md) แล้ว
milestone นี้มีแค่ระบบปาร์ตี้ ยังไม่พาปาร์ตี้เข้าดันเจียนด้วยกัน (เป็นงานของ P3b-M2)

## เตรียมเครื่อง

1. Rojo: `rojo serve` แล้วกด **Connect** ใน Studio (เหมือนทุกครั้ง)
2. แท็บ **Test** → กลุ่ม **Clients and Servers** → เลือก **Local Server** และจำนวนผู้เล่น **3** → กด **Start**
3. Studio เปิดหน้าต่าง **Server**, **Player1**, **Player2**, **Player3**
   - Output ของแต่ละหน้าต่างแยกกัน บรรทัด `[VOIDRA][Party]` อยู่ในหน้าต่าง **Server**
   - ใน Studio ผู้เล่นทดสอบมี UserId ติดลบ: Player1 = `-1`, Player2 = `-2`, Player3 = `-3`
4. Output ของหน้าต่าง Server ตอนเริ่ม:
   - [ ] มี `Init 7/... PartyService` ในรายการ (จำนวนล่าสุดดู SETUP.md ส่วนที่ 3)
   - [ ] หน้าต่าง Player มี `Init 11/... PartyController` ในรายการ
   - [ ] ไม่มี error สีแดง

**คำสั่งช่วยดู** (Command Bar โหมด **Server**): ใครอยู่ปาร์ตี้ไหน

```lua
for _, p in game.Players:GetPlayers() do print(p.Name, p:GetAttribute("PartyId")) end
```

## Test 1: เปิดหน้าจอ Party

ทำในหน้าต่าง Player1:

1. กด **P** บนคีย์บอร์ด
   - [ ] หน้าต่าง **Party** เปิดกลางจอ มีหัวข้อ **Invites**, **Members**, **Other players**
   - [ ] ใน Other players มี Player2 และ Player3 พร้อมปุ่ม **Invite**
   - [ ] ยังไม่มีปุ่ม **Leave party** (ยังไม่อยู่ปาร์ตี้)
2. กด **P** อีกครั้ง → [ ] หน้าต่างปิด
3. ปุ่ม **Party** ทางขวาของจอ (อยู่เหนือปุ่ม Stats/Bag) → [ ] กดแล้วเปิดและปิดได้เหมือนกัน
4. ถ้ามีจอยเกม: ปุ่ม **L2** → [ ] เปิดและปิดได้ เลือกปุ่มในหน้าต่างด้วย D-pad ได้
5. ถ้าทดสอบแบบจอสัมผัส (Device Emulator): [ ] มีปุ่ม **Party** บนจอ

## Test 2: ชวนและรับ (สร้างปาร์ตี้)

1. Player1 เปิด Party → กด **Invite** ที่ Player2
   - [ ] Player1 เห็นข้อความ `Invite sent to Player2` และปุ่มเปลี่ยนเป็น **Invited**
   - [ ] Player2 เห็นข้อความ `Player1 invites you to a party (open Party to answer)`
   - [ ] ปุ่ม Party ของ Player2 มี **จุดแดงพร้อมเลข 1**
   - [ ] Output Server: `[VOIDRA][Party] Player1 invited Player2`
2. Player2 เปิด Party → ใน Invites มี Player1 → กด **Accept**
   - [ ] Output Server: `Player1 made Party1` ตามด้วย `Player2 joined Party1 (2/4)`
   - [ ] Player1 เห็น `Player2 joined the party` และ Player2 เห็น `You joined Player1's party`
   - [ ] ทั้งสองคนเห็นรายชื่อใน Members: Player1 เป็น **สีทอง** (หัวหน้า)
   - [ ] จุดแดงของ Player2 หายไป
   - [ ] คำสั่งช่วยดู: Player1 และ Player2 มี `Party1`, Player3 เป็น `nil`
3. รายชื่อเพื่อนทางซ้ายของจอ:
   - [ ] Player1 เห็นแถบของ Player2 (ชื่อ + แถบเลือด)
   - [ ] Player2 เห็นแถบของ Player1 มี **★** หน้าชื่อ (หัวหน้า)
   - [ ] ใน Command Bar โหมด Server: `game.Players.Player2.Character.Humanoid.Health = 40` → แถบเลือดของ Player2 ในจอ Player1 ลดลงภายในไม่ถึง 1 วินาที

## Test 3: ปฏิเสธ และคนที่ไม่ใช่หัวหน้าชวนไม่ได้

1. Player2 (สมาชิก ไม่ใช่หัวหน้า) เปิด Party
   - [ ] Player3 ใน Other players **ไม่มีปุ่ม Invite** (ไม่ใช่หัวหน้า)
2. Player1 ชวน Player3 → Player3 กด **Decline**
   - [ ] Player1 เห็นข้อความ `Player3 declined your invite`
   - [ ] ปุ่มที่ Player3 ในจอ Player1 กลับเป็น **Invite**

## Test 4: ปาร์ตี้ 3 คน และหัวหน้าออก

1. Player1 ชวน Player3 → Player3 กด Accept
   - [ ] Output: `Player3 joined Party1 (3/4)`
   - [ ] Player1 และ Player2 เห็น `Player3 joined the party`; Player3 เห็น `You joined Player1's party`
   - [ ] รายชื่อทางซ้ายของแต่ละคนมีเพื่อน 2 คน
2. Player1 (หัวหน้า) กด **Leave party**
   - [ ] Player1 เห็น `You left the party` แถบทางซ้ายหายหมด
   - [ ] Player2 และ Player3 เห็น `Player1 left the party` แวบหนึ่ง แล้วตามด้วย
     `Player2 now leads the party` (คนที่เข้าก่อนได้เป็นหัวหน้า; ข้อความหลังทับข้อความแรก)
   - [ ] Player2 เป็นสีทองใน Members และมีปุ่ม **Remove** ที่ Player3

## Test 5: ปาร์ตี้จบเมื่อเหลือคนเดียว

ต่อจาก Test 4 (Player2 กับ Player3 อยู่ด้วยกัน):

1. Player2 กด **Remove** ที่ Player3
   - [ ] Player3 เห็น `You were removed from the party`
   - [ ] Player2 เห็น `The party ended` (เหลือคนเดียวจึงจบปาร์ตี้)
   - [ ] Output: `Player2 removed Player3 from Party1` และ `Party1 ended`
   - [ ] คำสั่งช่วยดู: ทุกคนเป็น `nil`
2. สร้างปาร์ตี้ใหม่ (Player1 ชวน Player2 แล้วรับ)
   - [ ] ชื่อเป็น `Party2` (เลขเพิ่มทีละ 1)
3. ปิดหน้าต่าง Player2 (กด X)
   - [ ] Player1 เห็น `The party ended` แถบทางซ้ายหายไป ไม่มี error
   - [ ] Output: `Party2 ended`

## Test 6: ขีดจำกัดคำเชิญ

เริ่ม Test ใหม่ด้วยผู้เล่น **3** คน (กด Stop แล้ว Start ใหม่):

1. Player1 ชวน Player2 แล้ว **ไม่ต้องตอบ** รอ 60 วินาที
   - [ ] หลังประมาณ 60 วินาที คำเชิญหายจากจอ Player2 และจุดแดงหายไป
   - [ ] ปุ่มในจอ Player1 กลับเป็น **Invite**
2. Player3 ชวน Player2 แล้วปิดหน้าต่าง Player3 (กด X) ก่อน Player2 ตอบ
   - [ ] คำเชิญของ Player3 หายจากจอ Player2 ภายในไม่ถึง 1 วินาที
3. ชวนซ้ำ: ใน Command Bar โหมด **Client** ของ Player1 (ส่งตรงไปที่ remote):

   ```lua
   game.ReplicatedStorage.Remotes.PartyRequest:FireServer("Invite", -2)
   ```

   - [ ] ได้ข้อความ `Invite sent to Player2`
   - [ ] ส่งคำสั่งเดิมซ้ำอีกครั้ง → ได้ข้อความเดิม และ Player2 ยังมีคำเชิญจาก Player1 แค่ใบเดียว
     (ต่อเวลาใบเดิม ไม่นับเป็นใบใหม่)
   - ขีดจำกัด 3 ใบต้องใช้ผู้เล่น 5 คน (ข้ามได้ ตัวกฎมี unit test แล้ว)

## Test 7: ส่งค่าแปลก ๆ (โกงจาก Client)

เริ่ม Test ใหม่ (3 คน) ให้ Player1 กับ Player2 อยู่ปาร์ตี้เดียวกัน และ Player3 **ไม่อยู่ปาร์ตี้**
แล้วใช้ Command Bar โหมด **Client** ของ Player3 วางคำสั่งทีละบรรทัด **เว้นประมาณ 1 วินาที**
ระหว่างคำสั่ง (เหตุผลเดิมถูกบันทึกได้ไม่เกินวินาทีละครั้ง)

ในตาราง `PR` ย่อมาจาก `game.ReplicatedStorage.Remotes.PartyRequest` ให้พิมพ์เต็มเสมอ เช่น
`game.ReplicatedStorage.Remotes.PartyRequest:FireServer()` (Command Bar ไม่จำตัวแปรข้ามคำสั่ง)

| # | ทำอะไร | คำสั่ง (แทน PR ด้วยชื่อเต็ม) | Output Server (`Refused Player3: ...`) |
|---|---|---|---|
| 7.1 | ไม่ส่งอะไรเลย | `PR:FireServer()` | `BadArgCount` |
| 7.2 | action ไม่มีจริง | `PR:FireServer("MakeLeader", -3)` | `UnknownAction action="MakeLeader"` |
| 7.3 | userId เป็นข้อความ | `PR:FireServer("Kick", "Player1")` | `BadValue action=Kick ...` |
| 7.4 | userId เป็น NaN | `PR:FireServer("Invite", 0/0)` | `BadValue action=Invite ...` |
| 7.5 | userId มีทศนิยม | `PR:FireServer("Accept", 1.5)` | `BadValue action=Accept ...` |
| 7.6 | Leave มีค่าแถม | `PR:FireServer("Leave", 1)` | `BadArgCount action=Leave` |
| 7.7 | เตะคนอื่นทั้งที่ไม่ใช่หัวหน้า | `PR:FireServer("Kick", -1)` | `NotLeader kick=-1` |
| 7.8 | รับคำเชิญที่ไม่มี | `PR:FireServer("Accept", -1)` | `NoInvite from=-1` |
| 7.9 | ชวนตัวเอง | `PR:FireServer("Invite", -3)` | `Self invite=-3` |
| 7.10 | ชวนคนที่ไม่มีอยู่ | `PR:FireServer("Invite", 999999)` | `TargetGone invite=999999` |
| 7.11 | ส่งรัว | `for i = 1, 50 do PR:FireServer("Sync") end` | `RateLimited` (บรรทัดเดียวต่อวินาที) |

- [ ] ทุกข้อ: ไม่มี error สีแดง และปาร์ตี้ของคนอื่นไม่เปลี่ยน (ดูด้วยคำสั่งช่วยดู)
- [ ] ข้อ 7.7–7.10: Player3 เห็นข้อความปฏิเสธบนจอ เช่น `Only the party leader can do that`
- [ ] ข้อความ Refused แต่ละแบบขึ้นไม่เกิน 1 บรรทัดต่อวินาที แม้กดซ้ำเร็ว ๆ

**Attribute PartyId ตั้งเองไม่ได้:** Command Bar โหมด Client ของ Player3:
`game.Players.LocalPlayer:SetAttribute("PartyId", "Party1")`

- [ ] คำสั่งช่วยดู (โหมด Server) ยังเห็น Player3 เป็นค่าเดิม (การตั้งค่าฝั่ง Client ไม่ส่งไปที่ Server)

## Test 8: ปาร์ตี้เต็ม (ถ้าเครื่องไหว)

ต้องใช้ผู้เล่น **5** คน (เครื่องช้ามาก ข้ามได้ ตัวกฎมี unit test แล้ว)

1. Player1 ชวน Player2–4 และรับครบ → `Party1 (4/4)`
   - [ ] ปุ่มที่ Player5 ในจอ Player1 ไม่มี Invite
   - [ ] Command Bar Client ของ Player1:
     `game.ReplicatedStorage.Remotes.PartyRequest:FireServer("Invite", -5)` → `Refused Player1: Full invite=-5`

## จดผล

ส่งผลมาพร้อมกับ Output ของหน้าต่าง Server ถ้ามีข้อไหนไม่ผ่าน
