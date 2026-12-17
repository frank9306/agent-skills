---
id: ISSUE-0052
title: "收录 learn 私人学习教练"
status: done
priority: medium
created: 2026-12-17
updated: 2026-12-17
closed: 2026-12-17
sources: ["https://x.com/CopperForgeAI/status/2133364143550026165"]
related_adrs: []
depends_on: []
---

# ISSUE-0052: 收录 learn 私人学习教练

## Problem

已有的学习教练只在本机安装，尚不能从技能仓库安装或恢复。

## Desired outcome

通过仓库提供同名 learn 技能及安装入口，保留逐题练习、独立检验与续学功能。

## Acceptance criteria

- [x] 仓库能找到唯一的 `learn`，目录名、元数据、默认提示和 README 安装命令一致。
- [x] 与安装版核对正文和界面元数据，确保教学流程与进度卡一致，技能包中没有个人学习记录。
- [x] 通过技能结构检查、仓库回归和提交差异审查。

## Out of scope

自动提醒、学习数据存储、发布压缩包和修改本机安装。

## Decisions

沿用现有 `$learn` 接口和仓库的内容类技能结构。用户提供目标或进度卡，`skills/content/learn/SKILL.md` 负责逐题引导、提示、独立检验与续学。缺少进度时先询问，借助提示完成的任务不计为独立通过。`agents/openai.yaml` 提供选择器入口。无需脚本或外部服务。用安装版对照、`npm run check` 和 `npm test` 验证。

## Implementation notes

收录现有教学说明和选择器元数据，补充安装命令和保留单词命令的原因。README 的开发流程指向仓库现行工作流和共享设计门禁。

## Verification

初始检查确认仓库缺少 learn。加入后核对目录、元数据和安装入口，正文与安装版仅换行格式不同。Codex 技能校验通过，npm run check 覆盖 30 个技能，npm test 的 121 项回归均通过。检查提交差异及技能包，未包含个人学习记录。

## Activity log

### 2026-12-17 — Created

Issue created from the supplied project input.

### 2026-12-17 — Status changed from proposed to ready.

### 2026-12-17 — Status changed from ready to in-progress.

### 2026-12-17 — Status changed from in-progress to done.

## Completion summary

新增 learn 私人学习教练，支持逐题练习、间隔复习、独立检验和进度卡续学。
