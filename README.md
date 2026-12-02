# Godot Project Template
    
A feature-rich **Godot 4.7** starter template for 2D and 3D games, including singleplayer, LAN/direct-IP
multiplayer, save/load persistence, inventory, objectives, accessibility settings, debug tooling, and Android / Google Play Game Services
integration.
            
## Features
                                                                                                                                              
- **Main Menu & Multiplayer Lobby** (`Scenes/Levels/main_menu.tscn`, `Scripts/MainMenu/main_menu.gd`)
  - Singleplayer launch, LAN server discovery/broadcasting, Direct/Wi-Fi Direct IP join, lobby player list, and randomized usernames via
  `NetworkHandler`.
  - Dynamic **Credits** panel parsed from `credits.txt`.
- **2D & 3D Player / Actor Controllers** (`Scripts/Actor/`)
  - Base `Actor2D`, `Actor3D`, and `Controller` classes, plus ready-to-use `FPSController` and `TopDownController` setups.
- **Pause Menu & Accessibility** (`Scenes/PauseMenu/`, `Scripts/PauseMenu/`)
  - Input rebinding (`rebindable_saver.gd`), audio/gameplay settings (`GameplaySettings`), gamma adjustment (`gamma_screen_shader.gdshader`), 
  and colorblind filter (`colorblind_screen_shader.gdshader`).
- **Level Management & Shader Warm-Up** (`Scripts/LevelManager/`, `Scripts/ParentEnvironment/`)
  - `LevelManager` scene transitions with `ShaderWarmup` (`shader_warmup.tscn`) to reduce pipeline compilation stutter.
  - `ParentEnvironment` / `SubEnvironment` for per-level `Environment` overrides.
- **Inventory & Items** (`Scripts/Inventory/`, `Scenes/UI/inventory_ui.tscn`)
  - Slot-based `Inv`, `InvSlot`, and `InvItem` resources with stacking, slot swapping/merging, JSON serialization, `InventoryUI`, tooltips
  (`ItemTooltip`), and server-validated multiplayer RPCs.
- **Objectives & Rewards** (`Scripts/Objective/`, `Scenes/UI/objective_ui.tscn`)
  - Modular `Objective` types (`GetItemObjective`, `LocationObjective`, `ProgressObjective`) and rewards (`ItemReward`, `ChainReward`).
- **Save System** (`Scripts/Savable/`, `Scripts/Singleton/save_manager.gd`)
  - `Savable` component + `GameSave` / `GlobalSave` / `SaveData` resources for persistent scene and global state.
- **UI, Chat & Input Prompts** (`Scripts/UI/`, `Scripts/Utils/`, `Scripts/Singleton/input_icon_translator.gd`)
  - `HUD`, `UILayer` stack management, `Toaster` notifications, multiplayer `Chat` with emoji support (`Resources/Emojis/`), and automatic
  keyboard/gamepad prompt icons (`InputIconTranslater`).
- **Debug Overlay** (`Scenes/UI/debug_ui.tscn`, `Scripts/UI/Debug UI/debug_ui.gd`)
  - Toggleable with `debug_panel` (`F3` / configured key): FPS, frame/physics timings, draw calls, VRAM/RAM usage with rolling memory graph,
  debug render modes, level switcher, item cheats, Play Services test controls, and shader warm-up benchmarking.
- **Gameplay Building Blocks**
  - `Damageable`, `Interactable2D` / `Interactable3D` & `Interacter2D` / `Interacter3D`, `Projectile2D` / `Projectile3D`, `Spawner2D` /
  `Spawner3D`, `Trigger2D` / `Trigger3D`, `NodePool`, `AutoFree`, `AutoPlay`.
- **Audio** (`Scripts/Audio/`, `default_bus_layout.tres`)
  - `AudioPool`, `MusicManager`, `AudioPlayer2D`, `AudioPlayer3D`, and `SurfaceFootstepAudio`.
- **Localization** (`Resources/Localization/`)
  - Preconfigured `translations.csv` supporting English (`en`), Spanish (`es`), French (`fr`), German (`de`), and Japanese (`ja`).
- **Mobile & Android / Google Play Services** (`Scripts/Mobile/`, `Scripts/Android/`, `docs/android_keystore_and_build_guide.md`)
  - Touch controls (`touch_controls.tscn`, `TouchButton`, `TouchSwipeZone`, `SafeAreaContainer`) and `MobileManager`.
  - `GodotPlayGameServices` plugin + `PlayServices` wrappers for Auth, Cloud Saves, Achievements, Leaderboards, In-App Reviews, In-App
  Updates, and Google Play Billing (IAP).

## Autoloads

Configured in `project.godot`:

| Autoload | Script / Scene | Purpose |
| --- | --- | --- |
| `TreeRefs` | `Scripts/Singleton/tree_refs.gd` | Central references to active runtime nodes (player, HUD, level manager, etc.) |
| `SaveManager` | `Scripts/Singleton/save_manager.gd` | Game & global save/load orchestration |
| `InputIconTranslater` | `Scripts/Singleton/input_icon_translator.gd` | Maps input actions/devices to Kenney prompt icons |
| `NetworkHandler` | `Scripts/Singleton/network_handler.gd` | ENet multiplayer, LAN discovery, and lobby state |
| `GameplaySettings` | `Scripts/Singleton/gameplay_settings.gd` | Sensitivity, accessibility, and gameplay preferences |
| `AudioPool` | `Scripts/Audio/audio_pool.gd` | Pooled SFX playback |
| `MusicManager` | `Scripts/Audio/music_manager.gd` | Background music playback/transitions |
| `GodotPlayGameServices` | `addons/GodotPlayGameServices/...` | Google Play Game Services plugin singleton |
| `PlayServices` | `Scripts/Android/play_services_manager.gd` | High-level Play Services wrapper |
| `MobileManager` | `Scripts/Mobile/mobile_manager.gd` | Mobile platform and touch helpers |

## Project Structure

```text
├── Resources/      # Items, Achievements, Billing, Emojis, Localization, Materials
├── Scenes/         # Main game scene, Levels, PauseMenu, LevelManager, UI
├── Scripts/        # Organized by system (Actor, Android, Audio, Inventory, Savable, UI, Utils, etc.)
├── Shaders/        # Colorblind and gamma screen shaders
├── Sounds/         # Audio assets
├── Sprites/        # Kenney Input Prompts, Prototype Textures, logos
├── Models/         # 3D models
├── addons/         # GodotPlayGameServices, at-icons
├── docs/           # Android keystore & build guide
├── credits.txt     # Credits entries rendered dynamically on the Main Menu
└── export_presets.cfg

  Getting Started
  
  1. Open the project in Godot 4.7 (Forward+ renderer, Jolt Physics enabled for 3D).
  2. The entry scene is Scenes/game.tscn, which loads the main menu and level manager.
  3. Update credits.txt to add or edit attributions shown in the Main Menu Credits screen.
  4. For Android builds, keystore setup, and Play Services configuration, see docs/android_keystore_and_build_guide.md.
