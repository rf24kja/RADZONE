import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(HERE)
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import gen_map_world_content as gwc

OBJ_TYPE_ITEM = 0
OBJ_TYPE_CRITTER = 1
OBJ_TYPE_SCENERY = 2
OBJ_TYPE_MISC = 5


def obj(pid_type, proto_id, tile=0, **extra):
    entry = {"pid": (pid_type << 24) | proto_id, "tile": tile, "file_elevation": 0}
    entry.update(extra)
    return entry


class ContentFromMapTest(unittest.TestCase):
    def test_critter_with_inventory(self):
        result = {"objects": [obj(
            OBJ_TYPE_CRITTER, 20, tile=205, rotation=2,
            inventory=[{"quantity": 1, "item": obj(OBJ_TYPE_ITEM, 7)}])]}
        content = gwc.content_from_map(
            result, item_messages={7: 700}, item_ids={"item_msg_700"}, item_types={7: 3})
        self.assertEqual(len(content["critters"]), 1)
        critter = content["critters"][0]
        # MAP hex tile = tile_y * 200 + tile_x.
        self.assertEqual((critter["x"], critter["y"]), (5, 1))
        self.assertEqual(critter["inventory"][0]["item_id"], "item_msg_700")
        self.assertEqual(critter["inventory"][0]["type"], 3)

    def test_item_msg_id_only_when_known(self):
        result = {"objects": [obj(OBJ_TYPE_ITEM, 41)]}
        known = gwc.content_from_map(
            result, item_messages={41: 4100}, item_ids={"item_msg_4100"})
        self.assertEqual(known["items"][0]["item_id"], "item_msg_4100")
        unknown = gwc.content_from_map(result, item_messages={41: 4100}, item_ids=set())
        self.assertNotIn("item_id", unknown["items"][0])

    def test_exit_grid_resolves_stem(self):
        result = {"objects": [obj(
            OBJ_TYPE_MISC, 16, tile=300,
            exit={"map": 6, "tile": 23895, "elevation": 0, "rotation": 0})]}
        content = gwc.content_from_map(result, map_indexes={6: "denbus1"})
        self.assertEqual(content["exits"][0]["destination_stem"], "denbus1")
        self.assertEqual(content["exits"][0]["destination_tile"], 23895)

    def test_stairs_resolve_stem(self):
        result = {"objects": [obj(
            OBJ_TYPE_SCENERY, 500, tile=400,
            destination_map=2, destination_built_tile=123)]}
        content = gwc.content_from_map(result, map_indexes={2: "denbus2"})
        self.assertEqual(content["exits"][0]["kind"], "stairs")
        self.assertEqual(content["exits"][0]["destination_stem"], "denbus2")
        self.assertEqual(content["exits"][0]["destination_tile"], 123)

    def test_ladder_without_map_stays_on_same_map(self):
        result = {"objects": [obj(OBJ_TYPE_SCENERY, 501, tile=401, destination_built_tile=55)]}
        content = gwc.content_from_map(result, map_stem_name="denbus1")
        self.assertEqual(content["exits"][0]["destination_stem"], "denbus1")
        self.assertEqual(content["exits"][0]["destination_tile"], 55)

    def test_door_is_not_an_exit(self):
        result = {"objects": [obj(OBJ_TYPE_SCENERY, 502, tile=402, open_flags=1)]}
        content = gwc.content_from_map(result)
        self.assertEqual(content["exits"], [])


if __name__ == "__main__":
    unittest.main()
