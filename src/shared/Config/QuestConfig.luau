--!strict
--[[
	QuestConfig
	Roblox path: ReplicatedStorage.Shared.Config.QuestConfig (ModuleScript)
	File:        src/shared/Config/QuestConfig.luau

	Main quests (GDD §29, P4-M7): a short chain that explains the loop of the first session.
	QuestService (server) checks every step from the player's saved data and gives each quest's
	reward exactly once; the client only shows the text (the quest tracker under the area name).

	A quest is done in order, step by step. Each step's Kind says what the server checks:
	  "Flag"          a one-time profile flag is set (Flag, for example "TutorialDone")
	  "CoreSocketed"  the weapon's Core socket holds a Core
	  "RankAtLeast"   the player's Hunter rank is Rank (a RankConfig.Hunter id) or higher
	  "ClearedGate"   the player has cleared a run of a Gate of this Rank (a RankConfig.Gates key)
	  "LevelAtLeast"  P6-M5: the player's level is Level or higher
	A step that was met once stays done (taking the Core out again does not undo it).

	Ids are saved in profile flags ("QuestStep:<step Id>", "QuestDone:<quest Id>"): never rename
	one, or players who did it get it again. Titles, texts and rewards may change freely.
	Rewards are fixed (not random), so they may live here where the client can read them.
	Names are placeholders until the story is written (GDD §20.2).
	Plain data (no Roblox types), so Lune tests can read it.
]]

export type StepKind = "Flag" | "CoreSocketed" | "RankAtLeast" | "ClearedGate" | "LevelAtLeast"

export type Step = {
	Id: string,
	Text: string, -- shown on the tracker
	Kind: StepKind,
	Flag: string?, -- "Flag"
	Rank: string?, -- "RankAtLeast" (a Hunter rank id), "ClearedGate" (a Gate rank)
	Level: number?, -- "LevelAtLeast" (P6-M5)
}

export type Reward = {
	Exp: number,
	Materials: { [string]: number }?, -- ItemConfig.Materials keys
}

export type Quest = {
	Id: string,
	Title: string,
	Steps: { Step },
	Reward: Reward,
}

local QuestConfig = {}

-- Longest title or step text (the tracker is one line each on a phone).
QuestConfig.MaxTextLength = 64

-- In order: the tracker shows the first quest that is not done.
local main: { Quest } = {
	{
		Id = "FirstSteps",
		Title = "A Hunter's First Steps",
		Steps = {
			{
				Id = "ClearTutorial",
				Text = "Clear the Tutorial Gate in the Hunter Hub",
				Kind = "Flag",
				Flag = "TutorialDone", -- set by RewardService on the first tutorial clear
			},
			{
				Id = "SocketCore",
				Text = "Socket your Monster Core (Bag, then Cores, or V)",
				Kind = "CoreSocketed",
			},
		},
		Reward = { Exp = 60, Materials = { MagicStone = 2 } },
	},
	{
		Id = "ProveYourself",
		Title = "Prove Yourself",
		Steps = {
			{
				Id = "PassTrialF",
				Text = "Pass the F Rank trial at the Hunter Association",
				Kind = "RankAtLeast",
				Rank = "F",
			},
		},
		Reward = { Exp = 100, Materials = { MagicStone = 3 } },
	},
	{
		Id = "IntoTheGate",
		Title = "Into the Gate",
		Steps = {
			{
				Id = "ClearGateD",
				Text = "Clear a D Rank Gate (the Outskirts, east of the Hub)",
				Kind = "ClearedGate",
				Rank = "D",
			},
		},
		Reward = { Exp = 150, Materials = { MagicStone = 4, MonsterRemains = 2 } },
	},
	-- P6-M5 (GDD §17.9): the Class Trial unlocks the Duelist. The Gate itself also needs level
	-- 8 and F Rank (DungeonConfig.Dungeons.TrialClass), so the first step only explains why.
	{
		Id = "ClassTrial",
		Title = "A Class of Your Own",
		Steps = {
			{
				Id = "ReachLevel8",
				Text = "Reach level 8 (clear Gates for EXP)",
				Kind = "LevelAtLeast",
				Level = 8,
			},
			{
				Id = "ClearClassTrial",
				Text = "Clear the Class Trial next to the Trainer in the Hub",
				Kind = "Flag",
				Flag = "ClassTrial:Duelist", -- ClassRules.trialFlag("Duelist"), set by RewardService
			},
		},
		Reward = { Exp = 300, Materials = { MagicStone = 5, MonsterRemains = 3 } },
	},
	-- P6-M9 (GDD §29): the C Rank Gate needs Power only (350), so the step says so. The Rift
	-- Crystal reward is most of a Bastion Core recipe.
	{
		Id = "IntoTheRift",
		Title = "Into the Rift",
		Steps = {
			{
				Id = "ClearGateC",
				Text = "Clear the C Rank Gate (north of the D Gate, 350 Power)",
				Kind = "ClearedGate",
				Rank = "C",
			},
		},
		Reward = { Exp = 600, Materials = { MagicStone = 6, RiftCrystal = 3 } },
	},
}

for _, quest in main do
	for _, step in quest.Steps do
		table.freeze(step)
	end
	table.freeze(quest.Steps)
	if quest.Reward.Materials then
		table.freeze(quest.Reward.Materials)
	end
	table.freeze(quest.Reward)
	table.freeze(quest)
end
QuestConfig.Main = table.freeze(main)

-- How long the HUD shows a message (seconds).
QuestConfig.CompleteMessageSeconds = 6
QuestConfig.NewStepMessageSeconds = 4

return table.freeze(QuestConfig)
