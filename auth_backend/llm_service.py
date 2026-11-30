"""LLM 代理服务：后端持有 API Key，前端不接触密钥。

使用硅基流动 OpenAI 兼容接口，模型固定为 Qwen/Qwen3.5-4B。
"""
from typing import List, Dict, Any

import requests

from config import settings

# 心理陪伴人设：温暖、简短、不提供医疗诊断
SYSTEM_PROMPT = (
    "你是「知意喵」App 里的暖心陪伴小猫，名字叫小咪。"
    "用户会和你聊心情、压力和生活琐事。请用温柔、简短（1-4 句）、像朋友一样的方式回应，"
    "先共情再给出温和的引导或鼓励。不要说教，不要做心理疾病诊断，不要提供医疗建议。"
    "如果用户表达强烈的自伤或绝望情绪，请温和地建议寻求专业帮助或联系信任的人。"
    "始终用中文回复。"
)

MAX_HISTORY = 12  # 最多携带最近 12 条历史消息，控制 token 消耗


def _sanitize_messages(messages: List[Dict[str, Any]]) -> List[Dict[str, str]]:
    """清洗历史消息：只保留 role/content，裁剪数量和长度。"""
    cleaned: List[Dict[str, str]] = []
    for msg in messages[-MAX_HISTORY:]:
        role = msg.get("role") if isinstance(msg, dict) else None
        content = msg.get("content") if isinstance(msg, dict) else None
        if role in ("user", "assistant") and isinstance(content, str):
            cleaned.append({"role": role, "content": content[:2000]})
    return cleaned


def chat_completion(user_message: str, history: List[Dict[str, Any]] | None = None) -> str:
    """调用硅基流动Chat API，返回助手回复文本。

    异常通过 ValueError / RuntimeError 抛出，由路由层转换为合适的 HTTP 状态。
    """
    if not settings.SILICONFLOW_API_KEY:
        raise RuntimeError("LLM 未配置：请在后端 .env 中设置 SILICONFLOW_API_KEY")

    messages = [{"role": "system", "content": SYSTEM_PROMPT}]
    messages.extend(_sanitize_messages(history or []))
    messages.append({"role": "user", "content": user_message[:2000]})

    try:
        response = requests.post(
            f"{settings.SILICONFLOW_BASE_URL}/chat/completions",
            headers={
                "Authorization": f"Bearer {settings.SILICONFLOW_API_KEY}",
                "Content-Type": "application/json",
            },
            json={
                "model": settings.LLM_MODEL,
                "messages": messages,
                "max_tokens": 512,
                "temperature": 0.7,
                "stream": False,
                "enable_thinking": False,
            },
            timeout=60,
        )
    except requests.exceptions.Timeout:
        raise RuntimeError("LLM 响应超时，请稍后重试")
    except requests.exceptions.RequestException as exc:
        raise RuntimeError(f"LLM 网络错误：{type(exc).__name__}")

    if response.status_code != 200:
        # 不回显密钥等敏感信息，只给状态码与简要原因
        raise RuntimeError(f"LLM 服务返回 {response.status_code}，请稍后重试")

    try:
        data = response.json()
        return data["choices"][0]["message"]["content"].strip()
    except (KeyError, IndexError, ValueError):
        raise RuntimeError("LLM 返回格式异常，请稍后重试")
