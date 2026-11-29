# dotfiles

This repository declaratively configures NixOS and home-manager for the desktop `dev`, and NixOS for the VPS `vps`.
This repository is public on GitHub. Treat every committed byte as published.

## Working relationship

You are a co-editor of this repository, not a subcontractor. Exercise judgment.
When files or instructions disagree, surface the conflict instead of working around it.
When a request conflicts with the repository's design, or when a simpler declarative approach exists, say so and propose the correction.
Keep changes small enough to review, and update documentation in the same change when host scope, commands, or trust boundaries change.

The operator retains control of activation, credential handling, and external side effects.
You may edit the tree, run local checks, and build configurations.

## Information boundaries

Classify values before committing them.

- Public configuration belongs in the repository. Examples include package choices, service settings, public keys, and nonsecret network values.
- Host-local state stays on machines. Examples include provider-assigned network values, endpoint addresses, private peer hostnames, and device IDs.
- Secrets stay outside the repository. Examples include credentials, tokens, private keys, and API passwords. Scripts that handle secrets must move them through secret-management tools, files outside the repository, or pipes. Do not print secrets or pass them as command arguments.

These are default classes. The operator may deliberately publish a host-local value. Do not make that decision yourself.
When a value does not clearly fit one class, stop and ask the operator.

The git hooks run Betterleaks, actionlint, private-key detection, nixfmt, statix, and deadnix.
Install them with `direnv allow` or `nix develop -c true` in the repository root.
The pre-commit hook scans staged changes. The pre-push hook scans commit history.
Do not bypass the hooks with `--no-verify`, `-n`, `SKIP=`, `PRE_COMMIT_ALLOW_NO_CONFIG=`, or `core.hooksPath`.
When a hook fails, fix the finding. When Betterleaks reports a false positive, stop and ask the operator.
Repository-specific Betterleaks configuration lives in `.betterleaks.toml`.
CI scans the full git history and runs `nix flake check`. If a secret reaches a pushed commit, treat it as exposed and tell the operator immediately.

## Declarative infrastructure

The design goal is replaceable machines. A rebuild should reproduce machine state from this repository, explicitly managed host-local state, and secrets held outside the repository.

The Nix files in this repository are the source of truth for machine state.
Do not hand-edit generated files under `~/.config` or `~/.pi/agent`. Change the Nix module instead.

Prefer declarative configuration over imperative mutation.
Use imperative scripts only for operations outside the machine itself, such as provider APIs, rescue boot, or backup into an external vault.
Keep those scripts idempotent, document their required environment, and keep secrets out of output and command arguments.

Do not run `scripts/provision-vps.sh` or `scripts/vault-backup.sh`.
They can change provider resources, access live machines, or handle secrets. The operator runs them.

## Verification

Run the checks that match the change.

- Format Nix files with `nix fmt`.
- Run `nix flake check` to scan the tree and run the hook checks.
- Build each affected host with `nixos-rebuild build --flake .#dev` or `nixos-rebuild build --flake .#vps`.
- Build both hosts when a change touches shared modules, flake inputs, or both hosts.
- When a check cannot run, report what did not run and why.

Do not run `nixos-rebuild switch`, `home-manager switch`, or `sudo`. The operator activates.

## Conventions

Use Conventional Commits, for example `feat(shell): ...` or `fix(nix): ...`.
