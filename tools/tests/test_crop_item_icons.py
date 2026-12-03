"""Synthetic atlas tests. Run from repository root:
python -m unittest discover -s tools/tests -p 'test_*.py'
"""
import tempfile
import unittest
from pathlib import Path

from PIL import Image

from tools.crop_item_icons import crop_icons


class CropIconsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.texture = self.root / "item_icons1.png"
        self.output = self.root / "out"
        image = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
        image.paste((10, 20, 30, 128), (4, 0, 8, 4))
        image.save(self.texture)
        self.part = {
            "partName": {"$value": "test_part"},
            "clippingRectInUVCoords": {"Left": .5, "Top": 0, "Right": 1, "Bottom": .5},
        }
        self.slot = {
            "texture": {"DepotPath": {"$value": r"base\item_icons1.xbm"}},
            "parts": [self.part],
        }
        self.atlas = {"Data": {"RootChunk": {"slots": {"Elements": [self.slot]}}}}

    def crop(self, mapping):
        return crop_icons(self.atlas, self.texture, mapping, self.output)

    def test_crop_preserves_dimensions_and_alpha(self):
        paths = self.crop({"test_item": "test_part"})
        self.assertEqual(paths, [self.output / "test_item.png"])
        with Image.open(paths[0]) as result:
            self.assertEqual(result.size, (4, 4))
            self.assertEqual(result.getpixel((0, 0)), (10, 20, 30, 128))

    def test_missing_part_writes_nothing(self):
        with self.assertRaises(ValueError):
            self.crop({"a": "test_part", "b": "missing"})
        self.assertFalse(self.output.exists())

    def test_duplicate_part_is_rejected(self):
        self.slot["parts"].append(self.part)
        with self.assertRaises(ValueError):
            self.crop({"test_item": "test_part"})
        self.assertFalse(self.output.exists())

    def test_invalid_uv_is_rejected(self):
        self.part["clippingRectInUVCoords"]["Right"] = 1.1
        with self.assertRaises(ValueError):
            self.crop({"test_item": "test_part"})

    def test_invalid_item_id_is_rejected(self):
        with self.assertRaises(ValueError):
            self.crop({"../escape": "test_part"})

    def test_existing_file_is_not_overwritten(self):
        target = self.crop({"test_item": "test_part"})[0]
        original = target.read_bytes()
        with self.assertRaises(FileExistsError):
            self.crop({"test_item": "test_part"})
        self.assertEqual(original, target.read_bytes())

    def test_wrong_texture_is_rejected(self):
        self.slot["texture"]["DepotPath"]["$value"] = "other.xbm"
        with self.assertRaises(ValueError):
            self.crop({"test_item": "test_part"})

    def test_transparent_region_is_rejected(self):
        self.part["clippingRectInUVCoords"].update(Left=0, Right=.5)
        with self.assertRaises(ValueError):
            self.crop({"test_item": "test_part"})


if __name__ == "__main__":
    unittest.main()
