#!/usr/bin/env python3
"""ElevenLabs API Audio Generator for After Bell Brawl.

Reads ELEVENLABS_API_KEY from os.environ.get("ELEVENLABS_API_KEY").
Exits cleanly with exit code 0 if ELEVENLABS_API_KEY is not set.

Uses:
  - Text-to-Speech API: POST https://api.elevenlabs.io/v1/text-to-speech/{voice_id} (eleven_multilingual_v2)
  - Sound Generation API: POST https://api.elevenlabs.io/v1/sound-generation (eleven_text_to_sound_v3)
Saves .mp3 clips into assets/audio/voices/ and assets/audio/sfx/.
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VOICES_DIR = ROOT / "assets" / "audio" / "voices"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
API_BASE = "https://api.elevenlabs.io/v1"

# Each voice clip maps to a preferred voice archetype + text line
VOICE_LINES = [
	("player_start", "male_young", "Let's go! After bell, it's showtime!"),
	("player_hia", "male_young", "Ha! Take that!"),
	("player_throw", "male_young", "Heads up! Incoming desk!"),
	("delinquent_taunt", "male_deep", "Hey! Nobody crosses my schoolyard without a fight!"),
	("rival_taunt", "male_cool", "Show me your strongest combo after the bell!"),
	("class_rep_greet", "female_young", "Excuse me! Please keep the hallway tidy before class!"),
	("teacher_shout", "male_mature", "Hey! Settle down right now, or it's after-school detention!"),
	("club_cheer", "female_bright", "Track club rules! Keep jumping and keep your spirit high!"),
	("monitor_warn", "male_cool", "No running in the hallway — unless we're sparring!"),
	("bell_brawl_announcer", "male_deep", "The bell has rung! After Bell Brawl begins!"),
	("ko_announcer", "male_deep", "Knockout! What a hit!"),
]

# Sound effects via ElevenLabs Sound Generation API (SFX v3)
SFX_PROMPTS = [
	("punch_light", "Crisp anime fighting game light punch impact snap, short and punchy", 0.6),
	("punch_heavy", "Heavy dramatic anime punch smash with brief bass thump and impact crack", 0.9),
	("kick_whoosh", "Fast martial arts spinning kick air whoosh followed by sharp slap", 0.7),
	("desk_crash", "Wooden school desk crashing and rattling loudly on a tiled floor", 1.2),
	("jump_pop", "Quick energetic sneaker jump whoosh pop from concrete", 0.5),
	("ko_ding", "Bright boxing ring bell ding ding knockout chime", 1.4),
	("school_bell", "Classic cheerful Japanese school chime bell melody ringing across a courtyard", 3.0),
	("footstep", "Single quick rubber sneaker footstep tap on school hallway tile", 0.5),
	("ui_click", "Crisp upbeat anime arcade button click chime", 0.5),
]


def _http_json(url: str, api_key: str, method: str = "GET", payload: dict | None = None) -> bytes:
	data = json.dumps(payload).encode("utf-8") if payload is not None else None
	headers = {
		"xi-api-key": api_key,
		"Accept": "audio/mpeg" if method == "POST" else "application/json",
	}
	if data is not None:
		headers["Content-Type"] = "application/json"
	req = urllib.request.Request(url, data=data, headers=headers, method=method)
	with urllib.request.urlopen(req, timeout=45) as resp:
		return resp.read()


def _pick_voices(api_key: str) -> dict[str, str]:
	"""Query /v1/voices to pick real available voice IDs on the user's account."""
	male_ids: list[str] = []
	female_ids: list[str] = []
	all_ids: list[str] = []
	try:
		raw = _http_json(f"{API_BASE}/voices", api_key, method="GET")
		data = json.loads(raw.decode("utf-8"))
		for v in data.get("voices", []):
			vid = v.get("voice_id", "")
			if not vid:
				continue
			all_ids.append(vid)
			gender = str(v.get("labels", {}).get("gender", "")).lower()
			if gender == "female":
				female_ids.append(vid)
			elif gender == "male":
				male_ids.append(vid)
	except Exception as exc:
		print(f"[generate_audio] Warning: could not query /v1/voices ({exc}); using fallback IDs.")

	# Classic public premade fallbacks if account query failed
	if not all_ids:
		all_ids = ["pNInz6obpgDQGcFmaJgB"]  # Adam
	if not male_ids:
		male_ids = all_ids
	if not female_ids:
		female_ids = all_ids

	return {
		"male_young": male_ids[0],
		"male_cool": male_ids[1 % len(male_ids)],
		"male_deep": male_ids[2 % len(male_ids)],
		"male_mature": male_ids[3 % len(male_ids)],
		"female_young": female_ids[0],
		"female_bright": female_ids[1 % len(female_ids)],
	}


def generate_tts(api_key: str, voice_id: str, text: str, out_path: Path) -> bool:
	url = f"{API_BASE}/text-to-speech/{voice_id}?output_format=mp3_44100_128"
	payload = {
		"text": text,
		"model_id": "eleven_multilingual_v2",
		"voice_settings": {
			"stability": 0.42,
			"similarity_boost": 0.78,
			"style": 0.55,
			"use_speaker_boost": True,
		},
	}
	for attempt in range(3):
		try:
			audio = _http_json(url, api_key, method="POST", payload=payload)
			out_path.write_bytes(audio)
			print(f"[generate_audio] VOICE saved {out_path.name} ({len(audio)} bytes)")
			return True
		except urllib.error.HTTPError as e:
			body = e.read().decode("utf-8", errors="ignore")[:240]
			print(f"[generate_audio] TTS HTTP {e.code} for {out_path.name}: {body}")
			if e.code in (429, 500, 502, 503):
				time.sleep(1.5 * (attempt + 1))
				continue
			return False
		except Exception as e:
			print(f"[generate_audio] TTS error for {out_path.name}: {e}")
			return False
	return False


def generate_sfx(api_key: str, prompt: str, duration: float, out_path: Path) -> bool:
	url = f"{API_BASE}/sound-generation"
	payload = {
		"text": prompt,
		"model_id": "eleven_text_to_sound_v3",
		"duration_seconds": max(0.5, min(30.0, float(duration))),
		"prompt_influence": 0.55,
	}
	for attempt in range(3):
		try:
			audio = _http_json(url, api_key, method="POST", payload=payload)
			out_path.write_bytes(audio)
			print(f"[generate_audio] SFX saved {out_path.name} ({len(audio)} bytes)")
			return True
		except urllib.error.HTTPError as e:
			body = e.read().decode("utf-8", errors="ignore")[:240]
			print(f"[generate_audio] SFX HTTP {e.code} for {out_path.name}: {body}")
			if e.code in (429, 500, 502, 503):
				time.sleep(1.5 * (attempt + 1))
				continue
			return False
		except Exception as e:
			print(f"[generate_audio] SFX error for {out_path.name}: {e}")
			return False
	return False


def main() -> int:
	ap = argparse.ArgumentParser(description="Generate ElevenLabs voices and SFX for After Bell Brawl.")
	ap.add_argument("--force", action="store_true", help="Regenerate files even if they already exist.")
	args = ap.parse_args()

	VOICES_DIR.mkdir(parents=True, exist_ok=True)
	SFX_DIR.mkdir(parents=True, exist_ok=True)

	api_key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
	if not api_key:
		print("[generate_audio] ELEVENLABS_API_KEY not set — skipping audio generation cleanly.")
		return 0

	voices = _pick_voices(api_key)
	for clip_id, archetype, line in VOICE_LINES:
		out_path = VOICES_DIR / f"{clip_id}.mp3"
		if out_path.exists() and not args.force:
			print(f"[generate_audio] Skipping existing {out_path.name}")
			continue
		generate_tts(api_key, voices[archetype], line, out_path)

	for sfx_id, prompt, dur in SFX_PROMPTS:
		out_path = SFX_DIR / f"{sfx_id}.mp3"
		if out_path.exists() and not args.force:
			print(f"[generate_audio] Skipping existing {out_path.name}")
			continue
		generate_sfx(api_key, prompt, dur, out_path)

	print("[generate_audio] Finished ElevenLabs audio pass!")
	return 0


if __name__ == "__main__":
	sys.exit(main())
