# Codex-skin repository instructions

When a user provides this repository and asks to install the skin, treat `INSTALL_WITH_CODEX.md` as the authoritative runbook.

- Never modify `app.asar`, WindowsApps, a macOS application bundle, code signatures, system security settings, global proxies, or hosts files.
- Never pipe a remote script directly into a shell. Clone/read the repository first.
- First installation order is `doctor`, `install --dry-run --no-launch`, `install --no-launch`, then `verify`.
- Installation must not start, stop, or restart Codex unless the user separately asks to enable the skin.
- `start`, `restore`, `uninstall`, and `purge` are explicit lifecycle commands; do not infer permission to run them.
- Keep CDP on the exact IPv4 loopback address `127.0.0.1`.
- If official-app identity, signature, DOM fingerprint, managed-release ownership, or path containment checks fail, stop and report the structured error. Do not bypass a check.
- On a private GitHub repository, use only the user's existing GitHub authorization. Never ask the user to paste a personal access token into chat.
