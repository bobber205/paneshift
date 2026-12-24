#!/usr/bin/env python3
"""Generate and sign the bundled 'PaneShift Move.shortcut' helper for Mac App Store sandboxing.

Input JSON expected from Shortcuts Events:
  {"app": "Safari", "x": 0, "y": 30, "w": 960, "h": 969}

Actions:
  1. Get Dictionary from Shortcut Input
  2. Extract app, x, y, w, h
  3. Find Windows where App Name == app and Is Visible == true, sorted by Window Index ascending (limit 1)
  4. Resize Window to Dimensions (w x h)
  5. Move Window to Coordinates (x, y)
  6. Resize Window to Dimensions (w x h) (second pass enforces target size on destination monitor)
"""
from __future__ import annotations

import plistlib
import subprocess
import tempfile
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "Resources" / "PaneShift Move.shortcut"


def action_output(output_uuid: str, output_name: str, coerce_number: bool = False) -> dict:
    val: dict = {
        "OutputName": output_name,
        "OutputUUID": output_uuid,
        "Type": "ActionOutput",
    }
    if coerce_number:
        val["Aggrandizements"] = [
            {
                "CoercionItemClass": "WFNumberContentItem",
                "Type": "WFCoercionVariableAggrandizement",
            }
        ]
    return {
        "Value": val,
        "WFSerializationType": "WFTextTokenAttachment",
    }


def token_string(output_uuid: str, output_name: str) -> dict:
    return {
        "Value": {
            "attachmentsByRange": {
                "{0, 1}": {
                    "OutputName": output_name,
                    "OutputUUID": output_uuid,
                    "Type": "ActionOutput",
                }
            },
            "string": "\ufffc",
        },
        "WFSerializationType": "WFTextTokenString",
    }


def build_shortcut_dict() -> dict:
    # Deterministic UUIDs so regenerated shortcut files stay cleanly diffable
    ns = uuid.UUID("7f3b5f0a-4a51-4e7b-9f1b-50616e655368")
    dict_uuid = str(uuid.uuid5(ns, "dict")).upper()
    app_uuid = str(uuid.uuid5(ns, "app")).upper()
    x_uuid = str(uuid.uuid5(ns, "x")).upper()
    y_uuid = str(uuid.uuid5(ns, "y")).upper()
    w_uuid = str(uuid.uuid5(ns, "w")).upper()
    h_uuid = str(uuid.uuid5(ns, "h")).upper()
    win_uuid = str(uuid.uuid5(ns, "win")).upper()

    def get_key(key: str, out_uuid: str) -> dict:
        return {
            "WFWorkflowActionIdentifier": "is.workflow.actions.getvalueforkey",
            "WFWorkflowActionParameters": {
                "UUID": out_uuid,
                "WFDictionaryKey": key,
                "WFInput": action_output(dict_uuid, "Dictionary"),
            },
        }

    resize_action = lambda: {
        "WFWorkflowActionIdentifier": "is.workflow.actions.resizewindow",
        "WFWorkflowActionParameters": {
            "WFWindow": action_output(win_uuid, "Windows"),
            "WFConfiguration": "Dimensions",
            "WFWidth": action_output(w_uuid, "Dictionary Value", coerce_number=True),
            "WFHeight": action_output(h_uuid, "Dictionary Value", coerce_number=True),
            "WFBringToFront": False,
        },
    }

    return {
        "WFWorkflowMinimumClientVersion": 1113,
        "WFWorkflowMinimumClientVersionString": "1113",
        "WFWorkflowClientVersion": "2605.0.5",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": True,
        "WFWorkflowIcon": {
            "WFWorkflowIconStartColor": 4274264319,  # Cobalt blue
            "WFWorkflowIconGlyphNumber": 59771,
        },
        "WFWorkflowImportQuestions": [],
        "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowTypes": [],
        "WFWorkflowActions": [
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.detect.dictionary",
                "WFWorkflowActionParameters": {
                    "UUID": dict_uuid,
                    "WFInput": {
                        "Value": {"Type": "ExtensionInput"},
                        "WFSerializationType": "WFTextTokenAttachment",
                    },
                },
            },
            get_key("app", app_uuid),
            get_key("x", x_uuid),
            get_key("y", y_uuid),
            get_key("w", w_uuid),
            get_key("h", h_uuid),
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.filter.windows",
                "WFWorkflowActionParameters": {
                    "UUID": win_uuid,
                    "WFContentItemFilter": {
                        "Value": {
                            "WFActionParameterFilterPrefix": 1,
                            "WFContentPredicateBoundedDate": False,
                            "WFActionParameterFilterTemplates": [
                                {
                                    "Operator": 4,
                                    "Property": "App Name",
                                    "Removable": True,
                                    "Values": {
                                        "String": token_string(app_uuid, "Dictionary Value"),
                                    },
                                },
                                {
                                    "Operator": 4,
                                    "Property": "Is Visible",
                                    "Removable": True,
                                    "Values": {
                                        "Bool": True,
                                    },
                                },
                            ],
                        },
                        "WFSerializationType": "WFContentPredicateTableTemplate",
                    },
                    "WFContentItemSortProperty": "Window Index",
                    "WFContentItemSortOrder": "Smallest First",
                    "WFContentItemLimitEnabled": True,
                    "WFContentItemLimitNumber": 1,
                },
            },
            resize_action(),
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.movewindow",
                "WFWorkflowActionParameters": {
                    "WFWindow": action_output(win_uuid, "Windows"),
                    "WFPosition": "Coordinates",
                    "WFXCoordinate": action_output(x_uuid, "Dictionary Value", coerce_number=True),
                    "WFYCoordinate": action_output(y_uuid, "Dictionary Value", coerce_number=True),
                    "WFBringToFront": False,
                },
            },
            resize_action(),
        ],
    }


def main() -> None:
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        unsigned = Path(tmp) / "PaneShift-Move-unsigned.shortcut"
        with open(unsigned, "wb") as f:
            plistlib.dump(build_shortcut_dict(), f, fmt=plistlib.FMT_BINARY)
        subprocess.run(
            ["shortcuts", "sign", "--mode", "anyone", "--input", str(unsigned), "--output", str(OUTPUT)],
            check=True,
        )
    print(f"Generated signed helper shortcut: {OUTPUT} ({OUTPUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
