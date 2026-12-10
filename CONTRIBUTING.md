# 反馈与贡献

感谢你愿意帮忙。这款平板的 Windows 移植还有不少地方要完善，问题反馈和功能建议都很有价值。

## 提交问题

请使用 Issue 模板：

- [问题反馈](https://github.com/zlj857857-alt/onepluspad-2pro-woa/issues/new?template=bug_report.yml) — 黑屏、卡死、功能不可用等可复现的问题
- [功能建议](https://github.com/zlj857857-alt/onepluspad-2pro-woa/issues/new?template=feature_request.yml) — 希望支持的硬件或功能
- [安装或启动求助](https://github.com/zlj857857-alt/onepluspad-2pro-woa/issues/new?template=install_help.yml) — 装不上、进不去

提交前请先搜索已有 Issue，并对照首页的[已知问题](https://github.com/zlj857857-alt/onepluspad-2pro-woa#已知问题)一节。

## 提交流程建议

**请先开 Issue，再开 PR。** 对于驱动本身的改动，直接在 PR 里描述改动往往难以核对，先在一个 Issue 里讨论清楚背景、现象和复现条件，能让后续改动更容易被验证。

## 提交 PR

1. Fork 仓库，从 `main` 切出分支。
2. 一次 PR 只做一件事，避免把无关改动混在一起。
3. 在 PR 描述里写清楚：
   - 改了什么，为什么改
   - 对应哪个 Issue
   - 在真机上验证的结果，包括机型、驱动版本、测试场景
4. 涉及驱动二进制、签名文件或安装脚本的改动，请说明验证方式；只在本地模拟验证的改动，请明确标注。

## 关于测试环境

这份移植工作依赖真机验证。报告结果时请写清楚机型容量、Windows 版本、驱动版本和具体操作路径，这样别人才能复现。只说「我的也不行」的信息很难推进问题。

## 其他

涉及安全问题的内容请不要公开提交到 Issue，直接在仓库里通过 GitHub 的私密渠道联系维护者。
