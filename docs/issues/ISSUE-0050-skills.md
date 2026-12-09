---
id: ISSUE-0050
title: "解除工程文档模板对已退役本机 Skills 的依赖"
status: done
priority: P2
created: 2026-12-09
updated: 2026-12-09
closed: 2026-12-09
related_adrs: []
depends_on: []
---

# ISSUE-0050: 解除工程文档模板对已退役本机 Skills 的依赖

## Problem

文档初始化模板优先读取本机 implement-issue，TypeScript 检查说明直接点名本机 review-code。Windows Codex 已改用 pstack。

## Desired outcome

生成的项目文档可直接读取共享设计门禁，并继续要求项目自己的行为测试和只读评审。

## Acceptance criteria

- [x] 新项目的文档模板通过共享链接读取设计门禁，保留测试和只读评审要求。
- [x] 检查参考文档不依赖已退役的本机评审 Skill。
- [x] 初始化器回归与从空目录生成的文档检查通过。

## Out of scope

存量业务项目和旧 Skill 的上游源码。

## Decisions

保留共享模块设计门禁的既有来源，生成模板直接链接该来源。现有业务项目在以后获准开发时才修正旧入口。

## Implementation notes

更新 init-docs 的文档和模板，保留设计、测试及只读评审要求。init-checks 的 TypeScript 参考直接引用项目评审流程。

## Verification

npm run check 检查 29 个 Skills；npm run test:init-docs 2 项通过；npm run test:init-checks 17 项 Node 和 51 项 Python 回归通过。本机模板从隔离空目录生成 12 个文件，再运行 12 个全部不变。

## Activity log

### 2026-12-09 — Created

Issue created from the supplied project input.

### 2026-12-09 — Status changed from proposed to ready.

### 2026-12-09 — Status changed from ready to in-progress.

### 2026-12-09 — Status changed from in-progress to done.

## Completion summary

init-docs 模板直接使用共享门禁，TypeScript 检查说明沿用项目自己的只读评审入口。
