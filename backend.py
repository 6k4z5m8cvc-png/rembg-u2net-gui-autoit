#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
一键抠图工具 koutu_v3.2.1.3 配套后端（加固版）

在原逻辑基础上修复：
1. 本地模型存在且大小正常时直接使用，不再联网；
2. 自动在“脚本目录/models、%USERPROFILE%\\.u2net、KOUTU_MODEL_DIR”里找模型，
   即使脚本被启动器解压到临时目录也能命中 F:\\koutu\\models；
3. 模型目录在 import rembg 之前写入 U2NET_HOME，避免 rembg 仍读默认目录；
4. 下载时 SSL 证书失败自动降级为不校验证书，并尝试 GitHub 加速镜像；
5. 模型名中的特殊连字符（如 U+2011）归一化为 ASCII 减号。

命令行参数与 AutoIt 界面保持一致：
    python backend.py --model u2net --input in.png --output out.png \
                     --alpha 1 --fore 240 --back 10
"""

import argparse
import os
import sys
import shutil
from pathlib import Path

# ============ 模型配置表，新增模型在此处添加 ============
# min_size 用于判断文件是否下载完整（字节），过小通常是错误页面或半截文件
MODEL_INFO = {
    "u2net": {
        "url": "https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2net.onnx",
        "filename": "u2net.onnx",
        "min_size": 100 * 1024 * 1024,
    },
    "u2netp": {
        "url": "https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx",
        "filename": "u2netp.onnx",
        "min_size": 2 * 1024 * 1024,
    },
    "isnet-anime": {
        "url": "https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-anime.onnx",
        "filename": "isnet-anime.onnx",
        "min_size": 50 * 1024 * 1024,
    },
    "isnet-general-use": {
        "url": "https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx",
        "filename": "isnet-general-use.onnx",
        "min_size": 100 * 1024 * 1024,
    },
    "birefnet-portrait": {
        "url": "https://github.com/danielgatis/rembg/releases/download/v0.0.0/birefnet-portrait.onnx",
        "filename": "birefnet-portrait.onnx",
        "min_size": 50 * 1024 * 1024,
    },
}

# GitHub 直连失败时的加速前缀（镜像可能变化，可自行增删）
MIRROR_PREFIXES = [
    "",
    "https://ghfast.top/",
    "https://gh-proxy.com/",
    "https://ghproxy.net/",
    "https://mirror.ghproxy.com/",
]

# 模型所在目录的候选位置
def candidate_dirs():
    dirs = []
    env_dir = os.environ.get("KOUTU_MODEL_DIR", "").strip()
    if env_dir:
        dirs.append(Path(env_dir))
    # 脚本同级 models（原逻辑）
    dirs.append(Path(__file__).resolve().parent / "models")
    # rembg 默认目录 %USERPROFILE%\.u2net
    dirs.append(Path(os.path.expanduser("~")) / ".u2net")
    # 去重，保持顺序
    seen = set()
    result = []
    for d in dirs:
        key = str(d).lower()
        if key not in seen:
            seen.add(key)
            result.append(d)
    return result


def normalize_model_name(name: str) -> str:
    """把非 ASCII 连字符（U+2010~U+2015）统一成普通减号，并去掉空白。"""
    if name is None:
        return ""
    out = name.strip()
    for ch in ("\u2010", "\u2011", "\u2012", "\u2013", "\u2014", "\u2015"):
        out = out.replace(ch, "-")
    return out.lower()


def find_local_model(model_name: str):
    """在候选目录里查找完整模型，返回 (文件路径, 所在目录) 或 (None, None)。"""
    cfg = MODEL_INFO.get(model_name)
    if not cfg:
        return None, None
    filename = cfg["filename"]
    min_size = cfg.get("min_size", 1024 * 1024)

    for d in candidate_dirs():
        p = d / filename
        try:
            if p.exists() and p.is_file() and p.stat().st_size >= min_size:
                return p, d
        except OSError:
            continue
    return None, None


def _download_one(url: str, dst: Path, verify: bool = True):
    """下载单个地址；SSL 错误时自动降级为不校验证书。"""
    import requests

    try:
        resp = requests.get(url, stream=True, timeout=300, verify=verify)
        resp.raise_for_status()
    except requests.exceptions.SSLError:
        if verify:
            print("[WARN] SSL 证书校验失败，改用不校验证书重试：%s" % url)
            return _download_one(url, dst, verify=False)
        raise

    total_size = int(resp.headers.get("content-length", 0))
    tmp = dst.with_suffix(dst.suffix + ".part")
    downloaded = 0
    with open(tmp, "wb") as f:
        for chunk in resp.iter_content(chunk_size=65536):
            if chunk:
                f.write(chunk)
                downloaded += len(chunk)
                if total_size > 0:
                    percent = downloaded / total_size * 100
                    print("\r[DOWNLOAD] %.1f%% %.1f/%.1f MB" % (
                        percent, downloaded / 1048576.0, total_size / 1048576.0),
                        end="", flush=True)
    print()
    tmp.replace(dst)
    return downloaded


def ensure_model_download(model_name: str):
    """
    检查模型文件：本地完整存在则直接使用；
    否则下载到脚本同级 models 目录。
    返回模型所在目录（用于设置 U2NET_HOME）。
    """
    model_name = normalize_model_name(model_name)
    if model_name not in MODEL_INFO:
        print(f"[ERROR] 不支持该模型: {model_name}", file=sys.stderr)
        sys.exit(1)

    cfg = MODEL_INFO[model_name]
    filename = cfg["filename"]
    min_size = cfg.get("min_size", 1024 * 1024)

    # 1) 优先在多个候选目录中找本地完整模型
    local_path, local_dir = find_local_model(model_name)
    if local_path is not None:
        print(f"[INFO] 本地模型已存在: {local_path}")
        os.environ["U2NET_HOME"] = str(local_dir)
        return local_dir

    # 2) 没找到，下载到脚本同级 models
    save_dir = Path(__file__).resolve().parent / "models"
    save_dir.mkdir(parents=True, exist_ok=True)
    target_path = save_dir / filename

    print(f"[INFO] 未找到本地完整模型，开始下载 {model_name}")
    print(f"[INFO] 保存路径: {target_path}")

    last_err = None
    for prefix in MIRROR_PREFIXES:
        url = prefix + cfg["url"]
        print(f"[INFO] 尝试下载地址: {url}")
        try:
            size = _download_one(url, target_path, verify=True)
            if size < min_size:
                raise RuntimeError(f"文件过小（{size} 字节），可能是错误页面")
            print(f"[INFO] 模型下载完成: {filename} ({size} 字节)")
            os.environ["U2NET_HOME"] = str(save_dir)
            return save_dir
        except Exception as e:
            last_err = e
            print(f"[WARN] 该地址下载失败: {e}", file=sys.stderr)

    print(f"[ERROR] 所有下载地址均失败: {last_err}", file=sys.stderr)
    print("[HINT] 可手动下载后放到：%s" % target_path, file=sys.stderr)
    sys.exit(1)


def run_matting(input_path: str, output_path: str, model_name: str,
                use_alpha: bool, fore_thresh: int, back_thresh: int):
    """执行抠图主逻辑。"""
    input_file = Path(input_path)
    output_file = Path(output_path)

    if not input_file.exists():
        print(f"[ERROR] 输入图片不存在: {input_path}", file=sys.stderr)
        sys.exit(1)

    output_file.parent.mkdir(parents=True, exist_ok=True)

    # 先定位模型并设置 U2NET_HOME，再 import rembg，避免 rembg 提前固化目录
    ensure_model_download(model_name)

    # 延迟导入：确保上面的环境变量已经生效
    from rembg import remove, new_session

    print(f"[INFO] 开始抠图 | model={normalize_model_name(model_name)} "
          f"alpha={use_alpha} fore={fore_thresh} back={back_thresh}")

    try:
        with open(input_file, "rb") as f:
            img_data = f.read()

        # 不同 rembg 版本的 remove() 参数不一致：
        # 新版用 session=...，旧版用 model_name=...。这里先建立 session，
        # 再只传 session，避免出现 model_name 被重复传入的 TypeError。
        session = new_session(normalize_model_name(model_name))
        out_data = remove(
            img_data,
            session=session,
            alpha_matting=use_alpha,
            alpha_matting_foreground_threshold=fore_thresh,
            alpha_matting_background_threshold=back_thresh,
        )

        with open(output_file, "wb") as f_out:
            f_out.write(out_data)

        print(f"[SUCCESS] 输出完成: {output_path}")

    except Exception as e:
        print(f"[ERROR] 抠图处理异常: {repr(e)}", file=sys.stderr)
        sys.exit(1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", required=True, help="模型名称")
    parser.add_argument("--input", required=True, help="输入图片完整路径")
    parser.add_argument("--output", required=True, help="输出图片完整路径")
    parser.add_argument("--alpha", type=int, default=0, help="是否开启 alpha 抠边 1开启 0关闭")
    parser.add_argument("--fore", type=int, default=240, help="前景阈值")
    parser.add_argument("--back", type=int, default=10, help="背景阈值")
    args = parser.parse_args()

    run_matting(
        input_path=args.input,
        output_path=args.output,
        model_name=args.model,
        use_alpha=bool(args.alpha),
        fore_thresh=args.fore,
        back_thresh=args.back,
    )


if __name__ == "__main__":
    main()
#（注：内容由AI生成）
