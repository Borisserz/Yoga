#!/usr/bin/env python3
"""Render all 40 App Store screenshots (Variant A: Asymmetric Editorial + Floating Glass Callouts)
and 10 Header/Search banners (EN + RU, iPhone 6.9" + iPad 13") using Headless Chrome + Pillow RGB.
"""

from __future__ import annotations

import base64
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass
from pathlib import Path

from PIL import Image

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
RAW_ROOT = Path(
    "/Users/borisserzhanovich/.gemini/antigravity/brain/d6901542-9d12-42b0-8b97-9ba13e5681fb/scratch/raw"
)
ART_ROOT = Path(
    "/Users/borisserzhanovich/.gemini/antigravity/brain/4bfc6c18-635d-48fb-b56b-8e9c463b1271/scratch/art"
)
APP_ICON_LIGHT = Path(
    "/Users/borisserzhanovich/projects/Yoga1/Yoga1/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
)
APP_ICON_DARK = Path(
    "/Users/borisserzhanovich/projects/Yoga1/Yoga1/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png"
)
OUT_ROOT = Path("/Users/borisserzhanovich/projects/Yoga1/docs/app-store-screenshots")

SPECS = {
    "iphone-6.9": (1320, 2868),
    "ipad-13": (2064, 2752),
}


@dataclass(frozen=True)
class ThemeStyle:
    is_dark: bool
    bg_gradient: str
    glow_a: str
    glow_b: str
    tag_bg: str
    tag_border: str
    tag_fg: str
    title_fg: str
    em_fg: str
    sub_fg: str
    card_border: str
    card_shadow: str
    float_bg: str
    float_border: str
    float_k: str
    float_v: str
    float_s: str
    ribbon_start: str
    ribbon_end: str


THEMES: dict[str, ThemeStyle] = {
    "day_sage": ThemeStyle(
        is_dark=False,
        bg_gradient="linear-gradient(155deg, #F8F3EA 0%, #EFE5D4 58%, #E5D7C2 100%)",
        glow_a="radial-gradient(circle at 12% 14%, rgba(79,122,101,0.18), transparent 45%)",
        glow_b="radial-gradient(circle at 92% 70%, rgba(201,111,75,0.16), transparent 48%)",
        tag_bg="rgba(79,122,101,0.12)",
        tag_border="rgba(79,122,101,0.28)",
        tag_fg="#2F5442",
        title_fg="#19211D",
        em_fg="#B85835",
        sub_fg="#4C5650",
        card_border="rgba(30,36,33,0.12)",
        card_shadow="0 38px 100px rgba(30,32,26,0.22)",
        float_bg="rgba(255,253,249,0.92)",
        float_border="rgba(79,122,101,0.24)",
        float_k="#4F7A65",
        float_v="#19211D",
        float_s="#5A645E",
        ribbon_start="#4F7A65",
        ribbon_end="#C96F4B",
    ),
    "day_terracotta": ThemeStyle(
        is_dark=False,
        bg_gradient="linear-gradient(155deg, #FAF3EB 0%, #F1E3D3 56%, #E7D2BC 100%)",
        glow_a="radial-gradient(circle at 14% 14%, rgba(201,111,75,0.22), transparent 46%)",
        glow_b="radial-gradient(circle at 90% 72%, rgba(79,122,101,0.16), transparent 48%)",
        tag_bg="rgba(201,111,75,0.14)",
        tag_border="rgba(201,111,75,0.30)",
        tag_fg="#9E4828",
        title_fg="#231B17",
        em_fg="#365A48",
        sub_fg="#594C45",
        card_border="rgba(35,27,23,0.12)",
        card_shadow="0 38px 100px rgba(48,30,20,0.20)",
        float_bg="rgba(255,252,247,0.93)",
        float_border="rgba(201,111,75,0.28)",
        float_k="#B85835",
        float_v="#231B17",
        float_s="#5C4F47",
        ribbon_start="#C96F4B",
        ribbon_end="#4F7A65",
    ),
    "night_sanctuary": ThemeStyle(
        is_dark=True,
        bg_gradient="linear-gradient(155deg, #071411 0%, #0E261F 54%, #07110E 100%)",
        glow_a="radial-gradient(circle at 86% 18%, rgba(229,184,105,0.24), transparent 46%)",
        glow_b="radial-gradient(circle at 18% 66%, rgba(61,214,181,0.22), transparent 48%)",
        tag_bg="rgba(229,184,105,0.16)",
        tag_border="rgba(229,184,105,0.34)",
        tag_fg="#F2CE88",
        title_fg="#F5F8F6",
        em_fg="#5BE2C5",
        sub_fg="#B7CAC3",
        card_border="rgba(110,231,204,0.28)",
        card_shadow="0 40px 100px rgba(0,0,0,0.62)",
        float_bg="rgba(12,28,23,0.91)",
        float_border="rgba(110,231,204,0.32)",
        float_k="#F2CE88",
        float_v="#F5F8F6",
        float_s="#6EE7CC",
        ribbon_start="#C96F4B",
        ribbon_end="#3DD6B5",
    ),
    "night_jade": ThemeStyle(
        is_dark=True,
        bg_gradient="linear-gradient(155deg, #081216 0%, #0F2329 54%, #081013 100%)",
        glow_a="radial-gradient(circle at 16% 16%, rgba(61,214,181,0.25), transparent 48%)",
        glow_b="radial-gradient(circle at 88% 68%, rgba(133,146,232,0.18), transparent 48%)",
        tag_bg="rgba(61,214,181,0.14)",
        tag_border="rgba(61,214,181,0.32)",
        tag_fg="#6EE7CC",
        title_fg="#F4F7F5",
        em_fg="#F2CE88",
        sub_fg="#B2C5C0",
        card_border="rgba(255,255,255,0.18)",
        card_shadow="0 40px 100px rgba(0,0,0,0.60)",
        float_bg="rgba(12,26,30,0.92)",
        float_border="rgba(110,231,204,0.32)",
        float_k="#6EE7CC",
        float_v="#F5F8F6",
        float_s="#A9BEB8",
        ribbon_start="#3DD6B5",
        ribbon_end="#8592E8",
    ),
    "night_indigo": ThemeStyle(
        is_dark=True,
        bg_gradient="linear-gradient(155deg, #0A0D1D 0%, #161B38 54%, #0B0D18 100%)",
        glow_a="radial-gradient(circle at 84% 16%, rgba(133,146,232,0.28), transparent 48%)",
        glow_b="radial-gradient(circle at 18% 66%, rgba(61,214,181,0.16), transparent 48%)",
        tag_bg="rgba(133,146,232,0.16)",
        tag_border="rgba(133,146,232,0.36)",
        tag_fg="#B8C1FF",
        title_fg="#F5F6FC",
        em_fg="#F2CE88",
        sub_fg="#B6BCD9",
        card_border="rgba(184,193,255,0.24)",
        card_shadow="0 40px 100px rgba(0,0,0,0.62)",
        float_bg="rgba(17,21,42,0.92)",
        float_border="rgba(184,193,255,0.30)",
        float_k="#B8C1FF",
        float_v="#F5F6FC",
        float_s="#AEB5D6",
        ribbon_start="#8592E8",
        ribbon_end="#E5B869",
    ),
    "night_gold": ThemeStyle(
        is_dark=True,
        bg_gradient="linear-gradient(155deg, #110F0A 0%, #211B12 54%, #0D0B08 100%)",
        glow_a="radial-gradient(circle at 82% 18%, rgba(229,184,105,0.28), transparent 48%)",
        glow_b="radial-gradient(circle at 18% 68%, rgba(61,214,181,0.14), transparent 48%)",
        tag_bg="rgba(229,184,105,0.16)",
        tag_border="rgba(229,184,105,0.36)",
        tag_fg="#F2CE88",
        title_fg="#FAF7F0",
        em_fg="#6EE7CC",
        sub_fg="#CFC5B2",
        card_border="rgba(242,206,136,0.26)",
        card_shadow="0 40px 100px rgba(0,0,0,0.62)",
        float_bg="rgba(24,20,14,0.92)",
        float_border="rgba(242,206,136,0.34)",
        float_k="#F2CE88",
        float_v="#FAF7F0",
        float_s="#C8BFA8",
        ribbon_start="#E5B869",
        ribbon_end="#3DD6B5",
    ),
}


@dataclass(frozen=True)
class ShotSpec:
    index: int  # 1..10 (odd = UI offset right, even = UI offset left)
    raw_file: str
    out_file: str
    theme: str
    eyebrow_en: str
    title_en: str
    sub_en: str
    eyebrow_ru: str
    title_ru: str
    sub_ru: str
    c1_k_en: str
    c1_v_en: str
    c1_s_en: str
    c1_k_ru: str
    c1_v_ru: str
    c1_s_ru: str
    c2_t_en: str
    c2_s_en: str
    c2_t_ru: str
    c2_s_ru: str
    orb_asset: str | None = None
    is_sanctuary_ladder: bool = False
    sub_en_ipad: str | None = None
    sub_ru_ipad: str | None = None
    raw_file_ipad: str | None = None


SHOTS: list[ShotSpec] = [
    ShotSpec(
        index=1,
        raw_file="01_today.png",
        out_file="01-daily-flow.png",
        theme="day_sage",
        eyebrow_en="01 · Adaptive Practice",
        title_en="Your calm <em>daily</em><br>yoga flow",
        sub_en="Circadian Day/Night UI synced with Apple Health Sleep &amp; HRV",
        eyebrow_ru="01 · Адаптивная практика",
        title_ru="Йога <em>в твоём</em><br>ритме дня",
        sub_ru="Циркадная тема День/Ночь, сон и ВСР из Apple Health",
        c1_k_en="Smart Pick", c1_v_en="15 min · Core &amp; Power", c1_s_en="Sleep &amp; HRV adaptive intensity",
        c1_k_ru="Умный подбор", c1_v_ru="15 мин · Сила и кор", c1_s_ru="Адаптация под сон и ВСР",
        c2_t_en="Native Apple Design", c2_s_en="Live circadian clock &amp; OLED Dark",
        c2_t_ru="Нативный дизайн Apple", c2_s_ru="Живые часы и OLED-тёмная тема",
        orb_asset="sanctuary_stage_6",
    ),
    ShotSpec(
        index=2,
        raw_file="02_sanctuary_night.png",
        out_file="02-living-sanctuary.png",
        theme="night_sanctuary",
        eyebrow_en="02 · Living Sanctuary",
        title_en="Grow your <em>living</em><br>tree &amp; garden",
        sub_en="Animated waterfalls, leaves &amp; 6 evolving 3D island stages",
        eyebrow_ru="02 · Живое святилище",
        title_ru="Расти <em>живое</em><br>дерево и сад",
        sub_ru="Живые водопады, листья и 6 стадий 3D-острова за практику",
        c1_k_en="Evolution · 6 Stages", c1_v_en="Eternal Sanctuary", c1_s_en="2,150 XP unlocked",
        c1_k_ru="Эволюция · 6 этапов", c1_v_ru="Вечный сад", c1_s_ru="2 150 XP открыто",
        c2_t_en="", c2_s_en="", c2_t_ru="", c2_s_ru="",
        is_sanctuary_ladder=True,
    ),
    ShotSpec(
        index=3,
        raw_file="03_pose_guide.png",
        out_file="03-ai-camera-coach.png",
        theme="night_jade",
        eyebrow_en="03 · On-Device Camera Coach",
        title_en="Smart <em>posture</em><br>alignment guide",
        sub_en="Live posture cues for 38 poses. Video stays on iPhone.",
        sub_en_ipad="Live posture cues for 38 poses. Video stays on your iPad.",
        eyebrow_ru="03 · Камера-коуч на устройстве",
        title_ru="Умный <em>гид</em><br>по каждой асане",
        sub_ru="Подсказки осанки для 38 поз. Видео остаётся на iPhone.",
        sub_ru_ipad="Подсказки осанки для 38 поз. Видео остаётся на iPad.",
        c1_k_en="100% Private AI", c1_v_en="Apple Vision", c1_s_en="Video is never saved or uploaded",
        c1_k_ru="Приватный AI", c1_v_ru="Apple Vision", c1_s_ru="Видео не сохраняется и не уходит",
        c2_t_en="38 Voiced Poses", c2_s_en="Step-by-step EN &amp; RU audio",
        c2_t_ru="38 поз с озвучкой", c2_s_ru="Пошаговые аудиогиды EN и RU",
    ),
    ShotSpec(
        index=4,
        raw_file="04_flow_builder.png",
        out_file="04-flow-builder.png",
        theme="day_sage",
        eyebrow_en="04 · Smart Flow Builder",
        title_en="Build your <em>ideal</em><br>yoga session",
        sub_en="Pick goal, 7-petal Balance Lotus zones &amp; duration in seconds",
        eyebrow_ru="04 · Конструктор практик",
        title_ru="Собери <em>свою</em><br>практику за миг",
        sub_ru="Выбери цель, зоны на Лотосе баланса и время от 5 до 45 мин",
        c1_k_en="Balance Lotus", c1_v_en="7 Body Zones", c1_s_en="Shoulders · Hips · Back · Calm",
        c1_k_ru="Лотос баланса", c1_v_ru="7 зон тела", c1_s_ru="Плечи · Бёдра · Спина · Покой",
        c2_t_en="5 — 45 Minutes", c2_s_en="Instant offline &amp; Cloud AI",
        c2_t_ru="5 — 45 минут", c2_s_ru="Мгновенно офлайн и с AI",
    ),
    ShotSpec(
        index=5,
        raw_file="05_breathing.png",
        out_file="05-breathing-coach.png",
        theme="night_jade",
        eyebrow_en="05 · Breath &amp; Soundscapes",
        title_en="Breathe into <em>deep</em><br>stillness",
        sub_en="6 guided rhythms, tactile haptics &amp; seamless nature audio",
        eyebrow_ru="05 · Дыхание и звук",
        title_ru="Дыши <em>глубоко</em><br>и осознанно",
        sub_ru="6 техник дыхания, тактильный ритм и живые звуки природы",
        c1_k_en="6 Breath Rhythms", c1_v_en="Box · 4-7-8 · 5.5", c1_s_en="Gentle inhale/exhale haptics",
        c1_k_ru="6 техник дыхания", c1_v_ru="Квадрат · 4-7-8", c1_s_ru="Тактильный ритм вдоха и выдоха",
        c2_t_en="4-Bus Audio Mixer", c2_s_en="Temple Rain · Bowls · Forest",
        c2_t_ru="4-шинный звук", c2_s_ru="Дождь в храме · Тибетские чаши",
    ),
    ShotSpec(
        index=6,
        raw_file="06_meditation.png",
        out_file="06-meditation-calm.png",
        theme="night_indigo",
        eyebrow_en="06 · Guided Meditations",
        title_en="Calm focus &amp;<br><em>deep</em> sleep",
        sub_en="15 voiced sessions for mornings, stress relief &amp; restful nights",
        eyebrow_ru="06 · Медитации и сон",
        title_ru="Спокойствие<br>и <em>глубокий</em> сон",
        sub_ru="15 озвученных сеансов для утра, снятия стресса и отдыха",
        c1_k_en="15 Meditations", c1_v_en="Studio Voiced", c1_s_en="Morning · Focus · Sleep · Relief",
        c1_k_ru="15 медитаций", c1_v_ru="Студийный голос", c1_s_ru="Утро · Фокус · Сон · Антистресс",
        c2_t_en="Apple Health Sync", c2_s_en="Saves Mindful Minutes",
        c2_t_ru="Apple Здоровье", c2_s_ru="Запись минут осознанности",
        orb_asset="med_cat_gratitude",
    ),
    ShotSpec(
        index=7,
        raw_file="07_programs.png",
        out_file="07-yoga-journeys.png",
        theme="day_terracotta",
        eyebrow_en="07 · Multi-Day Programs",
        title_en="Journeys that<br><em>actually</em> stick",
        sub_en="10 structured plans for spine, flexibility, strength &amp; calm",
        eyebrow_ru="07 · Курсы и программы",
        title_ru="Курсы, которые<br><em>входят</em> в привычку",
        sub_ru="10 программ для спины, гибкости, силы и восстановления",
        c1_k_en="10 Yoga Plans", c1_v_en="7 to 30 Days", c1_s_en="Beginner to Intermediate tracks",
        c1_k_ru="10 программ", c1_v_ru="От 7 до 30 дней", c1_s_ru="От базового уровня к сильному",
        c2_t_en="One Session a Day", c2_s_en="Unlock step by step",
        c2_t_ru="Шаг за шагом", c2_s_ru="Без перегруза и спешки",
    ),
    ShotSpec(
        index=8,
        raw_file="08_studio.png",
        out_file="08-practice-studio.png",
        theme="day_sage",
        eyebrow_en="08 · Practice Studio",
        title_en="8 workouts &amp;<br><em>38 voiced</em> poses",
        sub_en="Curated sequences + full step-by-step EN &amp; RU audio guides",
        eyebrow_ru="08 · Студия практики",
        title_ru="8 тренировок и<br><em>38 асан</em> с голосом",
        sub_ru="Готовые комплексы и пошаговые аудиогиды на русском и EN",
        c1_k_en="Full Asana Studio", c1_v_en="8 Workouts · 38 Poses", c1_s_en="Yoga · Mobility · Desk Reset",
        c1_k_ru="Полная библиотека", c1_v_ru="8 практик · 38 асан", c1_s_ru="Йога · Мобильность · Разминка",
        c2_t_en="76 Audio Guides", c2_s_en="Play, pause &amp; seek offline",
        c2_t_ru="76 аудиогидов", c2_s_ru="Офлайн-плеер с перемоткой",
    ),
    ShotSpec(
        index=9,
        raw_file="09_progress.png",
        raw_file_ipad="09_progress.png",
        out_file="09-progress-heatmap.png",
        theme="day_terracotta",
        eyebrow_en="09 · Anatomy &amp; Progress",
        title_en="21-muscle map &amp;<br><em>flexibility</em> trends",
        sub_en="Interactive front/back anatomy &amp; joint-angle progress tracker",
        eyebrow_ru="09 · Анатомия и прогресс",
        title_ru="Анатомия <em>21 мышцы</em><br>и трекер гибкости",
        sub_ru="Интерактивное тело спереди/сзади и динамика углов суставов",
        c1_k_en="21-Muscle Anatomy", c1_v_en="Front &amp; Back View", c1_s_en="Tap any muscle group to inspect",
        c1_k_ru="Анатомия 21 мышцы", c1_v_ru="Спереди и сзади", c1_s_ru="Нажми на любую группу мышц",
        c2_t_en="Flexibility Progress", c2_s_en="7 days, month &amp; year trends",
        c2_t_ru="Трекер гибкости", c2_s_ru="7 дней, месяц и год",
    ),
    ShotSpec(
        index=10,
        raw_file="10_trophy_vault.png",
        out_file="10-trophy-vault.png",
        theme="night_gold",
        eyebrow_en="10 · 3D Trophy Vault",
        title_en="Celebrate every<br><em>quiet</em> milestone",
        sub_en="18 sculpted 3D medals, Widgets &amp; Live Activities — 100% free",
        eyebrow_ru="10 · 3D-зал трофеев",
        title_ru="Награды за<br><em>бережный</em> ритм",
        sub_ru="18 объёмных 3D-медалей, виджеты и Dynamic Island — бесплатно",
        c1_k_en="3D Trophy Vault", c1_v_en="18 Medals", c1_s_en="Interactive 360° inspection",
        c1_k_ru="Зал трофеев", c1_v_ru="18 3D-медалей", c1_s_ru="Вращай и делись прогрессом",
        c2_t_en="Widgets &amp; Island", c2_s_en="Home, Lock Screen &amp; Siri",
        c2_t_ru="Виджеты и Island", c2_s_ru="Экран блокировки и Siri",
        orb_asset="achievement_sanctuary_eternal",
    ),
]


def data_uri(path: Path) -> str:
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:image/png;base64,{b64}"


def render_html_to_rgb_png(
    html: str, width: int, height: int, out_path: Path, tmp_dir: Path, scale: int = 1
) -> None:
    if width % scale != 0 or height % scale != 0:
        raise ValueError(f"Target size {width}x{height} must be divisible by scale {scale}")
    win_w = width // scale
    win_h = height // scale
    html_file = tmp_dir / f"{out_path.parent.parent.name}_{out_path.parent.name}_{out_path.stem}_{width}x{height}.html"
    raw_shot = tmp_dir / f"{out_path.parent.parent.name}_{out_path.parent.name}_{out_path.stem}_{width}x{height}.png"
    html_file.write_text(html, encoding="utf-8")

    cmd = [
        CHROME,
        "--headless=new",
        "--disable-gpu",
        "--hide-scrollbars",
        "--no-sandbox",
        f"--force-device-scale-factor={scale}",
        f"--window-size={win_w},{win_h}",
        f"--screenshot={raw_shot}",
        html_file.as_uri(),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0 or not raw_shot.exists():
        raise RuntimeError(f"Chrome screenshot failed for {out_path}: {proc.stderr}")

    with Image.open(raw_shot) as img:
        if img.size != (width, height):
            img = img.crop((0, 0, width, height))
        rgb = img.convert("RGB")
        assert rgb.size == (width, height), (rgb.size, (width, height))
        out_path.parent.mkdir(parents=True, exist_ok=True)
        rgb.save(out_path, "PNG", optimize=True, compress_level=9)


def sanctuary_ladder_html(lang: str, is_phone: bool, t: ThemeStyle, art_uris: dict[str, str]) -> str:
    steps = [
        ("sanctuary_stage_1", "1. Seedling" if lang == "en" else "1. Росток", "0 XP · Start" if lang == "en" else "0 XP · Старт", False),
        ("sanctuary_stage_3", "3. Bamboo" if lang == "en" else "3. Бамбук", "350 XP · Growth" if lang == "en" else "350 XP · Рост", False),
        ("sanctuary_stage_6", "6. Eternal" if lang == "en" else "6. Вечный сад", "2,000+ XP" if lang == "en" else "2 000+ XP", True),
    ]
    hdr = "Evolution · 6 Stages" if lang == "en" else "Эволюция · 6 этапов"
    w_box = 408 if is_phone else 560
    pos_css = f"right:{46 if is_phone else 64}px;top:{740 if is_phone else 660}px;width:{w_box}px;"
    pad = "26px" if is_phone else "32px"
    hdr_sz = 19 if is_phone else 23
    img_sz = 92 if is_phone else 118
    img_last = 108 if is_phone else 136
    t_sz = 25 if is_phone else 31
    s_sz = 20 if is_phone else 24

    rows = []
    for asset, label, xp, is_last in steps:
        sz = img_last if is_last else img_sz
        border = "3px solid #E5B869;box-shadow:0 0 28px rgba(229,184,105,0.45);" if is_last else "2px solid rgba(61,214,181,0.6);"
        rows.append(
            f"""
            <div style="display:flex;align-items:center;gap:{16 if is_phone else 20}px;">
              <img src="{art_uris[asset]}" style="width:{sz}px;height:{sz}px;border-radius:50%;object-fit:cover;border:{border};flex-shrink:0;" />
              <div>
                <div style="font-size:{t_sz}px;font-weight:700;color:#F5F8F6;line-height:1.15;">{label}</div>
                <div style="font-size:{s_sz}px;font-weight:600;color:#6EE7CC;margin-top:4px;">{xp}</div>
              </div>
            </div>
            """
        )

    return f"""
    <div style="position:absolute;{pos_css}z-index:5;padding:{pad};border-radius:34px;
                background:{t.float_bg};backdrop-filter:blur(20px);
                border:1.5px solid {t.float_border};box-shadow:0 32px 75px rgba(0,0,0,0.55);
                display:flex;flex-direction:column;gap:{20 if is_phone else 24}px;">
      <div style="font-size:{hdr_sz}px;font-weight:700;letter-spacing:0.12em;text-transform:uppercase;color:{t.float_k};">{hdr}</div>
      {"".join(rows)}
    </div>
    """


def floating_widgets_html(
    shot: ShotSpec, lang: str, is_phone: bool, t: ThemeStyle, art_uris: dict[str, str]
) -> str:
    if shot.is_sanctuary_ladder:
        return sanctuary_ladder_html(lang, is_phone, t, art_uris)

    is_odd = (shot.index % 2 == 1)
    c1_k = shot.c1_k_en if lang == "en" else shot.c1_k_ru
    c1_v = shot.c1_v_en if lang == "en" else shot.c1_v_ru
    c1_s = shot.c1_s_en if lang == "en" else shot.c1_s_ru
    c2_t = shot.c2_t_en if lang == "en" else shot.c2_t_ru
    c2_s = shot.c2_s_en if lang == "en" else shot.c2_s_ru

    if is_phone:
        side_prop = "left:44px;" if is_odd else "right:46px;"
        w1 = 416 if is_odd else 448
        if shot.index == 1:
            top1, top2 = 1090, 1380
        elif shot.index == 9:
            top1, top2 = 1160, 1450
        else:
            top1 = 1040 if is_odd else 960
            top2 = 1340 if is_odd else 1260
        k_sz, v_sz, s_sz = 19, 37 if is_odd else 39, 22
        orb_sz = 88
        t2_sz, s2_sz = 23, 19
        pad1, pad2 = "22px 24px", "16px 20px"
    else:
        side_prop = "left:54px;" if is_odd else "right:64px;"
        w1 = 500 if is_odd else 560
        if shot.index == 1:
            top1, top2 = 960, 1280
        elif shot.index == 9:
            top1, top2 = 1030, 1350
        else:
            top1 = 920 if is_odd else 840
            top2 = 1240 if is_odd else 1170
        k_sz, v_sz, s_sz = 21, 44, 25
        orb_sz = 104
        t2_sz, s2_sz = 27, 22
        pad1, pad2 = "26px 30px", "20px 24px"

    card1 = f"""
    <div style="position:absolute;{side_prop}top:{top1}px;z-index:5;width:{w1}px;padding:{pad1};
                border-radius:30px;background:{t.float_bg};backdrop-filter:blur(20px);
                border:1.5px solid {t.float_border};box-shadow:0 28px 65px rgba(0,0,0,{0.48 if t.is_dark else 0.18});">
      <div style="font-size:{k_sz}px;font-weight:700;letter-spacing:0.10em;text-transform:uppercase;color:{t.float_k};">{c1_k}</div>
      <div style="margin-top:8px;font-family:'New York',ui-serif,serif;font-size:{v_sz}px;font-weight:700;color:{t.float_v};line-height:1.08;">{c1_v}</div>
      <div style="margin-top:8px;font-size:{s_sz}px;color:{t.float_s};line-height:1.22;">{c1_s}</div>
    </div>
    """

    if shot.orb_asset and shot.orb_asset in art_uris:
        orb_html = f'<img src="{art_uris[shot.orb_asset]}" style="width:{orb_sz}px;height:{orb_sz}px;border-radius:50%;object-fit:cover;border:2.5px solid #E5B869;flex-shrink:0;" />'
    else:
        dot_c = t.em_fg if t.is_dark else t.float_k
        orb_html = f'<div style="width:{int(orb_sz*0.64)}px;height:{int(orb_sz*0.64)}px;border-radius:50%;background:linear-gradient(135deg,{dot_c},{t.ribbon_end});display:flex;align-items:center;justify-content:center;color:#FFF;font-size:{int(orb_sz*0.32)}px;font-weight:800;flex-shrink:0;">✦</div>'

    pill2_bg = "rgba(20,38,31,0.94)" if not t.is_dark else "rgba(10,22,19,0.94)"
    pill2_border = "rgba(110,231,204,0.34)" if not t.is_dark else t.float_border
    card2 = f"""
    <div style="position:absolute;{side_prop}top:{top2}px;z-index:5;max-width:{w1}px;
                display:flex;align-items:center;gap:16px;padding:{pad2};border-radius:28px;
                background:{pill2_bg};border:1.5px solid {pill2_border};box-shadow:0 26px 60px rgba(0,0,0,0.32);">
      {orb_html}
      <div>
        <div style="font-size:{t2_sz}px;font-weight:700;color:#F4F7F5;line-height:1.15;">{c2_t}</div>
        <div style="font-size:{s2_sz}px;color:#6EE7CC;margin-top:4px;line-height:1.2;">{c2_s}</div>
      </div>
    </div>
    """
    return card1 + card2


def build_screenshot_html(
    shot: ShotSpec, device_key: str, lang: str, raw_uri: str, art_uris: dict[str, str]
) -> str:
    W, H = SPECS[device_key]
    is_phone = device_key == "iphone-6.9"
    t = THEMES[shot.theme]
    is_odd = (shot.index % 2 == 1)

    eyebrow = shot.eyebrow_en if lang == "en" else shot.eyebrow_ru
    title = shot.title_en if lang == "en" else shot.title_ru
    if lang == "en":
        sub = shot.sub_en_ipad if (not is_phone and shot.sub_en_ipad) else shot.sub_en
    else:
        sub = shot.sub_ru_ipad if (not is_phone and shot.sub_ru_ipad) else shot.sub_ru

    if is_phone:
        hdr_pad = "88px 82px 0 82px"
        tag_sz, h1_sz, sub_sz = 22, 102, 34
        sub_max = 980
        ui_top = 610
        ui_radius = 58
        if is_odd:
            ui_pos = "left:186px;width:1190px;"
            ui_shadow = f"-26px 40px 100px rgba(0,0,0,{0.60 if t.is_dark else 0.20})"
        else:
            ui_pos = "left:-74px;width:1160px;"
            ui_shadow = f"28px 40px 100px rgba(0,0,0,{0.62 if t.is_dark else 0.22})"
        rib_y1, rib_y2 = 1980, 1940
    else:
        hdr_pad = "64px 104px 0 104px"
        tag_sz, h1_sz, sub_sz = 24, 104, 38
        sub_max = 1360
        ui_top = 520
        ui_radius = 38
        if is_odd:
            ui_pos = "left:328px;width:1790px;"
            ui_shadow = f"-26px 40px 100px rgba(0,0,0,{0.60 if t.is_dark else 0.20})"
        else:
            ui_pos = "left:-84px;width:1770px;"
            ui_shadow = f"28px 40px 100px rgba(0,0,0,{0.62 if t.is_dark else 0.22})"
        rib_y1, rib_y2 = 1880, 1840

    widgets = floating_widgets_html(shot, lang, is_phone, t, art_uris)

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{
    width:{W}px; height:{H}px; overflow:hidden;
    font-family:-apple-system, BlinkMacSystemFont, 'SF Pro Display', system-ui, sans-serif;
    background:{t.bg_gradient}; -webkit-font-smoothing:antialiased;
  }}
  .wrap {{
    position:relative; width:{W}px; height:{H}px;
    background-image:{t.glow_a}, {t.glow_b};
  }}
  .hdr {{ position:relative; z-index:4; padding:{hdr_pad}; text-align:left; }}
  .tag {{
    display:inline-flex; align-items:center; gap:10px; padding:10px 22px; border-radius:999px;
    background:{t.tag_bg}; border:1.5px solid {t.tag_border}; color:{t.tag_fg};
    font-size:{tag_sz}px; font-weight:700; letter-spacing:0.13em; text-transform:uppercase;
  }}
  h1 {{
    margin-top:24px; font-family:'New York', ui-serif, Georgia, serif;
    font-size:{h1_sz}px; font-weight:700; line-height:0.98; letter-spacing:-0.025em; color:{t.title_fg};
  }}
  h1 em {{ font-style:italic; color:{t.em_fg}; }}
  .sub {{
    margin-top:20px; font-size:{sub_sz}px; line-height:1.30; color:{t.sub_fg};
    max-width:{sub_max}px; font-weight:500;
  }}
  .ui-offset {{
    position:absolute; {ui_pos} top:{ui_top}px; z-index:2;
    border-radius:{ui_radius}px; overflow:hidden; border:2px solid {t.card_border};
    box-shadow:{ui_shadow};
  }}
  .ui-offset img {{ width:100%; height:auto; display:block; }}
  .ribbon-svg {{ position:absolute; inset:0; z-index:1; pointer-events:none; }}
</style>
</head>
<body>
  <div class="wrap">
    <svg class="ribbon-svg" viewBox="0 0 {W} {H}" fill="none">
      <path d="M -60 {rib_y1} C {int(W*0.32)} {rib_y1 - 180}, {int(W*0.66)} {rib_y2 + 240}, {W + 60} {rib_y2}"
            stroke="url(#rib)" stroke-width="10" stroke-linecap="round" opacity="0.42" />
      <defs>
        <linearGradient id="rib" x1="0" y1="0" x2="{W}" y2="0" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="{t.ribbon_start}" />
          <stop offset="100%" stop-color="{t.ribbon_end}" />
        </linearGradient>
      </defs>
    </svg>
    <div class="hdr">
      <div class="tag">{eyebrow}</div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
    </div>
    <div class="ui-offset"><img src="{raw_uri}" /></div>
    {widgets}
  </div>
</body>
</html>"""


# ---------------------------------------------------------------------------
# Header & Search Banners (with Terracotta Zen AppIcon + Variant A 3-up Preview)
# ---------------------------------------------------------------------------

def build_header_1920_html(
    lang: str,
    icon_uri: str,
    stage_uris: dict[int, str],
    ui_today: str,
    ui_sanctuary: str,
    logical_w: int = 1920,
    logical_h: int = 1080,
) -> str:
    def sc(v: float) -> int:
        return round(v * (logical_w / 1920.0))

    if lang == "en":
        badge = "YOGA COACH & RELAX · V2.0"
        title = "Your daily yoga.<br>A growing sanctuary."
        sub = "Adaptive flows, on-device AI posture cues, breath &amp; a 6-stage living garden — 100% free."
        pills = ["32 Poses &amp; AI Guide", "6-Stage Living Tree", "Breath &amp; 15 Meditations"]
        s_labels = ["Seedling", "Bamboo Grove", "Eternal Sanctuary"]
    else:
        badge = "YOGA COACH & RELAX · V2.0"
        title = "Йога каждый день.<br>Живой сад внутри."
        sub = "Адаптивные потоки, камера-коуч на устройстве, дыхание и 6 стадий роста сада — бесплатно."
        pills = ["32 асаны и AI-гид", "Живое дерево · 6 стадий", "Дыхание и 15 медитаций"]
        s_labels = ["Росток", "Бамбук", "Вечный сад"]

    pills_html = "".join(
        f'<span style="padding:{sc(11)}px {sc(20)}px;border-radius:999px;background:rgba(61,214,181,0.14);border:{sc(1.5)}px solid rgba(61,214,181,0.30);color:#8AF0DA;font-size:{sc(21)}px;font-weight:600;">{p}</span>'
        for p in pills
    )

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: {logical_w}px; height: {logical_h}px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(130deg, #071210 0%, #0E231D 52%, #091315 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ position: relative; width: {logical_w}px; height: {logical_h}px; display: flex; align-items: center; justify-content: space-between;
    padding: {sc(64)}px {sc(86)}px;
    background-image: radial-gradient(circle at 22% 20%, rgba(61,214,181,0.22), transparent 50%),
                      radial-gradient(circle at 80% 55%, rgba(229,184,105,0.20), transparent 52%); }}
  .left {{ width: {sc(920)}px; z-index: 2; }}
  .brand-row {{ display: flex; align-items: center; gap: {sc(20)}px; }}
  .app-icon {{ width: {sc(88)}px; height: {sc(88)}px; border-radius: {sc(22)}px; overflow: hidden; border: {sc(1.5)}px solid rgba(255,255,255,0.22); box-shadow: 0 {sc(18)}px {sc(40)}px rgba(0,0,0,0.45); }}
  .app-icon img {{ width: 100%; height: 100%; display: block; }}
  .badge {{ padding: {sc(9)}px {sc(18)}px; border-radius: 999px; background: rgba(229,184,105,0.16); border: {sc(1.5)}px solid rgba(229,184,105,0.34); color: #F2CE88; font-size: {sc(18)}px; font-weight: 700; letter-spacing: 0.14em; }}
  h1 {{ margin-top: {sc(30)}px; font-family: 'New York', ui-serif, Georgia, serif; font-size: {sc(86)}px; font-weight: 700; line-height: 1.05; color: #F5F8F6; letter-spacing: -0.02em; }}
  .sub {{ margin-top: {sc(22)}px; font-size: {sc(30)}px; line-height: 1.35; color: #B8CBC4; max-width: {sc(820)}px; }}
  .pills {{ margin-top: {sc(30)}px; display: flex; flex-wrap: wrap; gap: {sc(12)}px; }}
  .evo {{ margin-top: {sc(36)}px; display: inline-flex; align-items: center; gap: {sc(22)}px; padding: {sc(16)}px {sc(26)}px; border-radius: {sc(24)}px; background: rgba(11, 26, 22, 0.76); border: {sc(1.5)}px solid rgba(110,231,204,0.24); }}
  .evo-item {{ display: flex; align-items: center; gap: {sc(12)}px; }}
  .evo-item img {{ width: {sc(56)}px; height: {sc(56)}px; border-radius: 50%; object-fit: cover; border: {sc(2)}px solid #3DD6B5; }}
  .evo-item.gold img {{ border-color: #E5B869; box-shadow: 0 0 {sc(22)}px rgba(229,184,105,0.4); }}
  .evo-lbl {{ font-size: {sc(19)}px; font-weight: 700; color: #F4F7F5; }}
  .evo-arrow {{ width: {sc(32)}px; height: {sc(2)}px; background: linear-gradient(90deg, #3DD6B5, #E5B869); }}
  .right {{ position: relative; width: {sc(820)}px; height: {sc(950)}px; z-index: 2; }}
  .card-back {{ position: absolute; right: {sc(12)}px; top: {sc(36)}px; width: {sc(410)}px; border-radius: {sc(40)}px; overflow: hidden; border: {sc(2)}px solid rgba(255,255,255,0.16); box-shadow: 0 {sc(36)}px {sc(80)}px rgba(0,0,0,0.55); opacity: 0.94; }}
  .card-front {{ position: absolute; left: {sc(26)}px; top: 0; width: {sc(446)}px; border-radius: {sc(44)}px; overflow: hidden; border: {sc(2.5)}px solid rgba(110,231,204,0.34); box-shadow: 0 {sc(44)}px {sc(100)}px rgba(0,0,0,0.68), 0 0 {sc(70)}px rgba(61,214,181,0.16); }}
  .card-back img, .card-front img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="left">
      <div class="brand-row">
        <div class="app-icon"><img src="{icon_uri}" /></div>
        <div class="badge">{badge}</div>
      </div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
      <div class="pills">{pills_html}</div>
      <div class="evo">
        <div class="evo-item"><img src="{stage_uris[1]}" /><span class="evo-lbl">{s_labels[0]}</span></div>
        <div class="evo-arrow"></div>
        <div class="evo-item"><img src="{stage_uris[3]}" /><span class="evo-lbl">{s_labels[1]}</span></div>
        <div class="evo-arrow"></div>
        <div class="evo-item gold"><img src="{stage_uris[6]}" /><span class="evo-lbl">{s_labels[2]}</span></div>
      </div>
    </div>
    <div class="right">
      <div class="card-back"><img src="{ui_today}" /></div>
      <div class="card-front"><img src="{ui_sanctuary}" /></div>
    </div>
  </div>
</body></html>"""


def build_header_wide_2560_html(
    lang: str,
    icon_uri: str,
    stage_uris: dict[int, str],
    ui_today: str,
    ui_sanctuary: str,
    ui_pose: str,
    logical_w: int = 2560,
    logical_h: int = 1080,
) -> str:
    def sc(v: float) -> int:
        return round(v * (logical_w / 2560.0))

    if lang == "en":
        badge = "APP STORE · IPHONE & IPAD · 100% FREE"
        title = "Yoga Coach &amp; relax"
        sub = "Adaptive daily yoga, live on-device camera alignment, breathwork &amp; your growing 6-stage Living Sanctuary."
        s_labels = ["1 · Seedling", "3 · Bamboo Grove", "6 · Eternal Sanctuary"]
    else:
        badge = "APP STORE · IPHONE И IPAD · БЕСПЛАТНО"
        title = "Yoga Coach &amp; relax"
        sub = "Персональная йога на каждый день, умный камера-коуч на устройстве, дыхание и живой 3D-сад из 6 этапов."
        s_labels = ["1 · Росток", "3 · Бамбуковая роща", "6 · Вечное святилище"]

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: {logical_w}px; height: {logical_h}px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(125deg, #071210 0%, #0F241F 45%, #0D1622 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ position: relative; width: {logical_w}px; height: {logical_h}px; display: flex; align-items: center; justify-content: space-between;
    padding: {sc(58)}px {sc(96)}px;
    background-image: radial-gradient(circle at 18% 22%, rgba(61,214,181,0.24), transparent 46%),
                      radial-gradient(circle at 74% 38%, rgba(229,184,105,0.20), transparent 50%); }}
  .left {{ width: {sc(1040)}px; z-index: 2; }}
  .brand {{ display: flex; align-items: center; gap: {sc(22)}px; }}
  .icon {{ width: {sc(96)}px; height: {sc(96)}px; border-radius: {sc(24)}px; overflow: hidden; border: {sc(2)}px solid rgba(255,255,255,0.22); box-shadow: 0 {sc(20)}px {sc(44)}px rgba(0,0,0,0.45); }}
  .icon img {{ width: 100%; height: 100%; display: block; }}
  .badge {{ padding: {sc(10)}px {sc(22)}px; border-radius: 999px; background: rgba(61,214,181,0.14); border: {sc(1.5)}px solid rgba(61,214,181,0.32); color: #74EBD0; font-size: {sc(20)}px; font-weight: 700; letter-spacing: 0.14em; }}
  h1 {{ margin-top: {sc(28)}px; font-family: 'New York', ui-serif, Georgia, serif; font-size: {sc(104)}px; font-weight: 700; color: #F7FAF8; line-height: 1.02; letter-spacing: -0.025em; }}
  .sub {{ margin-top: {sc(22)}px; font-size: {sc(33)}px; line-height: 1.38; color: #B9CCC5; max-width: {sc(940)}px; }}
  .stages {{ margin-top: {sc(38)}px; display: inline-flex; align-items: center; gap: {sc(24)}px; padding: {sc(18)}px {sc(28)}px; border-radius: {sc(26)}px; background: rgba(11,26,22,0.78); border: {sc(1.5)}px solid rgba(229,184,105,0.28); }}
  .st {{ display: flex; align-items: center; gap: {sc(14)}px; }}
  .st img {{ width: {sc(64)}px; height: {sc(64)}px; border-radius: 50%; object-fit: cover; border: {sc(2)}px solid #3DD6B5; }}
  .st.end img {{ border-color: #E5B869; box-shadow: 0 0 {sc(24)}px rgba(229,184,105,0.45); }}
  .st span {{ font-size: {sc(21)}px; font-weight: 700; color: #F5F8F6; }}
  .line {{ width: {sc(42)}px; height: {sc(2)}px; background: linear-gradient(90deg, #3DD6B5, #E5B869); }}
  .triptych {{ display: flex; align-items: flex-end; gap: {sc(28)}px; z-index: 2; }}
  .shot {{ width: {sc(396)}px; border-radius: {sc(38)}px; overflow: hidden; border: {sc(2)}px solid rgba(255,255,255,0.16); box-shadow: 0 {sc(36)}px {sc(84)}px rgba(0,0,0,0.58); }}
  .shot.center {{ width: {sc(432)}px; transform: translateY(-{sc(18)}px); border-color: rgba(110,231,204,0.38); box-shadow: 0 {sc(46)}px {sc(105)}px rgba(0,0,0,0.72), 0 0 {sc(70)}px rgba(61,214,181,0.18); }}
  .shot img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="left">
      <div class="brand">
        <div class="icon"><img src="{icon_uri}" /></div>
        <div class="badge">{badge}</div>
      </div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
      <div class="stages">
        <div class="st"><img src="{stage_uris[1]}" /><span>{s_labels[0]}</span></div>
        <div class="line"></div>
        <div class="st"><img src="{stage_uris[3]}" /><span>{s_labels[1]}</span></div>
        <div class="line"></div>
        <div class="st end"><img src="{stage_uris[6]}" /><span>{s_labels[2]}</span></div>
      </div>
    </div>
    <div class="triptych">
      <div class="shot"><img src="{ui_today}" /></div>
      <div class="shot center"><img src="{ui_sanctuary}" /></div>
      <div class="shot"><img src="{ui_pose}" /></div>
    </div>
  </div>
</body></html>"""


def build_asc_header_html(
    lang: str, stage_uris: dict[int, str], logical_w: int, logical_h: int
) -> str:
    def sc(v: float) -> int:
        return round(v * (logical_h / 1475.0))

    if lang == "en":
        badge_text = "YOGA 2.0 · 100% FREE"
        h1_line1 = "Your daily yoga."
        h1_line2 = "Grow a living garden."
        h1_sz = sc(56)
        sub_text = "Adaptive daily flows, on-device AI posture cues &amp; 6 breathing rhythms."
        sub_sz = sc(23)
        s_labels = ["Seedling", "Bamboo", "Eternal"]
    else:
        badge_text = "YOGA 2.0 · БЕСПЛАТНО"
        h1_line1 = "Йога каждый день."
        h1_line2 = "Расти живой сад."
        h1_sz = sc(54)
        sub_text = "Адаптивные потоки, AI-подсказки осанки на устройстве и 6 техник дыхания."
        sub_sz = sc(22)
        s_labels = ["Росток", "Бамбук", "Вечный сад"]

    bokeh = [
        (11, 22, 18, 0.22, "#3DD6B5"),
        (17, 68, 28, 0.14, "#E5B869"),
        (24, 38, 12, 0.26, "#8AF0DA"),
        (31, 18, 14, 0.16, "#E5B869"),
        (68, 18, 16, 0.18, "#3DD6B5"),
        (77, 74, 24, 0.16, "#E5B869"),
        (84, 30, 14, 0.24, "#8AF0DA"),
        (90, 58, 22, 0.18, "#3DD6B5"),
    ]
    bokeh_html = "".join(
        f'<div style="position:absolute;left:{bx}%;top:{by}%;width:{sc(sz)}px;height:{sc(sz)}px;border-radius:50%;background:{col};opacity:{op};filter:blur({sc(4)}px);pointer-events:none;"></div>'
        for bx, by, sz, op, col in bokeh
    )

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: {logical_w}px; height: {logical_h}px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(135deg, #05110E 0%, #0C261F 52%, #071715 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ position: relative; width: {logical_w}px; height: {logical_h}px; overflow: hidden;
    background-image:
      radial-gradient(circle at 61% 40%, rgba(229,184,105,0.26), transparent 34%),
      radial-gradient(circle at 38% 36%, rgba(61,214,181,0.22), transparent 46%),
      radial-gradient(circle at 12% 45%, rgba(61,214,181,0.10), transparent 28%),
      radial-gradient(circle at 88% 45%, rgba(229,184,105,0.10), transparent 28%); }}
  .halo-inner {{ position: absolute; left: 61%; top: 40%;
    width: {sc(590)}px; height: {sc(590)}px; border-radius: 50%;
    transform: translate(-50%, -50%);
    border: {max(1, sc(1.5))}px solid rgba(110,231,204,0.16);
    box-shadow: 0 0 {sc(80)}px rgba(61,214,181,0.08);
    pointer-events: none; }}
  .halo-outer {{ position: absolute; left: 61%; top: 40%;
    width: {sc(880)}px; height: {sc(880)}px; border-radius: 50%;
    transform: translate(-50%, -50%);
    border: {max(1, sc(1.5))}px solid rgba(229,184,105,0.11);
    pointer-events: none; }}
  .safe-hero {{ position: absolute; left: 50%; top: {sc(320)}px;
    transform: translateX(-50%);
    width: {sc(1150)}px; height: {sc(530)}px;
    display: flex; align-items: center; justify-content: space-between; z-index: 3; }}
  .left-col {{ width: {sc(600)}px; display: flex; flex-direction: column; align-items: flex-start; }}
  .top-pill {{ padding: {sc(8)}px {sc(18)}px; border-radius: 999px;
    background: rgba(229,184,105,0.16); border: {max(1, sc(1.5))}px solid rgba(229,184,105,0.38);
    color: #F4D590; font-size: {sc(17)}px; font-weight: 700; letter-spacing: 0.13em;
    white-space: nowrap; }}
  h1 {{ margin-top: {sc(20)}px; font-family: 'New York', ui-serif, Georgia, serif;
    font-size: {h1_sz}px; font-weight: 700; line-height: 1.07; color: #F7FAF8;
    letter-spacing: -0.02em; }}
  h1 .accent {{ background: linear-gradient(90deg, #8AF0DA 0%, #F2CE88 100%);
    -webkit-background-clip: text; -webkit-text-fill-color: transparent; }}
  .sub {{ margin-top: {sc(18)}px; font-size: {sub_sz}px; line-height: 1.36;
    color: #BDD0C9; max-width: {sc(570)}px; }}
  .evo-strip {{ margin-top: {sc(24)}px; display: inline-flex; align-items: center; gap: {sc(14)}px;
    padding: {sc(10)}px {sc(18)}px; border-radius: 999px;
    background: rgba(8,22,18,0.78); border: {max(1, sc(1.5))}px solid rgba(110,231,204,0.28);
    box-shadow: 0 {sc(14)}px {sc(36)}px rgba(0,0,0,0.40); }}
  .evo-step {{ display: flex; align-items: center; gap: {sc(8)}px; }}
  .evo-step img {{ width: {sc(42)}px; height: {sc(42)}px; border-radius: 50%; object-fit: cover;
    border: {max(1, sc(2))}px solid #3DD6B5; }}
  .evo-step.final img {{ border-color: #E5B869; box-shadow: 0 0 {sc(14)}px rgba(229,184,105,0.42); }}
  .evo-step span {{ font-size: {sc(15)}px; font-weight: 700; color: #F4F7F5; white-space: nowrap; }}
  .evo-arrow {{ font-size: {sc(15)}px; font-weight: 700; color: #74EBD0; opacity: 0.85; }}
  .right-col {{ position: relative; width: {sc(490)}px; height: {sc(510)}px;
    display: flex; align-items: center; justify-content: center; flex-shrink: 0; }}
  .hero-medallion {{ width: {sc(420)}px; height: {sc(420)}px; border-radius: 50%; padding: {sc(10)}px;
    background: linear-gradient(135deg, rgba(229,184,105,0.34), rgba(61,214,181,0.28));
    border: {max(1, sc(2))}px solid rgba(229,184,105,0.46);
    box-shadow: 0 {sc(34)}px {sc(90)}px rgba(0,0,0,0.68), 0 0 {sc(82)}px rgba(229,184,105,0.26); }}
  .hero-medallion-inner {{ width: 100%; height: 100%; border-radius: 50%; padding: {sc(5)}px;
    background: linear-gradient(135deg, #E5B869, #3DD6B5); }}
  .hero-medallion-inner img {{ width: 100%; height: 100%; border-radius: 50%; object-fit: cover; display: block; }}
  .sat-orb {{ position: absolute; border-radius: 50%; padding: {sc(4)}px;
    box-shadow: 0 {sc(18)}px {sc(44)}px rgba(0,0,0,0.60); }}
  .sat-orb img {{ width: 100%; height: 100%; border-radius: 50%; object-fit: cover; display: block; }}
  .sat-top {{ left: 0; top: {sc(18)}px; width: {sc(104)}px; height: {sc(104)}px;
    background: linear-gradient(135deg, #3DD6B5, rgba(110,231,204,0.55)); }}
  .sat-bot {{ right: 0; bottom: {sc(18)}px; width: {sc(108)}px; height: {sc(108)}px;
    background: linear-gradient(135deg, #E5B869, rgba(242,206,136,0.55)); }}
</style></head>
<body>
  <div class="wrap">
    {bokeh_html}
    <div class="halo-outer"></div>
    <div class="halo-inner"></div>
    <div class="safe-hero">
      <div class="left-col">
        <div class="top-pill">{badge_text}</div>
        <h1>{h1_line1}<br><span class="accent">{h1_line2}</span></h1>
        <p class="sub">{sub_text}</p>
        <div class="evo-strip">
          <div class="evo-step"><img src="{stage_uris[1]}" /><span>{s_labels[0]}</span></div>
          <span class="evo-arrow">&rarr;</span>
          <div class="evo-step"><img src="{stage_uris[3]}" /><span>{s_labels[1]}</span></div>
          <span class="evo-arrow">&rarr;</span>
          <div class="evo-step final"><img src="{stage_uris[6]}" /><span>{s_labels[2]}</span></div>
        </div>
      </div>
      <div class="right-col">
        <div class="hero-medallion">
          <div class="hero-medallion-inner"><img src="{stage_uris[6]}" /></div>
        </div>
        <div class="sat-orb sat-top"><img src="{stage_uris[1]}" /></div>
        <div class="sat-orb sat-bot"><img src="{stage_uris[3]}" /></div>
      </div>
    </div>
  </div>
</body></html>"""


def build_search_3x2_html(lang: str, icon_uri: str, stage6_uri: str, ui_sanctuary: str) -> str:
    if lang == "en":
        pill = "100% FREE · ON-DEVICE AI"
        title = "Daily Yoga.<br>Grow Your Tree."
        sub = "Adaptive flows, pose camera coach &amp; 6-stage living garden."
        cta = "Download Free"
        h1_sz = 94
    else:
        pill = "БЕСПЛАТНО · AI НА УСТРОЙСТВЕ"
        title = "Йога каждый день.<br>Расти свой сад."
        sub = "Адаптивные потоки, камера-коуч и живое дерево в 6 этапов."
        cta = "Скачать бесплатно"
        h1_sz = 80

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: 1920px; height: 1280px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(135deg, #071210 0%, #0F231E 56%, #081214 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ position: relative; width: 1920px; height: 1280px; display: flex; align-items: center; justify-content: space-between;
    padding: 96px 116px;
    background-image: radial-gradient(circle at 20% 24%, rgba(61,214,181,0.24), transparent 52%),
                      radial-gradient(circle at 82% 52%, rgba(229,184,105,0.22), transparent 52%); }}
  .left {{ width: 900px; z-index: 2; }}
  .top-row {{ display: flex; align-items: center; gap: 22px; }}
  .icon {{ width: 98px; height: 98px; border-radius: 24px; overflow: hidden; border: 2px solid rgba(255,255,255,0.22); box-shadow: 0 20px 44px rgba(0,0,0,0.45); }}
  .icon img {{ width: 100%; height: 100%; display: block; }}
  .pill {{ padding: 12px 24px; border-radius: 999px; background: rgba(61,214,181,0.16); border: 2px solid rgba(61,214,181,0.34); color: #74EBD0; font-size: 21px; font-weight: 700; letter-spacing: 0.12em; }}
  h1 {{ margin-top: 32px; font-family: 'New York', ui-serif, Georgia, serif; font-size: {h1_sz}px; font-weight: 700; line-height: 1.08; color: #F5F8F6; letter-spacing: -0.02em; }}
  .sub {{ margin-top: 24px; font-size: 34px; line-height: 1.35; color: #B8CBC4; max-width: 820px; }}
  .bottom {{ margin-top: 40px; display: flex; align-items: center; gap: 26px; }}
  .cta {{ padding: 20px 42px; border-radius: 999px; background: linear-gradient(135deg, #3DD6B5, #29B697); color: #061411; font-size: 28px; font-weight: 800; box-shadow: 0 18px 44px rgba(61,214,181,0.30); }}
  .brand-name {{ font-size: 26px; font-weight: 600; color: #E5B869; }}
  .right {{ position: relative; width: 700px; height: 1088px; display: flex; align-items: center; justify-content: flex-end; gap: 26px; z-index: 2; }}
  .tree-portal {{ width: 248px; height: 248px; border-radius: 50%; padding: 6px; background: linear-gradient(135deg, #E5B869, #3DD6B5); box-shadow: 0 32px 76px rgba(0,0,0,0.55), 0 0 56px rgba(229,184,105,0.28); align-self: center; flex-shrink: 0; }}
  .tree-portal img {{ width: 100%; height: 100%; border-radius: 50%; object-fit: cover; display: block; }}
  .ui-card {{ width: 410px; border-radius: 42px; overflow: hidden; border: 3px solid rgba(110,231,204,0.34); box-shadow: 0 38px 92px rgba(0,0,0,0.65); flex-shrink: 0; }}
  .ui-card img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="left">
      <div class="top-row">
        <div class="icon"><img src="{icon_uri}" /></div>
        <div class="pill">{pill}</div>
      </div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
      <div class="bottom">
        <div class="cta">{cta}</div>
        <div class="brand-name">Yoga Coach &amp; relax</div>
      </div>
    </div>
    <div class="right">
      <div class="tree-portal"><img src="{stage6_uri}" /></div>
      <div class="ui-card"><img src="{ui_sanctuary}" /></div>
    </div>
  </div>
</body></html>"""


def build_search_1200_html(lang: str, icon_uri: str, stage6_uri: str, ui_sanctuary: str) -> str:
    if lang == "en":
        pill = "100% FREE · ON-DEVICE AI"
        title = "Daily Yoga.<br>Grow Your Tree."
        sub = "Adaptive flows, pose camera coach &amp; 6-stage living garden."
        cta = "Download Free"
        h1_sz = 62
    else:
        pill = "БЕСПЛАТНО · AI НА УСТРОЙСТВЕ"
        title = "Йога каждый день.<br>Расти свой сад."
        sub = "Адаптивные потоки, камера-коуч и живое дерево в 6 этапов."
        cta = "Скачать бесплатно"
        h1_sz = 53

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: 1200px; height: 628px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(135deg, #071210 0%, #0F231E 56%, #081214 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ position: relative; width: 1200px; height: 628px; display: flex; align-items: center; justify-content: space-between;
    padding: 40px 54px;
    background-image: radial-gradient(circle at 20% 24%, rgba(61,214,181,0.24), transparent 52%),
                      radial-gradient(circle at 82% 52%, rgba(229,184,105,0.22), transparent 52%); }}
  .left {{ width: 620px; z-index: 2; }}
  .top-row {{ display: flex; align-items: center; gap: 16px; }}
  .icon {{ width: 66px; height: 66px; border-radius: 16px; overflow: hidden; border: 1.5px solid rgba(255,255,255,0.22); }}
  .icon img {{ width: 100%; height: 100%; display: block; }}
  .pill {{ padding: 8px 16px; border-radius: 999px; background: rgba(61,214,181,0.16); border: 1.5px solid rgba(61,214,181,0.34); color: #74EBD0; font-size: 14px; font-weight: 700; letter-spacing: 0.12em; }}
  h1 {{ margin-top: 22px; font-family: 'New York', ui-serif, Georgia, serif; font-size: {h1_sz}px; font-weight: 700; line-height: 1.08; color: #F5F8F6; letter-spacing: -0.02em; }}
  .sub {{ margin-top: 16px; font-size: 23px; line-height: 1.32; color: #B8CBC4; max-width: 560px; }}
  .bottom {{ margin-top: 28px; display: flex; align-items: center; gap: 18px; }}
  .cta {{ padding: 14px 28px; border-radius: 999px; background: linear-gradient(135deg, #3DD6B5, #29B697); color: #061411; font-size: 20px; font-weight: 800; box-shadow: 0 12px 30px rgba(61,214,181,0.30); }}
  .brand-name {{ font-size: 18px; font-weight: 600; color: #E5B869; }}
  .right {{ position: relative; width: 470px; height: 550px; display: flex; align-items: center; justify-content: flex-end; gap: 18px; }}
  .tree-portal {{ width: 196px; height: 196px; border-radius: 50%; padding: 4px; background: linear-gradient(135deg, #E5B869, #3DD6B5); box-shadow: 0 24px 60px rgba(0,0,0,0.55), 0 0 40px rgba(229,184,105,0.28); align-self: center; }}
  .tree-portal img {{ width: 100%; height: 100%; border-radius: 50%; object-fit: cover; display: block; }}
  .ui-card {{ width: 256px; border-radius: 28px; overflow: hidden; border: 2px solid rgba(110,231,204,0.34); box-shadow: 0 28px 70px rgba(0,0,0,0.65); }}
  .ui-card img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="left">
      <div class="top-row">
        <div class="icon"><img src="{icon_uri}" /></div>
        <div class="pill">{pill}</div>
      </div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
      <div class="bottom">
        <div class="cta">{cta}</div>
        <div class="brand-name">Yoga Coach &amp; relax</div>
      </div>
    </div>
    <div class="right">
      <div class="tree-portal"><img src="{stage6_uri}" /></div>
      <div class="ui-card"><img src="{ui_sanctuary}" /></div>
    </div>
  </div>
</body></html>"""


def build_event_details_1080_html(lang: str, stage_uris: dict[int, str], ui_sanctuary: str) -> str:
    if lang == "en":
        badge = "LIVING SANCTUARY · 6 STAGES"
        title = "Grow Your Yoga Tree<br>&amp; Living Sanctuary"
        sub = "Earn XP with every pose, breath &amp; meditation — watch your sanctuary evolve from a quiet seedling to the Eternal Sanctuary."
        s_labels = ["Seedling", "Bamboo Grove", "Eternal Sanctuary"]
    else:
        badge = "ЖИВОЙ САД · 6 ЭТАПОВ РОСТА"
        title = "Вырасти свой<br>живой сад практик"
        sub = "Получай XP за каждую асану, дыхание и медитацию — наблюдай, как росток превращается в Вечное святилище."
        s_labels = ["Росток", "Бамбук", "Вечный сад"]

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: 1080px; height: 1920px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: linear-gradient(170deg, #071210 0%, #0E231D 48%, #081210 100%);
    -webkit-font-smoothing: antialiased; }}
  .wrap {{ width: 1080px; height: 1920px; padding: 58px 54px 28px 54px; display: flex; flex-direction: column; align-items: center; justify-content: space-between;
    background-image: radial-gradient(circle at 50% 18%, rgba(61,214,181,0.28), transparent 54%),
                      radial-gradient(circle at 80% 12%, rgba(229,184,105,0.20), transparent 45%); }}
  .top {{ text-align: center; display: flex; flex-direction: column; align-items: center; }}
  .badge {{ padding: 10px 22px; border-radius: 999px; background: rgba(229,184,105,0.16); border: 1.5px solid rgba(229,184,105,0.34); color: #F2CE88; font-size: 20px; font-weight: 700; letter-spacing: 0.14em; }}
  h1 {{ margin-top: 20px; font-family: 'New York', ui-serif, Georgia, serif; font-size: 64px; font-weight: 700; line-height: 1.08; color: #F5F8F6; max-width: 920px; }}
  .sub {{ margin-top: 14px; font-size: 26px; line-height: 1.32; color: #B8CBC4; max-width: 880px; }}
  .ribbon {{ margin-top: 22px; display: flex; align-items: center; gap: 20px; padding: 14px 26px; border-radius: 999px; background: rgba(11,26,22,0.78); border: 1.5px solid rgba(110,231,204,0.28); }}
  .node {{ display: flex; align-items: center; gap: 10px; }}
  .node img {{ width: 58px; height: 58px; border-radius: 50%; object-fit: cover; border: 2px solid #3DD6B5; }}
  .node.gold img {{ border-color: #E5B869; box-shadow: 0 0 22px rgba(229,184,105,0.45); }}
  .node span {{ font-size: 19px; font-weight: 700; color: #F5F8F6; }}
  .conn {{ width: 28px; height: 2px; background: linear-gradient(90deg, #3DD6B5, #E5B869); }}
  .ui {{ width: 620px; border-radius: 44px; overflow: hidden; border: 2px solid rgba(110,231,204,0.30); box-shadow: 0 36px 90px rgba(0,0,0,0.65); }}
  .ui img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="top">
      <div class="badge">{badge}</div>
      <h1>{title}</h1>
      <p class="sub">{sub}</p>
      <div class="ribbon">
        <div class="node"><img src="{stage_uris[1]}" /><span>{s_labels[0]}</span></div>
        <div class="conn"></div>
        <div class="node"><img src="{stage_uris[3]}" /><span>{s_labels[1]}</span></div>
        <div class="conn"></div>
        <div class="node gold"><img src="{stage_uris[6]}" /><span>{s_labels[2]}</span></div>
      </div>
    </div>
    <div class="ui"><img src="{ui_sanctuary}" /></div>
  </div>
</body></html>"""


def build_search_3up_preview_html(lang: str, icon_uri: str, s1: str, s2: str, s3: str) -> str:
    if lang == "en":
        header_lbl = "APP STORE SEARCH RESULTS PREVIEW (EN-US)"
        search_q = "daily yoga sanctuary"
        app_title = "Yoga Coach & relax"
        app_sub = "Daily Flow, Breath & Sanctuary"
        get_btn = "GET"
        cat = "Health & Fitness"
        age = "4+"
        age_lbl = "Age"
        cat_lbl = "Category"
        free_note = "Free · No Paywall"
    else:
        header_lbl = "ПРЕВЬЮ ПОИСКА APP STORE (RU)"
        search_q = "йога и медитация дома"
        app_title = "Yoga Coach: Йога и Медитация"
        app_sub = "Дыхание, растяжка и живой сад"
        get_btn = "ЗАГРУЗИТЬ"
        cat = "Здоровье и фитнес"
        age = "4+"
        age_lbl = "Возраст"
        cat_lbl = "Категория"
        free_note = "Бесплатно · Без подписок"

    return f"""<!doctype html>
<html>
<head><meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: 1320px; height: 1760px; overflow: hidden;
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif;
    background: #0B0D10; color: #F5F6F8; -webkit-font-smoothing: antialiased; }}
  .wrap {{ padding: 48px 52px; }}
  .top-tag {{ font-size: 18px; font-weight: 700; letter-spacing: 0.14em; color: #7C8794; margin-bottom: 24px; }}
  .search-bar {{ display: flex; align-items: center; gap: 16px; padding: 20px 26px; border-radius: 22px; background: #1B1E24; border: 1px solid rgba(255,255,255,0.08); font-size: 30px; color: #EEF1F4; margin-bottom: 34px; }}
  .card {{ padding: 36px; border-radius: 36px; background: #14171C; border: 1.5px solid rgba(255,255,255,0.10); box-shadow: 0 30px 70px rgba(0,0,0,0.45); }}
  .row {{ display: flex; align-items: center; justify-content: space-between; gap: 24px; }}
  .left {{ display: flex; align-items: center; gap: 24px; }}
  .icon {{ width: 128px; height: 128px; border-radius: 28px; overflow: hidden; border: 1.5px solid rgba(255,255,255,0.16); flex-shrink: 0; }}
  .icon img {{ width: 100%; height: 100%; display: block; }}
  .title {{ font-size: 34px; font-weight: 700; color: #FFFFFF; }}
  .sub {{ font-size: 24px; color: #9BA5B0; margin-top: 6px; }}
  .meta {{ font-size: 20px; color: #6F7A86; margin-top: 8px; }}
  .get {{ padding: 14px 32px; border-radius: 999px; background: #0A84FF; color: #FFFFFF; font-size: 22px; font-weight: 700; flex-shrink: 0; }}
  .stats {{ margin-top: 28px; padding: 18px 0; border-top: 1px solid rgba(255,255,255,0.08); border-bottom: 1px solid rgba(255,255,255,0.08);
    display: flex; justify-content: space-around; text-align: center; }}
  .st-val {{ font-size: 24px; font-weight: 700; color: #DDE3EA; }}
  .st-lbl {{ font-size: 16px; color: #7C8794; margin-top: 4px; }}
  .trio {{ margin-top: 30px; display: grid; grid-template-columns: repeat(3, 1fr); gap: 20px; }}
  .trio-item {{ border-radius: 28px; overflow: hidden; border: 1.5px solid rgba(255,255,255,0.12); box-shadow: 0 18px 40px rgba(0,0,0,0.4); }}
  .trio-item img {{ width: 100%; height: auto; display: block; }}
</style></head>
<body>
  <div class="wrap">
    <div class="top-tag">{header_lbl}</div>
    <div class="search-bar">🔍 <span>{search_q}</span></div>
    <div class="card">
      <div class="row">
        <div class="left">
          <div class="icon"><img src="{icon_uri}" /></div>
          <div>
            <div class="title">{app_title}</div>
            <div class="sub">{app_sub}</div>
            <div class="meta">{free_note}</div>
          </div>
        </div>
        <div class="get">{get_btn}</div>
      </div>
      <div class="stats">
        <div><div class="st-val">★★★★★</div><div class="st-lbl">App Store</div></div>
        <div><div class="st-val">{age}</div><div class="st-lbl">{age_lbl}</div></div>
        <div><div class="st-val">{cat}</div><div class="st-lbl">{cat_lbl}</div></div>
      </div>
      <div class="trio">
        <div class="trio-item"><img src="{s1}" /></div>
        <div class="trio-item"><img src="{s2}" /></div>
        <div class="trio-item"><img src="{s3}" /></div>
      </div>
    </div>
  </div>
</body></html>"""


def main() -> None:
    tmp_dir = Path(tempfile.mkdtemp(prefix="yoga_render_"))
    try:
        art_uris = {
            "sanctuary_stage_1": data_uri(ART_ROOT / "sanctuary_stage_1.png"),
            "sanctuary_stage_2": data_uri(ART_ROOT / "sanctuary_stage_2.png"),
            "sanctuary_stage_3": data_uri(ART_ROOT / "sanctuary_stage_3.png"),
            "sanctuary_stage_5": data_uri(ART_ROOT / "sanctuary_stage_5.png"),
            "sanctuary_stage_6": data_uri(ART_ROOT / "sanctuary_stage_6.png"),
            "med_cat_gratitude": data_uri(ART_ROOT / "med_cat_gratitude.png"),
            "achievement_sanctuary_eternal": data_uri(ART_ROOT / "achievement_sanctuary_eternal.png"),
        }
        stage_uris = {
            1: art_uris["sanctuary_stage_1"],
            2: art_uris["sanctuary_stage_2"],
            3: art_uris["sanctuary_stage_3"],
            5: art_uris["sanctuary_stage_5"],
            6: art_uris["sanctuary_stage_6"],
        }
        icon_light_uri = data_uri(APP_ICON_LIGHT)

        asc_header_only = "--asc-header-only" in sys.argv
        banners_only = "--banners-only" in sys.argv or asc_header_only

        if not banners_only:
            for legacy_dir in (OUT_ROOT / "iphone-6.9", OUT_ROOT / "ipad-13"):
                legacy_dir.mkdir(parents=True, exist_ok=True)
                for old in legacy_dir.glob("*.png"):
                    old.unlink()

            jobs: list[tuple[str, int, int, Path, str]] = []
            for device_key, (W, H) in SPECS.items():
                for lang in ("en", "ru"):
                    out_dir = OUT_ROOT / lang / device_key
                    out_dir.mkdir(parents=True, exist_ok=True)
                    for old in out_dir.glob("*.png"):
                        old.unlink()

                    for shot in SHOTS:
                        raw_name = (
                            shot.raw_file_ipad
                            if (device_key == "ipad-13" and shot.raw_file_ipad)
                            else shot.raw_file
                        )
                        raw_path = RAW_ROOT / device_key / lang / raw_name
                        if not raw_path.exists():
                            raise FileNotFoundError(f"Missing raw capture: {raw_path}")
                        raw_uri = data_uri(raw_path)
                        html = build_screenshot_html(shot, device_key, lang, raw_uri, art_uris)
                        out_path = out_dir / shot.out_file
                        jobs.append((html, W, H, out_path, f"{device_key}/{lang}/{shot.out_file}"))

            with ThreadPoolExecutor(max_workers=4) as pool:
                futs = {
                    pool.submit(render_html_to_rgb_png, html, W, H, out_path, tmp_dir): label
                    for html, W, H, out_path, label in jobs
                }
                for fut in as_completed(futs):
                    fut.result()
                    print(f"OK {futs[fut]}", flush=True)

            # Sync EN sets to legacy iphone-6.9/ and ipad-13/ mirrors
            for device_key in SPECS:
                for shot in SHOTS:
                    shutil.copy2(
                        OUT_ROOT / "en" / device_key / shot.out_file,
                        OUT_ROOT / device_key / shot.out_file,
                    )

        # Render Header & Search Banners (EN + RU) using the new Terracotta Zen AppIcon & Variant A 3-up preview
        banner_jobs: list[tuple[str, int, int, int, Path, str]] = []
        for lang in ("en", "ru"):
            banner_dir = OUT_ROOT / "banners" / lang
            banner_dir.mkdir(parents=True, exist_ok=True)
            if not asc_header_only:
                for old in banner_dir.glob("*.png"):
                    old.unlink()

            if asc_header_only:
                banner_jobs.append((
                    build_asc_header_html(lang, stage_uris, logical_w=2622, logical_h=1475),
                    5244,
                    2950,
                    2,
                    banner_dir / "header-banner-5244x2950.png",
                    f"banners/{lang}/header-banner-5244x2950.png",
                ))
                continue

            raw_today = data_uri(RAW_ROOT / "iphone-6.9" / lang / "01_today.png")
            raw_sanctuary = data_uri(RAW_ROOT / "iphone-6.9" / lang / "02_sanctuary_night.png")
            raw_pose = data_uri(RAW_ROOT / "iphone-6.9" / lang / "03_pose_guide.png")
            s1 = data_uri(OUT_ROOT / lang / "iphone-6.9" / "01-daily-flow.png")
            s2 = data_uri(OUT_ROOT / lang / "iphone-6.9" / "02-living-sanctuary.png")
            s3 = data_uri(OUT_ROOT / lang / "iphone-6.9" / "03-ai-camera-coach.png")

            banner_jobs.extend([
                (build_header_1920_html(lang, icon_light_uri, stage_uris, raw_today, raw_sanctuary), 1920, 1080, 1, banner_dir / "header-banner-1920x1080.png", f"banners/{lang}/header-banner-1920x1080.png"),
                (build_asc_header_html(lang, stage_uris, logical_w=2622, logical_h=1475), 5244, 2950, 2, banner_dir / "header-banner-5244x2950.png", f"banners/{lang}/header-banner-5244x2950.png"),
                (build_header_wide_2560_html(lang, icon_light_uri, stage_uris, raw_today, raw_sanctuary, raw_pose), 2560, 1080, 1, banner_dir / "header-banner-wide-2560x1080.png", f"banners/{lang}/header-banner-wide-2560x1080.png"),
                (build_asc_header_html(lang, stage_uris, logical_w=1920, logical_h=823), 3840, 1646, 2, banner_dir / "header-banner-wide-3840x1646.png", f"banners/{lang}/header-banner-wide-3840x1646.png"),
                (build_search_1200_html(lang, icon_light_uri, stage_uris[6], raw_sanctuary), 1200, 628, 1, banner_dir / "search-banner-1200x628.png", f"banners/{lang}/search-banner-1200x628.png"),
                (build_search_3x2_html(lang, icon_light_uri, stage_uris[6], raw_sanctuary), 1920, 1280, 1, banner_dir / "search-banner-1920x1280.png", f"banners/{lang}/search-banner-1920x1280.png"),
                (build_search_3x2_html(lang, icon_light_uri, stage_uris[6], raw_sanctuary), 3840, 2560, 2, banner_dir / "search-banner-3840x2560.png", f"banners/{lang}/search-banner-3840x2560.png"),
                (build_event_details_1080_html(lang, stage_uris, raw_sanctuary), 1080, 1920, 1, banner_dir / "search-event-details-1080x1920.png", f"banners/{lang}/search-event-details-1080x1920.png"),
                (build_search_3up_preview_html(lang, icon_light_uri, s1, s2, s3), 1320, 1760, 1, banner_dir / "search-results-3up-preview.png", f"banners/{lang}/search-results-3up-preview.png"),
            ])

        with ThreadPoolExecutor(max_workers=4) as pool:
            futs = {
                pool.submit(render_html_to_rgb_png, html, W, H, out_path, tmp_dir, scale): label
                for html, W, H, scale, out_path, label in banner_jobs
            }
            for fut in as_completed(futs):
                fut.result()
                print(f"OK {futs[fut]}", flush=True)

        print("ALL_RENDERING_COMPLETE", flush=True)
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


if __name__ == "__main__":
    main()
