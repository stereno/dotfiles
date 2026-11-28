# dotfiles

1 台のマシン (`dev`) 用の NixOS と home-manager の設定。GitHub で公開しており、認証情報やマシン固有の秘密値はコミットしない。

```bash
sudo nixos-rebuild switch --flake ~/dotfiles#dev
```

エージェント向けのルールは [AGENTS.md](AGENTS.md) にある。
