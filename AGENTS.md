# AGENTS.md

Instructions for AI coding agents working in this repository.

## Project status

- Project: **superaisloppvz**, an early-stage Plants vs. Zombies-inspired Godot game.
- Engine baseline: **Godot 4.8** (see `project.godot`).
- The repository currently contains the Godot project configuration, project icon, Git settings, README, and `github.py` Git helper.
- Gameplay scope, mechanics, art direction, architecture, and progression are **not yet decided**. Treat them as open design questions, not established requirements.

## Approved creative direction

- **No conventional graphics or imported game-art sprites.** Visuals are to be generated procedurally in code and/or authored as custom SVG. Do not introduce raster sprites, downloaded art packs, or conventional external graphics unless the user explicitly changes this direction.
- **Core gimmick: PVZ3-style plant fusion.** Plants can be fused with other plants in the same tier. The exact fusion rules, outcomes, limits, economy, and progression are still open design questions; do not assume or implement details until discussed.

## Working principles

1. **Discuss before committing to major design decisions.** Do not invent a full game direction, core loop, progression model, mechanics, or content roster and then implement it as though it were approved.
2. **Prefer small, understandable steps.** For prototypes, implement the smallest playable experiment that answers the current design question.
3. **Preserve the existing project.** Inspect files and the current Git status before editing. Do not overwrite, delete, regenerate, or mass-reformat project files without a clear reason.
4. **Do not perform destructive Git operations without explicit approval.** This includes `git reset --hard`, `git clean -fd`, force-pushes, and `python github.py force-pull`.
5. **Sync before pushing.** Inspect the working tree, commit intentional local changes, incorporate remote changes (normally with `git pull --rebase`), resolve conflicts deliberately, and only then push. Never overwrite remote work to make a push succeed.
6. **Do not add dependencies or plugins casually.** Explain why a dependency is needed before introducing it.
7. **Keep documentation honest.** Mark undecided features as proposals or open questions; do not describe speculative features as implemented.

## Godot conventions

- Keep the project compatible with the Godot version recorded in `project.godot`, unless the user explicitly chooses to upgrade.
- Prefer clear, idiomatic GDScript and scene composition over premature frameworks or elaborate abstractions.
- Use descriptive node, scene, script, and resource names.
- Keep gameplay logic modular when it improves clarity, but avoid building generalized systems before a concrete use case exists.
- Do not commit generated Godot cache data (the `.godot/` directory is ignored).
- Run the Godot editor or headless checks when available; report clearly when validation could not be run.

## Assets and references

- Treat existing Plants vs. Zombies material as a genre/reference point, not permission to copy proprietary art, audio, code, or other assets.
- Use original or appropriately licensed assets. Record licenses and attribution when required.

## Git helper

- `github.py` provides push, pull, force-pull, and status commands.
- Its force-pull path uses `git reset --hard` against the remote branch and can discard local tracked-file changes. Do not invoke it without explicit user approval.
- The helper's push path does not itself pull/rebase first. Check and synchronize the branch before pushing.

## Before making a change

1. Inspect the relevant files and `git status`.
2. Identify the smallest change that addresses the agreed task.
3. Preserve unrelated edits and existing user work.
4. Summarize what changed and what was tested, including any checks that could not be run.
