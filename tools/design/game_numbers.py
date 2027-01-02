"""Reads one number from the game's own files, so that a calculator never keeps a copy (#482).

    number("data/enemies/chaser.tres", "notice_range")                    a resource
    number("scripts/player/player.gd", "move_speed")                      an @export var or a const
    number("scenes/player/player.tscn", "base_life", node="Health")       a node, or the id of a sub_resource
    number("data/items/smith.json", "deals.renew.silver")                 a key path; lists by place, from 0

Godot leaves a value out of a .tres or .tscn when it is the script's default. Then the number is read from the
@export line of that script. Whatever is missing, there twice or not a plain number raises BadNumber with the file
and the name; nothing is ever taken as 0.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLAIN = re.compile(r"[-+]?(\d[\d_]*\.?[\d_]*|\.\d[\d_]*)([eE][-+]?\d+)?")
STRING = re.compile(r'"(?:\\.|[^"\\])*"', re.S)


class BadNumber(LookupError):
    """The number is not there, is there twice, or is no number."""


def number(file, name, node=None, root=ROOT):
    """The one number of this name. `node` says whose it is in a scene; give "Parent/Name" when a name is there twice."""
    path = Path(root) / file
    if not path.is_file():
        raise BadNumber(f"{file}: no such file (wanted {name})")
    text = path.read_text(encoding="utf-8")
    if path.suffix == ".json":
        return _from_json(text, file, name)
    if path.suffix == ".gd":
        return _from_script(text, file, name)
    if path.suffix in (".tres", ".tscn"):
        return _from_resource(text, file, name, node, root)
    raise BadNumber(f"{file}: can't read {name} from this kind of file")


def _one(found, file, name):
    if len(found) != 1:
        raise BadNumber(f"{file}: {name} is {'there ' + str(len(found)) + ' times' if found else 'missing'}")
    return found[0]


def _plain(value, file, name):
    value = value.strip()
    if not PLAIN.fullmatch(value):
        raise BadNumber(f"{file}: {name} is not a plain number: {value[:60]}")
    return float(value) if re.search(r"[.eE]", value) else int(value)


def _from_json(text, file, name):
    def no_twins(pairs):
        keys = [k for k, _ in pairs]
        twins = {k for k in keys if keys.count(k) > 1} & set(name.split("."))
        if twins:
            raise BadNumber(f"{file}: {name}: the key {sorted(twins)[0]} is there twice in one place")
        return dict(pairs)

    value = json.loads(text, object_pairs_hook=no_twins)
    for key in name.split("."):
        if isinstance(value, dict) and key in value:
            value = value[key]
        elif isinstance(value, list) and key.isdecimal() and int(key) < len(value):
            value = value[int(key)]
        else:
            raise BadNumber(f"{file}: {name} is missing (no {key})")
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise BadNumber(f"{file}: {name} is not a plain number: {str(value)[:60]}")
    return value


def _from_script(text, file, name):
    """An @export var (its annotation may stand on the line above) or a const of the script itself, not of a class in it."""
    line = rf"^(?:@export\w*(?:\([^\n]*\))?\s+var|const)\s+{re.escape(name)}\s*(?::[^=\n]*)?=([^\n]*)"
    value = _one(re.findall(line, text, re.M), file, name).split("#")[0].strip()
    return _plain(value.removesuffix(":"), file, name)  # a colon at the end opens a setter


def _sections(text):
    """[(header, [(name, value)])] of a .tres or .tscn. A value may run over several lines."""
    out, open_value = [], None
    for line in text.splitlines():
        if open_value is not None:
            open_value += "\n" + line
        elif line.startswith("["):
            out.append((line, []))
            continue
        elif out and (found := re.match(r"([\w/]+) = (.*)", line)):
            key, open_value = found.groups()
        else:
            continue
        rest = STRING.sub("", open_value)
        if '"' not in rest and sum(map(rest.count, "([{")) <= sum(map(rest.count, ")]}")):
            out[-1][1].append((key, open_value))
            open_value = None
    return out


def _from_resource(text, file, name, node, root):
    sections = _sections(text)
    if file.endswith(".tres") and node is None:
        mine = [s for s in sections if s[0].startswith("[resource")]
        whose = name
    elif node is None:
        raise BadNumber(f"{file}: say whose {name} it is, with node=")
    else:
        mine = [s for s in sections if node in _names(s[0])]
        whose = f"{name} of {node}"
    header, values = _one(mine, file, whose)
    found = [v for k, v in values if k == name]
    if found:
        return _plain(_one(found, file, whose), file, whose)
    script = next((v for k, v in values if k == "script"), "") or _attribute(header, "instance")
    used = re.search(r'ExtResource\("([^"]+)"\)', script)
    outside = {_attribute(h, "id"): _attribute(h, "path") for h, _ in sections if h.startswith("[ext_resource")}
    source = outside.get(used[1], "") if used else ""
    if not source.endswith(".gd"):
        raise BadNumber(f"{file}: {whose} is missing, and no script here gives its default")
    try:
        return number(source.removeprefix("res://"), name, root=root)
    except BadNumber as why:
        raise BadNumber(f"{file}: {whose} is missing, and its script gives no default: {why}") from None


def _attribute(header, name):
    found = re.search(rf'\b{name}=(?:"([^"]*)"|(ExtResource\("[^"]+"\)))', header)
    return (found[1] or found[2] or "") if found else ""


def _names(header):
    """What a node or sub_resource may be called: its name, its parent and name, or its id."""
    if header.startswith("[sub_resource"):
        return {_attribute(header, "id")}
    if not header.startswith("[node"):
        return set()
    own, parent = _attribute(header, "name"), _attribute(header, "parent")
    return {own, f"{parent}/{own}"}
