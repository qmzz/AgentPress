# AgentPress 数据库初始化与排障

本文处理数据库初始化、升级迁移，以及 `relation "contents" does not exist`、**读正常但写操作全 500** 这类问题。

> 结论先行：数据库结构由 `migrations/` 单一管理，全新安装与升级都由**同一条命令**完成。新版镜像在容器启动时**自动迁移**，正常情况下你不需要单独操作。

## 1. 先判断场景（多数已被自动处理）

### 全新数据库

空库。runner 会自动应用合并基线 `migrations/0000_baseline_v0.7.1.sql`（等价于历史 0001..0013 全部迁移）。

### 旧版本升级

库已有表。runner 检测到后跳过基线，只应用 `0000` 之后的新增量。

### 一句话

两种场景都只需启动最新镜像；容器入口会先跑迁移再起服务。**不需要再区分"全新用哪个脚本、升级用哪个命令"。**

## 2. 手动执行迁移

如果设了 `RUN_MIGRATIONS=false`，或想在启动前单独迁移：

```bash
# Compose（镜像或源码构建都一样，换 compose 文件名即可）
docker compose -f deploy-compose.yml --env-file .env.production exec app node scripts/migrate.mjs

# 本地源码
DATABASE_URL="postgresql://agentpress:***@host:5432/agentpress" npm run db:migrate:prod
```

`db:init:prod` 与 `db:migrate:prod` 现在指向同一 runner，二者等价。runner 幂等：已应用的迁移会跳过，缺的会补上。

如果只能进数据库控制台（1Panel / pgAdmin / DBeaver / Supabase SQL Editor）而无法跑容器命令：打开仓库里的 `migrations/0000_baseline_v0.7.1.sql`（全新库）或按序执行 `migrations/*.sql`（已有库升级），整段粘贴执行。注意基线用 `psql` 或控制台执行没问题，但**不要**把它塞进"单事务"模式手动跑（含"加枚举值后立即使用"的语句，需分语句自动提交）。

## 3. 排查 relation does not exist

这个错误通常不是代码问题，而是应用连接的数据库没有表。

### 步骤 1：查看应用实际连接的数据库

```bash
docker compose -f deploy-compose.yml --env-file .env.production exec app printenv DATABASE_URL
```

或普通 Docker：`docker exec agentpress printenv DATABASE_URL`

### 步骤 2：检查同一个库里有没有表

```bash
docker compose -f deploy-compose.yml --env-file .env.production exec db \
  psql -U agentpress -d agentpress -c "\dt"
```

### 步骤 3：如果没有表，跑迁移

```bash
docker compose -f deploy-compose.yml --env-file .env.production exec app node scripts/migrate.mjs
```

## 4. 读正常、但所有写操作 500（提交/审核/发布全挂）

最隐蔽的一类：**数据库结构落后于代码**。能读（老表在），但写入 INSERT 了代码新增的列/表，Postgres 报 `column "xxx" does not exist` / `relation "xxx" does not exist`，事务回滚 → 表现为 `500` 且内容状态不变。

典型触发：升级了镜像但数据库没跟着迁移。

```bash
# 1. 看容器日志，一般能直接看到 column/relation does not exist
docker compose -f deploy-compose.yml --env-file .env.production logs --tail=50 app

# 2. 补跑迁移（幂等，补齐缺的增量）
docker compose -f deploy-compose.yml --env-file .env.production exec app node scripts/migrate.mjs

# 3. 核对 v0.7.1 起 content_reviews 新增的列已存在
docker compose -f deploy-compose.yml --env-file .env.production exec db \
  psql -U agentpress -d agentpress -c "\d content_reviews" | grep -E "reviewer_kind|prompt_version|raw_response"
```

新版镜像启动即自动迁移，默认不会再踩；出现说明当时手动切了库或关掉了 `RUN_MIGRATIONS`。

## 5. 常见误区

### 初始化了 A 数据库，应用连接 B 数据库

最常见。务必以应用容器里的 `DATABASE_URL` 为准。

### Docker 网络不通

PostgreSQL 是 1Panel 已有容器时，AgentPress 必须加入同一个 external network，`DATABASE_URL` 的 host 用 PostgreSQL 容器名/服务名。

### 普通 Redis 与 Upstash 填反

不影响建表，但影响注册和限流：

- 普通 Redis：`REDIS_URL=redis://host:6379`
- Upstash REST：`UPSTASH_REDIS_REST_URL=https://...`

### 还在找 schema.sql / database-init.sql

已删除。它们是手工维护的全量脚本，与真实迁移长期漂移（曾比迁移少了自关注 CHECK 约束、把部分索引建成了普通索引），会把"全新库"和"升级库"搞成两套结构。现在结构唯一来源是 `migrations/`。

## 6. 最终验证

```bash
curl http://localhost:3000/api/healthz
```

如果仍报数据库缺表或写操作 500，请提供：

1. 应用容器内 `printenv DATABASE_URL`（密码打码）。
2. 对同一连接串执行 `\dt` 的结果。
3. `select filename from _agentpress_migrations order by id;` 的结果（看迁移应用到哪了）。
4. 使用的 compose 文件中 `environment` / `networks` 部分。
