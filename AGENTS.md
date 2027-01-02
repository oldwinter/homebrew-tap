# AGENTS.md

`oldwinter/tap` 的 Homebrew formula 与 cask。

- `Formula/all-cli.rb` 由 all-cli 的发布流程自动提交（提交信息 `Brew formula update for all-cli ...`），不要手改版本和 sha256；改发布逻辑去 `oldwinter/all-cli`。
- `Formula/vorssaint.rb` 的发布脚本位于上游 `oldwinter/vorssaint-cli`，后续切到首个 release 时由上游同步。
- `Casks/nekong.rb` 的源码主页在 `oldwinter/nekong`，公开 DMG 资产托管在本仓库的 `nekong-v*` Releases（受 `scripts/check-tap-security` 保护）。
- 新增或删除 formula/cask 时同步 README 的 Included 列表，`scripts/check-tap-catalog` 会校验两者一致，`scripts/check-tap-security` 会校验 HTTPS/SHA256/DSL/workflow/secret 安全护栏。
- 架构地图与决策记录见 `docs/architecture/ARCHAEOLOGY.md` 与 `docs/adr/README.md`。
- 校验：`scripts/test-all`；本地有 Homebrew 时可补充 `brew audit --strict --formula oldwinter/tap/<name>` 与 `brew audit --strict --cask oldwinter/tap/<name>`（注意 `brew audit` 默认检查已 tap 目录，验证本地未合入改动前请先同步或使用本地 tap）。
