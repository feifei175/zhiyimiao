"""图片上传落盘工具：广场/亲密模块共用。

统一把上传文件写入项目根目录下的 uploads/，返回可通过 /uploads/<filename> 访问的 URL。
main.py 负责把该目录挂载为静态资源。
"""
from pathlib import Path
from datetime import datetime
import os

# 允许的图片扩展名（小写）
ALLOWED_EXTENSIONS = {"jpg", "jpeg", "png", "gif", "webp"}
MAX_UPLOAD_SIZE = 5 * 1024 * 1024  # 5MB

# 上传目录：项目根目录下的 uploads/
UPLOAD_DIR = Path(__file__).resolve().parent / "uploads"


def ensure_upload_dir() -> Path:
    """确保上传目录存在，返回目录路径。"""
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    return UPLOAD_DIR


def safe_extension(content_type: str, filename: str | None = None) -> str:
    """从 content_type 或原文件名推断安全扩展名，返回不含点的低位字符串。

    不在白名单内返回空字符串，调用方应据此拒绝。
    """
    ext = ""
    if content_type:
        ext = content_type.split("/")[-1].strip().lower()
    if ext not in ALLOWED_EXTENSIONS and filename:
        candidate = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
        if candidate in ALLOWED_EXTENSIONS:
            ext = candidate
    return ext if ext in ALLOWED_EXTENSIONS else ""


def build_upload_filename(prefix: str, user_id: int, ext: str) -> str:
    """生成不含用户可控路径段的安全文件名。"""
    timestamp = int(datetime.now().timestamp() * 1000)
    return f"{prefix}_user_{int(user_id)}_{timestamp}.{ext}"


def save_upload(content: bytes, prefix: str, user_id: int, content_type: str,
                original_filename: str | None = None) -> tuple[str, str, int]:
    """校验并保存上传文件。

    返回 (filename, url, size)；扩展名不合法时抛出 ValueError。
    """
    ext = safe_extension(content_type, original_filename)
    if not ext:
        raise ValueError("不支持的文件类型，只允许: " + ", ".join(sorted(ALLOWED_EXTENSIONS)))
    if len(content) > MAX_UPLOAD_SIZE:
        raise ValueError("图片大小不能超过5MB")

    filename = build_upload_filename(prefix, user_id, ext)
    directory = ensure_upload_dir()
    target = (directory / filename).resolve()
    # 二次校验：确保目标路径位于上传目录内（防路径穿越）
    if directory.resolve() not in target.parents:
        raise ValueError("非法的文件路径")

    with open(target, "wb") as f:
        f.write(content)

    return filename, f"/uploads/{filename}", len(content)
