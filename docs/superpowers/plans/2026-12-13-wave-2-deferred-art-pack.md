# Yoga 2.0 — Deferred Wave 2 Art Pack (52 Assets)

Generated on `feat/v2.0` after `image-generator` (Nano Banana) hit a 5-hour quota limit (`HTTP 429 RESOURCE_EXHAUSTED`) during Task 4A.  
12 core assets (`AppIcon` Light/Dark/Tinted, `sanctuary_stage_1...6`, `program_adaptive`, `program_flexibility`, `studio_hero`) are already bundled in `Yoga1/Assets.xcassets/`.

Every Swift view checks `UIImage(named:)` first with styled fallback art, so generating and dropping these 52 PNGs into `Yoga1/Assets.xcassets/<name>.imageset/` activates all visuals automatically with **zero Swift code changes** (and flip `deferredPostQuotaAssets` in `AssetCatalogIntegrityTests.swift` into strict assertions once added).

---

## Batch A — Remaining Program Covers (2 Assets, 1024×1024)
1. `program_strength` -> `Yoga1/Assets.xcassets/program_strength.imageset/program_strength.png`
   - *Prompt:* Cinema4D Octane 3D architectural sculpture — interlocking matte black obsidian and warm brushed bronze monolith arches balanced over a calm reflective dark slate mirror surface with a subtle warm jade glow seam, zero text.
2. `program_calm` -> `Yoga1/Assets.xcassets/program_calm.imageset/program_calm.png`
   - *Prompt:* Cinema4D Octane 3D zen miniature sculpture — balanced stack of matte alabaster, pale celadon jade, and frosted moonstone pebbles resting on mirror-still misty water with gentle ripples, zero text.

## Batch B — Meditation, Breathing, Quests & Onboarding (16 Assets, 1024×1024)
### Meditation Categories (`med_cat_*`, 6)
3. `med_cat_morning` — warm golden sunrise light over ceramic incense bowl and sage hills (3D miniature, zero text).
4. `med_cat_focus` — floating sapphire-glass crystal prism balanced over smooth dark slate stones (zero text).
5. `med_cat_sleep` — glowing crescent moonstone resting on velvety indigo clouds and tranquil water (zero text).
6. `med_cat_stress` — jade leaves floating gently above rippled Zen sand pool (zero text).
7. `med_cat_anxiety` — soft rose-quartz sphere emitting calm warm amber aura in dark obsidian alcove (zero text).
8. `med_cat_gratitude` — luminous lotus lantern surrounded by floating golden fireflies (zero text).

### Breathing Coaches (`breath_*`, 3)
9. `breath_box` — glowing translucent cyan glass cube suspended in calm mist (4-4-4-4 visual metaphor, zero text).
10. `breath_deep` — smooth layered jade waves flowing around a floating pearl orb (zero text).
11. `breath_fire` — warm terracotta & amber sculpted flame crystal radiating gentle energy rings (zero text).

### Quests (`quest_*`, 3)
12. `quest_1` — sculpted 3D challenge talisman: flame lotus in brushed bronze & jade crystal (zero text).
13. `quest_2` — sculpted 3D challenge talisman: wind ribbon crystal in frosted cyan glass & silver (zero text).
14. `quest_3` — sculpted 3D challenge talisman: lightning jade crest in obsidian & luminous gold (zero text).

### Onboarding (`onb_*`, 4)
15. `onb_welcome` — frosted jade lotus sanctuary doorway bathed in soft dawn mist (3D miniature, zero text).
16. `onb_goal` — three ascending stoneware pedestals with glowing lotus, compass stone, and balance sphere (zero text).
17. `onb_sanctuary` — isometric floating moss-and-bamboo garden island in luminous jade glass dome (zero text).
18. `onb_ready` — serene golden-hour open meditation deck overlooking calm reflective infinity pool (zero text).

## Batch C — 10 Sculpted 3D Trophy Medals + 24 Pose Animation Frames (34 Assets, 1024×1024)
### Sculpted 3D Trophy Medallions (`achievement_*`, 10)
Centered circular sculpted 3D enamel/brushed-gold/frosted-jade medallion (Apple Fitness+ style, zero text):
19. `achievement_streak_14`
20. `achievement_minutes_60`
21. `achievement_minutes_300`
22. `achievement_minutes_1000`
23. `achievement_night_owl`
24. `achievement_mastery_10`
25. `achievement_mastery_all`
26. `achievement_ai_precision_90`
27. `achievement_sanctuary_grove`
28. `achievement_sanctuary_eternal`

### Pose Animation Frames (`<key>_1`, `<key>_2`, 24)
Match each base `<key>.imageset` framing, lighting, and palette:
29–30. `warrior_i_1`, `warrior_i_2`
31–32. `warrior_ii_1`, `warrior_ii_2`
33–34. `boat_1`, `boat_2`
35–36. `plank_1`, `plank_2`
37–38. `seated_forward_bend_1`, `seated_forward_bend_2`
39–40. `seated_twist_1`, `seated_twist_2`
41–42. `triangle_1`, `triangle_2`
43–44. `utkatasana_1`, `utkatasana_2`
45–46. `bakasana_1`, `bakasana_2`
47–48. `camel_1`, `camel_2`
49–50. `half_moon_1`, `half_moon_2`
51–52. `pigeon_1`, `pigeon_2`
