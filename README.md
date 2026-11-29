# dotfiles

このリポジトリは、デスクトップ `dev` 用の NixOS と home-manager の設定、および VPS `vps` 用の NixOS 設定を管理する。

```bash
sudo nixos-rebuild switch --flake ~/dotfiles#dev
```

## 検査

`direnv allow` または `nix develop -c true` で git hooks を install する。
pre-commit は staged diff、pre-push は commit history を Betterleaks で scan する。
Betterleaks の設定は `.betterleaks.toml` に置く。
CI でも full history scan と `nix flake check` を実行する。
