#!/usr/bin/env python3
"""Build once and capture EN + RU raw App Store screenshots on iPhone 6.9\" and iPad 13\" Simulators."""

from __future__ import annotations

import json
import os
import plistlib
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

PROJECT = Path("/Users/borisserzhanovich/projects/Yoga1/Yoga1.xcodeproj")
SCHEME = "Yoga1"
BUNDLE_ID = "com.borisdev.Yoga"
DERIVED_DATA = Path("/tmp/Yoga1ScreenshotsDD")
RAW_ROOT = Path(
    "/Users/borisserzhanovich/.gemini/antigravity/brain/d6901542-9d12-42b0-8b97-9ba13e5681fb/scratch/raw"
)

DEVICES = {
    "iphone-6.9": "656CBD22-C2E3-46A7-B25A-A0D9B4A6473A",  # iPhone 17 Pro Max (1320x2868)
    "ipad-13": "6AAE33E1-9856-4118-949E-1C15F1ACB8EB",     # iPad Pro 13-inch (M5) (2064x2752)
}

APPLE_EPOCH_OFFSET = 978307200.0  # Seconds between 1970-01-01 and 2001-01-01

ENV = dict(os.environ)
ENV["DEVELOPER_DIR"] = "/Applications/Xcode.app/Contents/Developer"
ENV["PATH"] = "/Applications/Xcode.app/Contents/Developer/usr/bin:" + ENV.get("PATH", "")


def run(cmd: list[str], check: bool = True, env: dict[str, str] | None = None) -> subprocess.CompletedProcess:
    print("+", " ".join(cmd), flush=True)
    return subprocess.run(cmd, env=env or ENV, check=check, text=True)


def apple_ref_time(unix_ts: float) -> float:
    return unix_ts - APPLE_EPOCH_OFFSET


def make_seed_plist(lang: str, mode: str) -> Path:
    now = time.time()
    # 12 varied sessions spread across the past 7 days so Weekly Activity & Body Heatmap look rich.
    session_specs = [
        (0, 18, "downward_dog", ["downward_dog", "cobra", "bridge", "vrksasana"], 0.95),
        (0, 14, "warrior_ii", ["warrior_i", "warrior_ii", "triangle"], 0.93),
        (1, 20, "pigeon", ["cat_cow", "pigeon", "seated_twist", "balasana"], 0.94),
        (2, 16, "cobra", ["cat_cow", "cobra", "downward_dog"], 0.91),
        (3, 24, "vrksasana", ["tadasana", "vrksasana", "warrior_i", "boat"], 0.96),
        (4, 15, "bridge", ["bridge", "corpse", "balasana"], 0.92),
        (5, 22, "plank", ["plank", "boat", "utkatasana", "warrior_ii"], 0.90),
        (6, 18, "seated_forward_bend", ["seated_forward_bend", "camel", "corpse"], 0.94),
    ]
    sessions = []
    for days_ago, mins, primary, keys, acc in session_specs:
        ts = apple_ref_time(now - days_ago * 86400 - 3600)
        sessions.append({
            "id": str(uuid.uuid4()).upper(),
            "date": ts,
            "durationMinutes": mins,
            "poseKey": primary,
            "poseKeys": keys,
            "accuracy": acc,
        })

    if lang == "ru":
        display_name = "Майя"
        journal_texts = [
            "Утренний поток мягко раскрыл плечи и спину, дыхание стало ровным.",
            "Десять минут в Саду перед сном полностью сняли напряжение дня.",
            "В позе Дерева сегодня поймала идеальный баланс и 96% точности.",
        ]
    else:
        display_name = "Maya"
        journal_texts = [
            "Morning flow opened my shoulders and eased lower-back stiffness.",
            "Ten quiet minutes in the Sanctuary before sleep settled my mind.",
            "Held Tree of Life with steady breath and 96% alignment today.",
        ]

    journal_entries = [
        {
            "id": str(uuid.uuid4()).upper(),
            "date": apple_ref_time(now - idx * 86400 - 7200),
            "text": txt,
        }
        for idx, txt in enumerate(journal_texts)
    ]

    snapshot = {
        "hasCompletedOnboarding": True,
        "earnedAchievements": [
            "achievement.first_step",
            "achievement.streak_7",
            "achievement.streak_14",
            "achievement.early_yogi",
            "achievement.minutes_60",
            "achievement.minutes_300",
            "achievement.mastery_5",
            "achievement.mastery_10",
            "achievement.ai_precision_90",
            "achievement.zen",
            "achievement.breath_guru",
            "achievement.sanctuary_grove",
            "achievement.sanctuary_eternal",
        ],
        "completedMinutes": 345,
        "streakDays": 14,
        "lastSessionDate": apple_ref_time(now - 3600),
        "moodKey": "mood.calm",
        "journalEntries": journal_entries,
        "sessions": sessions,
        "totalXP": 2150,  # Unlocks Stage 6: Eternal Sanctuary
        "lastSessionScore": 96,
        "onboardingLevelKey": "onb.level.intermediate",
        "onboardingGoalKey": "onb.goal.flexibility",
        "focusAreaKeys": ["onb.focus.back", "onb.focus.hips", "onb.focus.stress"],
        "weeklyTargetDays": 5,
        "preferredTimeKey": "onb.time.morning",
        "sessionLengthMinutes": 15,
        "displayName": display_name,
        "avatarPresetIndex": 0,
        "completedQuestKeys": ["quest_consistency", "quest_mobility"],
    }

    plist_data = {
        "hasCompletedOnboarding": True,
        "yoga_completed_spotlight_tour_v1": True,
        "yoga_selected_language_v1": lang,
        "yoga.theme.appearanceMode": mode,
        "yoga_app_state_v2": json.dumps(snapshot, ensure_ascii=False).encode("utf-8"),
        "AppleLanguages": [lang],
    }

    tmp = Path(tempfile.gettempdir()) / f"yoga_seed_{lang}_{mode}.plist"
    with open(tmp, "wb") as f:
        plistlib.dump(plist_data, f)
    return tmp


def boot_and_prepare_simulator(udid: str) -> None:
    run(["xcrun", "simctl", "boot", udid], check=False)
    run(["xcrun", "simctl", "bootstatus", udid, "-b"])
    run([
        "xcrun", "simctl", "status_bar", udid, "override",
        "--time", "9:41",
        "--dataNetwork", "wifi",
        "--wifiMode", "active",
        "--wifiBars", "3",
        "--cellularMode", "active",
        "--cellularBars", "4",
        "--batteryState", "charged",
        "--batteryLevel", "100",
    ])


def build_for_testing(udid: str) -> None:
    run([
        "xcodebuild", "build-for-testing",
        "-project", str(PROJECT),
        "-scheme", SCHEME,
        "-destination", f"id={udid}",
        "-derivedDataPath", str(DERIVED_DATA),
        "CODE_SIGNING_ALLOWED=NO",
    ])


def seed_defaults(udid: str, lang: str, mode: str) -> None:
    run(["xcrun", "simctl", "terminate", udid, BUNDLE_ID], check=False)
    plist_path = make_seed_plist(lang, mode)
    run(["xcrun", "simctl", "spawn", udid, "defaults", "import", BUNDLE_ID, str(plist_path)])


def run_capture(udid: str, device_key: str, lang: str, mode: str, only: str = "") -> None:
    out_dir = RAW_ROOT / device_key / lang
    out_dir.mkdir(parents=True, exist_ok=True)
    boot_and_prepare_simulator(udid)
    seed_defaults(udid, lang, mode)

    test_env = dict(ENV)
    test_env["TEST_RUNNER_CAPTURE_APPSTORE_SCREENSHOTS"] = "1"
    test_env["TEST_RUNNER_CAPTURE_OUT_DIR"] = str(out_dir)
    test_env["TEST_RUNNER_CAPTURE_LANG"] = lang
    test_env["TEST_RUNNER_CAPTURE_MODE"] = mode
    if only:
        test_env["TEST_RUNNER_CAPTURE_ONLY"] = only

    run([
        "xcodebuild", "test-without-building",
        "-project", str(PROJECT),
        "-scheme", SCHEME,
        "-destination", f"id={udid}",
        "-derivedDataPath", str(DERIVED_DATA),
        "-parallel-testing-enabled", "NO",
        "-only-testing:Yoga1UITests/YogaAppStoreCaptureUITests/testCaptureScreens",
        "CODE_SIGNING_ALLOWED=NO",
    ], env=test_env)


def main() -> None:
    args = sys.argv[1:]
    only = ""
    if "--only" in args:
        idx = args.index("--only")
        only = args[idx + 1]
        args = args[:idx] + args[idx + 2:]

    targets = args if args else list(DEVICES.keys())
    modes = ("night",) if only == "trophy" else ("day", "night")
    for device_key in targets:
        udid = DEVICES[device_key]
        boot_and_prepare_simulator(udid)
        build_for_testing(udid)
        for lang in ("en", "ru"):
            for mode in modes:
                print(f"=== Capturing {device_key} | lang={lang} | mode={mode} | only={only or 'all'} ===", flush=True)
                run_capture(udid, device_key, lang, mode, only=only)
    print("RAW_CAPTURE_COMPLETE", RAW_ROOT)


if __name__ == "__main__":
    main()
