# rembg-u2net-gui-autoit

> Windows 平台 AutoIt 编写的 rembg / U2Net 系列抠图图形前端。
> 配套项目：[UE-VirtualAvatarDriver-5.0-5.9](https://github.com/6k4z5m8cvc-png/UE-VirtualAvatarDriver-5.0-5.9)，可作为 VTuber 虚拟皮套素材抠图预处理工具。

> ⚠️ **重要声明**
> 本项目仅为 GUI 调度外壳，**不内置 Python、rembg、任何 ONNX 模型**。
> 本地有完整模型时不会联网；没有才自动下载，也可到 Releases 取离线包。

---

## 功能特性

- 单张 / 批量抠图，支持文件拖拽、多选、清单导入导出
- 多模型切换：`u2net` / `u2netp` / `isnet-anime` / `isnet-general-use` / `birefnet-portrait`，支持自定义 `.onnx`
- Alpha 抠边：前景 / 背景阈值双滑杆，改善毛发与半透明边缘
- 预设方案：保存 / 加载 / 删除抠图参数，UTF-8 存储，中文预设名不乱码
- 输出控制：PNG / JPEG、文件名前后缀、最长边缩放、重名策略（覆盖 / 自动编号 / 跳过）
- 预览：原图、结果、左右并排对比，透明区域铺浅灰底便于看边缘
- 统计与报告：成功 / 失败计数、耗时，导出 CSV 明细 + TXT 汇总
- 运维工具：环境体检、问题诊断、临时文件清理、日志导出
- 最近打开列表、系统托盘驻留、结果复制到剪贴板
- **命令行静默模式**，可被其他程序调用，适合流水线预处理

## 环境依赖

| 项 | 要求 |
| --- | --- |
| 操作系统 | Windows 7 SP1 及以上 |
| 编译源码 | AutoIt 3.3.16+（用现成 exe 则不需要） |
| Python | 3.8 及以上 |
| 推理依赖 | `pip install -r requirements.txt` |

## 快速使用

1. 下载本仓库源码；
2. `backend.py` 必须和主程序**放在同一目录**（脚本会自动在 `@ScriptDir`、工作目录、上级目录、`backend\`、`lib\` 中检索）；
3. 用 AutoIt 编译 `Source/koutu_v3.2.1.3.au3`，或直接运行；
4. 首次使用某个模型时，后端会自动下载到脚本同级 `models/` 或 `%USERPROFILE%\.u2net`（几十到两百 MB）。

> 已有 `.onnx` 想复用：放进脚本同级 `models\` 或 `%USERPROFILE%\.u2net`，或在环境变量 `KOUTU_MODEL_DIR` 指定目录，程序不会重复下载。

## 命令行调用

```bat
:: 静默批处理
koutu.exe /in "D:\pics" /out "D:\out" /model isnet-anime /silent

:: 直接调后端
python backend.py --model u2net --input in.jpg --output out.png --alpha 1 --fore 240 --back 10
```

| 参数 | 说明 |
| --- | --- |
| `/in` | 输入图片或目录 |
| `/out` | 输出目录 |
| `/model` | 模型名 |
| `/alpha` | 1 开启 Alpha 抠边，0 关闭 |
| `/fore` | 前景阈值 0–255 |
| `/back` | 背景阈值 0–255 |
| `/format` | PNG / JPEG |
| `/scale` | 最长边像素，0 为保持原尺寸 |
| `/silent` | 静默运行，处理完自动退出 |

后端退出码：`0` 成功，非 `0` 失败（具体原因见日志里的 `[ERROR]` / `[HINT]` 行）。
完整契约见 [docs/backend-contract.md](docs/backend-contract.md)。

## 目录结构

```
rembg-u2net-gui-autoit/
├── Source/
│   └── koutu_v3.2.1.3.au3      # AutoIt 主程序
├── backend.py                  # Python 抠图后端（含模型定位与下载）
├── requirements.txt            # 后端依赖
├── docs/
│   └── backend-contract.md     # 前后端接口与退出码约定
├── LICENSE                     # MIT
├── DISCLAIMER.md               # 免责声明
├── CHANGELOG.md                # 更新记录
└── .gitignore
```

## 离线模型

模型不是必需的，联网会自动下载。完全断网时，到 [Releases](https://github.com/6k4z5m8cvc-png/rembg-u2net-gui-autoit/releases) 取模型附件，放进 `%USERPROFILE%\.u2net` 或脚本同级 `models\`。

> 不要把 `.onnx` 提交进代码仓库：单文件超过 GitHub 100 MiB 限制且会拖慢克隆。Git LFS 也不建议，免费流量很容易被耗尽。
> 同理**不要提交编译好的 `.exe`**：体积进历史清不掉，还容易被安全软件误判。

## 已知局限

1. 只处理静态图片，没有视频 / 摄像头实时抠图；
2. 不含运行环境与模型，开箱不能直接跑；
3. AutoIt 仅支持 Windows；
4. JPEG 不支持透明通道，导出 JPEG 时会自动铺白底（否则透明区域变黑）。

## 配套工具链

[**UE-VirtualAvatarDriver-5.0-5.9**](https://github.com/6k4z5m8cvc-png/UE-VirtualAvatarDriver-5.0-5.9)
> UE 5.0–5.9 虚拟皮套驱动：UDP 面捕接收、VRM SpringBone 导入、布料与次级骨物理、2K30 性能调度。
> 本工具可作为其中的素材抠图预处理环节。

## 免责说明

详见 [DISCLAIMER.md](./DISCLAIMER.md)。

- 代码为人工整理 + AI 辅助生成，仅做过静态检查，未完成全覆盖实机测试；
- rembg / U2Net / BiRefNet 等第三方组件遵循各自许可，商用前请自行确认模型条款；
- 按 AS-IS 提供，使用风险自负。

## License

MIT License，详见 [LICENSE](LICENSE)。
