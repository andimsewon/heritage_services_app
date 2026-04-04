"""
Image proxy endpoints.

Proxies Firebase Storage images through the API to avoid browser CORS issues
and applies lightweight in-memory and on-disk caching.
"""

import hashlib
import io
import time
from typing import Optional

import httpx
from fastapi import APIRouter, HTTPException
from fastapi.responses import StreamingResponse

from .cache_manager import disk_cache

router = APIRouter()

_image_cache = {}
_cache_max_size = 500
_cache_ttl = 14400


def _get_cache_key(url: str) -> str:
    return hashlib.md5(url.encode()).hexdigest()


def _clean_cache() -> None:
    current_time = time.time()
    keys_to_remove = []

    for key, (_, timestamp, _) in list(_image_cache.items()):
        if current_time - timestamp > _cache_ttl:
            keys_to_remove.append(key)

    for key in keys_to_remove:
        del _image_cache[key]

    if len(_image_cache) > _cache_max_size:
        sorted_items = sorted(_image_cache.items(), key=lambda item: item[1][1])
        for key, _ in sorted_items[: len(_image_cache) - _cache_max_size]:
            del _image_cache[key]


@router.get("/proxy")
async def proxy_image(
    url: str,
    maxWidth: Optional[int] = None,
    maxHeight: Optional[int] = None,
    quality: Optional[int] = None,
):
    if not url:
        raise HTTPException(status_code=400, detail="URL is required.")

    if not url.startswith("https://firebasestorage.googleapis.com/"):
        raise HTTPException(
            status_code=400,
            detail="Only Firebase Storage URLs are supported.",
        )

    cache_key = _get_cache_key(f"{url}:{maxWidth}:{maxHeight}:{quality}")

    _clean_cache()
    if cache_key in _image_cache:
        cached_data, _, cached_media_type = _image_cache[cache_key]
        return StreamingResponse(
            io.BytesIO(cached_data),
            media_type=cached_media_type,
            headers={
                "Cache-Control": "public, max-age=31536000, immutable",
                "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Methods": "GET",
                "Access-Control-Allow-Headers": "*",
                "X-Cache": "HIT-MEM",
                "X-Content-Length": str(len(cached_data)),
            },
        )

    disk_cached = disk_cache.get(cache_key)
    if disk_cached:
        cached_data, cached_media_type = disk_cached
        return StreamingResponse(
            io.BytesIO(cached_data),
            media_type=cached_media_type,
            headers={
                "Cache-Control": "public, max-age=31536000, immutable",
                "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Methods": "GET",
                "Access-Control-Allow-Headers": "*",
                "X-Cache": "HIT-DISK",
                "X-Content-Length": str(len(cached_data)),
            },
        )

    try:
        async with httpx.AsyncClient(
            timeout=httpx.Timeout(30.0, connect=10.0)
        ) as client:
            response = await client.get(url)
            response.raise_for_status()

            image_data = response.content

            if maxWidth or maxHeight or quality:
                try:
                    from PIL import Image

                    img = Image.open(io.BytesIO(image_data))

                    if maxWidth or maxHeight:
                        original_width, original_height = img.size
                        if maxWidth and maxHeight:
                            ratio = min(
                                maxWidth / original_width,
                                maxHeight / original_height,
                            )
                            new_width = int(original_width * ratio)
                            new_height = int(original_height * ratio)
                        elif maxWidth:
                            ratio = maxWidth / original_width
                            new_width = maxWidth
                            new_height = int(original_height * ratio)
                        else:
                            ratio = maxHeight / original_height
                            new_width = int(original_width * ratio)
                            new_height = maxHeight

                        if new_width < original_width or new_height < original_height:
                            img = img.resize(
                                (new_width, new_height),
                                Image.Resampling.LANCZOS,
                            )

                    output = io.BytesIO()
                    quality_value = quality if quality and 1 <= quality <= 100 else 85
                    img_format = img.format or "JPEG"

                    try:
                        if img_format != "PNG" and img.mode != "RGBA":
                            img.save(
                                output,
                                format="WEBP",
                                quality=quality_value,
                                method=6,
                            )
                            image_data = output.getvalue()
                        elif img_format == "PNG":
                            img.save(output, format="PNG", optimize=True)
                            image_data = output.getvalue()
                        else:
                            img.save(
                                output,
                                format="JPEG",
                                quality=quality_value,
                                optimize=True,
                            )
                            image_data = output.getvalue()
                    except Exception:
                        if img_format == "PNG":
                            img.save(output, format="PNG", optimize=True)
                        else:
                            img.save(
                                output,
                                format="JPEG",
                                quality=quality_value,
                                optimize=True,
                            )
                        image_data = output.getvalue()
                except Exception as exc:
                    print(f"[Image Proxy] image processing failed, using original: {exc}")

            media_type = (
                "image/webp"
                if image_data[:4] == b"RIFF"
                else response.headers.get("content-type", "image/jpeg")
            )

            if len(image_data) < 15 * 1024 * 1024:
                _image_cache[cache_key] = (image_data, time.time(), media_type)
                disk_cache.set(cache_key, image_data, media_type)

            return StreamingResponse(
                io.BytesIO(image_data),
                media_type=media_type,
                headers={
                    "Cache-Control": "public, max-age=31536000, immutable",
                    "Access-Control-Allow-Origin": "*",
                    "Access-Control-Allow-Methods": "GET",
                    "Access-Control-Allow-Headers": "*",
                    "X-Cache": "MISS",
                    "X-Content-Length": str(len(image_data)),
                },
            )

    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="Image load timed out.")
    except httpx.HTTPStatusError as exc:
        raise HTTPException(
            status_code=exc.response.status_code,
            detail=f"Image load failed: {exc.response.status_code}",
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Image proxy error: {exc}")


@router.get("/proxy/health")
async def proxy_health():
    return {"status": "ok", "service": "Image Proxy"}


@router.get("/proxy/info")
async def proxy_info():
    return {
        "service": "Firebase Storage Image Proxy",
        "description": "Proxy Firebase Storage images without CORS issues.",
        "usage": "/image/proxy?url=<firebase_storage_url>",
        "example": "/image/proxy?url=https://firebasestorage.googleapis.com/...",
    }
