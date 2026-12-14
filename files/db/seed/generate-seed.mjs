#!/usr/bin/env node
/**
 * 目录种子生成器
 * 数据源：data/catalog.json（10 品牌 · 3 一级分类 · 18 二级分类 · 183 商品 · 373 规格）
 * 输出：data/catalog.json（规范化重写）、files/db/0002_seed_catalog.sql、files/db/0003_seed_products.sql
 *
 * 用法：node files/db/seed/generate-seed.mjs
 */
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';

const ROOT = process.cwd();
const CATALOG_PATH = join(ROOT, 'data', 'catalog.json');
const DB_DIR = join(ROOT, 'files', 'db');

const catalog = JSON.parse(readFileSync(CATALOG_PATH, 'utf8'));

function validate() {
  const slugs = new Set();
  for (const b of catalog.brands) {
    if (slugs.has(b.slug)) throw new Error(`duplicate brand slug: ${b.slug}`);
    slugs.add(b.slug);
  }
  const cats = new Set();
  const subs = new Map();
  for (const top of catalog.categories) {
    if (top.level !== 0) throw new Error(`top category level must be 0: ${top.slug}`);
    cats.add(top.slug);
    for (const child of top.children) {
      if (child.level !== 1) throw new Error(`sub category level must be 1: ${child.slug}`);
      if (cats.has(child.slug)) throw new Error(`duplicate category slug: ${child.slug}`);
      cats.add(child.slug);
      subs.set(child.slug, top.slug);
    }
  }
  const skus = new Set();
  let variants = 0;
  for (const p of catalog.products) {
    if (skus.has(p.sku)) throw new Error(`duplicate product sku: ${p.sku}`);
    skus.add(p.sku);
    if (!slugs.has(p.brand)) throw new Error(`unknown brand ${p.brand} on ${p.sku}`);
    if (!cats.has(p.category) || !cats.has(p.parent)) throw new Error(`unknown category on ${p.sku}`);
    if (subs.get(p.category) !== p.parent) throw new Error(`category/parent mismatch on ${p.sku}`);
    if (p.variants.length === 0) throw new Error(`no variants on ${p.sku}`);
    for (const v of p.variants) {
      if (skus.has(v.sku)) throw new Error(`duplicate sku: ${v.sku}`);
      skus.add(v.sku);
      variants++;
    }
  }
  return { variants };
}

const q = (value) => {
  if (value === null || value === undefined) return 'null';
  if (typeof value === 'number') return String(value);
  if (typeof value === 'boolean') return value ? 'true' : 'false';
  return `'${String(value).replace(/'/g, "''")}'`;
};

const HEADER = '-- 自动生成，请勿手工修改。重新生成：node files/db/seed/generate-seed.mjs\n';

function buildCatalogSeed() {
  const lines = [HEADER, 'begin;\n'];

  const brandRows = catalog.brands
    .slice()
    .sort((a, b) => a.sortOrder - b.sortOrder)
    .map(
      (b) =>
        `  (${q(b.slug)}, ${q(b.code)}, ${q(b.nameEn)}, ${q(b.nameZh)}, ${q(b.tagline)}, ${q(b.country)}, ${b.founded}, ${b.sortOrder})`,
    );
  lines.push(
    'insert into brands (slug, code, name_en, name_zh, tagline, country, founded, sort_order) values\n' +
      brandRows.join(',\n') +
      '\non conflict (slug) do update set code = excluded.code, name_en = excluded.name_en, name_zh = excluded.name_zh, tagline = excluded.tagline, country = excluded.country, founded = excluded.founded, sort_order = excluded.sort_order;\n',
  );

  const topRows = catalog.categories
    .slice()
    .sort((a, b) => a.sortOrder - b.sortOrder)
    .map((c) => `  (${q(c.slug)}, ${q(c.nameEn)}, ${q(c.nameZh)}, 0, null, ${c.sortOrder})`);
  lines.push(
    'insert into categories (slug, name_en, name_zh, level, parent_id, sort_order) values\n' +
      topRows.join(',\n') +
      '\non conflict (slug) do update set name_en = excluded.name_en, name_zh = excluded.name_zh, sort_order = excluded.sort_order;\n',
  );

  const subRows = [];
  for (const top of catalog.categories.slice().sort((a, b) => a.sortOrder - b.sortOrder)) {
    for (const c of top.children.slice().sort((a, b) => a.sortOrder - b.sortOrder)) {
      subRows.push(
        `  (${q(c.slug)}, ${q(c.nameEn)}, ${q(c.nameZh)}, 1, (select id from categories where slug = ${q(top.slug)}), ${c.sortOrder})`,
      );
    }
  }
  lines.push(
    'insert into categories (slug, name_en, name_zh, level, parent_id, sort_order) values\n' +
      subRows.join(',\n') +
      '\non conflict (slug) do update set name_en = excluded.name_en, name_zh = excluded.name_zh, parent_id = excluded.parent_id, sort_order = excluded.sort_order;\n',
  );

  lines.push('commit;\n');
  return lines.join('\n');
}

function buildProductSeed() {
  const lines = [HEADER, 'begin;\n'];

  const productRows = catalog.products.map((p) => {
    const cols = [
      q(p.sku),
      q(p.model),
      q(p.series),
      q(p.nameEn),
      q(p.nameZh),
      `(select id from brands where slug = ${q(p.brand)})`,
      `(select id from categories where slug = ${q(p.category)})`,
      `(select id from categories where slug = ${q(p.parent)})`,
      p.price,
      q(p.currency),
      q(p.size),
      q(p.isNew),
      q(p.isFeatured),
      q(p.isBestseller),
      p.rating,
      p.reviewCount,
      p.viewCount,
      q(p.descriptionZh),
      q(p.descriptionEn),
      q(p.image),
    ];
    return `  (${cols.join(', ')})`;
  });

  lines.push(
    'insert into products (sku, model, series, name_en, name_zh, brand_id, category_id, parent_category_id, price, currency, size, is_new, is_featured, is_bestseller, rating, review_count, view_count, description_zh, description_en, image) values\n' +
      productRows.join(',\n') +
      '\non conflict (sku) do update set model = excluded.model, series = excluded.series, name_en = excluded.name_en, name_zh = excluded.name_zh, brand_id = excluded.brand_id, category_id = excluded.category_id, parent_category_id = excluded.parent_category_id, price = excluded.price, currency = excluded.currency, size = excluded.size, is_new = excluded.is_new, is_featured = excluded.is_featured, is_bestseller = excluded.is_bestseller, rating = excluded.rating, review_count = excluded.review_count, view_count = excluded.view_count, description_zh = excluded.description_zh, description_en = excluded.description_en, image = excluded.image;\n',
  );

  const variantRows = [];
  for (const p of catalog.products) {
    for (const v of p.variants) {
      variantRows.push(
        `  ((select id from products where sku = ${q(p.sku)}), ${q(v.sku)}, ${q(v.shadeCode)}, ${q(v.shadeNameEn)}, ${q(v.shadeNameZh)}, ${q(v.shadeHex)}, ${q(v.sizeLabel)}, ${q(v.volumeMl)}, ${v.stock})`,
      );
    }
  }
  lines.push(
    'insert into product_variants (product_id, sku, shade_code, shade_name_en, shade_name_zh, shade_hex, size_label, volume_ml, stock) values\n' +
      variantRows.join(',\n') +
      '\non conflict (sku) do update set product_id = excluded.product_id, shade_code = excluded.shade_code, shade_name_en = excluded.shade_name_en, shade_name_zh = excluded.shade_name_zh, shade_hex = excluded.shade_hex, size_label = excluded.size_label, volume_ml = excluded.volume_ml, stock = excluded.stock;\n',
  );

  lines.push('commit;\n');
  return lines.join('\n');
}

const { variants } = validate();

writeFileSync(CATALOG_PATH, JSON.stringify(catalog, null, 2) + '\n', 'utf8');
mkdirSync(DB_DIR, { recursive: true });
writeFileSync(join(DB_DIR, '0002_seed_catalog.sql'), buildCatalogSeed(), 'utf8');
writeFileSync(join(DB_DIR, '0003_seed_products.sql'), buildProductSeed(), 'utf8');

const subCount = catalog.categories.reduce((n, c) => n + c.children.length, 0);
console.log(
  `已生成 data/catalog.json 与 files/db/0002_seed_catalog.sql、files/db/0003_seed_products.sql：` +
    `${catalog.brands.length} 个品牌、${catalog.categories.length} 个一级分类、${subCount} 个二级分类、${catalog.products.length} 件商品、${variants} 条规格`,
);
