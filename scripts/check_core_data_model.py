#!/usr/bin/env python3
"""Compare the hand-built Core Data model in PersistenceController.swift with pass.xcdatamodel."""
import re
import sys
import xml.etree.ElementTree as ET

XML = "passKit/pass.xcdatamodeld/pass.xcdatamodel/contents"
SWIFT = "passKit/Controllers/PersistenceController.swift"

TYPES = {"Binary": "binaryDataAttributeType", "Boolean": "booleanAttributeType", "String": "stringAttributeType"}
DEFAULTS = {"Boolean": {"YES": "true", "NO": "false"}}


def expected():
    entity = ET.parse(XML).getroot().find("entity")
    out = {"entity": entity.get("name"), "class": "passKit" + entity.get("representedClassName")}
    props = {}
    for a in entity.findall("attribute"):
        t = a.get("attributeType")
        default = a.get("defaultValueString")
        props[a.get("name")] = (
            "attribute", TYPES[t], a.get("optional") == "YES",
            DEFAULTS[t][default] if default else None,
            a.get("allowsExternalBinaryDataStorage") == "YES",
        )
    for r in entity.findall("relationship"):
        props[r.get("name")] = (
            "relationship", r.get("destinationEntity") == entity.get("name"), r.get("optional") == "YES",
            0, 0 if r.get("toMany") == "YES" else int(r.get("maxCount")),
            r.get("deletionRule"), r.get("inverseName"),
        )
    out["props"] = props
    return out


def actual():
    src = open(SWIFT).read()
    src = src[src.index("#if SWIFT_PACKAGE"):src.index("#else")]
    out = {
        "entity": re.search(r'entity\.name = "(\w+)"', src).group(1),
        "class": re.search(r'managedObjectClassName = "([\w.]+)"', src).group(1),
    }
    props = {}
    external = set(re.findall(r"(\w+)\.allowsExternalBinaryDataStorage = true", src))
    for m in re.finditer(r'(?:let (\w+) = )?attribute\("(\w+)", \.(\w+), optional: (true|false)(?:, defaultValue: (\w+))?\)', src):
        var, name, typ, opt, default = m.groups()
        props[name] = ("attribute", typ, opt == "true", default, var in external)
    for var in re.findall(r"let (\w+) = NSRelationshipDescription\(\)", src):
        def get(field):
            return re.search(rf"{var}\.{field} = (.+)", src).group(1).strip()
        inverse = re.search(rf"{var}\.inverseRelationship = (\w+)", src).group(1)
        inverse_name = re.search(rf"{inverse}\.name = \"(\w+)\"", src).group(1)
        rule = get("deleteRule").lstrip(".").replace("DeleteRule", "")
        props[get("name").strip('"')] = (
            "relationship", get("destinationEntity") == "entity", get("isOptional") == "true",
            int(get("minCount")), int(get("maxCount")), rule.capitalize(), inverse_name,
        )
    out["props"] = props
    return out


e, a = expected(), actual()
if e != a:
    print("MISMATCH")
    for key in ("entity", "class"):
        if e[key] != a[key]:
            print(key, e[key], a[key])
    for name in sorted(set(e["props"]) | set(a["props"])):
        if e["props"].get(name) != a["props"].get(name):
            print(name, "xml:", e["props"].get(name), "swift:", a["props"].get(name))
    sys.exit(1)
print("OK:", len(e["props"]), "properties match")
