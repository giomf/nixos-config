---
name: build
description: Rules for builds and other long-running commands. Use before running anything that compiles or takes more than a few seconds: nix build, nixos-rebuild build/dry-build, nix flake check, home-manager build, just build/check recipes, cargo/make/cmake/ninja/west/npm builds, docker build, test suites, or any script/just recipe that does one of these.
---

# Build: ask before building

Before starting a build or any other long-running command, ask the user first and wait for an explicit yes. Every time: approval for one build does not cover the next one.

When asking, state:

- the exact command
- why it is needed (what it verifies)
- the cheaper alternative if there is one (e.g. `nix eval` instead of `nix build`)

Offer to let the user run it themselves; if they prefer that, stop and hand over the command.

Cheap checks need no ask: `nix eval` of a single option, formatters, linters, `--dry-run` that does not build.
