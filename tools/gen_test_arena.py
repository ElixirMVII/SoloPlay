"""Generate src/world/TestArena.model.json (graybox test arena for Phase 1).

Usage (from the repository root):  python3 tools/gen_test_arena.py src/world/TestArena.model.json
Claude uses this to rebuild the arena; the developer does not need to run it.

The arena sits on the Baseplate template (top surface at y = 0), centred on the
origin so the template's SpawnLocation is inside it. Since P4-M1 the south wall has a
doorway to the Hunter Hub (tools/gen_overworld.py); players spawn in the Hub.
P6-M6: a Shield Brute (south-west corner) and a Rift Caster (south-east corner) stand in
the arena for testing the C Rank enemies before the C Rank dungeon (P6-M7).
P7-M5: a 30-stud TrussPart (ClimbTower, west side) for testing that climbing is not
flagged as flying (MovementService).
"""
import json
import sys

IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

WALL = [0.55, 0.55, 0.58]
WALL_DARK = [0.40, 0.40, 0.44]
OBSTACLE = [0.62, 0.52, 0.40]
PLATFORM = [0.45, 0.55, 0.62]
MARKER_DUMMY = [0.90, 0.75, 0.20]
MARKER_ENEMY = [0.85, 0.25, 0.25]
MARKER_OTHER_CONTEXT = [0.60, 0.35, 0.85]
MARKER_GATE = [0.59, 0.35, 1.0]


def part(name, size, pos, color, class_name="Part", collide=True, transparency=0.0, attributes=None):
    props = {
        "Anchored": True,
        "Locked": True,
        "Size": size,
        "CFrame": {"CFrame": {"position": pos, "orientation": IDENTITY}},
        "Color": color,
        "Material": "SmoothPlastic",
        "TopSurface": "Smooth",
        "BottomSurface": "Smooth",
    }
    if not collide:
        props.update({"CanCollide": False, "CanTouch": False, "CanQuery": False, "CastShadow": False})
    if transparency:
        props["Transparency"] = transparency
    node = {"name": name, "className": class_name, "properties": props}
    if attributes:
        node["attributes"] = attributes
    return node


def folder(name, children):
    return {"name": name, "className": "Folder", "children": children}


HALF = 70  # arena is 140 x 140 studs
H = 14  # wall height
T = 2  # wall thickness
DOOR = 8  # half width of the doorway to the Hub in the south wall (P4-M1)

south_length = HALF + T / 2 - DOOR  # from the corner to the doorway
walls = [
    part("NorthWall", [2 * HALF + T, H, T], [0, H / 2, -HALF], WALL),
    part("SouthWallWest", [south_length, H, T], [-(DOOR + south_length / 2), H / 2, HALF], WALL),
    part("SouthWallEast", [south_length, H, T], [DOOR + south_length / 2, H / 2, HALF], WALL),
    part("EastWall", [T, H, 2 * HALF + T], [HALF, H / 2, 0], WALL),
    part("WestWall", [T, H, 2 * HALF + T], [-HALF, H / 2, 0], WALL),
]

# Corridor along X, 8 studs wide inside, half of it roofed at a low height (camera test).
corridor = [
    part("CorridorWallA", [40, H, T], [40, H / 2, -29], WALL_DARK),
    part("CorridorWallB", [40, H, T], [40, H / 2, -39], WALL_DARK),
    part("CorridorCeiling", [20, 1, 12], [50, 9.5, -34], WALL_DARK),
]

obstacles = [
    part("PillarA", [4, H, 4], [-30, H / 2, -30], WALL),
    part("PillarB", [4, H, 4], [-30, H / 2, 30], WALL),
    part("CrateA", [6, 6, 6], [25, 3, 25], OBSTACLE),
    part("CrateB", [6, 6, 6], [33, 3, 31], OBSTACLE),
    part("CrateC", [6, 6, 6], [27, 3, 38], OBSTACLE),
    part("JumpStep", [8, 2, 8], [0, 1, 40], PLATFORM),
    # A wedge rises toward +Z; the platform continues from its high end.
    part("Ramp", [12, 6, 16], [-45, 3, 10], PLATFORM, class_name="WedgePart"),
    part("RampPlatform", [12, 6, 12], [-45, 3, 24], PLATFORM),
    # P7-M5: climbing test. A TrussPart is always 2 x 2 across.
    part("ClimbTower", [2, 30, 2], [-55, 15, -15], WALL_DARK, class_name="TrussPart"),
]

spawns = [
    part("DummySpawn1", [4, 1, 4], [-8, 0.5, -20], MARKER_DUMMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "TrainingDummy"}),
    part("DummySpawn2", [4, 1, 4], [0, 0.5, -22], MARKER_DUMMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "TrainingDummy"}),
    part("DummySpawn3", [4, 1, 4], [8, 0.5, -20], MARKER_DUMMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "TrainingDummy"}),
    part("EnemySpawn1", [4, 1, 4], [-30, 0.5, -50], MARKER_ENEMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "Grunt"}),
    # P6-M6: the C Rank enemies, in the two south corners: more than their detect range from
    # the doorway, the dummies, the Grunt, the ramp, the corridor and the Gate, so the older
    # tests are not disturbed. The crates can hide a player from the Rift Caster.
    part("ShieldBruteSpawn", [4, 1, 4], [-60, 0.5, 58], MARKER_ENEMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "ShieldBrute"}),
    part("RiftCasterSpawn", [4, 1, 4], [58, 0.5, 58], MARKER_ENEMY, collide=False, transparency=0.6,
         attributes={"EnemyType": "RiftCaster"}),
    # M3 exploit test: a dummy in another context. Players in the TestArena context must never
    # damage it, even when standing next to it (GDD 14.5).
    part("DummySpawnOtherContext", [4, 1, 4], [20, 0.5, -20], MARKER_OTHER_CONTEXT, collide=False,
         transparency=0.6, attributes={"EnemyType": "TrainingDummy", "ContextId": "OtherContext"}),
]

# P3a-M1: the D Rank Gate (DungeonService builds it on this marker). A second D Gate stands in
# the Outskirts since P4-M1; this one stays for the earlier tests.
gates = [
    part("GateD1", [8, 1, 8], [55, 0.5, 5], MARKER_GATE, collide=False, transparency=0.6,
         attributes={"DungeonId": "GrayboxD", "FacingDegrees": 90}),
]

arena = {
    "className": "Folder",
    "children": [
        folder("Walls", walls),
        folder("Corridor", corridor),
        folder("Obstacles", obstacles),
        folder("EnemySpawns", spawns),
        folder("Gates", gates),
    ],
}

with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(arena, f, indent=2)
    f.write("\n")
print("written", sys.argv[1])
