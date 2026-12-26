# 前后端命令行契约

前端（AutoIt）不直接做推理，每个任务拼一条命令启动 Python 后端。
只要满足这份契约，后端可以整份替换（换推理引擎、加预处理），前端不用改一行。

## 调用方式

```
<解释器> backend.py --model <模型名> --input <输入图> --output <输出图> \
                    --alpha <0|1> --fore <0-255> --back <0-255>
```

前端实际拼装（`Source/koutu_v3.2.1.3.au3`）：

```autoit
$sCmd = $sPy & ' "' & $g_sBackendPy & '" --model "' & $sSelModel & '" --input "' & $sInFile & _
    '" --output "' & $sOutFile & '" --alpha ' & $sAlphaArg & ' --fore ' & $iFore & ' --back ' & $iBack
```

- `<解释器>` 取界面「rembg 路径」输入框，留空则为 `python`；
- 前端**逐行读 stdout / stderr 打进日志面板**，所以后端输出要短；
- 前端靠 `GetExitCodeProcess` 判断成败，**不解析输出内容**。

## 参数

| 参数 | 类型 | 说明 |
| --- | --- | --- |
| `--model` | string | 模型名：`u2net` / `u2netp` / `isnet-anime` / `isnet-general-use` / `birefnet-portrait` |
| `--input` | path | 输入图片，必须可读 |
| `--output` | path | 输出路径，父目录不存在时后端自动创建 |
| `--alpha` | 0/1 | 1 开启 Alpha 抠边（更慢，毛发更好），默认 0 |
| `--fore` | 0–255 | Alpha 前景阈值，默认 240 |
| `--back` | 0–255 | Alpha 背景阈值，默认 10 |

## 输出与退出码

| 输出 | 含义 |
| --- | --- |
| `[SUCCESS] 输出完成: <路径>` | 成功 |
| `[WARN] ...` | 可恢复问题（某一镜像不可用等），继续尝试 |
| `[ERROR] ...` + `[HINT] ...` | 失败原因与人工处理建议 |

| 退出码 | 含义 |
| --- | --- |
| 0 | 成功 |
| 1 | 任何失败（不支持模型 / 输入不存在 / 模型下载失败 / 推理异常） |

前端只区分「0 = 成功」「非 0 = 失败」，并在日志里保留具体错误行。

## 模型查找顺序（后端实现）

后端在 `import rembg` **之前**先定位模型并设置 `U2NET_HOME`，否则 rembg 会把默认目录固化下来。查找顺序：

1. 脚本同级 `models/`
2. `%USERPROFILE%\.u2net`
3. 环境变量 `KOUTU_MODEL_DIR`

都找不到才联网下载；下载会依次尝试官方地址与加速镜像，本地已有完整模型时**不会联网**。

## 扩展建议

想在不改前端的前提下加能力：

1. **实时摄像头**：加 `--source camera --index 0` 分支，推理后推 UDP，对接 UE 侧面捕接收；
2. **换推理引擎**：rembg 换成 onnxruntime-directml / TensorRT，退出码不变，前端零改动；
3. **批量并发**：前端是串行调用单进程，想做并行改前端任务队列，后端保持无状态即可。
