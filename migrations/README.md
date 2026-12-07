# migrations/ — 数据库结构（单一来源）

AgentPress 的数据库结构由本目录**单一管理**。旧的 `schema.sql` / `database-init.sql`
两份手工全量脚本已废弃删除（它们与真实迁移长期漂移，曾导致"全新库"与"升级库"结构不一致）。

## 文件

| 文件 | 作用 |
| --- | --- |
| `0000_baseline_v0.7.1.sql` | **合并基线**：v0.7.1 时点的完整 schema，等价于历史 `0001..0013` 全部迁移累积执行的结果。全新库只跑这一个文件。由迁移链 `pg_dump` 生成，请勿手改。 |
| `*.sql`（0000 之后） | v0.7.1 之后的新增量迁移，升级时按文件名顺序应用。 |
| `archive/pre-v0.7.1/` | 归档的历史增量迁移（0001..0013），仅作参考，**不参与运行**（runner 只读本层 `*.sql`，不递归子目录）。 |

## 执行

统一由 `scripts/migrate.mjs` 执行，**全新安装与升级是同一条命令**：

```bash
# 容器内（镜像路径）
docker compose -f deploy-compose.yml --env-file .env.production exec app node scripts/migrate.mjs
# 或 npm run db:migrate:prod / db:init:prod（均指向 runner）
```

runner 行为：
- **空库**（无 `contents` 表）→ 应用 `0000_baseline_*.sql`。
- **已有库**（`contents` 存在但无基线记录，例如从 v0.7.1 之前升级）→ 基线**打标不重跑**，随后只应用 `0000` 之后的新增量。
- 每次应用后写入 `_agentpress_migrations`（filename + sha256 校验和）。已应用的迁移**不可再修改内容**，否则 checksum 不匹配会中止。

## 新增迁移的约定

1. 文件名以数字序号开头，递增（如 `0001_add_xxx.sql`），按 ASCII 顺序应用。
2. 使用幂等 DDL 更稳妥（`IF NOT EXISTS` / `IF EXISTS`）。
3. 不要用 BOM 保存文件（编辑器请关闭"UTF-8 with BOM"）；runner 只剥离文件头 BOM，中段 BOM 会中断 SQL。
4. 提交前跑 `npm test`（`migrate-core` 单测会校验迁移文件与基线）。
