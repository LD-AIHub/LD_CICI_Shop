# LD_CICI_Shop

国际美妆零售商城：十品牌（CHANEL、DIOR、YSL、ESTÉE LAUDER、LANCÔME、GUERLAIN、SK-II、CLINIQUE、SHISEIDO、CLARINS）× 护肤 / 彩妆 / 香水，中英双语，缅甸缅元（Ks）计价。

**在线地址**

- 生产：https://ld-cici-shop-0c67bv.freebuff.site
- 预览：https://ld-cici-shop-0c67bv-preview.freebuff.site

## 进度

| 阶段 | 内容 | 状态 |
|---|---|---|
| 一 | 商城前台（首页/品牌/分类/详情/购物车/结账/订单查询/客服） | 已完成，已部署 |
| 二 | 后台 + 数据库写入 | 界面完成；写入待接入数据库 |
| 三 | 自动化运营 | 规则开关界面完成；执行引擎待接入 |
| 四 | 社交营销 + 统一客服后台 | 界面完成；平台授权待接入 |
| 五 | 部署交付 | 预览与生产均已上线 |

## 技术栈

- Next.js 16.4.1（App Router）+ TypeScript 严格模式
- React 19 + Tailwind CSS 3
- 数据：`data/catalog.json`
- 部署：Freebuff Sites（Cloudflare Workers + OpenNext）
- 目标数据库：Supabase PostgreSQL（`files/db/*.sql`）

> Next.js 版本说明：OpenNext 适配器要求 15.5.28+ 或 16.4.1+。15.5.28 已超出官方支持期，16.5.0 在打包时会出现 `ReferenceError: e is not defined`，因此锁定 16.4.1。

## 本地运行

```bash
npm install
npm run dev        # http://localhost:3000
npm run build
npm run start
npm run typecheck
```

## 数据

- 10 个品牌、3 个一级分类、18 个二级分类、183 件商品、373 条规格
- 生成：`node files/db/seed/generate-seed.mjs`（同时输出 `data/catalog.json` 与 `files/db/0003_seed_products.sql`）
- 占位图：`node scripts/make-placeholders.mjs`（18 张分类示意图）

## 数据库

`files/db/` 下按序执行：`0001_schema.sql`（23 张表、触发器、视图、RLS）→ `0002_seed_catalog.sql` → `0003_seed_products.sql`。`0001_schema.sql` 为仓库恢复时重建的版本，已在 PostgreSQL 19 上按序执行验证：23 张表、10 个触发器、3 个视图和 RLS 策略均创建成功，183 件商品、373 条规格与目录数据逐条一致。该脚本面向 Supabase；在普通 PostgreSQL 上执行前，需先提供 `auth.users` 表和 `auth.uid()` 函数。

## 目录

```
app/            页面（首页、品牌、分类、商品、购物车、结账、订单、会员、后台）
components/     头部、页脚、商品卡片、商品详情、客服、购物车与语言状态
lib/            目录数据访问、价格格式化、订单本地存储
data/           商品目录 JSON
public/img/     分类占位示意图
files/db/       数据库结构与种子数据
scripts/        占位图生成器
```

## 重要说明

- 价格为统一测试展示价 **99999 Ks**，由后台统一调整。
- 商品图片为**分类示意图**并明确标注，不使用任何品牌官方素材；正式上线需取得品牌授权。
- **不接第三方支付网关**：下单后进入「待确认收款」，由客服线下确认。
- 当前订单与客服消息保存在浏览器 localStorage，数据库接入后同步到服务端。
- 社交平台未配置授权时显示「未连接」，不伪造发布成功。
