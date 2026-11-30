"""安全地清理 gifts 表的重复数据。

策略：
1. 备份 gifts / gift_records 全表到 JSON
2. 按 (name, price) 分组，保留最小 id
3. 把 gift_records 中指向重复 id 的引用迁移到保留 id
4. 删除重复礼物行
5. 加 (name, price) 唯一约束，防止再次膨胀

全程在一个事务内，任何失败自动回滚。
"""
import json
import os
from datetime import datetime
from pathlib import Path

from dotenv import load_dotenv
from sqlalchemy import create_engine, text

load_dotenv()
url = os.getenv("SQUARE_DATABASE_URL") or os.getenv("DATABASE_URL")
engine = create_engine(url)

backup_dir = Path(__file__).resolve().parent / "backups"
backup_dir.mkdir(exist_ok=True)
ts = datetime.now().strftime("%Y%m%d_%H%M%S")


def rows_to_dicts(conn, sql):
    result = conn.execute(text(sql))
    return [dict(r._mapping) for r in result]


def jsonable(v):
    if isinstance(v, datetime):
        return v.isoformat()
    return v


with engine.begin() as conn:
    gifts = rows_to_dicts(conn, "SELECT * FROM gifts ORDER BY id")
    records = rows_to_dicts(conn, "SELECT * FROM gift_records ORDER BY id")

    # 备份
    for name, data in (("gifts", gifts), ("gift_records", records)):
        path = backup_dir / f"{name}_{ts}.json"
        path.write_text(
            json.dumps([{k: jsonable(v) for k, v in row.items()} for row in data],
                       ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        print(f"备份 {name}: {len(data)} 行 -> {path.name}")

    # 每个 (name, price) 保留最小 id
    keep = {}
    for g in gifts:
        key = (g["name"], g["price"])
        if key not in keep or g["id"] < keep[key]:
            keep[key] = g["id"]
    keep_ids = set(keep.values())
    duplicate_ids = {g["id"] for g in gifts} - keep_ids

    print(f"保留 {len(keep_ids)} 个礼物 id: {sorted(keep_ids)}")
    print(f"待删除重复 id ({len(duplicate_ids)}): {sorted(duplicate_ids)}")

    if not duplicate_ids:
        print("没有重复数据，无需处理")
    else:
        # 迁移 gift_records 引用
        migrated = 0
        for dup_id in sorted(duplicate_ids):
            g = next(x for x in gifts if x["id"] == dup_id)
            target = keep[(g["name"], g["price"])]
            result = conn.execute(
                text("UPDATE gift_records SET gift_id = :target WHERE gift_id = :dup"),
                {"target": target, "dup": dup_id},
            )
            if result.rowcount:
                print(f"  迁移 gift_records: {dup_id} -> {target} ({result.rowcount} 行)")
                migrated += result.rowcount
        print(f"共迁移 {migrated} 条引用")

        # 删除重复礼物
        result = conn.execute(
            text(f"DELETE FROM gifts WHERE id IN ({','.join(str(i) for i in sorted(duplicate_ids))})")
        )
        print(f"删除重复礼物 {result.rowcount} 行")

    # 加唯一约束（幂等）
    exists = conn.execute(text("""
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_gifts_name_price'
    """)).scalar()
    if not exists:
        conn.execute(text("""
            ALTER TABLE gifts ADD CONSTRAINT uq_gifts_name_price UNIQUE (name, price)
        """))
        print("已添加唯一约束 uq_gifts_name_price")
    else:
        print("唯一约束已存在")

print("去重完成（事务已提交）")
