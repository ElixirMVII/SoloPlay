# คู่มือติดตั้งและทดสอบ (M0) สำหรับมือใหม่

ครั้งแรกใช้เวลาประมาณ 30–45 นาที ทำตามทีละขั้น ถ้าติดตรงไหนให้ copy ข้อความ
error ทั้งหมดส่งมาให้ Claude (ดูส่วนที่ 8)

> คู่มือนี้เขียนสำหรับ **Windows** เป็นหลัก ขั้นตอนที่ macOS ต่างออกไปจะมีหมายเหตุ 🍎

---

## ภาพรวม: เราทำงานร่วมกันอย่างไร

```text
Claude เขียนโค้ดในไฟล์ src/ → push ขึ้น GitHub
        │
        ▼
คุณ: GitHub Desktop (Pull) → เปิด rojo serve → Studio กด Connect ใน Rojo
        → กด Play ทดสอบตาม checklist → ส่งผลกลับให้ Claude
```

- **Git / GitHub** เก็บโค้ดทุกเวอร์ชัน ย้อนกลับได้เสมอ
- **Rojo** คัดลอกโค้ดจากไฟล์ในเครื่องเข้า Roblox Studio ให้อัตโนมัติ
- **Roblox Studio** ใช้ทดสอบเกม และเก็บแผนที่ (Part, Terrain)

---

## ส่วนที่ 1: ติดตั้งโปรแกรม (ทำครั้งเดียว)

### 1.1 GitHub Desktop และดาวน์โหลดโปรเจกต์

1. ดาวน์โหลดและติดตั้ง GitHub Desktop จาก <https://desktop.github.com>
2. เปิดโปรแกรม แล้ว **Sign in to GitHub.com** ด้วยบัญชี GitHub ของคุณ
3. เมนู **File → Clone repository…** → แท็บ **GitHub.com** → เลือก
   `ElixirMVII/SoloPlay`
4. **Local path** ให้เลือกโฟลเดอร์ที่ชื่อไม่มีภาษาไทยและไม่อยู่ใน OneDrive
   เช่น `C:\Dev\SoloPlay` แล้วกด **Clone**
5. ⚠️ **เปลี่ยน branch:** ที่แถบด้านบนกด **Current branch** → เลือก
   `claude/new-session-vbv0uq`
   (ถ้าไม่เห็น ให้กด **Fetch origin** ก่อน) งานทั้งหมดอยู่ใน branch นี้ ไม่ใช่ `main`

### 1.2 Rokit (ตัวติดตั้งเครื่องมือ)

Rokit ติดตั้ง Rojo, selene, StyLua และ Lune ให้ตรงเวอร์ชันที่โปรเจกต์กำหนดไว้ใน `rokit.toml`
(Lune ใช้รัน unit test ในโฟลเดอร์ `tests/` ตั้งแต่ M2)

1. กดปุ่ม Start พิมพ์ `PowerShell` แล้วเปิด **Windows PowerShell**
2. วางคำสั่งนี้แล้วกด Enter:

   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```

   คำสั่งนี้ดาวน์โหลดสคริปต์ติดตั้งจาก repository ทางการของ Rokit (`rojo-rbx/rokit`)
   แล้วรันทันที ถ้าไม่อยากรันสคริปต์จากอินเทอร์เน็ต ให้ใช้วิธีสำรอง: ดาวน์โหลด
   `rokit.exe` จาก <https://github.com/rojo-rbx/rokit/releases/latest>
   แล้วดับเบิลคลิกเพื่อติดตั้ง
3. **ปิด PowerShell แล้วเปิดใหม่** (เพื่อให้ Windows รู้จักคำสั่ง `rokit`)
4. พิมพ์ `rokit --version` ต้องเห็นเลขเวอร์ชัน เช่น `rokit 1.x.x`

🍎 macOS: เปิด Terminal แล้วรัน
`curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
แล้วปิด/เปิด Terminal ใหม่

### 1.3 ติดตั้ง Rojo, selene, StyLua และ Lune

1. ใน GitHub Desktop เมนู **Repository → Open in Command Prompt**
   (อาจชื่อ *Open in PowerShell* ขึ้นกับการตั้งค่า; 🍎 *Open in Terminal*)
   หน้าต่างที่เปิดขึ้นจะอยู่ในโฟลเดอร์โปรเจกต์แล้ว
2. รัน:

   ```text
   rokit install
   ```

   ถ้ามีคำถามให้ยืนยันการติดตั้งหรือ trust เครื่องมือ ให้ตอบ `y`
3. ตรวจสอบ:

   ```text
   rojo --version
   ```

   ต้องเห็น `Rojo 7.7.1`

### 1.4 ติดตั้ง Rojo plugin ใน Studio

1. ปิด Roblox Studio ถ้าเปิดอยู่
2. ในหน้าต่างคำสั่งเดิม รัน:

   ```text
   rojo plugin install
   ```

3. เปิด Roblox Studio ใหม่ → จะเห็นปุ่ม **Rojo** ในแท็บ **Plugins**

> 🔒 ติดตั้ง Rojo plugin ด้วยคำสั่งนี้เท่านั้น อย่าค้นหาใน Toolbox เพราะมี plugin
> ปลอมที่ตั้งชื่อเลียนแบบและแฝงโค้ดอันตราย

### 1.5 สร้าง Group และ place สำหรับพัฒนา

เกมนี้ใช้ **Group** (Roblox เรียกว่า Communities) เป็นเจ้าของ experience (GDD §20.1)
เพราะ animation และข้อมูลผู้เล่นผูกกับเจ้าของ experience และให้เพื่อนช่วยทำได้โดยไม่ต้องให้รหัสบัญชี

1. 🔒 **เปิด 2-Step Verification ก่อน:** roblox.com → **Settings → Security → 2-Step Verification**
   (แบบ Authenticator App ปลอดภัยที่สุด) บัญชีนี้จะเป็นเจ้าของ Group ถ้าบัญชีถูกแฮก Group และเกมจะหายไปด้วย
2. **สร้าง Group:** roblox.com → **Communities** → **Create Community**
   - ตั้งชื่อทีมหรือชื่อสตูดิโอ 🔒 ห้ามมีข้อมูลส่วนตัว (ชื่อจริง ที่อยู่ ที่เรียน ที่ทำงาน)
   - จ่าย **100 Robux ครั้งเดียว** (ไม่ใช่รายเดือน) ซื้อ Robux จากเว็บหรือแอป Roblox หรือบัตร Gift Card เท่านั้น
3. Roblox Studio → **New** → เลือก **Baseplate**
4. เมนู **File → Publish to Roblox As…** → **Create new experience**
   - Name: `VOIDRA Dev`
   - Creator: **เลือก Group ของคุณ** (ไม่ใช่บัญชีส่วนตัว)
   - กด **Create**
   - ถ้าเคย publish `VOIDRA Dev` ใต้บัญชีส่วนตัวไปแล้ว ให้ทำข้อนี้ใหม่ใต้ Group แล้วใช้อันใหม่แทน
     (ตอนนี้ยังไม่มีข้อมูลผู้เล่นหรือ animation จึงไม่เสียอะไร)
5. Experience ใหม่จะเป็น **Private** (มีแค่คุณที่เข้าเล่นได้) ให้คงไว้แบบนี้
6. ไม่ต้องเปิด *Allow HTTP Requests* ใน Game Settings
7. ถ้าวันหลังมีเพื่อนมาช่วย ให้เชิญเข้า Group แล้วให้ **Role ที่มีสิทธิ์เท่าที่จำเป็น**
   อย่าให้สิทธิ์เจ้าของ และอย่าบอกรหัสผ่านบัญชีกับใคร
8. ภายหลัง (ก่อนเปิดให้คนเล่นจริง) จะสร้าง experience สำหรับเปิดจริงอีกอันใต้ Group เดียวกัน
   `VOIDRA Dev` ใช้ทดสอบต่อไป (GDD §14.7)

---

## ส่วนที่ 2: เชื่อมต่อ Rojo กับ Studio

1. ในหน้าต่างคำสั่ง (อยู่ในโฟลเดอร์โปรเจกต์) รัน:

   ```text
   rojo serve
   ```

   ต้องเห็นข้อความว่า Rojo กำลังรอการเชื่อมต่อที่ `localhost` port `34872`
   **เปิดหน้าต่างนี้ทิ้งไว้ตลอดเวลาที่ทำงาน**
   (ถ้า Windows Firewall ถาม ให้อนุญาตเฉพาะ Private network)
2. ใน Studio: แท็บ **Plugins → Rojo** → หน้าต่าง Rojo จะเปิดขึ้น → กด **Connect**
3. ถ้า Studio ถามว่าอนุญาตให้ Rojo เชื่อมต่อ localhost หรือไม่ → กด **Allow**
4. ถ้ามีหน้าต่างแสดงรายการเปลี่ยนแปลงให้ยืนยัน → กด **Accept**
5. เปิด **View → Explorer** แล้วตรวจว่ามีของเหล่านี้:

```text
ReplicatedStorage
└─ Shared
   └─ Util
      └─ Loader
Workspace
├─ Overworld        (Hunter Hub, ถนน และ Outskirts — P4-M1; มีโฟลเดอร์ Npcs → Trainer — P6-M1)
└─ TestArena        (สนามทดสอบ อยู่ทางเหนือของ Hub)
ServerScriptService
├─ Bootstrap
├─ ServerConfig
│  ├─ LootConfig
│  └─ MovementConfig  (ค่าระบบตรวจการเคลื่อนที่ — P5-M6)
└─ Services
   ├─ BotService
   ├─ ClassService     (อาชีพ และ Trainer ใน Hub — P6-M1)
   ├─ CombatService
   ├─ CraftingService  (Market: ขายวัตถุดิบเป็น Gold — P5-M1)
   ├─ DevService       (คำสั่งช่วยทดสอบ ใช้ได้เฉพาะใน Studio)
   ├─ DungeonService
   ├─ EnemyService
   ├─ InventoryService
   ├─ MovementService  (ตรวจความเร็วการเคลื่อนที่ และย้ายผู้เล่นโดย server — P5-M6)
   ├─ PartyService
   ├─ PlayerDataService
   ├─ PowerService
   ├─ ProgressionService
   ├─ QuestService
   ├─ RankService
   ├─ ReviveService
   ├─ RewardService
   └─ WorldService
StarterPlayer
└─ StarterPlayerScripts
   ├─ ClientBootstrap
   ├─ Controllers
   │  ├─ AnimationController
   │  ├─ CameraController
   │  ├─ ClassController  (หน้าต่าง Trainer — P6-M1)
   │  ├─ CombatController
   │  ├─ DungeonController
   │  ├─ HudController
   │  ├─ InputController
   │  ├─ InventoryController
   │  ├─ PartyController
   │  ├─ QuestController
   │  ├─ ReviveController
   │  ├─ SettingsController  (หน้าต่าง Settings — P7-M4)
   │  ├─ ShopController
   │  ├─ SoundController  (เสียงสั้น ๆ บนเครื่องผู้เล่น — P7-M5)
   │  ├─ StatsController
   │  ├─ TargetLockController
   │  ├─ TouchControlsController
   │  └─ WorldController
   └─ Hud
      ├─ CorePanel
      ├─ DungeonHud
      ├─ ForgePanel
      ├─ InventoryPanel
      ├─ MarketPanel
      ├─ MenuWindow  (ปุ่มเมนูแถวที่สอง + หน้าต่าง Quests / Settings — P7-M4)
      ├─ PartyList
      ├─ PartyPanel
      ├─ StatsPanel
      ├─ StatusBars
      ├─ TrainerPanel
      └─ Windows
```
(รายการนี้ตรงกับโค้ดล่าสุด ถ้าทดสอบ milestone เก่า บางชื่ออาจยังไม่มีซึ่งปกติ)

> **ตั้งแต่ P4-M1 ผู้เล่นเกิดที่ Hunter Hub** (ลานหินทางใต้ของสนามทดสอบ) ไม่ได้เกิดกลางสนามทดสอบแล้ว
> Test checklist ของ milestone เก่าที่บอกให้ "ยืนในสนาม" ให้เดินขึ้นเหนือจาก Hub ผ่านทางเดินเข้าประตูกำแพงใต้ของสนามก่อน
> (ประมาณ 10 วินาที) ถ้าใน place ยังมี **SpawnLocation** เดิมจาก template Baseplate อยู่กลางสนาม จะลบหรือเก็บไว้ก็ได้
> เพราะ server บังคับให้เกิดที่ `Workspace.Overworld.HubSpawn` อยู่แล้ว

---

## ส่วนที่ 3: Test checklist ของ M0

### Test 1: ลำดับการเริ่มระบบ

1. เปิด **View → Output**
2. กด **Play** (F5)
3. ใน Output ต้องเห็นบรรทัดเหล่านี้ **ตามลำดับนี้** (ตัวเลขเวลาท้ายบรรทัด Ready อาจต่างได้)
   รายการนี้ตรงกับ **โค้ดล่าสุด** ระบบใหม่จะถูกเพิ่มเข้ามาทุก milestone
   และอาจมีบรรทัดอื่นแทรกระหว่างกลาง เช่น `[VOIDRA][Data] ...` หรือ `[VOIDRA][Enemy] Spawned ...` ซึ่งปกติ

```text
[VOIDRA][Server] Init 1/18 PlayerDataService
[VOIDRA][Server] Init 2/18 WorldService
[VOIDRA][Server] Init 3/18 MovementService
[VOIDRA][Server] Init 4/18 EnemyService
[VOIDRA][Server] Init 5/18 ProgressionService
[VOIDRA][Server] Init 6/18 RankService
[VOIDRA][Server] Init 7/18 InventoryService
[VOIDRA][Server] Init 8/18 PowerService
[VOIDRA][Server] Init 9/18 CombatService
[VOIDRA][Server] Init 10/18 PartyService
[VOIDRA][Server] Init 11/18 DungeonService
[VOIDRA][Server] Init 12/18 BotService
[VOIDRA][Server] Init 13/18 ReviveService
[VOIDRA][Server] Init 14/18 ClassService
[VOIDRA][Server] Init 15/18 RewardService
[VOIDRA][Server] Init 16/18 QuestService
[VOIDRA][Server] Init 17/18 CraftingService
[VOIDRA][Server] Init 18/18 DevService
[VOIDRA][Server] Start 1/18 PlayerDataService
[VOIDRA][Server] Start 2/18 WorldService
[VOIDRA][Server] Start 3/18 MovementService
[VOIDRA][Server] Start 4/18 EnemyService
[VOIDRA][Server] Start 5/18 ProgressionService
[VOIDRA][Server] Start 6/18 RankService
[VOIDRA][Server] Start 7/18 InventoryService
[VOIDRA][Server] Start 8/18 PowerService
[VOIDRA][Server] Start 9/18 CombatService
[VOIDRA][Server] Start 10/18 PartyService
[VOIDRA][Server] Start 11/18 DungeonService
[VOIDRA][Server] Start 12/18 BotService
[VOIDRA][Server] Start 13/18 ReviveService
[VOIDRA][Server] Start 14/18 ClassService
[VOIDRA][Server] Start 15/18 RewardService
[VOIDRA][Server] Start 16/18 QuestService
[VOIDRA][Server] Start 17/18 CraftingService
[VOIDRA][Server] Start 18/18 DevService
[VOIDRA][Dev] Studio test commands ready: game.ServerStorage.DevCommands:Invoke("help")
[VOIDRA][Server] Ready: 18 module(s) in 0.000 s
[VOIDRA][Client] Init 1/18 InputController
[VOIDRA][Client] Init 2/18 TouchControlsController
[VOIDRA][Client] Init 3/18 CameraController
[VOIDRA][Client] Init 4/18 TargetLockController
[VOIDRA][Client] Init 5/18 AnimationController
[VOIDRA][Client] Init 6/18 SoundController
[VOIDRA][Client] Init 7/18 CombatController
[VOIDRA][Client] Init 8/18 HudController
[VOIDRA][Client] Init 9/18 WorldController
[VOIDRA][Client] Init 10/18 StatsController
[VOIDRA][Client] Init 11/18 InventoryController
[VOIDRA][Client] Init 12/18 DungeonController
[VOIDRA][Client] Init 13/18 PartyController
[VOIDRA][Client] Init 14/18 ReviveController
[VOIDRA][Client] Init 15/18 QuestController
[VOIDRA][Client] Init 16/18 ShopController
[VOIDRA][Client] Init 17/18 ClassController
[VOIDRA][Client] Init 18/18 SettingsController
[VOIDRA][Client] Start 1/18 InputController
[VOIDRA][Client] Start 2/18 TouchControlsController
[VOIDRA][Client] Start 3/18 CameraController
[VOIDRA][Client] Start 4/18 TargetLockController
[VOIDRA][Client] Start 5/18 AnimationController
[VOIDRA][Client] Start 6/18 SoundController
[VOIDRA][Client] Start 7/18 CombatController
[VOIDRA][Client] Start 8/18 HudController
[VOIDRA][Client] Start 9/18 WorldController
[VOIDRA][Client] Start 10/18 StatsController
[VOIDRA][Client] Start 11/18 InventoryController
[VOIDRA][Client] Start 12/18 DungeonController
[VOIDRA][Client] Start 13/18 PartyController
[VOIDRA][Client] Start 14/18 ReviveController
[VOIDRA][Client] Start 15/18 QuestController
[VOIDRA][Client] Start 16/18 ShopController
[VOIDRA][Client] Start 17/18 ClassController
[VOIDRA][Client] Start 18/18 SettingsController
[VOIDRA][Client] Ready: 18 module(s) in 0.000 s
```

   ถ้าไม่ได้ publish place หรือยังไม่เปิดสิทธิ์ DataStore จะมีบรรทัดสีส้มสองบรรทัด
   `[VOIDRA][Data] DataStore unavailable (...)` และ `[VOIDRA][Data] ... nothing will be saved`
   ซึ่งปกติในตอนนี้ (ดู [tests/P2-M1.md](tests/P2-M1.md))

   คอลัมน์ขวาสุดของแต่ละบรรทัดบอกว่าข้อความมาจากไหน (`Server`, `Client` หรือ `Studio`)
   บรรทัดที่ลงท้ายด้วย `- Studio` มาจากตัว Studio เอง ไม่ใช่โค้ดเกมของเรา เช่น
   `ContentId: rbxassetid://... failed due to: Asset type does not match requested type`
   ข้ามได้ ถ้าไม่แน่ใจให้ส่งมาให้ Claude ดู

4. กด **Stop** (Shift+F5)

### Test 2: แก้โค้ดแล้วย้อนกลับด้วย Git

1. ใน GitHub Desktop: **Repository → Show in Explorer**
2. เปิดไฟล์ `src\server\Services\CombatService.luau` ด้วย Notepad
   (คลิกขวา → Open with → Notepad)
3. หาบรรทัด `function CombatService:Start()` (ใกล้ท้ายไฟล์) แล้วเพิ่มบรรทัด `print` ไว้ใต้บรรทัดนั้นทันที
   ให้หน้าตาเป็นแบบนี้ (บรรทัดอื่นไม่ต้องแตะ):

   ```lua
   function CombatService:Start()
   	print("Hello from CombatService")
   	combatAction.OnServerEvent:Connect(onCombatAction)
   ```

4. Save ไฟล์ → ใน Studio สคริปต์ CombatService จะเปลี่ยนตามเองภายใน 1–2 วินาที
5. กด Play → ต้องเห็น `Hello from CombatService` ใน Output → กด Stop
6. กลับไปที่ GitHub Desktop แท็บ **Changes** จะเห็นไฟล์ที่แก้ →
   คลิกขวาที่ไฟล์ → **Discard changes…** → ยืนยัน
7. Studio จะกลับเป็นโค้ดเดิมเอง → กด Play อีกครั้ง → ข้อความ Hello ต้อง **หายไป**

### Test 3: ตรวจโค้ดด้วย linter

ในหน้าต่างคำสั่ง (เปิดหน้าต่างใหม่ เพราะหน้าต่างเดิมรัน `rojo serve` อยู่):

```text
selene src
stylua --check src tests
```

- `selene` ครั้งแรกจะดาวน์โหลดข้อมูล Roblox API (ต้องต่ออินเทอร์เน็ต)
  ผลที่ถูกต้องคือ `0 errors` และ `0 warnings`
- `stylua --check src tests` ต้องไม่แสดงอะไรเลย ถ้าไม่แสดงอะไรแปลว่าผ่าน
- (ไม่บังคับ) ถ้าเครื่องมี Git Bash ใช้คำสั่งเดียวตรวจทุกอย่างได้ (build, stylua,
  selene และ unit test ทั้งหมด): `bash tools/check.sh` บรรทัดสุดท้ายต้องเป็น
  `== all checks passed`

### Test 4: บันทึก place

**File → Publish to Roblox** (Alt+P) เพื่อเก็บ place ไว้บน Roblox

### ผ่าน M0 เมื่อ

- [ ] Explorer มีของครบตามส่วนที่ 2
- [ ] Output ตรงกับ Test 1 และไม่มีข้อความสีแดง หรือสีส้มที่ขึ้นต้นด้วย `[VOIDRA]` (ยกเว้นสองบรรทัด `[VOIDRA][Data]` ที่บอกว่า DataStore ใช้ไม่ได้)
- [ ] Test 2 แก้และย้อนกลับได้
- [ ] Test 3 ได้ 0 errors, 0 warnings
- [ ] Publish place ได้

---

## ส่วนที่ 4: โค้ดใน M0 ทำอะไร

### Server กับ Client

- **Server** คือเครื่องของ Roblox ที่รันเกม มีเครื่องเดียวต่อหนึ่งห้องเกม
  เป็นผู้ตัดสินทุกอย่างที่สำคัญ เช่น ดาเมจ เลือด ไอเทม
- **Client** คือเครื่องของผู้เล่นแต่ละคน (PC หรือมือถือ) ดูแลการกดปุ่ม
  กล้อง และหน้าจอ UI
- ผู้เล่นโกงได้เฉพาะสิ่งที่อยู่บน client เกมนี้จึงไม่เชื่อสิ่งที่ client ส่งมา
  (GDD §7.5)

### ชนิดของสคริปต์ และชื่อไฟล์

| ไฟล์ลงท้ายด้วย | ใน Studio จะเป็น | ทำงานที่ |
|---|---|---|
| `.server.luau` | **Script** | Server |
| `.client.luau` | **LocalScript** | Client |
| `.luau` | **ModuleScript** (โค้ดที่สคริปต์อื่นเรียกใช้ด้วย `require`) | ที่เดียวกับสคริปต์ที่เรียกใช้ |
| โฟลเดอร์ | **Folder** | – |

### ไฟล์ใน `src/` ไปอยู่ตรงไหนใน Studio

| โฟลเดอร์ในเครื่อง | ใน Studio | ใช้ทำอะไร |
|---|---|---|
| `src/shared/` | `ReplicatedStorage.Shared` | โค้ดที่ทั้ง server และ client ใช้ร่วมกัน |
| `src/server/` | `ServerScriptService` | โค้ดฝั่ง server (ผู้เล่นมองไม่เห็น) |
| `src/client/` | `StarterPlayer.StarterPlayerScripts` | โค้ดฝั่ง client |

### Bootstrap, Loader, Init และ Start

- **Bootstrap** (server) และ **ClientBootstrap** (client) เป็นจุดเริ่มต้นเพียง
  จุดเดียวของแต่ละฝั่ง ทั้งสองไฟล์มีรายชื่อระบบ (service/controller) เรียงตามลำดับ
- **Loader** เริ่มระบบตามรายชื่อนั้น 2 รอบ:
  1. `Init()` ทุกระบบ: เตรียมข้อมูลเริ่มต้น
  2. `Start()` ทุกระบบ: เริ่มทำงานจริง ถึงตอนนี้ทุกระบบพร้อมแล้ว
     จึงเรียกใช้กันได้อย่างปลอดภัย
- ระบบทั้ง 8 ตัวใน M0 ยังเป็น **ตัวเปล่า (placeholder)** แต่ละตัวจะได้โค้ดจริง
  ใน milestone ของมัน ไฟล์บอกไว้ว่าเป็น milestone ไหน
- ถ้ามี ModuleScript อยู่ในโฟลเดอร์แต่ไม่ได้ใส่ในรายชื่อ Loader จะเตือนสีส้มว่า
  ระบบนั้นจะไม่ถูกเริ่ม

### ทำไมฝั่ง client ต้องใช้ `WaitForChild`

ของต่าง ๆ ต้องส่งผ่านอินเทอร์เน็ตจาก server มาที่เครื่องผู้เล่น ตอนที่สคริปต์เริ่มรัน
ของอาจยังมาไม่ครบ `WaitForChild("ชื่อ")` จึงรอจนกว่าของชิ้นนั้นจะมาถึง

---

## ส่วนที่ 5: กฎสำคัญ

1. **อย่าแก้สคริปต์ใน Studio** Rojo คัดลอกจากไฟล์ไป Studio ทางเดียว
   สิ่งที่แก้ใน Studio จะหายเมื่อ sync ครั้งถัดไป และจะไม่ถูกบันทึกลง Git
   ถ้าอยากแก้โค้ด ให้บอก Claude หรือแก้ไฟล์ใน `src/`
2. **อย่าสร้างหรือย้ายของด้วยมือ** ใน `ServerScriptService`,
   `StarterPlayerScripts` และ `ReplicatedStorage.Shared` เพราะ Rojo ดูแล
   ที่เหล่านี้ และอาจลบของที่ไม่มีอยู่ในไฟล์ออก
3. **งานแผนที่** (Part, Terrain และ UI ที่สร้างใน Studio) อยู่ใน place file
   ให้บันทึกด้วย **Publish to Roblox** ไม่ใช่ Git
4. ทำงานบน branch **`claude/new-session-vbv0uq`** เสมอ
5. 🔒 Repository นี้เป็น **public** ห้ามใส่รหัสผ่าน cookie หรือ API key ในไฟล์ใดก็ตาม
6. 🔒 อย่าใส่ Free Model จาก Toolbox ที่มีสคริปต์อยู่ข้างใน และติดตั้งเฉพาะ
   plugin ที่เชื่อถือได้ (GDD §14.6)

---

## ส่วนที่ 6: การทำงานประจำวัน

1. GitHub Desktop → **Fetch origin** → **Pull origin** (รับโค้ดใหม่จาก Claude)
2. **Repository → Open in Command Prompt** → `rojo serve`
3. Studio → **Plugins → Rojo → Connect**
4. ทดสอบตาม checklist ของ milestone นั้น
5. ส่งผลกลับให้ Claude (ส่วนที่ 8)

### Studio หน้าตาใหม่: ปุ่มที่คู่มือทดสอบพูดถึงอยู่ตรงไหน

Studio รุ่นใหม่ (แท็บด้านบนเป็น Home, Avatar, UI, Script, Model, Plugins) ย้ายปุ่มบางอย่าง
คู่มือทดสอบเก่าบางไฟล์ยังเขียนตามหน้าตาเดิม ให้เทียบตามตารางนี้

| คู่มือเขียนว่า | Studio หน้าตาใหม่ |
|---|---|
| **View → Command Bar** | Command Bar อยู่ใต้หน้าต่าง Output (ช่อง *Execute a command…*) |
| Command Bar โหมด **Server** / แท็บ **Test** ปุ่มสลับ **Client/Server** | ระหว่าง Play กดแท็บ **Server** เหนือจอเกม หัวแผงด้านขวาต้องเปลี่ยนเป็น **Explorer / Server** แล้วค่อยวางคำสั่ง กดแท็บ **Client** เพื่อกลับ |
| Command Bar โหมด **Client** | กดแท็บ **Client** เหนือจอเกม (หัวแผงเป็น **Explorer / Client**) |
| แท็บ **Test → Device**, **Test → Clients and Servers** | เมนู **Test** ในแถบเมนูบนสุด (File, Edit, View, Plugins, **Test**, Window, Help) |

ถ้าหาปุ่มไหนไม่เจอ ให้แคปหน้าจอทั้งหน้าต่าง Studio ส่งให้ Claude

---

## ส่วนที่ 7: แก้ปัญหาที่พบบ่อย

| อาการ | วิธีแก้ |
|---|---|
| `rokit` หรือ `rojo` is not recognized | ปิดหน้าต่างคำสั่งแล้วเปิดใหม่ ถ้ายังไม่หายให้ restart เครื่อง |
| `rokit install` ดาวน์โหลดไม่ได้ / แจ้ง rate limit | รอสักครู่แล้วลองใหม่ ถ้ายังไม่ได้ ให้ส่งข้อความ error มา |
| Rojo กด Connect แล้วเชื่อมต่อไม่ได้ | ตรวจว่า `rojo serve` ยังเปิดอยู่และรันในโฟลเดอร์โปรเจกต์ port ต้องเป็น 34872 |
| Rojo แจ้งว่าเวอร์ชัน plugin ไม่ตรง | รัน `rojo plugin install` อีกครั้งแล้วเปิด Studio ใหม่ |
| Output ขึ้น `Missing module` | Rojo ยังไม่ได้ sync ให้กด Connect ใหม่ แล้วตรวจ Explorer ตามส่วนที่ 2 |
| กด Play แล้วไม่มีข้อความ `[VOIDRA]` เลย | ตรวจว่ามี `Bootstrap` ใน ServerScriptService และตัวกรองของ Output ไม่ได้ซ่อนข้อความไว้ |
| มีเส้นใต้สีแดงหรือสีส้มในสคริปต์ (Script Analysis) | ถ่ายภาพหรือ copy ข้อความจาก **View → Script Analysis** ส่งมา |

---

## ส่วนที่ 8: ส่งผลการทดสอบให้ Claude

copy แบบฟอร์มนี้ไปกรอกแล้วส่งมาในแชท:

```text
Milestone: M0
เครื่อง: Windows / macOS
Test 1 (ลำดับการเริ่มระบบ): ผ่าน / ไม่ผ่าน
Test 2 (แก้แล้วย้อนกลับ): ผ่าน / ไม่ผ่าน
Test 3 (selene / stylua): ผลที่ได้ =
Test 4 (Publish): ผ่าน / ไม่ผ่าน
ข้อความใน Output (copy มาทั้งหมด):

ปัญหาอื่น ๆ:
```

> 🔒 ก่อนส่งภาพหน้าจอ ให้ตรวจว่าไม่มีข้อมูลส่วนตัวติดอยู่ในภาพ
