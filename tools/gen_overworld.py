"""Generate src/world/Overworld.model.json (graybox overworld region for Phase 4, P4-M1).

Usage (from the repository root):  python3 tools/gen_overworld.py src/world/Overworld.model.json
Claude uses this to rebuild the region; the developer does not need to run it.

Layout (top view, studs; the Baseplate template's top surface is y = 0):

    Training Ground (Workspace.TestArena)   x -70..70,   z -70..70   doorway in its south wall
    Path                                    x -8..8,     z 71..100
    Hunter Hub (safe zone, spawn)           x -60..60,   z 100..220
    Road                                    x 61..100,   z 152..168
    Outskirts (combat, D and C Rank Gates)  x 100..340,  z 40..280

Walls are at least 8 studs high so players cannot jump out onto the empty baseplate.
Every name here is a placeholder until the story is written (GDD 17.7).

Folders read by the server:
    Areas       invisible boxes; attributes AreaName (shown on the HUD) and Safe (no combat).
                Keep them unrotated: WorldService treats them as axis-aligned boxes.
    EnemySpawns markers like the test arena's (EnemyType, optional FacingDegrees). P4-M6: Rift
                Spitters and Rift Hounds too.
    Gates       markers like the test arena's (DungeonId, FacingDegrees): the Outskirts' D Rank
                Gate and (P6-M7) C Rank Gate, (P4-M3) the Tutorial Gate, (P4-M5) the F Rank trial
                and (P6-M5) the Class Trial in the Hub.
    HubSpawn    the SpawnLocation every player (re)spawns at (WorldService sets RespawnLocation).
    Shops       P5-M1: MarketCounter, the stall in front of the Market; CraftingService puts the
                "Sell materials" prompt on it. P5-M2: ForgeAnvil, in front of the Forge, with the
                "Craft Cores" prompt.
    Npcs        P6-M1: Trainer, a post on the west side of the Hub (between the Forge and the
                Hunter Association); ClassService puts the "Change class" prompt on it.
"""
import json
import sys

IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

HUB_FLOOR = [0.72, 0.70, 0.64]
PATH = [0.62, 0.55, 0.45]
GRASS = [0.38, 0.55, 0.32]
HUB_WALL = [0.80, 0.76, 0.68]
CLIFF = [0.46, 0.41, 0.37]
BUILDING = [0.64, 0.60, 0.54]
ROOF = [0.48, 0.27, 0.22]
ROCK = [0.52, 0.52, 0.54]
TRUNK = [0.42, 0.30, 0.20]
LEAVES = [0.26, 0.46, 0.23]
SPAWN = [0.35, 0.75, 0.55]
ZONE_SAFE = [0.30, 0.90, 0.40]
ZONE_COMBAT = [0.90, 0.40, 0.30]
MARKER_ENEMY = [0.85, 0.25, 0.25]
MARKER_GATE = [0.59, 0.35, 1.0]
COUNTER = [0.55, 0.40, 0.25]
ANVIL = [0.30, 0.30, 0.33]
TRAINER = [0.25, 0.45, 0.75]

FLOOR_T = 0.2  # floor tiles lie on the baseplate; their top is y = 0.2
GROUND = FLOOR_T
FENCE_H = 8
CLIFF_H = 16
WALL_T = 2


def part(name, size, pos, color, class_name="Part", collide=True, transparency=0.0, attributes=None,
         material="SmoothPlastic", shape=None, extra=None):
    props = {
        "Anchored": True,
        "Locked": True,
        "Size": size,
        "CFrame": {"CFrame": {"position": pos, "orientation": IDENTITY}},
        "Color": color,
        "Material": material,
        "TopSurface": "Smooth",
        "BottomSurface": "Smooth",
    }
    if not collide:
        props.update({"CanCollide": False, "CanTouch": False, "CanQuery": False, "CastShadow": False})
    if transparency:
        props["Transparency"] = transparency
    if shape:
        props["Shape"] = shape
    if extra:
        props.update(extra)
    node = {"name": name, "className": class_name, "properties": props}
    if attributes:
        node["attributes"] = attributes
    return node


def folder(name, children):
    return {"name": name, "className": "Folder", "children": children}


def box(name, x0, x1, z0, z1, color, material="SmoothPlastic"):
    """A floor tile covering x0..x1, z0..z1."""
    return part(name, [x1 - x0, FLOOR_T, z1 - z0], [(x0 + x1) / 2, FLOOR_T / 2, (z0 + z1) / 2], color,
                material=material)


def wall_x(name, x0, x1, z, height, color, thickness=WALL_T):
    """A wall along X from x0 to x1 at z."""
    return part(name, [x1 - x0, height, thickness], [(x0 + x1) / 2, GROUND + height / 2, z], color)


def wall_z(name, z0, z1, x, height, color, thickness=WALL_T):
    """A wall along Z from z0 to z1 at x."""
    return part(name, [thickness, height, z1 - z0], [x, GROUND + height / 2, (z0 + z1) / 2], color)


def building(name, cx, cz, sx, sz, height):
    return [
        part(name, [sx, height, sz], [cx, GROUND + height / 2, cz], BUILDING),
        part(name + "Roof", [sx + 2, 2, sz + 2], [cx, GROUND + height + 1, cz], ROOF),
    ]


def tree(name, x, z):
    return [
        part(name + "Trunk", [2, 10, 2], [x, GROUND + 5, z], TRUNK),
        part(name + "Leaves", [9, 9, 9], [x, GROUND + 12, z], LEAVES, shape="Ball"),
    ]


def marker(name, x, z, color, attributes):
    return part(name, [4, 1, 4], [x, GROUND + 0.5, z], color, collide=False, transparency=0.6,
                attributes=attributes)


def zone(name, x0, x1, z0, z1, area_name, safe):
    height = 40
    return part(name, [x1 - x0, height, z1 - z0], [(x0 + x1) / 2, height / 2, (z0 + z1) / 2],
                ZONE_SAFE if safe else ZONE_COMBAT, collide=False, transparency=1,
                attributes={"AreaName": area_name, "Safe": safe})


ground = [
    box("PathFloor", -8, 8, 71, 100, PATH, "Concrete"),
    box("HubFloor", -60, 60, 100, 220, HUB_FLOOR, "Cobblestone"),
    box("RoadFloor", 61, 100, 152, 168, PATH, "Concrete"),
    box("OutskirtsFloor", 100, 340, 40, 280, GRASS, "Grass"),
]

walls = [
    # Path from the Training Ground's doorway to the Hub.
    wall_z("PathWallWest", 71, 100, -9, FENCE_H, HUB_WALL),
    wall_z("PathWallEast", 71, 100, 9, FENCE_H, HUB_WALL),
    # Hub fence: doorway north (x -8..8) and east (z 152..168).
    wall_x("HubWallNorthWest", -61, -8, 100, FENCE_H, HUB_WALL),
    wall_x("HubWallNorthEast", 8, 61, 100, FENCE_H, HUB_WALL),
    wall_x("HubWallSouth", -61, 61, 220, FENCE_H, HUB_WALL),
    wall_z("HubWallWest", 100, 220, -60, FENCE_H, HUB_WALL),
    wall_z("HubWallEastNorth", 100, 152, 60, FENCE_H, HUB_WALL),
    wall_z("HubWallEastSouth", 168, 220, 60, FENCE_H, HUB_WALL),
    # Road from the Hub to the Outskirts.
    wall_x("RoadWallNorth", 61, 100, 151, FENCE_H, HUB_WALL),
    wall_x("RoadWallSouth", 61, 100, 169, FENCE_H, HUB_WALL),
    # Outskirts cliffs: the way in is on the west side (z 152..168).
    wall_z("CliffWestNorth", 40, 152, 100, CLIFF_H, CLIFF, 4),
    wall_z("CliffWestSouth", 168, 280, 100, CLIFF_H, CLIFF, 4),
    wall_z("CliffEast", 38, 282, 340, CLIFF_H, CLIFF, 4),
    wall_x("CliffNorth", 100, 340, 40, CLIFF_H, CLIFF, 4),
    wall_x("CliffSouth", 100, 340, 280, CLIFF_H, CLIFF, 4),
]

# Hub buildings: graybox blocks for now (placeholders; the Hunter Association later holds the
# F Rank trial and quests).
buildings = (
    building("HunterAssociation", -30, 200, 36, 24, 18)
    + building("Market", 35, 200, 24, 16, 12)
    + building("Forge", -42, 130, 16, 16, 10)
    + building("Houses", 42, 125, 14, 14, 10)
)

# Outskirts: cover to fight around, away from the straight way to the Gate.
obstacles = [
    part("RockA", [10, 6, 8], [150, GROUND + 3, 95], ROCK),
    part("RockB", [8, 5, 10], [205, GROUND + 2.5, 70], ROCK, class_name="WedgePart"),
    part("RockC", [12, 8, 10], [215, GROUND + 4, 150], ROCK),
    part("RockD", [6, 4, 6], [280, GROUND + 2, 120], ROCK),
    part("RockE", [10, 7, 12], [190, GROUND + 3.5, 245], ROCK),
    part("RockF", [8, 5, 8], [300, GROUND + 2.5, 190], ROCK),
]
for index, (x, z) in enumerate([(130, 60), (125, 255), (175, 205), (235, 95), (265, 160), (320, 70),
                                (320, 270), (160, 175)]):
    obstacles += tree(f"Tree{index + 1}", x, z)

spawns = [
    # First group, about 70 studs from the way in.
    marker("GruntA1", 170, 130, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    marker("GruntA2", 178, 144, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    # Second group in the middle.
    marker("GruntB1", 240, 200, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    marker("GruntB2", 252, 190, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    marker("GruntB3", 248, 214, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    # Guards on the way to the Gate (40 studs from it, so players coming out are not hit at once).
    marker("GruntC1", 275, 245, MARKER_ENEMY, {"EnemyType": "Grunt", "FacingDegrees": 90}),
    # P4-M6: a Rift Spitter next to RockC, covering the middle group from a distance.
    marker("SpitterB1", 226, 168, MARKER_ENEMY, {"EnemyType": "RiftSpitter", "FacingDegrees": 90}),
    # P4-M6: a Rift Spitter near the Gate guard (over 32 studs from where players come out).
    marker("SpitterC1", 296, 262, MARKER_ENEMY, {"EnemyType": "RiftSpitter", "FacingDegrees": 90}),
    # P4-M6: a pair of Rift Hounds in the open north-east field, away from the way to the Gate.
    marker("HoundA1", 262, 84, MARKER_ENEMY, {"EnemyType": "RiftHound", "FacingDegrees": 90}),
    marker("HoundA2", 274, 96, MARKER_ENEMY, {"EnemyType": "RiftHound", "FacingDegrees": 90}),
]

gates = [
    # The D Rank Gate of the region, at the far end; it faces the way in (-X).
    marker("GateD2", 322, 230, MARKER_GATE, {"DungeonId": "GrayboxD", "FacingDegrees": 90}),
    # P6-M7: the C Rank Gate, on the east side 100 studs north of the D Gate, also facing the way
    # in (-X). Players coming out stand more than 50 studs from the nearest enemy (a Rift
    # Hound), so nothing attacks them at once.
    marker("GateC1", 322, 130, MARKER_GATE, {"DungeonId": "GrayboxC", "FacingDegrees": 90}),
    # P4-M3: the Tutorial Gate in the Hub, between the Hunter Association and the Market,
    # facing the spawn (-Z).
    marker("GateTutorial", 5, 198, MARKER_GATE, {"DungeonId": "Tutorial", "FacingDegrees": 0}),
    # P4-M5: the F Rank trial, in front of the Hunter Association, facing the spawn (-Z).
    marker("GateTrialF", -30, 178, MARKER_GATE, {"DungeonId": "TrialF", "FacingDegrees": 0}),
    # P6-M5: the Class Trial, in the north-west corner of the Hub, facing the Trainer (-Z):
    # 20 studs from the Trainer and 22 from the F Rank trial, so their prompts do not overlap.
    marker("GateTrialClass", -52, 180, MARKER_GATE, {"DungeonId": "TrialClass", "FacingDegrees": 0}),
]
for gate in gates:
    gate["properties"]["Size"] = [8, 1, 8]

# P5-M1: the Market's counter, a stall in front of its door (the building's front is z = 192).
shops = [
    part("MarketCounter", [8, 3, 3], [35, GROUND + 1.5, 188.5], COUNTER, material="WoodPlanks",
         attributes={"Shop": "Market"}),
    # P5-M2: the Forge's anvil, outside its east wall (x = -34), facing the spawn.
    part("ForgeAnvil", [3, 3, 6], [-30, GROUND + 1.5, 130], ANVIL, material="Metal",
         attributes={"Shop": "Forge"}),
]

# P6-M1: the Trainer, a post on the west side of the Hub facing the spawn: change class and
# reset attribute points there (in the safe zone).
npcs = [
    part("Trainer", [3, 7, 3], [-50, GROUND + 3.5, 160], TRAINER, material="SmoothPlastic",
         attributes={"Npc": "Trainer"}),
]

areas = [
    zone("HubArea", -60, 60, 100, 220, "Hunter Hub", True),
    zone("OutskirtsArea", 100, 340, 40, 280, "Outskirts", False),
    zone("TrainingGroundArea", -70, 70, -70, 70, "Training Ground", False),
]

hub_spawn = part("HubSpawn", [6, 1, 6], [0, GROUND + 0.5, 160], SPAWN, class_name="SpawnLocation",
                 extra={"Duration": 0, "Neutral": True})

world = {
    "className": "Folder",
    "children": [
        folder("Ground", ground),
        folder("Walls", walls),
        folder("Buildings", buildings),
        folder("Obstacles", obstacles),
        folder("Areas", areas),
        folder("EnemySpawns", spawns),
        folder("Gates", gates),
        folder("Shops", shops),
        folder("Npcs", npcs),
        hub_spawn,
    ],
}

with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(world, f, indent=2)
    f.write("\n")
print("written", sys.argv[1])
