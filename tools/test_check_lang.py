import io
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

from check_lang import check


class PhraseTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "lang"

    def write(self, code, entries):
        path = self.root / code / "player-ui.lua"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f'hg.Lang.Add("{code}", {{\n{entries}\n}})', encoding="utf-8")
        return path

    def validate(self, status, *messages):
        output = io.StringIO()
        with redirect_stdout(output), redirect_stderr(output):
            result = check(self.root)
        self.assertEqual(result, status, output.getvalue())
        for message in messages:
            self.assertIn(message, output.getvalue())

    def test_no_files(self):
        self.validate(0)

    def test_comments_quotes_and_formats(self):
        self.write("en", r'''
            -- ["ignored"] = "%u",
            ["player-ui.label"] = "\"%s\" -- %03d (%.1f%%)", // comment
            /* ["x"] = "y" */
        ''')
        self.write("tr", r'''
            --[[ ["ignored"] = "..." ]]
            ['player-ui.label'] = '%s\'nin puanı %03d (%%%.1f)';
        ''')
        self.validate(0)

    def test_missing_file_then_missing_keys_in_both_directions(self):
        self.write("en", '["player-ui.a"] = "A"')
        self.validate(1, "player-ui.lua")
        self.write("tr", '["player-ui.b"] = "B"')
        self.validate(1, "tr/player-ui.lua: missing 'player-ui.a'",
                      "en/player-ui.lua: missing 'player-ui.b'")

    def test_formats(self):
        self.write("en", '["player-ui.score"] = "%s %d %.2f"')
        for value in ("%d %s %.2f", "%s %d", "%s %d %.1f", "%s %%d %.2f"):
            with self.subTest(value=value):
                self.write("tr", f'["player-ui.score"] = "{value}"')
                self.validate(1, "format mismatch")

    def test_invalid_files(self):
        self.write("en", "")
        self.write("tr", '["other.a"] = "A"')
        self.validate(1, "expected prefix")
        self.write("tr", '["player-ui.x"] = "%s", ["player-ui.x"] = "B"')
        self.validate(1, "duplicate key")
        path = self.write("tr", '["player-ui.x"] = variable')
        self.validate(1, "expected a string")
        path.write_bytes(b"\xef\xbb\xbf" + path.read_bytes())
        self.validate(1, "BOM")
        path.write_bytes(b"\xff")
        self.validate(1, "utf-8")
