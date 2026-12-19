"""Check the public exchange format independently of the Swift importer."""

import csv
import json
from pathlib import Path

from jsonschema import Draft202012Validator

folder = Path(__file__).resolve().parents[1] / "FilmShelf"
schema = json.loads((folder / "Recipe.schema.json").read_text(encoding="utf-8"))
Draft202012Validator.check_schema(schema)
validator = Draft202012Validator(schema)

example = json.loads((folder / "Example.json").read_text(encoding="utf-8"))
validator.validate(example)
properties = schema["$defs"]["recipe"]["properties"]
recipes = []
with (folder / "Example.csv").open(encoding="utf-8", newline="") as source:
    rows = csv.DictReader(source)
    if rows.fieldnames != list(properties):
        raise ValueError("Example.csv needs one column per schema property in template order")
    for row in rows:
        if None in row or None in row.values():
            raise ValueError(f"Wrong column count on CSV line {rows.line_num}")
        recipe = {}
        for key, value in row.items():
            if value:
                kind = properties[key].get("type")
                recipe[key] = json.loads(value) if kind in ("integer", "number") else value
        recipes.append(recipe)

validator.validate(recipes)
if recipes[0] != example:
    raise ValueError("The first CSV recipe must match Example.json")

for invalid in [{}, [], {"name": "Bad shift", "wbBlue": 10}, {"name": "Bad tone", "shadow": 0.25},
                {"name": "Unknown field", "extra": True}, [example] * 101]:
    if validator.is_valid(invalid):
        raise ValueError(f"Schema accepted invalid input: {str(invalid)[:80]}")
print(f"Recipe schema, JSON example and {len(recipes)} CSV rows passed.")
