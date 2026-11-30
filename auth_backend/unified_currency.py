"""统一货币（小鱼干 🐟）。

历史遗留：任务/商城用 mission_wallets.balance（曾叫"喵喵币"），
广场用 square_users.fish_coins（叫"小鱼干"），两套钱包互不流通，
导致同一个用户在商城和广场看到不同余额。

本模块把二者打通为一个钱包：
  * mission_wallets.balance 是权威余额（有完整交易流水）
  * square_users.fish_coins 是它在广场的镜像
  * 任何一侧变动都必须经由本模块同步到另一侧

两个模块当前连接同一个 PostgreSQL 库（MISSION_DATABASE_URL /
SQUARE_DATABASE_URL 未单独配置时都回退到 DATABASE_URL），
所以可以在同一个 Session 内跨模块读写。若以后拆库，需改为事件/API 同步。
"""
from datetime import datetime
from typing import Optional

from sqlalchemy.orm import Session

# 新用户初始赠送的小鱼干数量（与原 square_users 默认值一致）
INITIAL_BALANCE = 100


def _models():
    # 延迟导入，避免 mission/square 模块初始化顺序问题
    from mission import models as mission_models
    from square import models as square_models
    return mission_models, square_models


def _ensure_square_user(db: Session, auth_user_id: int):
    """取得（必要时创建）广场用户。"""
    _, square_models = _models()
    user = db.query(square_models.SquareUser).filter(
        square_models.SquareUser.auth_user_id == auth_user_id
    ).first()
    if user is None:
        user = square_models.SquareUser(
            auth_user_id=auth_user_id,
            username=f'用户{auth_user_id}',
            fish_coins=INITIAL_BALANCE,
            level=1,
            experience=0,
        )
        db.add(user)
        db.flush()
    return user


def _ensure_wallet(db: Session, auth_user_id: int):
    """取得（必要时创建）任务钱包，初始余额沿用广场用户已有小鱼干。"""
    mission_models, square_models = _models()
    wallet = db.query(mission_models.Wallet).filter(
        mission_models.Wallet.user_id == auth_user_id
    ).first()
    if wallet is None:
        square_user = db.query(square_models.SquareUser).filter(
            square_models.SquareUser.auth_user_id == auth_user_id
        ).first()
        initial = max(0, square_user.fish_coins or 0) if square_user else INITIAL_BALANCE
        wallet = mission_models.Wallet(
            user_id=auth_user_id,
            balance=initial,
            total_earned=initial,
            total_spent=0,
        )
        db.add(wallet)
        db.flush()
    return wallet


def _record_transaction(db, auth_user_id: int, before: int, after: int,
                        transaction_type: str, description: str):
    """把余额变动写入任务模块流水（与任务奖励/商城扣款使用同一张表）。"""
    mission_models, _ = _models()
    delta = after - before
    if delta == 0:
        return
    tx = mission_models.Transaction(
        user_id=auth_user_id,
        amount=abs(delta),
        type='income' if delta > 0 else 'expense',
        transaction_type=transaction_type,
        description=description or '余额同步',
        balance_before=before,
        balance_after=after,
    )
    db.add(tx)


def _apply_delta(wallet, after: int):
    delta = after - wallet.balance
    wallet.balance = after
    if delta > 0:
        wallet.total_earned += delta
    elif delta < 0:
        wallet.total_spent += -delta
    wallet.updated_at = datetime.now()


def ensure_aligned(db: Session, auth_user_id: int, commit: bool = True):
    """确保两个钱包都存在且余额一致（以任务钱包为准），返回 Wallet 对象。
    commit=False 时只 flush，由调用方在同一事务内统一提交。"""
    wallet = _ensure_wallet(db, auth_user_id)
    square_user = _ensure_square_user(db, auth_user_id)
    if square_user.fish_coins != wallet.balance:
        # 历史数据两套钱包各自记账，取较大值合并，避免用户余额凭空减少
        merged = max(wallet.balance, square_user.fish_coins or 0)
        if merged != wallet.balance:
            _record_transaction(db, auth_user_id, wallet.balance, merged,
                                'balance_merge', '历史钱包余额合并')
            _apply_delta(wallet, merged)
            db.add(wallet)
        square_user.fish_coins = merged
        db.add(square_user)
        if commit:
            db.commit()
            db.refresh(wallet)
        else:
            db.flush()
    return wallet


def sync_from_mission(db: Session, auth_user_id: int, new_balance: int,
                      commit: bool = False) -> int:
    """任务/商城侧余额变动后镜像到广场。调用方随后会自行 commit。"""
    new_balance = max(0, int(new_balance))
    square_user = _ensure_square_user(db, auth_user_id)
    if square_user.fish_coins != new_balance:
        square_user.fish_coins = new_balance
        db.add(square_user)
        if commit:
            db.commit()
    return new_balance


def sync_from_square(db: Session, auth_user_id: int, new_balance: int,
                     transaction_type: str = 'square_sync',
                     description: str = '') -> int:
    """广场侧余额变动后同步到任务钱包，并记一条统一流水。"""
    new_balance = max(0, int(new_balance))
    square_user = _ensure_square_user(db, auth_user_id)
    square_user.fish_coins = new_balance
    db.add(square_user)
    db.flush()  # autoflush=False，显式 flush 保证同一事务内读到新值

    wallet = _ensure_wallet(db, auth_user_id)
    if wallet.balance != new_balance:
        before = wallet.balance
        _record_transaction(db, auth_user_id, before, new_balance,
                            transaction_type, description)
        _apply_delta(wallet, new_balance)
        db.add(wallet)
    db.commit()
    db.refresh(square_user)
    return new_balance


def spend_atomic(db: Session, auth_user_id: int, amount: int,
                 transaction_type: str = 'spend', description: str = '') -> int:
    """原子扣款（并发安全），返回扣款后余额；余额不足返回 None。

    mission_wallets 是权威余额，用条件 UPDATE (WHERE balance >= amount) 原子扣减，
    两个并发请求只有一个能通过余额校验。随后镜像到 square_users 并记流水。
    """
    mission_models, _ = _models()
    if amount <= 0:
        return get_balance(db, auth_user_id)

    # 先对齐，避免历史两边不一致时扣错
    wallet = ensure_aligned(db, auth_user_id)
    before = wallet.balance
    if before < amount:
        return None

    # 原子条件扣减（数据库层保证并发安全）
    updated = db.query(mission_models.Wallet).filter(
        mission_models.Wallet.user_id == auth_user_id,
        mission_models.Wallet.balance >= amount,
    ).update(
        {
            mission_models.Wallet.balance: mission_models.Wallet.balance - amount,
            mission_models.Wallet.total_spent: mission_models.Wallet.total_spent + amount,
            mission_models.Wallet.updated_at: datetime.now(),
        },
        synchronize_session=False,
    )
    if updated == 0:
        return None

    after = before - amount
    db.flush()
    _record_transaction(db, auth_user_id, before, after, transaction_type, description)
    sync_from_mission(db, auth_user_id, after)
    db.commit()
    return after


def get_balance(db: Session, auth_user_id: int) -> int:
    """读取统一余额（会顺带修复两边不一致的历史数据）。"""
    return ensure_aligned(db, auth_user_id).balance


def suggest_initial_balance(db: Session, auth_user_id: int) -> int:
    """创建广场用户时的初始小鱼干：已有任务钱包则沿用其余额，否则送 100。"""
    mission_models, _ = _models()
    wallet = db.query(mission_models.Wallet).filter(
        mission_models.Wallet.user_id == auth_user_id
    ).first()
    return max(0, wallet.balance) if wallet else INITIAL_BALANCE
