#!/usr/bin/env python3
"""Generate ElevenLabs studio voice cues, soundscapes, and SFX for Yoga Coach & relax."""

from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "assets" / "audio_raw"
ENV_PATH = ROOT / ".env"

BASE_URL = "https://api.elevenlabs.io/v1"
PREFERRED_VOICES = ("Sarah", "Lily", "Bella", "Charlotte", "Rachel", "Aria", "Alice", "Matilda")

SOUNDSCAPES: list[tuple[str, str, float]] = [
    ("amb_temple_rain", "Soft gentle tropical rain falling on wooden temple roof eaves with distant tranquil garden stillness, calm meditation ambiance, no thunder, no voices", 22.0),
    ("amb_cedar_forest", "Peaceful serene cedar mountain forest breeze rustling soft needles with warm organic stillness, meditative nature bed, no harsh wind, no voices", 22.0),
    ("amb_tibetan_bowls", "Warm resonant harmonic crystal and Tibetan singing bowls sustaining long peaceful temple overtones in tranquil sanctuary, slow ambient wash, no voices", 22.0),
    ("amb_ocean_dusk", "Slow calm gentle ocean waves lapping onto smooth pebbles at twilight dusk, peaceful rhythmic tide for yoga relaxation, no harsh surf, no voices", 22.0),
    ("amb_morning_birds", "Soft serene dawn garden atmosphere with delicate distant songbirds and gentle sunlit breeze, peaceful morning yoga ambiance, no voices", 22.0),
    ("amb_night_cosmos", "Deep velvety ambient drone pad in warm low celestial fifths with subtle shimmering stardust stillness for deep meditation and sleep, no voices", 22.0),
]

SFX_CLIPS: list[tuple[str, str, float]] = [
    ("sfx_bowl_start", "Single pure warm bronze Tibetan singing bowl strike with serene blooming resonance and smooth natural decay", 4.0),
    ("sfx_bowl_end", "Warm harmonic crystal meditation bowl chime with peaceful sustained ring fading softly into silence", 4.0),
    ("sfx_wood_chime", "Soft warm bamboo wooden meditation chime single gentle tap with natural sanctuary acoustics", 2.0),
    ("sfx_lock_on", "Crisp delicate jade crystalline two-note ascending chime confirming mindful alignment, clean UI bell", 1.5),
    ("sfx_hold_complete", "Warm uplifting harmonic mallet triad chime signaling completed yoga pose hold, calm bright bell", 2.2),
    ("sfx_breath_inhale", "Soft airy rising jade wind chime shimmer smoothly blooming upward for gentle breath inhale cue", 1.8),
    ("sfx_breath_hold", "Minimal tranquil suspended warm glass tone hover cue, centered still soft bell", 1.4),
    ("sfx_breath_exhale", "Warm descending soft cedar chime and silky warm pad breath release downward cue", 2.0),
    ("sfx_stage_up", "Magical warm sanctuary harmonic bloom chord with shimmering celesta bells ascending peacefully", 3.2),
    ("sfx_trophy_unlock", "Refined celebratory warm golden chime arpeggio, subtle luminous luxury wellness award sound", 2.8),
    ("sfx_ui_tap", "Ultra soft tactile wooden pebble click, minimalist luxury matte UI micro sound", 0.6),
    ("sfx_ui_toggle", "Crisp soft frosted ceramic switch blip, gentle minimalist UI toggle", 0.7),
    ("sfx_session_complete", "Serene triumphant warm lotus harp and singing bowl resolution chord fading peacefully", 3.5),
    ("sfx_countdown_tick", "Quiet rounded warm muted temple woodblock soft tick for mindful timer", 0.6),
]

POSE_CUES_EN: list[tuple[str, str]] = [
    ("balasana", "Rest your hips back toward your heels, soften your shoulders, and breathe smoothly in Child's Pose."),
    ("bridge", "Press your feet firmly down, lift your hips steadily, and open your chest into Bridge Pose."),
    ("cat_cow", "Flow smoothly between a gentle arch on your inhale and a rounded spine on your exhale."),
    ("cobra", "Draw your elbows close, lengthen your heart forward, and rise lightly into Cobra Pose."),
    ("corpse", "Release every muscle into the mat, soften your breath, and rest completely still in Savasana."),
    ("downward_dog", "Press through your palms, lift your hips high, and lengthen your spine in Downward Dog."),
    ("tadasana", "Root evenly through both feet, lengthen the crown of your head, and stand tall in Mountain Pose."),
    ("vrksasana", "Find a steady gaze ahead, ground through your standing leg, and balance calmly in Tree Pose."),
    ("warrior_i", "Square your hips forward, bend deeply into your front knee, and reach tall in Warrior One."),
    ("warrior_ii", "Open your hips wide, extend your arms strongly, and gaze softly past your front fingertips."),
    ("boat", "Lift your chest tall, engage your core, and float your legs steadily in Boat Pose."),
    ("plank", "Press the floor away, lengthen from heels to crown, and hold a strong, steady Plank."),
    ("seated_forward_bend", "Sit tall first, hinge calmly from your hips, and fold forward over extended legs."),
    ("seated_twist", "Lengthen upward through your spine, then rotate gently from your waist with each exhale."),
    ("triangle", "Ground through both feet, reach long over your front leg, and open your chest in Triangle Pose."),
    ("utkatasana", "Sink your hips back as if sitting in a chair, keep your chest lifted, and breathe steadily."),
    ("bakasana", "Spread your fingers wide, shift weight softly forward, and lift cleanly with engaged core in Crow."),
    ("camel", "Press your shins down, lift your sternum upward, and open gracefully into Camel Pose."),
    ("half_moon", "Root into your standing leg, stack your hips open, and extend steadily in Half Moon Pose."),
    ("pigeon", "Square your hips smoothly, soften your jaw, and breathe deep release into Pigeon Pose."),
]

POSE_CUES_RU: list[tuple[str, str]] = [
    ("balasana", "Опустите таз к пяткам, расслабьте плечи и дышите мягко и ровно в позе Ребёнка."),
    ("bridge", "Плотно упритесь стопами в коврик, плавно поднимите таз и раскройте грудную клетку в Мосте."),
    ("cat_cow", "Плавно перетекайте между мягким прогибом на вдохе и округлением спины на выдохе."),
    ("cobra", "Прижмите локти к корпусу, потянитесь сердцем вперёд и мягко приподнимитесь в позе Кобры."),
    ("corpse", "Полностью отпустите напряжение в коврик, смягчите дыхание и отдохните в Шавасане."),
    ("downward_dog", "Оттолкнитесь ладонями, направьте таз вверх и вытяните позвоночник в Собаке мордой вниз."),
    ("tadasana", "Распределите вес на обе стопы, вытянитесь макушкой вверх и встаньте ровно в позе Горы."),
    ("vrksasana", "Зафиксируйте спокойный взгляд, укрепите опорную ногу и держите равновесие в позе Дерева."),
    ("warrior_i", "Разверните таз вперёд, согните переднее колено и вытяните руки вверх в позе Воина один."),
    ("warrior_ii", "Раскройте бёдра в сторону, вытяните руки в линию и мягко смотрите за передней ладонью."),
    ("boat", "Вытяните спину, включите центр корпуса и уверенно удерживайте баланс в позе Лодки."),
    ("plank", "Оттолкнитесь от пола, выстройте ровную линию от пяток до макушки и держите сильную Планку."),
    ("seated_forward_bend", "Вытяните позвоночник вверх и плавно наклонитесь вперёд от тазобедренных суставов."),
    ("seated_twist", "Сначала вытянитесь макушкой вверх, затем мягко скрутитесь в талии с очередным выдохом."),
    ("triangle", "Упритесь обеими стопами, вытяните бок над передней ногой и раскройте грудь в Треугольнике."),
    ("utkatasana", "Отведите таз назад, удерживайте грудную клетку раскрытой и дышите ровно в позе Стула."),
    ("bakasana", "Широко расставьте пальцы, мягко перенесите вес вперёд и сгруппируйтесь в позе Ворона."),
    ("camel", "Упритесь голенями в пол, направьте грудину вверх и плавно раскройтесь в позе Верблюда."),
    ("half_moon", "Стабилизируйте опорную ногу, раскройте таз в сторону и держите ровный баланс в Полумесяце."),
    ("pigeon", "Выровняйте таз, расслабьте челюсть и направьте глубокий спокойный выдох в позу Голубя."),
]

FLOW_CUES_EN: list[tuple[str, str]] = [
    ("breath_inhale", "Breathe in gently and slowly."),
    ("breath_hold", "Hold softly, steady and calm."),
    ("breath_exhale", "Exhale slowly, releasing tension."),
    ("hold_complete", "Beautiful stillness. Gently transition when ready."),
    ("session_complete", "Your practice is complete. Carry this calm with you."),
]

FLOW_CUES_RU: list[tuple[str, str]] = [
    ("breath_inhale", "Сделайте мягкий и плавный вдох."),
    ("breath_hold", "Спокойная пауза, сохраняйте лёгкость."),
    ("breath_exhale", "Медленный выдох, отпускайте напряжение."),
    ("hold_complete", "Отличная выдержка. Плавно переходите дальше."),
    ("session_complete", "Практика завершена. Сохраните это спокойствие внутри."),
]

MEDITATION_INTROS_EN: list[tuple[str, str]] = [
    ("morning_intention", "Welcome the morning stillness. Set a clear, gentle intention for the day ahead."),
    ("breath_awareness", "Bring your full attention to the natural rhythm of your breath entering and leaving."),
    ("body_scan", "Soften from the crown of your head down to your toes, noticing each sensation kindly."),
    ("loving_kindness", "Rest in warmth around your heart, offering peace first to yourself and then outward."),
    ("anxiety_grounding", "Feel the solid support beneath your body right now. You are safe in this moment."),
    ("stress_release", "With every unhurried exhale, let today's effort melt gently off your shoulders."),
]

MEDITATION_INTROS_RU: list[tuple[str, str]] = [
    ("morning_intention", "Поприветствуйте утреннюю тишину и мягко выберите ясное намерение на сегодняшний день."),
    ("breath_awareness", "Переведите спокойное внимание на естественный ритм каждого вдоха и выдоха."),
    ("body_scan", "Постепенно смягчите тело от макушки до кончиков пальцев, бережно наблюдая ощущения."),
    ("loving_kindness", "Почувствуйте тепло в центре груди и пожелайте спокойствия себе и окружающему миру."),
    ("anxiety_grounding", "Ощутите надёжную опору под собой прямо сейчас. В этом моменте вы в безопасности."),
    ("stress_release", "С каждым неторопливым выдохом позвольте усталости мягко стечь с ваших плеч."),
]


def load_api_key() -> str:
    if env_val := os.environ.get("ELEVENLABS_API_KEY", "").strip():
        return env_val
    if ENV_PATH.exists():
        for raw_line in ENV_PATH.read_text(encoding="utf-8").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k.strip() == "ELEVENLABS_API_KEY":
                return v.strip().strip('"').strip("'")
    raise RuntimeError("Missing ELEVENLABS_API_KEY in environment or .env")


def api_json(url: str, api_key: str) -> dict:
    req = urllib.request.Request(url, headers={"xi-api-key": api_key, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def api_post_audio(url: str, api_key: str, payload: dict) -> bytes:
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
        },
    )
    with urllib.request.urlopen(req, timeout=90) as resp:
        return resp.read()


def pick_voice(voices_resp: dict) -> tuple[str, str]:
    voices = voices_resp.get("voices", [])
    by_name = {v.get("name", "").split(" ")[0].lower(): v for v in voices}
    for pref in PREFERRED_VOICES:
        if pref.lower() in by_name:
            v = by_name[pref.lower()]
            return v["voice_id"], v["name"]
    for v in voices:
        labels = v.get("labels", {}) or {}
        if labels.get("gender") == "female":
            return v["voice_id"], v["name"]
    if not voices:
        raise RuntimeError("No voices returned from /v1/voices")
    return voices[0]["voice_id"], voices[0]["name"]


def generate_item(out_path: Path, fn) -> bool:
    if out_path.exists() and out_path.stat().st_size > 2048:
        print(f"SKIP existing {out_path.name}")
        return True
    for attempt in range(3):
        try:
            audio = fn()
            if len(audio) < 1024:
                raise RuntimeError(f"Unexpected tiny response ({len(audio)} bytes)")
            out_path.write_bytes(audio)
            print(f"OK {out_path.name} ({len(audio) // 1024} KB)")
            return True
        except urllib.error.HTTPError as err:
            body = err.read().decode("utf-8", errors="ignore")[:240]
            print(f"HTTP {err.code} on {out_path.name}: {body}", file=sys.stderr)
            if "quota_exceeded" in body or err.code == 402:
                raise StopIteration(f"Quota reached before {out_path.name}") from err
            if err.code == 401:
                raise RuntimeError(f"Auth fatal error HTTP {err.code}: {body}") from err
            if err.code == 429 and attempt < 2:
                time.sleep(2.0 * (attempt + 1))
                continue
            return False
        except Exception as err:
            print(f"ERR on {out_path.name}: {err}", file=sys.stderr)
            if attempt < 2:
                time.sleep(1.5)
                continue
            return False
    return False


def main() -> int:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    api_key = load_api_key()

    sub = api_json(f"{BASE_URL}/user/subscription", api_key)
    tier = sub.get("tier", "unknown")
    used = sub.get("character_count", 0)
    limit = sub.get("character_limit", 0)
    remaining = max(0, limit - used)
    print(f"ElevenLabs subscription tier={tier}, used={used}/{limit}, remaining={remaining} chars")

    voices_resp = api_json(f"{BASE_URL}/voices", api_key)
    voice_id, voice_name = pick_voice(voices_resp)
    print(f"Selected studio voice: {voice_name} ({voice_id})")

    failures = 0

    for name, prompt, duration in SOUNDSCAPES:
        ok = generate_item(
            RAW_DIR / f"{name}.mp3",
            lambda p=prompt, d=duration: api_post_audio(
                f"{BASE_URL}/sound-generation",
                api_key,
                {"text": p, "duration_seconds": d, "prompt_influence": 0.35},
            ),
        )
        failures += int(not ok)

    for name, prompt, duration in SFX_CLIPS:
        ok = generate_item(
            RAW_DIR / f"{name}.mp3",
            lambda p=prompt, d=duration: api_post_audio(
                f"{BASE_URL}/sound-generation",
                api_key,
                {"text": p, "duration_seconds": d, "prompt_influence": 0.45},
            ),
        )
        failures += int(not ok)

    tts_url = f"{BASE_URL}/text-to-speech/{voice_id}?output_format=mp3_44100_128"
    tts_batches: list[tuple[str, str]] = []
    tts_batches += [(f"voice_en_pose_{k}", t) for k, t in POSE_CUES_EN]
    tts_batches += [(f"voice_ru_pose_{k}", t) for k, t in POSE_CUES_RU]
    tts_batches += [(f"voice_en_{k}", t) for k, t in FLOW_CUES_EN]
    tts_batches += [(f"voice_ru_{k}", t) for k, t in FLOW_CUES_RU]
    tts_batches += [(f"voice_en_med_{k}_intro", t) for k, t in MEDITATION_INTROS_EN]
    tts_batches += [(f"voice_ru_med_{k}_intro", t) for k, t in MEDITATION_INTROS_RU]

    for clip_name, text in tts_batches:
        try:
            ok = generate_item(
                RAW_DIR / f"{clip_name}.mp3",
                lambda txt=text: api_post_audio(
                    tts_url,
                    api_key,
                    {
                        "text": txt,
                        "model_id": "eleven_multilingual_v2",
                        "voice_settings": {
                            "stability": 0.58,
                            "similarity_boost": 0.78,
                            "style": 0.15,
                            "use_speaker_boost": True,
                        },
                    },
                ),
            )
            failures += int(not ok)
        except StopIteration as stop:
            print(f"Stopped early ({stop}); remaining optional clips will use VoiceCoach fallback.")
            break

    sub_after = api_json(f"{BASE_URL}/user/subscription", api_key)
    print(f"Finished generation. failures={failures}, chars_after={sub_after.get('character_count')}/{sub_after.get('character_limit')}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
