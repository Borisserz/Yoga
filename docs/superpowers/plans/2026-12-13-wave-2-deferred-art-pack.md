# Yoga 2.0 — Art Pack Status & Deferred Animation Frames

Updated `2026-12-17`: **All core UI icons, AppIcons, Sanctuary stages, Programs, Breathing, Meditations, Soundscapes, Base Poses, and 18/18 3D Trophy Medals are bundled (128/128 valid `.imageset`s, 0 broken references).**

Every Swift view checks `BundledAssetRegistry.hasImage(named:)` first, so dropping the remaining pose transition frames into `Yoga1/Assets.xcassets/<name>.imageset/` activates multi-frame animation automatically with zero Swift code changes.

---

## Complete Bundled Art Coverage

- **App Icon (`AppIcon.appiconset`):** **3/3 DONE** (`AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png` — Terracotta Zen, `1024×1024` RGB).
- **Living Sanctuary Dioramas (`sanctuary_stage_1...6`):** **6/6 DONE**.
- **3D Trophy Vault Medals (`achievement_*`):** **18/18 DONE** (10 original sculpted 3D medals + 8 upgraded legacy medals rendered via `scripts/render_3d_medals.py`).
- **Base Pose Art (`YogaLibrary.poses`):** **32/32 DONE** (`32/32` unified in warm botanical watercolor + `32/32` `_1`/`_2` watercolor breathing frames synced via `scripts/sync_watercolor_pose_frames.py`; `0` dark/neon remaining).
- **Programs (`program_*`):** **10/10 DONE**.
- **Meditation Categories (`med_cat_*`):** **6/6 DONE** (`med_cat_anxiety`, `med_cat_gratitude`, `med_cat_sleep`, `med_cat_stress` upgraded to sunlit Zen art; `0` dark/neon remaining).
- **Breathing Techniques (`breath_*`):** **6/6 DONE** (`6/6` upgraded to sunlit Zen glass/travertine art; `0` dark/neon remaining).
- **Ambient Soundscapes (`scene_*`):** **6/6 DONE**.
- **Quests (`quest_1...3`), Onboarding (`onb_*`), Categories (`category_*`), Studio Hero (`studio_hero`):** **12/12 DONE** (`category_*` `4/4` and `quest_1...3` `3/3` upgraded from dark/neon to warm sunlit travertine Zen art via `scripts/generate_openrouter_yoga_art.py`).

---

## Remaining Optional Art

### Wave 2 Extra Transition Frames (8 Assets, 1024×1024, Optional)
If full 3-frame animation is ever desired for these 5 poses, drop `.heic` frames into `Assets.xcassets`:
1. `utkatasana_2`
2–3. `bakasana_1`, `bakasana_2`
4–5. `camel_1`, `camel_2`
6. `half_moon_2`
7–8. `pigeon_1`, `pigeon_2`
