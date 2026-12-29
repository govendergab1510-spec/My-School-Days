# After Bell Brawl

A vibrant, high-definition **2.5D anime school-life and brawling game** built in **Godot 4.8-stable** (`gl_compatibility` renderer) targeting Android (`arm64-v8a` & `armeabi-v7a`, 4 GB RAM, Mali-G57 GPU) at crisp `1920×1080` (`canvas_items` / `expand`) resolution.

## Architecture Highlights
- **ONLY `.png` Visuals**: Zero `.glb` 3D models and zero `ColorRect` / `Polygon2D` / `CSGBox` placeholders for characters, props, or world geometry.
- **Individual Articulated 2.5D Paper-Doll Rigs (`scripts/rigs/PaperDollRig.gd`)**: Every character (`player`, `npc_delinquent`, `npc_rival`, `npc_class_rep`, `npc_teacher`, `npc_club_member`, `npc_hall_monitor`) has its own unique subfolder under `assets/sprites/characters/<id>/` with 10 separate joint-attached `.png` body parts on rotating `Node3D` pivots (`neck`, `shoulders`, `elbows`, `hips`, `knees`). Only the root visual `Node3D` rotates horizontally toward `Camera3D`, limbs use `BILLBOARD_DISABLED` with clean Z-depth offsets, all sprites use `ALPHA_CUT_OPAQUE_PREPASS`, and grounded oval blob shadow `Sprite3D`s sit beneath characters and props.
- **2.5D Anime Campus (`scripts/world/SchoolWorld.gd`)**: Continuous cherry-blossom schoolyard, main hallway, and classroom with seamless tiled `.png` surfaces (`shaders/anime_world_cel.gdshader`), `~38°` tilted `Camera3D`, subtle pastel distance fog in `WorldEnvironment`, sakura petals, comic hit FX, hit-stop frames, and throwable school desks!
- **ElevenLabs Audio (`scripts/generate_audio.py`)**: Uses ElevenLabs TTS (`eleven_multilingual_v2`) and Sound Generation (`eleven_text_to_sound_v3`) APIs to populate `assets/audio/voices/*.mp3` and `assets/audio/sfx/*.mp3`. Exits cleanly with code `0` if `ELEVENLABS_API_KEY` is missing. `AudioManager.gd` checks file existence before playing so missing audio never crashes.
- **Background Remover (`scripts/remove_bg.py`)**: Strips solid white backgrounds from `assets/sprites/` recursively (skipping `assets/sprites/textures/`), optional `--use-rembg` support, preserving up to **1080p (`1920px` max dimension)**.

## Android Controls
- **Bottom-Left**: Multi-touch Virtual Thumbstick (`Thumbstick.gd`)
- **Bottom-Right**: `PUNCH` (3-hit jab/hook/kick combo), `JUMP`, and `GRAB / TALK` (pick up/throw school desks or talk to NPCs!)
- **Keyboard (Desktop Testing)**: `WASD`/Arrows to move, `Space` to jump, `J`/`Z` to punch/kick, `E`/`K` to grab/throw/talk.
