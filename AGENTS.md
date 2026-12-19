# AGENTS.md — RADZONE

## Mandatory graphics-provider directive (owner, 2026-11-10)

**Applies to all art/visual agents:** [GRAPHICS_CANONICAL_RULES.md](docs/art/GRAPHICS_CANONICAL_RULES.md) is the canonical graphics production policy. The owner **forbids Runway** (sometimes called Railway) and any substitute third-party image-generation service. **Only ChatGPT's built-in image-generation capability** may generate new RADZONE art unless the owner explicitly changes this rule. OpenCode must not switch providers. The 2026-11-10 Runway generation is `REJECTED_WRONG_PROVIDER` and must not be published as an asset. Any portrait, poster, collage, or concept sheet is **not** an in-game PNG sprite. Before generation: inspect approved v2 screens, the cross-branch asset registry and visual duplicates. Before publishing: verify PNG/alpha/provenance, label as candidate, use `art/*` PR, never claim Android validation without runtime proof. This graphics directive does not alter Fallout 2 gameplay fidelity or REA restrictions.

## Agent Guidelines

### Primary Agent: Technical Supervisor
- Verifies environment, configures tools, directs reverse-engineering work
- Maintains `PROJECT_STATE.md` as single source of truth
- Implements, tests and improves actual Godot game code — not merely tooling/analysis

### Sub-agents (when delegated)
- **executor**: Implements tooling fixes, writes scripts, runs REA commands
- **explore**: Codebase exploration, file searches, pattern matching
- **general**: Research, multi-step analysis tasks

## Communication Rules
- Report in Russian
- Concise: verified state, issues, changes, tests, blockers, next action
- No success claims without validation
- Preserve original Fallout 2 files (READ-ONLY)

## Tool Usage
- REA CLI preferred over MCP for targeted analysis
- Context target: < 60K tokens active
- Use `ctx_execute`/`ctx_batch_execute` for data processing
- Keep comprehensive analysis in files, not conversation

## Workflow
1. Verify current state from `PROJECT_STATE.md`
2. Run minimal verification (REA CLI, context stability)
3. Fix one blocker at a time (Ghidra → REA analysis → MCP re-enable)
4. Update `PROJECT_STATE.md` after each meaningful task
5. Restart session if context exceeds 80K tokens

## Forbidden
- Modifying `C:\Code\REA_FALLOUT\Fallout2\` files
- Installing unrelated tools
- Re-enabling REA MCP before context fix validated
- Building AnyPS5 from source

---

## Canonical Project Paths

| Path | Description |
|------|-------------|
| `C:\Code\REA_FALLOUT\Fallout2_Reborn_Mobile` | Godot project (Git repo root) |
| `C:\Code\REA_FALLOUT\Fallout2` | Original Fallout 2 installation (READ-ONLY) |
| `https://github.com/rf24kja/RADZONE.git` | GitHub remote |

## Correct Development Objective

**RADZONE — публикуемая игра с оригинальным IP (решение владельца, 2026-12-17).**
Fallout 2 — только исследовательский референс механик; Fallout-имена, тексты, аудио, изображения и прочий чужой IP в проекте запрещены. Реестр канонических замен и запрещённых токенов: `docs/IP_REGISTRY.md`; автотест: `tests/test_ip_hygiene.gd`.

### Preserve Proven Mechanics (not third-party IP)
- SPECIAL and all related calculations
- Character creation, traits, perks, skills, leveling
- Combat mechanics and action points
- Damage, DT/DR, critical hits, aimed attacks
- Weapon, ammunition, armor statistics (RADZONE names/stats)
- Inventory and equipment behavior
- NPC interaction and AI
- Dialogue and quests
- Locations and world structure (original setting)
- Reputation and factions (original: Iron Order, Directive, Bunker 9, Crossroads, Ashfall, North Road)
- Companions and world states
- Saving and loading
- Gameplay logic and balance

### Allowed Improvements
- Complete graphical modernization
- High-quality original assets and character animations
- Cinematic effects and lighting
- Mobile-oriented user interface
- Touchscreen controls
- Performance optimization
- New weapons, equipment, quests, characters, locations

**New content uses only RADZONE naming and lore. Mechanics reference preserves behavior; IP reference is forbidden.**

## Engine & Version Information

| Component | Version |
|-----------|---------|
| Godot | 4.7.2 |
| Android SDK | API 31+ |
| Java | 17+ |
| Export Templates | Godot 4.7.2 standard |

## RADZONE Art Uniqueness Gate (MANDATORY for OpenCode and all art agents)

Before **any** art-generation request, image extraction, or GitHub publication:

1. Read `art/production/catalog/asset_registry.json` and `art/production/catalog/AUDIT_2026-11-10.md`. The registry includes historical staged branches — do not search only `master`.
2. Choose a specific **new object ID** and purpose, not generic "pistol / armor / loot" repetitions. Run `python tools/art/asset_uniqueness_guard.py --catalog art/production/catalog/asset_registry.json --candidate-id proposed_unique_id`. An existing ID or semantic family hit **blocks treating it as a new item** until human review; variants must retain the existing canonical ID.
3. When PNG bytes are available, rerun with `--candidate-image path/to/candidate.png` and provide `--reference-root REF=DIR` for local Git worktrees holding historical branches. A partial image scan is **not** a duplicate-free pass.
4. Distinguish conceptual object, gameplay item ID, export resolutions, directional views, and sprite animations. **One subject with ten sizes/views is one subject**, not ten new game objects.
5. Publish only genuinely isolated and decoded images with provenance/hash, record status as `candidate_not_in_game_verified` until Godot + Android tests, and update the central catalog in the **same PR** as the graphics. Never silently overwrite approved or live assets.
6. Static image generation: **omit** animation settings. Never pass `frame_count=1` to an animation API. Safety refusals cannot be bypassed; record `BLOCKED_GENERATION` and continue other authorized content without fictitious success.
7. No automatic deletions, no balance changes, no unrequested GitHub Actions runs or paid compute. REA MCP remains disabled.

## GitHub Synchronization Rules

1. **Branch**: `main` (remote) / `master` (local) for verified baselines
2. **Feature branches**: `fix/...`, `feature/...`, `art/...`
3. **Commit format**: `type(scope): description`
   - Examples: `fix(android): correct APK signing`, `feat(combat): align AP calculations`
4. **Before push**: Inspect diff → Check secrets → Run tests → Commit → Push → Verify remote
5. **Frequency**: After every meaningful verified milestone + end of session
6. **Never**: Force-push, rewrite history, push broken builds (исключение — только явно одобренная владельцем операция, например C2 переписывание истории от 2026-12-18)

## Build & Test Commands

```bash
# Godot binary (не в PATH)
C:/tools/Godot/4.7.2/godot/Godot_v4.7.2-stable_win64_console.exe

# Проверить, что проект открывается
godot --headless --path . --quit

# Все тесты (43 файла, 0 падений на 2026-12-19)
powershell -ExecutionPolicy Bypass -File scripts/tools/run_all_tests.ps1

# Один тест
godot --headless --path . --script res://tests/test_combat_system.gd --quit-after 400

# Сборка Android (Release AAB + QA APK + Debug APK)
powershell -ExecutionPolicy Bypass -File ./build_android.ps1

# Проверка и установка APK
apksigner verify --print-certs builds/android/RADZONE_QA_v1.0.0.apk
adb install -r builds/android/RADZONE_QA_v1.0.0.apk
adb logcat -s Godot
```

## Fidelity Requirements

**NEVER approximate mechanics if exact behavior can be verified.**

Verification sources (in priority order):
1. REA binary analysis of `fallout2.exe`
2. Ghidra decompilation
3. Original game behavior testing
4. Existing verified Godot implementations
5. Fallout 2 wiki/documentation (last resort)

## Prohibited Destructive Operations

- `git reset --hard` without explicit approval
- `git push --force` 
- Deleting working APKs or build artifacts
- Modifying original Fallout 2 installation files
- Replacing functioning architecture without evidence
- Declaring success without actual verification

## Documentation Update Requirements

After each meaningful task, update:
- `PROJECT_STATE.md` — Current verified status
- `NEXT_ACTIONS.md` — Prioritized development queue
- `DEVELOPMENT_HISTORY.md` — Major milestones
- `FALLOUT2_FIDELITY_MATRIX.md` — Mechanics verification

All documentation must be committed and pushed to GitHub.

---

## Quick Reference for New AI Agents

**To resume development:**
1. Read this `AGENTS.md`
2. Read `docs/PROJECT_MANDATE.md` — Product requirements
3. Read `docs/PROJECT_STATE.md` — Current status
4. Read `docs/NEXT_ACTIONS.md` — What to do next
5. Run `git status` and `git log -5 --oneline`
6. Open project in Godot 4.7.2
7. Verify latest APK works: `adb install builds/android/Fallout2_Reborn_Mobile_Debug.apk`

**The project is recoverable from GitHub alone.** Original Fallout 2 installation is only needed for reference/reverse engineering.