#!/usr/bin/env python3
"""Generate and sign the bundled 'PaneShift Move.shortcut' helper for Mac App Store sandboxing.

Input JSON expected from Shortcuts Events:
  {"app": "Safari", "x": 0, "y": 30, "w": 960, "h": 969, "ox": 100, "oy": 80, "ow": 800, "oh": 600}

Actions:
  1. Get Dictionary from Shortcut Input
  2. Extract app, x, y, w, h, ox, oy, ow, oh
  3. Find Windows matching App Name == app, Is Visible == true, X Position == ox, Y Position == oy,
     Width == ow, Height == oh (eliminates layer=3 floating overlays & disambiguates multi-window apps)
  4. If an exact match was found, use it; Otherwise fall back to topmost visible window of App Name
  5. Resize Window -> Move Window -> Resize Window (enforces target size on destination monitor)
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
    ns = uuid.UUID("7f3b5f0a-4a51-4e7b-9f1b-50616e655368")
    dict_uuid = str(uuid.uuid5(ns, "dict")).upper()
    app_uuid = str(uuid.uuid5(ns, "app")).upper()
    x_uuid = str(uuid.uuid5(ns, "x")).upper()
    y_uuid = str(uuid.uuid5(ns, "y")).upper()
    w_uuid = str(uuid.uuid5(ns, "w")).upper()
    h_uuid = str(uuid.uuid5(ns, "h")).upper()
    ox_uuid = str(uuid.uuid5(ns, "ox")).upper()
    oy_uuid = str(uuid.uuid5(ns, "oy")).upper()
    ow_uuid = str(uuid.uuid5(ns, "ow")).upper()
    oh_uuid = str(uuid.uuid5(ns, "oh")).upper()
    exact_win_uuid = str(uuid.uuid5(ns, "exact-win")).upper()
    fallback_win_uuid = str(uuid.uuid5(ns, "fallback-win")).upper()
    if_group_uuid = str(uuid.uuid5(ns, "if-group")).upper()
    if_end_uuid = str(uuid.uuid5(ns, "if-end")).upper()

    def get_key(key: str, out_uuid: str) -> dict:
        return {
            "WFWorkflowActionIdentifier": "is.workflow.actions.getvalueforkey",
            "WFWorkflowActionParameters": {
                "UUID": out_uuid,
                "WFDictionaryKey": key,
                "WFInput": action_output(dict_uuid, "Dictionary"),
            },
        }

    def num_filter(prop: str, val_uuid: str) -> dict:
        return {
            "Operator": 4,
            "Property": prop,
            "Removable": True,
            "Values": {
                "Number": action_output(val_uuid, "Dictionary Value", coerce_number=True),
            },
        }

    base_filters = [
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
    ]

    exact_filters = base_filters + [
        num_filter("X Position", ox_uuid),
        num_filter("Y Position", oy_uuid),
        num_filter("Width", ow_uuid),
        num_filter("Height", oh_uuid),
    ]

    def find_windows_action(out_uuid: str, templates: list[dict]) -> dict:
        return {
            "WFWorkflowActionIdentifier": "is.workflow.actions.filter.windows",
            "WFWorkflowActionParameters": {
                "UUID": out_uuid,
                "WFContentItemFilter": {
                    "Value": {
                        "WFActionParameterFilterPrefix": 1,
                        "WFContentPredicateBoundedDate": False,
                        "WFActionParameterFilterTemplates": templates,
                    },
                    "WFSerializationType": "WFContentPredicateTableTemplate",
                },
                "WFContentItemSortProperty": "Window Index",
                "WFContentItemSortOrder": "Smallest First",
                "WFContentItemLimitEnabled": True,
                "WFContentItemLimitNumber": 1,
            },
        }

    resize_action = lambda: {
        "WFWorkflowActionIdentifier": "is.workflow.actions.resizewindow",
        "WFWorkflowActionParameters": {
            "WFWindow": action_output(if_end_uuid, "If Result"),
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
            get_key("ox", ox_uuid),
            get_key("oy", oy_uuid),
            get_key("ow", ow_uuid),
            get_key("oh", oh_uuid),
            find_windows_action(exact_win_uuid, exact_filters),
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
                "WFWorkflowActionParameters": {
                    "GroupingIdentifier": if_group_uuid,
                    "WFCondition": 100,  # Has Any Value
                    "WFControlFlowMode": 0,
                    "WFInput": {
                        "Type": "Variable",
                        "Variable": action_output(exact_win_uuid, "Windows"),
                    },
                },
            },
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.getvariable",
                "WFWorkflowActionParameters": {
                    "WFVariable": action_output(exact_win_uuid, "Windows"),
                },
            },
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
                "WFWorkflowActionParameters": {
                    "GroupingIdentifier": if_group_uuid,
                    "WFControlFlowMode": 1,  # Otherwise
                },
            },
            find_windows_action(fallback_win_uuid, base_filters),
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
                "WFWorkflowActionParameters": {
                    "GroupingIdentifier": if_group_uuid,
                    "UUID": if_end_uuid,
                    "WFControlFlowMode": 2,  # End If
                },
            },
            resize_action(),
            {
                "WFWorkflowActionIdentifier": "is.workflow.actions.movewindow",
                "WFWorkflowActionParameters": {
                    "WFWindow": action_output(if_end_uuid, "If Result"),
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
