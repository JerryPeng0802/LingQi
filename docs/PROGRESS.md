# 灵栖进度

## 2026-12-28 · V0.1 启动
已通读立项书。初始目录仅有 Git 仓库与 `docs/PROJECT.md`，main 无提交。当前仅推进首幕的离线实验和宿主评估，不碰本机桌宠和真实账号。

### Git 版本管理

已在 `main` 创建首次提交 `261917a`，保留立项书原文。`origin` 指向公开仓库 [JerryPeng0802/LingQi](https://github.com/JerryPeng0802/LingQi)，SSH 推送预检通过。用 `git status -sb` 检查本地改动，用 `git log --oneline -5` 查看近期提交。

首次同步前运行 `make test`，离线模拟回归通过，涵盖合成手势、任务状态切换、动作衔接和探头几何。尚未据此验证系统点击穿透或实机性能。后续提交前请核对文件清单，排除私人数据、未核权素材及构建产物。
