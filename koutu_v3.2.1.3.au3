;=====================================================================
;  一键抠图 · rembg 图形前端
;  版本 : 3.2.1.3
;  平台 : Windows 7 SP1 及以上 / AutoIt 3.3.16 及以上
;  依赖 : python 3.8+ 与 rembg  (pip install "rembg[cpu,cli]")
;  组成 : 本脚本(.au3) + backend.py + u2net.onnx(可选,内置模型)
;
;  功能一览
;    · 单张抠图 / 批量抠图，支持拖拽、多选、清单导入导出
;    · 模型切换、Alpha 抠边、前景/背景阈值精调
;    · 预设方案（人像 / 商品 / 动漫 / 证件照 / 自定义）
;    · 输出文件名前后缀、格式(PNG/JPEG)、最长边缩放、重名策略
;    · 原图 / 结果 / 并排对比预览，图片尺寸、体积、DPI 信息面板
;    · 处理统计与 CSV/文本报告导出，日志分级、自动落盘
;    · 最近打开记忆、最小化到托盘、菜单快捷键；命令行静默模式便于批处理
;
;  说明 : 脚本内的版本号集中在 $VERSION 与下方两条 Wrapper 指令，
;         改版本时三处一起改，避免界面与文件属性不一致。
;
;  分区索引
;    · 界面与控件     标题带 / 菜单 / 双列布局 / 快捷键
;    · 配置与预设     配置读写 / 预设方案 / 窗口位置记忆
;    · 日志与进度     分级日志 / 进度条 / 速率换算
;    · 图片处理       预览 / 对比图 / 缩放 / 格式转换 / 剪贴板
;    · 抠图执行       单张 / 批量 / Python 后端调度
;    · 辅助工具       环境体检 / 处理前预检 / 报告导出 / 命令行
;    · 常驻能力       最近打开 / 系统托盘
;
;  更新记录
;    3.2.1.3  界面重排为三栏（日志区不再被裁），新增预设方案、输出设置、
;             图片信息、对比预览、统计与报告、体检与预检、清单导入导出、
;             命令行静默模式、最近打开、托盘驻留；修复单张流程传空路径、
;             GUICreate 泄漏、日志控件越界、批量多选解析等历史问题。
;    3.2.1.3b 预设改存 UTF-8 的 presets.txt（中文名不再被 ANSI 码页吃掉），
;             界面重排：标题带 + 双列对齐栅格 + 按钮统一尺寸，日志区加高。
;    3.2.1.3c 单张/批量抠图改用界面里填的解释器路径（不再固定 python），
;             预检与后端调用共用同一入口，填 rembg.exe 或指定 python 都能跑。
;    3.2.1.3d 修复：预检改用界面解释器、去掉一次通过就不再复查的缓存；
;             GDI+ 位图/绘图上下文空值兜底，失败降级直显不再崩；临时预览/对比
;             图随用随清；命令行参数解析跳过取值；MRU 菜单重建不再堆分隔符；
;             拖拽与剪贴板补存在性/打开失败防护。
;    3.2.1.3e 修复：GDI+ 失败路径中位图句柄错用 GraphicsDispose（改为 ImageDispose）；
;             剪贴板按 Win32 归属规则重写，写入成功后由剪贴板持有位图，失败才本地释放；
;             MRU“暂无记录”菜单项句柄纳入跟踪，重建不再残留空条目。
;    3.2.1.3f 修复：脚本被启动器解压到临时目录时 backend.py 找不到；
;             新增多候选目录检索并把命中路径记回配置，执行时缺失可弹浏览框手动指定。
;=====================================================================

#AutoIt3Wrapper_Res_FileVersion=3.2.1.3
#AutoIt3Wrapper_Res_ProductVersion=3.2.1.3
#AutoIt3Wrapper_Res_ProductName=一键抠图
#AutoIt3Wrapper_Res_LegalCopyright=Copyright(C) 2026
#AutoIt3Wrapper_Res_Description=一键抠图 - rembg 图形界面

; ---------------- 标准库 ----------------
#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include <EditConstants.au3>
#include <ButtonConstants.au3>
#include <StaticConstants.au3>
#include <FileConstants.au3>
#include <MsgBoxConstants.au3>
#include <ComboConstants.au3>
#include <ListBoxConstants.au3>
#include <File.au3>
#include <GuiEdit.au3>
#include <GuiListBox.au3>
#include <Clipboard.au3>
#include <Crypt.au3>
#include <GDIPlus.au3>
#include <Math.au3>
#include <AutoItConstants.au3>
#include <Constants.au3>

; 应用信息
Global Const $APP_NAME = "一键抠图"
Global Const $VERSION  = "v3.2.1.3e"
Global $APP_TITLE = $APP_NAME & " " & $VERSION & "  by lingjian"

; 路径常量
Global $g_sConfigDir  = @AppDataDir & "\KoutuTool"
Global $g_sConfigFile = $g_sConfigDir & "\config.ini"
Global $g_sPresetFile = $g_sConfigDir & "\presets.txt"   ; UTF-8，避免 ini 的 ANSI 码页吃掉中文
Global $g_sLogDir     = $g_sConfigDir & "\logs"
Global $g_sModelDir   = @UserProfileDir & "\.u2net"
Global $g_sRembg      = "rembg"
Global $g_sBackendPy  = @ScriptDir & "\backend.py"
Global $g_sTempDir    = @TempDir & "\KoutuTemp"

; 出厂默认值（改这里等于改“一键复位”的目标状态）
Global Const $g_DEF_FORE     = 240      ; 前景阈值 -af
Global Const $g_DEF_BACK     = 10       ; 背景阈值 -ab
Global Const $g_DEF_MODEL    = "u2net"  ; 默认模型
Global Const $g_DEF_ALPHA    = True     ; 默认开启 Alpha 抠边
Global Const $g_DEF_MAXEDGE  = 0        ; 0 表示不缩放
Global Const $g_DEF_FORMAT   = "PNG"    ; PNG / JPEG
Global Const $g_DEF_CONFLICT = "覆盖"   ; 覆盖 / 自动编号 / 跳过
Global Const $g_DEF_PREFIX   = ""
Global Const $g_DEF_SUFFIX   = "_touming"

; 运行状态
Global $g_sInputFile = ""
Global $g_sOutputFile = ""
Global $g_iForeThreshold = $g_DEF_FORE
Global $g_iBackThreshold = $g_DEF_BACK
Global $g_bAlphaMatting = $g_DEF_ALPHA
Global $g_bRunning = False
Global $g_hRunPID = 0
Global $g_bGDIPlusInit = False
Global $g_sLastOutDir = ""
Global $g_sLastInDir = @DesktopDir
Global $g_bExitRequest = False

; 输出相关设置
Global $g_iMaxEdge = $g_DEF_MAXEDGE
Global $g_sOutFormat = $g_DEF_FORMAT
Global $g_sConflictMode = $g_DEF_CONFLICT
Global $g_sOutPrefix = $g_DEF_PREFIX
Global $g_sOutSuffix = $g_DEF_SUFFIX
Global $g_bOpenAfterDone = False
Global $g_bCopyToClipboard = False
Global $g_bSoundOnDone = True
Global $g_bAutoSaveLog = False
Global $g_bPreflight = True

; 统计
Global $g_aJobName[0], $g_aJobStatus[0], $g_aJobMs[0], $g_aJobSize[0]
Global $g_iCfgTick = 0
Global $g_iSavedH = 940
Global $g_iStatOK = 0
Global $g_iStatFail = 0
Global $g_iStatTotalMs = 0
Global $g_iStatBytesIn = 0
Global $g_iStatBytesOut = 0
Global $g_llTokenStartTick = 0
Global $g_llTotalTokens = 0
Global $g_iBatchTotalCount = 0
Global $g_iBatchDoneCount = 0

; 批量列表（与 ListBox 同步的镜像数组，避免反复读控件）
Global $aBatchList[0]
Global $g_hBatchList

; 预设方案，每条形如 "名称|模型|前景|背景|Alpha"
Global $g_aPresets[0]
Global $aTips[0]

; 日志
Global Const $LOG_INFO = 0
Global Const $LOG_WARN = 1
Global Const $LOG_ERR  = 2
Global $g_iLogFilter = 0
Global $g_sLogBuffer = ""
Global $g_hLogFile = -1
Global $g_sLogPath = ""

; GUI 控件句柄
Global $g_hGUI = 0
Global $g_hMenuFile, $g_hMenuEdit, $g_hMenuView, $g_hMenuTools, $g_hMenuHelpRoot
Global $g_hMenuOpen, $g_hMenuSaveLog, $g_hMenuExit, $g_hMenuBrowseOut
Global $g_hMenuClearLog, $g_hMenuReset, $g_hMenuCopyPath
Global $g_hMenuAlwaysTop
Global $g_hMenuEnv, $g_hMenuTemp, $g_hMenuCfgDir, $g_hMenuCmdHelp
Global $g_hMenuAbout, $g_hMenuHelp, $g_hMenuShortcut

Global $g_hInputEdit, $g_hOutputEdit, $g_hRembgEdit, $g_hModelCombo
Global $g_hForeInput, $g_hBackInput, $g_hChkAlphaMatting
Global $g_hBtnBrowseInput, $g_hBtnBrowseOutput, $g_hBtnBrowseRembg
Global $g_hBtnDiagnose, $g_hBtnClearLog, $g_hBtnResetAll
Global $g_hBtnCustomModel, $g_hBtnRefreshModels, $g_hBtnModelDir
Global $g_hBtnExecute, $g_hBtnOpenDir, $g_hBtnOpenImg
Global $g_hBtnBatchAdd, $g_hBtnBatchDel, $g_hBtnBatchClear
Global $g_hBtnBatchUp, $g_hBtnBatchDown, $g_hBtnBatchStart
Global $g_hBtnBatchImport, $g_hBtnBatchExport
Global $g_hPreview, $g_hHelpEdit
Global $g_hProgressSingle, $g_hProgressBatch, $g_hLabelTokenSpeed
Global $g_hStatusLabel, $g_hTipLabel, $g_hLogEdit, $g_hLabelVersion

Global $g_hListHwnd = 0, $g_hLogHwnd = 0
Global $g_hPresetCombo, $g_hBtnPresetApply, $g_hBtnPresetSave, $g_hBtnPresetDel
Global $g_hPrefixInput, $g_hSuffixInput, $g_hFormatCombo, $g_hScaleInput
Global $g_hConflictCombo, $g_hChkOpenAfter, $g_hChkClipboard
Global $g_hInfoSize, $g_hInfoWeight, $g_hInfoFormat, $g_hInfoDpi
Global $g_hStatOK, $g_hStatFail, $g_hStatTime, $g_hStatAvg, $g_hBtnExportReport
Global $g_hComparePic, $g_hBtnCmpSrc, $g_hBtnCmpDst, $g_hBtnCmpBoth, $g_hCmpInfo
Global $g_hChkSound, $g_hChkAutoLog, $g_hChkPreflight, $g_hChkMinToTray
Global $g_hBtnEnvCheck, $g_hBtnClearTemp, $g_hBtnCfgDir
Global $g_hBtnShortcut, $g_hBtnHelp, $g_hBtnAbout

Global $g_sPreviewPath = ""
Global $g_sSrcPath = ""
Global $g_sLastPreviewTmp = ""
Global $g_sLastCmpTmp = ""

; 最近打开（菜单动态重建，ini 存 recent/f1..f8）
Global $g_aMRU[0], $g_aMRUItems[0]
Global $g_hMenuMRU, $g_hMenuMRUClear, $g_hMenuMRUSep, $g_hMenuMRUNone = 0

; 托盘
Global $g_hTrayShow, $g_hTrayOut, $g_hTrayExit
Global $g_bMinToTray = False

;=====================================================================
;  彩蛋 / 提示池
;  前若干条是正经使用提示，后面是私货，随机时会按权重混入
;=====================================================================
Global $aTips[] = [ _
    "tip：动漫图片优先选 isnet-anime 模型效果更好", _
    "tip：抠图不要抠上头，记得站起来活动脖子", _
    "tip：关闭Alpha抠边速度会快很多，但边缘会比较硬", _
    "tip：模型下载慢可以换网络，不要对着电脑念经", _
    "tip：输出务必用PNG格式，JPG不支持透明！", _
    "tip：不要拿表情包疯狂批量抠，CPU会哭", _
    "tip：阈值数值越大，保留前景越多；越小抠得越狠", _
    "tip：批量抠大图的时候可以去泡一杯水", _
    "tip：自定义onnx模型丢进模型目录点刷新即可加载", _
    "tip：不要一次性批量上百张，内存容易爆炸", _
    "tip：如果模型报错，点诊断按钮排查rembg环境", _
    "tip：透明图不要用画图直接保存，会丢失透明通道", _
    "tip：人像照选 birefnet-portrait，头发丝会感谢你", _
    "tip：输出最长边设 2000，电商图基本够用又不占空间", _
    "tip：批量前先点【环境体检】，比出问题再救火省事", _
    "tip：按住 Ctrl 可以在列表里多选，再去点【移除选中】", _
    "tip：命令行走 /silent 可以在批处理里静默跑完", _
    "tip：日志会自动截断，但导出报告保留完整统计", _
    "tip:bid:1125149156", _
    "tip:快去关注bid=3546559220288431的B站用户！", _
    "tip:快去关注bid=358085156的用户", _
    "tip:1785959089=qq", _
    "tip:3991174417=qq", _
    "tip:no want find me", _
    "tip:I'm sleep in you's bed zzzz", _
    "tip:I see you~", _
    "tip:wat can I speak? man!", _
    "tip:老大！想你了！", _
    "tip:https://space.bilibili.com/后面可以加上一些数字（tip里有哦。标志：bid）", _
    "tip:dududu~max v-------" _
]

;=====================================================================
;  GDI+ 生命周期
;  预览、缩放、格式转换共用一个 GDI+ 实例，退出时统一释放
;=====================================================================
Func _InitGDIPlus()
    If $g_bGDIPlusInit Then Return True

    Local $iRet = _GDIPlus_Startup()
    If $iRet And Not @error Then
        $g_bGDIPlusInit = True
        _LogWrite("GDIPlus 初始化成功。", False)
        Return True
    EndIf

    ; 第一次失败常见于残留的半初始化状态，清一次再试
    _LogWrite("GDIPlus 第一次初始化失败（ret=" & $iRet & " err=" & @error & "），清理后重试...", True, $LOG_WARN)
    _GDIPlus_Shutdown()
    Sleep(150)
    $iRet = _GDIPlus_Startup()
    If $iRet And Not @error Then
        $g_bGDIPlusInit = True
        _LogWrite("GDIPlus 重试初始化成功。", True)
        Return True
    EndIf

    _LogWrite("GDIPlus 初始化最终失败（ret=" & $iRet & " err=" & @error & "）。", True, $LOG_ERR)
    _LogWrite("   预览将降级为原始尺寸显示（不缩放，大图可能被裁剪），", True, $LOG_WARN)
    _LogWrite("   缩放与格式转换功能会自动跳过，抠图主流程不受影响。", True, $LOG_WARN)
    Return False
EndFunc

;  退出前释放 GDI+（只有初始化成功时才调用）
Func _ShutdownGDIPlus()
    If $g_bGDIPlusInit Then
        _GDIPlus_Shutdown()
        $g_bGDIPlusInit = False
    EndIf
EndFunc

;=====================================================================
;  主窗口
;  布局：顶部标题带 + 左操作区（输入/模型/批量/预览）+ 右工具区
;  （预设/输出/信息/统计/对比/环境）+ 底部进度与日志
;  尺寸 1240×980：宽了够放两列，高了让日志区有 200px 的呼吸空间
;=====================================================================
$g_hGUI = GUICreate($APP_TITLE, 1240, 980, -1, -1, $WS_OVERLAPPEDWINDOW)
GUISetFont(9, 400, 0, "Microsoft YaHei")
GUISetBkColor(0xF7F8FA, $g_hGUI)

;---------------------------------------------------------------------
;  标题带：左边名字与一句话说明，右边版本号
;---------------------------------------------------------------------
GUICtrlCreateLabel("一键抠图", 16, 6, 260, 32)
GUICtrlSetFont(-1, 16, 700)
GUICtrlSetColor(-1, 0x1B2430)

GUICtrlCreateLabel("把图丢进来，点一下就好  ·  rembg 本地运行，图片不上传", 18, 42, 470, 18)
GUICtrlSetColor(-1, 0x8A909A)

$g_hLabelVersion = GUICtrlCreateLabel($APP_NAME & " " & $VERSION & "  ·  " & @OSVersion & " " & @OSArch, 972, 12, 252, 18)
GUICtrlSetColor($g_hLabelVersion, 0xB0B4BB)

GUICtrlCreateLabel("", 16, 66, 1208, 1)
GUICtrlSetBkColor(-1, 0xE1E5EA)

;---------------------------------------------------------------------
;  菜单栏
;---------------------------------------------------------------------
$g_hMenuFile = GUICtrlCreateMenu("文件(&F)")
$g_hMenuOpen = GUICtrlCreateMenuItem("打开图片...  Ctrl+O", $g_hMenuFile)
$g_hMenuMRU = GUICtrlCreateMenu("最近打开(&R)", $g_hMenuFile)
GUICtrlCreateMenuItem("", $g_hMenuFile)
$g_hMenuBrowseOut = GUICtrlCreateMenuItem("设置输出目录...", $g_hMenuFile)
GUICtrlCreateMenuItem("", $g_hMenuFile)
$g_hMenuSaveLog = GUICtrlCreateMenuItem("导出运行日志...", $g_hMenuFile)
GUICtrlCreateMenuItem("", $g_hMenuFile)
$g_hMenuExit = GUICtrlCreateMenuItem("退出  Alt+F4", $g_hMenuFile)

$g_hMenuEdit = GUICtrlCreateMenu("编辑(&E)")
$g_hMenuCopyPath = GUICtrlCreateMenuItem("复制输入路径", $g_hMenuEdit)
$g_hMenuClearLog = GUICtrlCreateMenuItem("清空日志  Ctrl+L", $g_hMenuEdit)
$g_hMenuReset = GUICtrlCreateMenuItem("一键复位", $g_hMenuEdit)

$g_hMenuView = GUICtrlCreateMenu("视图(&V)")
$g_hMenuAlwaysTop = GUICtrlCreateMenuItem("窗口置顶", $g_hMenuView)

$g_hMenuTools = GUICtrlCreateMenu("工具(&T)")
$g_hMenuEnv = GUICtrlCreateMenuItem("环境体检", $g_hMenuTools)
$g_hMenuTemp = GUICtrlCreateMenuItem("清理临时文件", $g_hMenuTools)
$g_hMenuCfgDir = GUICtrlCreateMenuItem("打开配置目录", $g_hMenuTools)
GUICtrlCreateMenuItem("", $g_hMenuTools)
$g_hMenuCmdHelp = GUICtrlCreateMenuItem("命令行用法...", $g_hMenuTools)

$g_hMenuHelpRoot = GUICtrlCreateMenu("帮助(&H)")
$g_hMenuHelp = GUICtrlCreateMenuItem("使用说明  F1", $g_hMenuHelpRoot)
$g_hMenuShortcut = GUICtrlCreateMenuItem("快捷键一览", $g_hMenuHelpRoot)
GUICtrlCreateMenuItem("", $g_hMenuHelpRoot)
$g_hMenuAbout = GUICtrlCreateMenuItem("关于 " & $APP_NAME, $g_hMenuHelpRoot)

;---------------------------------------------------------------------
;  左列 · 第 1 行：输入图片
;---------------------------------------------------------------------
GUICtrlCreateLabel("单张输入", 16, 76, 72, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hInputEdit = GUICtrlCreateInput("", 96, 72, 456, 26)
GUICtrlSetTip($g_hInputEdit, "可直接把图片拖进窗口，或点【浏览...】选择")
$g_hBtnBrowseInput = GUICtrlCreateButton("浏览...", 560, 71, 78, 28)

;---------------------------------------------------------------------
;  左列 · 第 2 行：输出图片
;---------------------------------------------------------------------
GUICtrlCreateLabel("输出图片", 16, 110, 72, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hOutputEdit = GUICtrlCreateInput("", 96, 106, 456, 26)
GUICtrlSetTip($g_hOutputEdit, "留空则按“记忆输出目录 + 前后缀”自动生成")
$g_hBtnBrowseOutput = GUICtrlCreateButton("目录...", 560, 105, 78, 28)

;---------------------------------------------------------------------
;  左列 · 第 3 行：rembg 路径与维护按钮
;---------------------------------------------------------------------
GUICtrlCreateLabel("rembg", 16, 144, 72, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hRembgEdit = GUICtrlCreateInput($g_sRembg, 96, 140, 336, 26)
$g_hBtnBrowseRembg = GUICtrlCreateButton("选择...", 440, 139, 62, 28)
$g_hBtnDiagnose = GUICtrlCreateButton("诊断", 508, 139, 56, 28)
$g_hBtnResetAll = GUICtrlCreateButton("一键复位", 570, 139, 86, 28)

;---------------------------------------------------------------------
;  左列 · 第 4 行：模型
;---------------------------------------------------------------------
GUICtrlCreateLabel("模型", 16, 178, 72, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hModelCombo = GUICtrlCreateCombo("u2net", 96, 174, 244, 220, $CBS_DROPDOWNLIST)
GUICtrlSetTip($g_hModelCombo, "首次使用未下载的模型会自动下载（几十到两百 MB）")
$g_hBtnCustomModel = GUICtrlCreateButton("安装自定义模型...", 348, 173, 124, 28)
$g_hBtnRefreshModels = GUICtrlCreateButton("刷新", 478, 173, 56, 28)
$g_hBtnModelDir = GUICtrlCreateButton("模型目录", 540, 173, 110, 28)

;---------------------------------------------------------------------
;  左列 · 第 5 行：阈值、Alpha、执行按钮
;---------------------------------------------------------------------
GUICtrlCreateLabel("前景阈值", 16, 212, 56, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hForeInput = GUICtrlCreateInput(String($g_iForeThreshold), 74, 208, 56, 26, $ES_NUMBER)
GUICtrlSetTip($g_hForeInput, "Alpha 抠边前景阈值，0-255，越大保留越多")

GUICtrlCreateLabel("背景阈值", 138, 212, 56, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hBackInput = GUICtrlCreateInput(String($g_iBackThreshold), 196, 208, 56, 26, $ES_NUMBER)
GUICtrlSetTip($g_hBackInput, "Alpha 抠边背景阈值，0-255，越小抠得越狠")

GUICtrlCreateLabel("(0-255)", 256, 212, 52, 18)
GUICtrlSetColor(-1, 0x9AA0A6)

$g_hChkAlphaMatting = GUICtrlCreateCheckbox("开启 Alpha 抠边", 316, 211, 118, 20)
GUICtrlSetState($g_hChkAlphaMatting, $GUI_CHECKED)
GUICtrlSetTip($g_hChkAlphaMatting, "边缘更细腻，但耗时明显增加")

$g_hBtnExecute = GUICtrlCreateButton("单张抠图  F5", 444, 205, 112, 32)
GUICtrlSetFont($g_hBtnExecute, 9, 700)
$g_hBtnOpenDir = GUICtrlCreateButton("打开目录", 562, 205, 86, 32)
$g_hBtnOpenImg = GUICtrlCreateButton("查看输出图", 654, 205, 96, 32)

;---------------------------------------------------------------------
;  左列 · 批量抠图
;---------------------------------------------------------------------
GUICtrlCreateLabel("批量抠图列表（Ctrl 多选，支持拖入）", 16, 250, 340, 20)
GUICtrlSetFont(-1, 9, 700)
$g_hBatchList = GUICtrlCreateList("", 16, 274, 470, 134, BitOR($WS_BORDER, $WS_VSCROLL, $LBS_EXTENDEDSEL))
GUICtrlSetTip($g_hBatchList, "支持拖拽多个文件到窗口批量添加")

$g_hBtnBatchAdd = GUICtrlCreateButton("添加图片", 494, 274, 78, 30)
$g_hBtnBatchDel = GUICtrlCreateButton("移除选中", 576, 274, 78, 30)
$g_hBtnBatchClear = GUICtrlCreateButton("清空列表", 658, 274, 78, 30)
$g_hBtnBatchUp = GUICtrlCreateButton("上移", 494, 310, 78, 30)
$g_hBtnBatchDown = GUICtrlCreateButton("下移", 576, 310, 78, 30)
$g_hBtnBatchImport = GUICtrlCreateButton("导入清单", 658, 310, 78, 30)
$g_hBtnBatchExport = GUICtrlCreateButton("导出清单", 494, 346, 78, 34)
$g_hBtnBatchStart = GUICtrlCreateButton("开始批量抠图", 576, 346, 160, 34)
GUICtrlSetFont($g_hBtnBatchStart, 9, 700)

;---------------------------------------------------------------------
;  左列 · 预览与使用说明
;---------------------------------------------------------------------
GUICtrlCreateLabel("预览（透明区为浅灰）", 16, 426, 200, 18)
GUICtrlSetColor(-1, 0x8A909A)
$g_hPreview = GUICtrlCreatePic("", 16, 448, 310, 180)
GUICtrlSetBkColor($g_hPreview, 0xE8E8E8)
GUICtrlSetTip($g_hPreview, "显示当前输入图；抠图完成后自动切换到结果图")

GUICtrlCreateLabel("使用说明", 346, 426, 120, 18)
GUICtrlSetColor(-1, 0x8A909A)
$g_hHelpEdit = GUICtrlCreateEdit( _
    "1. 单张：浏览选图，或者图片直接拖进窗口；" & @CRLF & @CRLF & _
    "2. 批量：点【添加图片】多选多张，也可一次拖入多个文件；" & @CRLF & @CRLF & _
    "3. Alpha抠边：精细抠边缘，会消耗更多CPU；关闭速度变快；" & @CRLF & @CRLF & _
    "4. 模型下拉切换，首次使用会自动下载模型；" & @CRLF & @CRLF & _
    "5. 右侧可设输出格式、最长边、重名策略与预设方案；" & @CRLF & @CRLF & _
    "6. 批量运行时禁止单张抠图与复位，可关闭窗口弹窗终止任务。" , _
    346, 448, 394, 180, BitOR($ES_READONLY, $WS_VSCROLL))

;---------------------------------------------------------------------
;  底部 · 进度、速率、状态、提示、日志
;---------------------------------------------------------------------
GUICtrlCreateLabel("单张进度", 16, 648, 60, 18)
GUICtrlSetColor(-1, 0x4A5260)
$g_hProgressSingle = GUICtrlCreateProgress(80, 646, 300, 18)

GUICtrlCreateLabel("批量进度", 16, 674, 60, 18)
GUICtrlSetColor(-1, 0x4A5260)
$g_hProgressBatch = GUICtrlCreateProgress(80, 672, 300, 18)

$g_hLabelTokenSpeed = GUICtrlCreateLabel("处理速率：0.0 tokens/s", 396, 644, 344, 44)
GUICtrlSetFont($g_hLabelTokenSpeed, 10, 0, 0, "Consolas")
GUICtrlSetColor($g_hLabelTokenSpeed, 0x2A6FDB)

$g_hStatusLabel = GUICtrlCreateLabel("就绪", 16, 700, 720, 20)
GUICtrlSetColor($g_hStatusLabel, 0x5A6270)

$g_hTipLabel = GUICtrlCreateLabel("", 16, 722, 720, 18)
GUICtrlSetColor($g_hTipLabel, 0x9AA0A6)

GUICtrlCreateLabel("运行日志", 16, 746, 80, 18)
GUICtrlSetColor(-1, 0x8A909A)
$g_hBtnClearLog = GUICtrlCreateButton("清空日志", 664, 738, 70, 24)

$g_hLogEdit = GUICtrlCreateEdit("", 16, 766, 718, 196, BitOR($ES_READONLY, $WS_VSCROLL, $ES_AUTOVSCROLL))
GUICtrlSetBkColor($g_hLogEdit, 0xFCFCFD)
GUICtrlSetFont($g_hLogEdit, 9, 0, 0, "Consolas")

;---------------------------------------------------------------------
;  右列 · 预设方案
;---------------------------------------------------------------------
GUICtrlCreateGroup("预设方案", 772, 72, 452, 92)
GUICtrlSetFont(-1, 9, 700)
GUICtrlCreateLabel("方案", 784, 102, 36, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hPresetCombo = GUICtrlCreateCombo("", 824, 98, 192, 220, $CBS_DROPDOWNLIST)
$g_hBtnPresetApply = GUICtrlCreateButton("应用", 1024, 97, 56, 28)
$g_hBtnPresetSave = GUICtrlCreateButton("存为预设", 1088, 97, 68, 28)
$g_hBtnPresetDel = GUICtrlCreateButton("删除", 1164, 97, 48, 28)
GUICtrlCreateLabel("预设 = 模型 + 前景/背景阈值 + Alpha 开关，点【应用】一次套用", 784, 132, 428, 18)
GUICtrlSetColor(-1, 0x9AA0A6)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  右列 · 输出设置
;---------------------------------------------------------------------
GUICtrlCreateGroup("输出设置", 772, 172, 452, 152)
GUICtrlSetFont(-1, 9, 700)
GUICtrlCreateLabel("前缀", 784, 200, 36, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hPrefixInput = GUICtrlCreateInput($g_sOutPrefix, 822, 196, 140, 26)
GUICtrlSetTip($g_hPrefixInput, "加在原文件名前面，例如 out_")
GUICtrlCreateLabel("后缀", 972, 200, 36, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hSuffixInput = GUICtrlCreateInput($g_sOutSuffix, 1010, 196, 140, 26)
GUICtrlSetTip($g_hSuffixInput, "加在原文件名后面，例如 _touming")

GUICtrlCreateLabel("格式", 784, 232, 36, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hFormatCombo = GUICtrlCreateCombo("PNG", 822, 228, 96, 120, $CBS_DROPDOWNLIST)
GUICtrlSetData($g_hFormatCombo, "PNG|JPEG", "PNG")
GUICtrlSetTip($g_hFormatCombo, "PNG 保留透明通道；JPEG 体积小但会丢透明，用白底")
GUICtrlCreateLabel("最长边", 930, 232, 52, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hScaleInput = GUICtrlCreateInput("0", 986, 228, 64, 26, $ES_NUMBER)
GUICtrlSetTip($g_hScaleInput, "0 = 保持原始尺寸；如 2000 表示长边缩到 2000 像素")
GUICtrlCreateLabel("0=原图", 1058, 232, 70, 18)
GUICtrlSetColor(-1, 0x9AA0A6)

GUICtrlCreateLabel("重名", 784, 264, 36, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hConflictCombo = GUICtrlCreateCombo("覆盖", 822, 260, 140, 120, $CBS_DROPDOWNLIST)
GUICtrlSetData($g_hConflictCombo, "覆盖|自动编号|跳过", "覆盖")
GUICtrlSetTip($g_hConflictCombo, "输出文件已存在时的处理方式")

$g_hChkOpenAfter = GUICtrlCreateCheckbox("完成后打开目录", 784, 292, 140, 20)
$g_hChkClipboard = GUICtrlCreateCheckbox("复制到剪贴板", 932, 292, 130, 20)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  右列 · 当前图片信息
;---------------------------------------------------------------------
GUICtrlCreateGroup("图片信息", 772, 332, 452, 100)
GUICtrlSetFont(-1, 9, 700)
GUICtrlCreateLabel("尺寸", 784, 360, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hInfoSize = GUICtrlCreateLabel("—", 826, 360, 180, 20)
GUICtrlCreateLabel("大小", 1016, 360, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hInfoWeight = GUICtrlCreateLabel("—", 1058, 360, 150, 20)
GUICtrlCreateLabel("格式", 784, 388, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hInfoFormat = GUICtrlCreateLabel("—", 826, 388, 180, 20)
GUICtrlCreateLabel("DPI", 1016, 388, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hInfoDpi = GUICtrlCreateLabel("—", 1058, 388, 150, 20)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  右列 · 任务统计
;---------------------------------------------------------------------
GUICtrlCreateGroup("任务统计", 772, 440, 452, 112)
GUICtrlSetFont(-1, 9, 700)
GUICtrlCreateLabel("成功", 784, 470, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hStatOK = GUICtrlCreateLabel("0", 826, 470, 60, 20)
GUICtrlSetColor($g_hStatOK, 0x1E8E3E)
GUICtrlCreateLabel("失败", 896, 470, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hStatFail = GUICtrlCreateLabel("0", 938, 470, 60, 20)
GUICtrlSetColor($g_hStatFail, 0xC5221F)
GUICtrlCreateLabel("总耗时", 784, 498, 52, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hStatTime = GUICtrlCreateLabel("0.0 s", 838, 498, 88, 20)
GUICtrlCreateLabel("平均", 938, 498, 40, 20)
GUICtrlSetColor(-1, 0x4A5260)
$g_hStatAvg = GUICtrlCreateLabel("0.0 s", 980, 498, 80, 20)
$g_hBtnExportReport = GUICtrlCreateButton("导出报告", 1096, 464, 116, 30)
GUICtrlCreateLabel("统计仅记录本次运行，导出后可用于对账", 784, 526, 300, 18)
GUICtrlSetColor(-1, 0x9AA0A6)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  右列 · 对比预览
;---------------------------------------------------------------------
GUICtrlCreateGroup("原图 / 结果对比", 772, 560, 452, 190)
GUICtrlSetFont(-1, 9, 700)
$g_hComparePic = GUICtrlCreatePic("", 784, 586, 220, 140)
GUICtrlSetBkColor($g_hComparePic, 0xEDEDED)
$g_hBtnCmpSrc = GUICtrlCreateButton("看原图", 1014, 586, 100, 26)
$g_hBtnCmpDst = GUICtrlCreateButton("看结果", 1014, 618, 100, 26)
$g_hBtnCmpBoth = GUICtrlCreateButton("并排对比", 1014, 650, 100, 26)
$g_hCmpInfo = GUICtrlCreateLabel("选图后可对比", 1122, 590, 92, 120)
GUICtrlSetColor($g_hCmpInfo, 0x9AA0A6)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  右列 · 工具与环境
;---------------------------------------------------------------------
GUICtrlCreateGroup("工具与环境", 772, 758, 452, 204)
GUICtrlSetFont(-1, 9, 700)
$g_hChkSound = GUICtrlCreateCheckbox("完成后提示音", 784, 786, 116, 20)
GUICtrlSetState($g_hChkSound, $GUI_CHECKED)
$g_hChkAutoLog = GUICtrlCreateCheckbox("日志自动落盘", 904, 786, 116, 20)
$g_hChkPreflight = GUICtrlCreateCheckbox("处理前预检", 1024, 786, 120, 20)
GUICtrlSetState($g_hChkPreflight, $GUI_CHECKED)
GUICtrlSetTip($g_hChkPreflight, "运行前检查 backend.py、python、rembg、磁盘空间")

$g_hChkMinToTray = GUICtrlCreateCheckbox("最小化到托盘", 784, 812, 150, 20)
GUICtrlSetTip($g_hChkMinToTray, "勾选后点最小化按钮会把窗口收进系统托盘")

$g_hBtnEnvCheck = GUICtrlCreateButton("环境体检", 784, 844, 132, 30)
$g_hBtnClearTemp = GUICtrlCreateButton("清理临时", 920, 844, 132, 30)
$g_hBtnCfgDir = GUICtrlCreateButton("配置目录", 1056, 844, 132, 30)
$g_hBtnShortcut = GUICtrlCreateButton("快捷键", 784, 882, 132, 30)
$g_hBtnHelp = GUICtrlCreateButton("使用说明", 920, 882, 132, 30)
$g_hBtnAbout = GUICtrlCreateButton("关于", 1056, 882, 132, 30)
GUICtrlCreateGroup("", -99, -99, 1, 1)

;---------------------------------------------------------------------
;  快捷键（挂在菜单项上，只在窗口激活时生效，不影响其它程序）
;---------------------------------------------------------------------
$g_hListHwnd = GUICtrlGetHandle($g_hBatchList)
$g_hLogHwnd = GUICtrlGetHandle($g_hLogEdit)
Local $aAccel = _BuildAccelTable()
GUISetAccelerators($aAccel)

GUISetState(@SW_SHOW, $g_hGUI)
_ApplyWindowIcon()
_TrayInit()

;=====================================================================
;  启动初始化
;  顺序有讲究：先建目录与 GDI+，再读配置（写控件），然后扫模型、
;  恢复窗口位置、检查 rembg 是否可用
;=====================================================================
EnvSet("TQDM_DISABLE", "1")
EnvSet("MODEL_CHECKSUM_DISABLED", "1")

_EnsureDirs()
_InitGDIPlus()
_PresetInit()
_LoadConfig()
$g_sBackendPy = _ResolveBackendPy()
_MRU_Load()
_ScanAndFillModels()
_CopyBuiltinModel()
_RestoreWindowPos()
_LogOpen()
$g_iCfgTick = TimerInit()

_LogWrite("==================================================", True)
_LogWrite($APP_NAME & " " & $VERSION & " 启动完成。", True)
_RandomShowTip()
If $g_sLastOutDir <> "" And FileExists($g_sLastOutDir) Then _LogWrite("📌已记忆上次输出目录：" & $g_sLastOutDir, True)
_LogWrite("提示：可把图片直接拖进窗口，或点【浏览...】选择。", True)
_CheckRembgQuick()

; 命令行模式：带参数启动时先套用参数，命中 /silent 则跑完直接退出
_ParseCommandLine()

; 主消息循环
While 1
    Local $iMsg = GUIGetMsg()

    Switch $iMsg
        Case $GUI_EVENT_CLOSE
            If _ConfirmExit() Then ExitLoop

        Case $GUI_EVENT_DROPPED
            _HandleDrop(@GUI_DRAGFILE)

        Case $GUI_EVENT_MINIMIZE
            If GUICtrlRead($g_hChkMinToTray) = $GUI_CHECKED Then _HideToTray()

        ; ---------- 文件菜单 ----------
        Case $g_hMenuOpen, $g_hBtnBrowseInput
            BrowseInput()
        Case $g_hMenuBrowseOut, $g_hBtnBrowseOutput
            BrowseOutputDir()
        Case $g_hMenuSaveLog
            _LogExport()
        Case $g_hMenuExit
            If _ConfirmExit() Then ExitLoop

        ; ---------- 编辑菜单 ----------
        Case $g_hMenuCopyPath
            _CopyInputPath()
        Case $g_hMenuClearLog, $g_hBtnClearLog
            _LogClear()
        Case $g_hMenuReset, $g_hBtnResetAll
            _ResetAllSetting()

        ; ---------- 视图菜单 ----------
        Case $g_hMenuAlwaysTop
            _ToggleAlwaysOnTop()

        ; ---------- 工具菜单 ----------
        Case $g_hMenuEnv, $g_hBtnEnvCheck
            _EnvCheck()
        Case $g_hMenuTemp, $g_hBtnClearTemp
            _ClearTempFiles()
        Case $g_hMenuCfgDir, $g_hBtnCfgDir
            _OpenConfigDir()
        Case $g_hMenuCmdHelp
            _ShowCommandHelp()

        ; ---------- 帮助菜单 ----------
        Case $g_hMenuHelp, $g_hBtnHelp
            _ShowHelp()
        Case $g_hMenuShortcut, $g_hBtnShortcut
            _ShowShortcuts()
        Case $g_hMenuAbout, $g_hBtnAbout
            _ShowAbout()

        ; ---------- rembg 与模型 ----------
        Case $g_hBtnBrowseRembg
            BrowseRembgPath()
        Case $g_hBtnDiagnose
            DiagnoseRembg()
        Case $g_hBtnCustomModel
            BrowseCustomModel()
        Case $g_hBtnRefreshModels
            _ScanAndFillModels()
            _LogWrite("已刷新模型列表。", True)
        Case $g_hBtnModelDir
            _OpenModelDir()

        ; ---------- 单张 ----------
        Case $g_hBtnExecute
            OnExecute()
        Case $g_hBtnOpenDir
            _OpenOutputDir()
        Case $g_hBtnOpenImg
            _OpenOutputImage()

        ; ---------- 批量 ----------
        Case $g_hBtnBatchAdd
            _BatchAddFiles()
        Case $g_hBtnBatchDel
            _BatchRemoveSelected()
        Case $g_hBtnBatchClear
            _BatchClearList()
        Case $g_hBtnBatchUp
            _BatchMove(-1)
        Case $g_hBtnBatchDown
            _BatchMove(1)
        Case $g_hBtnBatchStart
            _BatchStartProcess()
        Case $g_hBtnBatchImport
            _BatchImportList()
        Case $g_hBtnBatchExport
            _BatchExportList()

        ; ---------- 预设 ----------
        Case $g_hBtnPresetApply
            _PresetApply(GUICtrlRead($g_hPresetCombo))
        Case $g_hBtnPresetSave
            _PresetSaveCurrent()
        Case $g_hBtnPresetDel
            _PresetDelete(GUICtrlRead($g_hPresetCombo))

        ; ---------- 对比预览 ----------
        Case $g_hBtnCmpSrc
            _ShowCompare(0)
        Case $g_hBtnCmpDst
            _ShowCompare(1)
        Case $g_hBtnCmpBoth
            _ShowCompare(2)

        ; ---------- 统计 ----------
        Case $g_hBtnExportReport
            _StatsExport()
        Case $g_hMenuMRUClear
            _MRU_Clear()
        Case Else
            _MRU_Click($iMsg)          ; 最近打开是动态菜单，只能这样反查
    EndSwitch

    ; 托盘菜单走独立的消息队列
    Switch TrayGetMsg()
        Case $g_hTrayShow
            _TrayShow()
        Case $g_hTrayOut
            _OpenOutputDir()
        Case $g_hTrayExit
            If _ConfirmExit() Then ExitLoop
    EndSwitch

    ; 设置项变化即时保存（只在值真的变了时写一次，避免频繁落盘）
    _LazySaveSettings()
WEnd

; 退出收尾
_SaveConfig()
_SaveWindowPos()
_LogWrite("程序退出，配置已保存。", True)
_LogClose()
_ShutdownGDIPlus()
GUIDelete($g_hGUI)
Exit

;=====================================================================
;  快捷键表
;  挂在菜单项 / 按钮的控件 ID 上，只在窗口激活时拦截，不外溢
;=====================================================================
Func _BuildAccelTable()
    ; 第一列是控件 ID，第二列是按键串；只在主窗口激活时生效
    Local $aAccel[8][2] = [ _
        [$g_hMenuOpen, "^{o}"], _
        [$g_hBtnExecute, "{F5}"], _
        [$g_hBtnBatchStart, "^{b}"], _
        [$g_hMenuClearLog, "^{l}"], _
        [$g_hMenuHelp, "{F1}"], _
        [$g_hMenuSaveLog, "^{s}"], _
        [$g_hBtnCmpBoth, "^{d}"], _
        [$g_hMenuEnv, "^{e}"] ]
    Return $aAccel
EndFunc

;=====================================================================
;  退出确认
;  运行中退出要先问一句，避免把跑了一半的批量任务直接掐掉
;=====================================================================
Func _ConfirmExit()
    If $g_bRunning Then
        Local $nRet = MsgBox(36, "提示", "正在抠图中，确定要退出并终止进程吗？" & @CRLF & @CRLF & _
            "当前任务会被中断，已完成的输出文件不受影响。")
        If $nRet <> 6 Then Return False
        If $g_hRunPID <> 0 Then
            ProcessClose($g_hRunPID)
            _LogWrite("⚠ 用户退出，已终止抠图进程 PID=" & $g_hRunPID, True, $LOG_WARN)
        EndIf
        $g_bRunning = False
        $g_hRunPID = 0
    EndIf
    $g_bExitRequest = True
    Return True
EndFunc

;=====================================================================
;  配置读写
;  所有设置都落在 %APPDATA%\KoutuTool\config.ini，删掉即恢复出厂
;=====================================================================
Func _EnsureDirs()
    DirCreate($g_sConfigDir)
    DirCreate($g_sLogDir)
    DirCreate($g_sTempDir)
EndFunc

;  定位 backend.py：脚本可能被启动器解压到临时目录，@ScriptDir 旁不一定有后端文件；
;  按“配置记忆 → 脚本目录 → 工作目录 → 上一级 → 常见子目录”依次找，找到就记回配置
Func _ResolveBackendPy()
    Local $sSaved = IniRead($g_sConfigFile, "main", "backend", "")
    Local $aCands[10]
    Local $i = 0
    If $sSaved <> "" Then $aCands[$i] = $sSaved
    $i += 1
    $aCands[$i] = @ScriptDir & "\backend.py"; $i += 1
    $aCands[$i] = @WorkingDir & "\backend.py"; $i += 1
    $aCands[$i] = @ScriptDir & "\..\backend.py"; $i += 1
    $aCands[$i] = @WorkingDir & "\..\backend.py"; $i += 1
    $aCands[$i] = @ScriptDir & "\backend\backend.py"; $i += 1
    $aCands[$i] = @ScriptDir & "\lib\backend.py"; $i += 1

    For $k = 0 To $i - 1
        If $aCands[$k] <> "" And FileExists($aCands[$k]) Then
            IniWrite($g_sConfigFile, "main", "backend", $aCands[$k])
            Return $aCands[$k]
        EndIf
    Next
    Return @ScriptDir & "\backend.py"
EndFunc

;  读 config.ini：文件不存在就按出厂默认启动
Func _LoadConfig()
    If Not FileExists($g_sConfigFile) Then
        _LogWrite("未发现配置文件，按出厂默认启动。", False)
        Return
    EndIf

    Local $sRem = IniRead($g_sConfigFile, "main", "rembg", "")
    If $sRem <> "" Then
        $g_sRembg = $sRem
        GUICtrlSetData($g_hRembgEdit, $sRem)
    EndIf
    Local $sModel = IniRead($g_sConfigFile, "main", "model", "")
    If $sModel <> "" Then GUICtrlSetData($g_hModelCombo, $sModel)

    Local $iFore = Int(IniRead($g_sConfigFile, "main", "fore_threshold", "-1"))
    If $iFore >= 0 And $iFore <= 255 Then
        $g_iForeThreshold = $iFore
        GUICtrlSetData($g_hForeInput, String($iFore))
    EndIf
    Local $iBack = Int(IniRead($g_sConfigFile, "main", "back_threshold", "-1"))
    If $iBack >= 0 And $iBack <= 255 Then
        $g_iBackThreshold = $iBack
        GUICtrlSetData($g_hBackInput, String($iBack))
    EndIf

    $g_sLastOutDir = IniRead($g_sConfigFile, "main", "outdir", "")
    Local $sInDir = IniRead($g_sConfigFile, "main", "indir", "")
    If $sInDir <> "" And FileExists($sInDir) Then $g_sLastInDir = $sInDir

    $g_bAlphaMatting = (IniRead($g_sConfigFile, "main", "alpha_matting", "1") = "1")
    GUICtrlSetState($g_hChkAlphaMatting, $g_bAlphaMatting ? $GUI_CHECKED : $GUI_UNCHECKED)

    Local $sFmt = IniRead($g_sConfigFile, "output", "format", $g_DEF_FORMAT)
    If $sFmt = "PNG" Or $sFmt = "JPEG" Then
        $g_sOutFormat = $sFmt
        GUICtrlSetData($g_hFormatCombo, $sFmt)
    EndIf
    $g_iMaxEdge = _Max(0, Int(IniRead($g_sConfigFile, "output", "maxedge", $g_DEF_MAXEDGE)))
    GUICtrlSetData($g_hScaleInput, String($g_iMaxEdge))

    Local $sCf = IniRead($g_sConfigFile, "output", "conflict", $g_DEF_CONFLICT)
    If StringInStr("覆盖|自动编号|跳过", $sCf) > 0 Then
        $g_sConflictMode = $sCf
        GUICtrlSetData($g_hConflictCombo, $sCf)
    EndIf
    $g_sOutPrefix = IniRead($g_sConfigFile, "output", "prefix", $g_DEF_PREFIX)
    $g_sOutSuffix = IniRead($g_sConfigFile, "output", "suffix", $g_DEF_SUFFIX)
    GUICtrlSetData($g_hPrefixInput, $g_sOutPrefix)
    GUICtrlSetData($g_hSuffixInput, $g_sOutSuffix)

    _LoadUiFlags()
    _LogWrite("已读取配置文件。", False)
EndFunc

; 界面开关一次性从 ini 读回，省得每个都写一遍四行
Func _LoadUiFlags()
    $g_bSoundOnDone = (IniRead($g_sConfigFile, "ui", "sound", "1") = "1")
    $g_bAutoSaveLog = (IniRead($g_sConfigFile, "ui", "autolog", "0") = "1")
    $g_bPreflight = (IniRead($g_sConfigFile, "ui", "preflight", "1") = "1")
    $g_bOpenAfterDone = (IniRead($g_sConfigFile, "ui", "open_after", "0") = "1")
    $g_bCopyToClipboard = (IniRead($g_sConfigFile, "ui", "clipboard", "0") = "1")
    GUICtrlSetState($g_hChkSound, $g_bSoundOnDone ? $GUI_CHECKED : $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkAutoLog, $g_bAutoSaveLog ? $GUI_CHECKED : $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkPreflight, $g_bPreflight ? $GUI_CHECKED : $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkOpenAfter, $g_bOpenAfterDone ? $GUI_CHECKED : $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkClipboard, $g_bCopyToClipboard ? $GUI_CHECKED : $GUI_UNCHECKED)
    $g_bMinToTray = (IniRead($g_sConfigFile, "ui", "mintotray", "0") = "1")
    GUICtrlSetState($g_hChkMinToTray, $g_bMinToTray ? $GUI_CHECKED : $GUI_UNCHECKED)
EndFunc

;  把界面上的当前设置整份写进 config.ini
Func _SaveConfig()
    DirCreate($g_sConfigDir)

    If $g_sBackendPy <> "" And FileExists($g_sBackendPy) Then IniWrite($g_sConfigFile, "main", "backend", $g_sBackendPy)
    IniWrite($g_sConfigFile, "main", "rembg", GUICtrlRead($g_hRembgEdit))
    IniWrite($g_sConfigFile, "main", "model", GUICtrlRead($g_hModelCombo))
    IniWrite($g_sConfigFile, "main", "fore_threshold", GUICtrlRead($g_hForeInput))
    IniWrite($g_sConfigFile, "main", "back_threshold", GUICtrlRead($g_hBackInput))
    IniWrite($g_sConfigFile, "main", "outdir", $g_sLastOutDir)
    IniWrite($g_sConfigFile, "main", "indir", $g_sLastInDir)
    IniWrite($g_sConfigFile, "main", "alpha_matting", (GUICtrlRead($g_hChkAlphaMatting) = $GUI_CHECKED) ? "1" : "0")

    IniWrite($g_sConfigFile, "output", "format", GUICtrlRead($g_hFormatCombo))
    IniWrite($g_sConfigFile, "output", "maxedge", GUICtrlRead($g_hScaleInput))
    IniWrite($g_sConfigFile, "output", "conflict", GUICtrlRead($g_hConflictCombo))
    IniWrite($g_sConfigFile, "output", "prefix", GUICtrlRead($g_hPrefixInput))
    IniWrite($g_sConfigFile, "output", "suffix", GUICtrlRead($g_hSuffixInput))

    IniWrite($g_sConfigFile, "ui", "sound", (GUICtrlRead($g_hChkSound) = $GUI_CHECKED) ? "1" : "0")
    IniWrite($g_sConfigFile, "ui", "autolog", (GUICtrlRead($g_hChkAutoLog) = $GUI_CHECKED) ? "1" : "0")
    IniWrite($g_sConfigFile, "ui", "preflight", (GUICtrlRead($g_hChkPreflight) = $GUI_CHECKED) ? "1" : "0")
    IniWrite($g_sConfigFile, "ui", "open_after", (GUICtrlRead($g_hChkOpenAfter) = $GUI_CHECKED) ? "1" : "0")
    IniWrite($g_sConfigFile, "ui", "clipboard", (GUICtrlRead($g_hChkClipboard) = $GUI_CHECKED) ? "1" : "0")
    IniWrite($g_sConfigFile, "ui", "mintotray", (GUICtrlRead($g_hChkMinToTray) = $GUI_CHECKED) ? "1" : "0")
EndFunc

;---------------------------------------------------------------------
;  把设置项从界面同步到全局变量，返回是否发生了改变
;  用于“改了就算数”，避免关窗口时异常退出把设置丢掉
;---------------------------------------------------------------------
Func _CollectSettingsFromUI()
    Local $bChanged = False, $sV, $iV

    $sV = GUICtrlRead($g_hPrefixInput)
    If $sV <> $g_sOutPrefix Then
        $g_sOutPrefix = $sV
        $bChanged = True
    EndIf
    $sV = GUICtrlRead($g_hSuffixInput)
    If $sV <> $g_sOutSuffix Then
        $g_sOutSuffix = $sV
        $bChanged = True
    EndIf
    $sV = GUICtrlRead($g_hFormatCombo)
    If $sV <> $g_sOutFormat Then
        $g_sOutFormat = $sV
        $bChanged = True
    EndIf
    $iV = Int(StringStripWS(GUICtrlRead($g_hScaleInput), 3))
    If $iV < 0 Then $iV = 0
    If $iV <> $g_iMaxEdge Then
        $g_iMaxEdge = $iV
        $bChanged = True
    EndIf
    $sV = GUICtrlRead($g_hConflictCombo)
    If $sV <> $g_sConflictMode Then
        $g_sConflictMode = $sV
        $bChanged = True
    EndIf
    Return $bChanged
EndFunc

; 节流：最快每 900ms 检查一次，避免主循环里频繁读控件
Func _LazySaveSettings()
    If TimerDiff($g_iCfgTick) < 900 Then Return
    $g_iCfgTick = TimerInit()
    If _CollectSettingsFromUI() Then _SaveConfig()
EndFunc

; 一键复位
Func _ResetAllSetting()
    If $g_bRunning Then
        MsgBox(48, "提示", "抠图任务正在运行，不能执行复位！")
        Return
    EndIf
    If MsgBox(292, "确认复位", "确定把全部设置恢复出厂默认？" & @CRLF & _
        "输出目录、模型、阈值、Alpha 开关、输出格式全部重置，配置文件会清空。") <> 6 Then Return

    If FileExists($g_sConfigFile) Then FileDelete($g_sConfigFile)
    If FileExists($g_sPresetFile) Then FileDelete($g_sPresetFile)

    $g_sLastOutDir = ""
    $g_iForeThreshold = $g_DEF_FORE
    $g_iBackThreshold = $g_DEF_BACK
    $g_bAlphaMatting = $g_DEF_ALPHA
    $g_sOutFormat = $g_DEF_FORMAT
    $g_iMaxEdge = $g_DEF_MAXEDGE
    $g_sConflictMode = $g_DEF_CONFLICT
    $g_sOutPrefix = $g_DEF_PREFIX
    $g_sOutSuffix = $g_DEF_SUFFIX
    $g_iStatOK = 0
    $g_iStatFail = 0
    $g_iStatTotalMs = 0
    $g_iStatBytesIn = 0
    $g_iStatBytesOut = 0
    ReDim $g_aJobName[0]
    ReDim $g_aJobStatus[0]
    ReDim $g_aJobMs[0]
    ReDim $g_aJobSize[0]
    _RefreshStatLabels()
    _BatchClearList()

    GUICtrlSetData($g_hModelCombo, $g_DEF_MODEL)
    GUICtrlSetData($g_hForeInput, String($g_DEF_FORE))
    GUICtrlSetData($g_hBackInput, String($g_DEF_BACK))
    GUICtrlSetState($g_hChkAlphaMatting, $GUI_CHECKED)
    GUICtrlSetData($g_hFormatCombo, $g_DEF_FORMAT)
    GUICtrlSetData($g_hScaleInput, String($g_DEF_MAXEDGE))
    GUICtrlSetData($g_hConflictCombo, $g_DEF_CONFLICT)
    GUICtrlSetData($g_hPrefixInput, $g_DEF_PREFIX)
    GUICtrlSetData($g_hSuffixInput, $g_DEF_SUFFIX)
    GUICtrlSetState($g_hChkSound, $GUI_CHECKED)
    GUICtrlSetState($g_hChkAutoLog, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkPreflight, $GUI_CHECKED)
    GUICtrlSetState($g_hChkOpenAfter, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkClipboard, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkMinToTray, $GUI_UNCHECKED)
    $g_bMinToTray = False
    _MRU_Clear()
    _PresetInit()

    GUICtrlSetData($g_hProgressSingle, 0)
    GUICtrlSetData($g_hProgressBatch, 0)
    GUICtrlSetData($g_hLabelTokenSpeed, "处理速率：0.0 tokens/s")

    _LogWrite("✅全部设置已恢复出厂默认，配置文件已清空。", True)
    _SetStatus("已执行一键复位")
EndFunc

;=====================================================================
;  预设方案
;  存储格式：名称|模型|前景|背景|Alpha(1/0)
;=====================================================================
Func _PresetInit()
    ReDim $g_aPresets[0]
    _PresetLoadAll()

    ; 一条都没有就塞几个常用组合，免得下拉框空空
    If UBound($g_aPresets) = 0 Then
        _PresetAppend("人像照片", "birefnet-portrait", 240, 10, True)
        _PresetAppend("电商商品", "isnet-general-use", 240, 8, True)
        _PresetAppend("动漫插画", "isnet-anime", 230, 10, True)
        _PresetAppend("证件照寸头", "u2net_human_seg", 250, 6, False)
        _PresetSaveAll()
    EndIf

    _PresetFillCombo()
EndFunc

;  往预设数组末尾追加一条：名称|模型|前景|背景|Alpha
Func _PresetAppend($sName, $sModel, $iFore, $iBack, $bAlpha)
    Local $n = UBound($g_aPresets)
    ReDim $g_aPresets[$n + 1]
    $g_aPresets[$n] = $sName & "|" & $sModel & "|" & $iFore & "|" & $iBack & "|" & ($bAlpha ? "1" : "0")
EndFunc

;  从 ini 的 [preset] 段载入全部预设
Func _PresetLoadAll()
    ReDim $g_aPresets[0]

    ; 预设走独立的 UTF-8 文本，一行一条：名称|模型|前景|背景|Alpha
    ; 放 ini 里会被 ANSI 码页转成问号，中文预设名就废了
    If FileExists($g_sPresetFile) Then
        Local $hFile = FileOpen($g_sPresetFile, $FO_READ + $FO_UTF8)
        If $hFile = -1 Then Return
        While 1
            Local $sLine = FileReadLine($hFile)
            If @error Then ExitLoop
            _PresetFromLine($sLine)
        WEnd
        FileClose($hFile)
        Return
    EndIf

    ; 老版本把预设存在 config.ini 的 [presets] 段，首次启动搬过来，随后写回新文件
    Local $bMigrated = False
    For $i = 1 To 24
        Local $sOld = IniRead($g_sConfigFile, "presets", "p" & $i, "")
        If $sOld <> "" Then
            _PresetFromLine($sOld)
            IniDelete($g_sConfigFile, "presets", "p" & $i)
            $bMigrated = True
        EndIf
    Next
    If $bMigrated And UBound($g_aPresets) > 0 Then _PresetSaveAll()
EndFunc

;  把预设数组整体写回 ini
Func _PresetSaveAll()
    DirCreate($g_sConfigDir)
    Local $hFile = FileOpen($g_sPresetFile, $FO_OVERWRITE + $FO_UTF8)
    If $hFile = -1 Then
        _LogWrite("⚠ 预设保存失败，无法写入：" & $g_sPresetFile, True, $LOG_WARN)
        Return False
    EndIf
    FileWriteLine($hFile, "; 预设方案：一行一条，格式 名称|模型|前景阈值|背景阈值|Alpha(1/0)")
    For $i = 0 To UBound($g_aPresets) - 1
        FileWriteLine($hFile, $g_aPresets[$i])
    Next
    FileClose($hFile)
    Return True
EndFunc

; 解析一行预设文本，空行与 ; 开头的注释直接忽略
Func _PresetFromLine($sLine)
    $sLine = StringStripWS($sLine, 3)
    If $sLine = "" Or StringLeft($sLine, 1) = ";" Then Return
    Local $aPart = StringSplit($sLine, "|")
    If $aPart[0] < 5 Then Return
    _PresetAppend($aPart[1], $aPart[2], Int($aPart[3]), Int($aPart[4]), $aPart[5] = "1")
EndFunc

;  预设下拉框填名字，尽量保留当前选中项
Func _PresetFillCombo()
    Local $sList = "", $sFirst = ""
    For $i = 0 To UBound($g_aPresets) - 1
        Local $aOne = StringSplit($g_aPresets[$i], "|")
        Local $sName = $aOne[1]
        If $i = 0 Then
            $sFirst = $sName
            $sList = $sName
        Else
            $sList &= "|" & $sName
        EndIf
    Next
    If $sList = "" Then Return
    GUICtrlSetData($g_hPresetCombo, "")
    GUICtrlSetData($g_hPresetCombo, $sList, $sFirst)
EndFunc

;  按名称查预设下标，没有就返回 -1
Func _PresetFind($sName)
    For $i = 0 To UBound($g_aPresets) - 1
        Local $aOne = StringSplit($g_aPresets[$i], "|")
        If $aOne[1] = $sName Then Return $i
    Next
    Return -1
EndFunc

;  把某条预设套到界面控件上
Func _PresetApply($sName)
    If $sName = "" Then Return
    Local $iIdx = _PresetFind($sName)
    If $iIdx < 0 Then
        _LogWrite("⚠ 预设不存在：" & $sName, True, $LOG_WARN)
        Return
    EndIf

    Local $aPart = StringSplit($g_aPresets[$iIdx], "|")
    GUICtrlSetData($g_hModelCombo, $aPart[2])
    GUICtrlSetData($g_hForeInput, $aPart[3])
    GUICtrlSetData($g_hBackInput, $aPart[4])
    GUICtrlSetState($g_hChkAlphaMatting, ($aPart[5] = "1") ? $GUI_CHECKED : $GUI_UNCHECKED)

    $g_iForeThreshold = Int($aPart[3])
    $g_iBackThreshold = Int($aPart[4])
    $g_bAlphaMatting = ($aPart[5] = "1")

    _LogWrite("已套用预设【" & $sName & "】：模型 " & $aPart[2] & "，阈值 " & $aPart[3] & "/" & $aPart[4] & "，Alpha " & ($g_bAlphaMatting ? "开" : "关"), True)
    _SetStatus("已套用预设：" & $sName)
EndFunc

;  用界面当前值另存为预设，重名则覆盖
Func _PresetSaveCurrent()
    Local $sName = InputBox("保存预设", "给这套参数起个名字（同名会覆盖）：", "我的方案", "", 320, 130, Default, Default, 0, $g_hGUI)
    If @error Or StringStripWS($sName, 3) = "" Then
        _LogWrite("已取消保存预设。", True)
        Return
    EndIf
    $sName = StringStripWS($sName, 3)

    Local $sModel = StringStripWS(GUICtrlRead($g_hModelCombo), 3)
    Local $iFore = _ValidateThreshold($g_hForeInput, $g_DEF_FORE, "前景")
    Local $iBack = _ValidateThreshold($g_hBackInput, $g_DEF_BACK, "背景")
    Local $bAlpha = (GUICtrlRead($g_hChkAlphaMatting) = $GUI_CHECKED)
    Local $sLine = $sName & "|" & $sModel & "|" & $iFore & "|" & $iBack & "|" & ($bAlpha ? "1" : "0")

    Local $iIdx = _PresetFind($sName)
    If $iIdx >= 0 Then
        $g_aPresets[$iIdx] = $sLine
    Else
        _PresetAppend($sName, $sModel, $iFore, $iBack, $bAlpha)
    EndIf

    _PresetSaveAll()
    _PresetFillCombo()
    GUICtrlSetData($g_hPresetCombo, $sName)
    _LogWrite("✅预设【" & $sName & "】已保存。", True)
EndFunc

;  删掉指定名称的预设并落盘
Func _PresetDelete($sName)
    If $sName = "" Then Return
    Local $iIdx = _PresetFind($sName)
    If $iIdx < 0 Then Return

    If MsgBox(292, "删除预设", "确定删除预设【" & $sName & "】？") <> 6 Then Return

    Local $aNew[0]
    For $i = 0 To UBound($g_aPresets) - 1
        If $i <> $iIdx Then
            Local $n = UBound($aNew)
            ReDim $aNew[$n + 1]
            $aNew[$n] = $g_aPresets[$i]
        EndIf
    Next
    $g_aPresets = $aNew

    _PresetSaveAll()
    _PresetFillCombo()
    _LogWrite("已删除预设【" & $sName & "】。", True)
EndFunc

;=====================================================================
;  窗口位置记忆
;=====================================================================
Func _RestoreWindowPos()
    Local $iX = Int(IniRead($g_sConfigFile, "ui", "x", "-1"))
    Local $iY = Int(IniRead($g_sConfigFile, "ui", "y", "-1"))
    Local $iW = Int(IniRead($g_sConfigFile, "ui", "w", "0"))
    Local $iH = Int(IniRead($g_sConfigFile, "ui", "h", "0"))
    If $iW < 900 Then $iW = 1240
    If $iH < 700 Then $iH = 980

    ; 判断上一次的坐标是否还在屏幕内（换了显示器就回中）
    If $iX < -50 Or $iY < -50 Or $iX > @DesktopWidth - 200 Or $iY > @DesktopHeight - 200 Then
        $iX = -1
        $iY = -1
    EndIf

    WinMove($g_hGUI, "", $iX, $iY, $iW, $iH)

    If IniRead($g_sConfigFile, "ui", "ontop", "0") = "1" Then
        WinSetOnTop($g_hGUI, "", 1)
        GUICtrlSetState($g_hMenuAlwaysTop, $GUI_CHECKED)
    EndIf
EndFunc

;  记住窗口位置，尺寸过小（最小化）时不记
Func _SaveWindowPos()
    Local $aPos = WinGetPos($g_hGUI)
    If Not IsArray($aPos) Then Return
    If $aPos[2] < 400 Or $aPos[3] < 300 Then Return
    IniWrite($g_sConfigFile, "ui", "x", $aPos[0])
    IniWrite($g_sConfigFile, "ui", "y", $aPos[1])
    IniWrite($g_sConfigFile, "ui", "w", $aPos[2])
    IniWrite($g_sConfigFile, "ui", "h", $aPos[3])
EndFunc

;  置顶菜单勾选/取消，实际动作交给 WinSetOnTop
Func _ToggleAlwaysOnTop()
    Local $bOn = (GUICtrlRead($g_hMenuAlwaysTop) = $GUI_CHECKED)
    If $bOn Then
        GUICtrlSetState($g_hMenuAlwaysTop, $GUI_UNCHECKED)
        WinSetOnTop($g_hGUI, "", 0)
        IniWrite($g_sConfigFile, "ui", "ontop", "0")
        _LogWrite("窗口已取消置顶。", True)
    Else
        GUICtrlSetState($g_hMenuAlwaysTop, $GUI_CHECKED)
        WinSetOnTop($g_hGUI, "", 1)
        IniWrite($g_sConfigFile, "ui", "ontop", "1")
        _LogWrite("窗口已置顶。", True)
    EndIf
EndFunc

;=====================================================================
;  日志
;  三档级别：INFO / WARN / ERR；同时可选落盘，便于事后追查
;=====================================================================
Func _LogWrite($sText, $bTimestamp = True, $iLevel = $LOG_INFO)
    Local $sLevelTag = ""
    Switch $iLevel
        Case $LOG_WARN
            $sLevelTag = "[WARN] "
        Case $LOG_ERR
            $sLevelTag = "[ERR ] "
    EndSwitch

    Local $sTime = ""
    If $bTimestamp Then $sTime = "[" & @HOUR & ":" & @MIN & ":" & @SEC & "] "
    Local $sLine = $sTime & $sLevelTag & $sText

    ; 全量缓冲区：导出日志时用，界面上只保留尾部
    $g_sLogBuffer &= $sLine & @CRLF
    If StringLen($g_sLogBuffer) > 300000 Then $g_sLogBuffer = StringRight($g_sLogBuffer, 200000)

    If $g_hLogEdit <> 0 Then
        Local $sOld = GUICtrlRead($g_hLogEdit)
        If StringLen($sOld) > 40000 Then GUICtrlSetData($g_hLogEdit, "...[日志已截断，完整内容请导出]..." & @CRLF)
        _GUICtrlEdit_AppendText($g_hLogHwnd, $sLine & @CRLF)
        _GUICtrlEdit_Scroll($g_hLogHwnd, 1)
    EndIf

    ; 落盘
    If $g_hLogFile <> -1 Then FileWriteLine($g_hLogFile, $sLine)
EndFunc

;  第一次写日志时惰性打开日志文件
Func _LogOpen()
    If Not $g_bAutoSaveLog Then Return
    If $g_hLogFile <> -1 Then Return

    DirCreate($g_sLogDir)
    $g_sLogPath = $g_sLogDir & "\koutu_" & @YEAR & @MON & @MDAY & ".log"
    $g_hLogFile = FileOpen($g_sLogPath, $FO_APPEND + $FO_UTF8)
    If $g_hLogFile = -1 Then
        $g_bAutoSaveLog = False
        _LogWrite("⚠ 日志文件打不开，已关闭自动落盘：" & $g_sLogPath, True, $LOG_WARN)
    EndIf
EndFunc

;  退出时关掉日志文件句柄
Func _LogClose()
    If $g_hLogFile <> -1 Then
        FileClose($g_hLogFile)
        $g_hLogFile = -1
    EndIf
EndFunc

;  清空日志面板和内存里的日志缓冲
Func _LogClear()
    $g_sLogBuffer = ""
    GUICtrlSetData($g_hLogEdit, "")
    _LogWrite("✅日志面板已清空", True)
EndFunc

;  把日志缓冲导出成 txt
Func _LogExport()
    If StringLen($g_sLogBuffer) = 0 Then
        MsgBox(48, "提示", "还没有日志可以导出。")
        Return
    EndIf

    Local $sDef = "koutu_log_" & @YEAR & @MON & @MDAY & "_" & @HOUR & @MIN & ".txt"
    Local $sFile = FileSaveDialog("导出运行日志", @DesktopDir, "文本文件 (*.txt)", 16, $sDef)
    If @error Or $sFile = "" Then
        _LogWrite("已取消导出日志。", True)
        Return
    EndIf

    Local $hFile = FileOpen($sFile, $FO_OVERWRITE + $FO_UTF8)
    If $hFile = -1 Then
        _LogWrite("❌ 日志导出失败，无法写入：" & $sFile, True, $LOG_ERR)
        Return
    EndIf

    FileWrite($hFile, "; " & $APP_TITLE & " 运行日志" & @CRLF & "; 导出时间：" & _NowStamp() & _
        @CRLF & "; 系统：" & @OSVersion & " " & @OSArch & " / AutoIt " & @AutoItVersion & @CRLF & _
        "; --------------------------------------------------" & @CRLF & $g_sLogBuffer)
    FileClose($hFile)
    _LogWrite("✅日志已导出：" & $sFile, True)
EndFunc

;=====================================================================
;  状态栏与提示
;=====================================================================
Func _SetStatus($sText)
    GUICtrlSetData($g_hStatusLabel, $sText)
EndFunc

;  更新底部那行灰色提示
Func _ShowTipLine($sText)
    GUICtrlSetData($g_hTipLabel, $sText)
EndFunc

; 从提示池里随机一条，20% 概率落进彩蛋区
Func RandomSelectTip()
    Local $randProb = Random(0, 100, 1)
    Local $iSel
    If $randProb < 20 Then
        $iSel = Random(12, UBound($aTips) - 1, 1)
    Else
        $iSel = Random(0, 11, 1)
    EndIf
    Local $sTip = $aTips[$iSel]
    _ShowTipLine($sTip)
    If $g_hTipLabel <> 0 Then GUICtrlSetTip($g_hTipLabel, $sTip)
    Return $sTip
EndFunc

;  从提示池随机取一条打到日志
Func _RandomShowTip()
    Local $sTip = RandomSelectTip()
    _LogWrite($sTip, True)
EndFunc

;=====================================================================
;  进度条与速率
;  rembg 拿不到真实 token 数，这里按处理字节量折算，仅作速度参考
;=====================================================================
Func _ResetProgressAll($iTotalJobCount)
    $g_iBatchTotalCount = $iTotalJobCount
    $g_iBatchDoneCount = 0
    $g_llTotalTokens = 0
    $g_llTokenStartTick = TimerInit()
    GUICtrlSetState($g_hChkSound, $GUI_CHECKED)
    GUICtrlSetState($g_hChkAutoLog, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkPreflight, $GUI_CHECKED)
    GUICtrlSetState($g_hChkOpenAfter, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkClipboard, $GUI_UNCHECKED)
    GUICtrlSetState($g_hChkMinToTray, $GUI_UNCHECKED)
    $g_bMinToTray = False
    _MRU_Clear()

    GUICtrlSetData($g_hProgressSingle, 0)
    GUICtrlSetData($g_hProgressBatch, 0)
    GUICtrlSetData($g_hLabelTokenSpeed, "处理速率：0.0 tokens/s")
EndFunc

;  单张进度条，先夹到 0-100 再设值
Func _SetSingleProgress($iPercent)
    If $iPercent < 0 Then $iPercent = 0
    If $iPercent > 100 Then $iPercent = 100
    GUICtrlSetData($g_hProgressSingle, $iPercent)
EndFunc

;  批量完成数 +1，换算成百分比推进度条
Func _IncBatchProgress()
    $g_iBatchDoneCount += 1
    If $g_iBatchTotalCount <= 0 Then Return
    Local $iVal = Int(($g_iBatchDoneCount / $g_iBatchTotalCount) * 100)
    GUICtrlSetData($g_hProgressBatch, $iVal)
EndFunc

;  累计 token 数除以耗时，算出每秒速率
Func _UpdateTokenSpeed($iNewTokens)
    $g_llTotalTokens += $iNewTokens
    Local $llElapsedMs = TimerDiff($g_llTokenStartTick)
    If $llElapsedMs < 1 Then $llElapsedMs = 1
    Local $fTokensPerSec = $g_llTotalTokens / ($llElapsedMs / 1000.0)
    GUICtrlSetData($g_hLabelTokenSpeed, StringFormat("处理速率：%.1f tokens/s", $fTokensPerSec))
EndFunc

;=====================================================================
;  模型管理
;=====================================================================
Func _ScanAndFillModels()
    Local $sBuiltin = "u2net|u2netp|u2net_human_seg|u2net_cloth_seg|silueta|isnet-general-use|" & _
        "isnet-anime|birefnet-general|birefnet-general-lite|birefnet-portrait|dis-anime|sam"
    Local $sAll = $sBuiltin

    DirCreate($g_sModelDir)
    Local $hFind = FileFindFirstFile($g_sModelDir & "\*.onnx")
    If $hFind <> -1 Then
        While 1
            Local $sFile = FileFindNextFile($hFind)
            If @error Then ExitLoop
            If @extended = 1 Then ContinueLoop       ; 跳过目录
            Local $sName = StringLeft($sFile, StringLen($sFile) - 5)
            If StringInStr("|" & $sAll & "|", "|" & $sName & "|") = 0 Then $sAll = $sAll & "|" & $sName
        WEnd
        FileClose($hFind)
    EndIf

    Local $sCurrent = GUICtrlRead($g_hModelCombo)
    GUICtrlSetData($g_hModelCombo, $sAll, $sCurrent)
    If StringInStr("|" & $sAll & "|", "|" & $sCurrent & "|") = 0 Then GUICtrlSetData($g_hModelCombo, $g_DEF_MODEL)
EndFunc

;  把编译版释放到临时目录的 u2net.onnx 搬到模型目录
Func _CopyBuiltinModel()
    ; 编译版会把 u2net.onnx 释放到临时目录，这里再搬到模型目录
    If Not FileExists(@TempDir & "\u2net.onnx") Then Return
    DirCreate($g_sModelDir)
    If Not FileExists($g_sModelDir & "\u2net.onnx") Then
        If FileCopy(@TempDir & "\u2net.onnx", $g_sModelDir & "\u2net.onnx", 1) Then
            _LogWrite("已把内置 u2net 模型装入：" & $g_sModelDir, True)
        Else
            _LogWrite("⚠ 内置模型复制失败，请检查模型目录权限。", True, $LOG_WARN)
        EndIf
    EndIf
EndFunc

;  打开模型缓存目录，没有就先建
Func _OpenModelDir()
    DirCreate($g_sModelDir)
    If FileExists($g_sModelDir) Then
        ShellExecute("explorer.exe", '"' & $g_sModelDir & '"')
    Else
        _LogWrite("⚠ 模型目录不存在：" & $g_sModelDir, True, $LOG_WARN)
    EndIf
EndFunc

;=====================================================================
;  rembg 可用性检查
;=====================================================================
Func _CheckRembgQuick()
    _SetStatus("正在检测 rembg...")
    Local $sCmd = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sCmd = "" Then $sCmd = "rembg"

    Local $iRet = RunWait(@ComSpec & " /c " & $sCmd & " --version", "", @SW_HIDE)
    If $iRet = 0 Then
        _SetStatus("rembg 可用")
        _LogWrite("rembg 检测通过。", False)
    Else
        _SetStatus("⚠ rembg 未找到，点【诊断】查看详情")
        _LogWrite("⚠ 未检测到 rembg：先 pip install ""rembg[cpu,cli]""，或点【选择...】指定 rembg.exe 路径。", True, $LOG_WARN)
    EndIf
EndFunc

; 详细诊断：版本、参数、模型目录三块
Func DiagnoseRembg()
    Local $sRembg = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sRembg = "" Then $sRembg = "rembg"

    _LogWrite("══════════ 诊断开始 ══════════", True)
    _LogWrite("rembg 命令: " & $sRembg, True)

    Local $sLogFile = $g_sTempDir & "\koutu_diag.log"
    DirCreate($g_sTempDir)
    FileDelete($sLogFile)
    Local $iRet = RunWait(@ComSpec & " /c " & $sRembg & " --version" & ' > "' & $sLogFile & '" 2>&1', "", @SW_HIDE)
    Local $sOut = FileRead($sLogFile)
    If $sOut <> "" Then _LogWrite("--- rembg --version ---" & @CRLF & _CleanOutput($sOut), False)
    _LogWrite("退出码: " & $iRet, False)

    If $iRet = 0 Then
        FileDelete($sLogFile)
        RunWait(@ComSpec & " /c " & $sRembg & " i --help" & ' > "' & $sLogFile & '" 2>&1', "", @SW_HIDE)
        $sOut = FileRead($sLogFile)
        If StringLen($sOut) > 3000 Then $sOut = StringLeft($sOut, 3000) & @CRLF & "...[已截断]..."
        If $sOut <> "" Then _LogWrite("--- rembg i --help ---" & @CRLF & _CleanOutput($sOut), False)
    EndIf

    _LogWrite("--- 模型目录: " & $g_sModelDir, False)
    DirCreate($g_sModelDir)
    Local $hFind = FileFindFirstFile($g_sModelDir & "\*.onnx")
    Local $iCount = 0
    If $hFind <> -1 Then
        While 1
            Local $sF = FileFindNextFile($hFind)
            If @error Then ExitLoop
            If @extended = 1 Then ContinueLoop
            _LogWrite("  - " & $sF, False)
            $iCount += 1
        WEnd
        FileClose($hFind)
    EndIf
    _LogWrite("  共 " & $iCount & " 个模型文件（目录为空时首次使用会自动下载）。", False)

    _LogWrite("--- backend.py ---", False)
    If FileExists($g_sBackendPy) Then
        _LogWrite("  存在: " & $g_sBackendPy & "（" & _FormatBytes(FileGetSize($g_sBackendPy)) & "）", False)
    Else
        _LogWrite("  缺失！已检索：" & $g_sBackendPy & "（执行时可浏览选择）", False, $LOG_ERR)
    EndIf

    FileDelete($sLogFile)
    _LogWrite("══════════ 诊断结束 ══════════", True)
EndFunc

;=====================================================================
;  文件选择
;=====================================================================
Func BrowseInput()
    Local $sFile = FileOpenDialog("选择输入图片", $g_sLastInDir, _
        "图片文件 (*.png;*.jpg;*.jpeg;*.bmp;*.webp;*.tif;*.tiff)", $FD_FILEMUSTEXIST, "", $g_hGUI)
    If @error Then
        _LogWrite("已取消选择图片。", True)
        Return
    EndIf

    $sFile = StringReplace($sFile, '"', '')
    If Not FileExists($sFile) Then
        _LogWrite("❌ 选择的文件不存在: " & $sFile, True, $LOG_ERR)
        Return
    EndIf

    GUICtrlSetData($g_hInputEdit, $sFile)
    _OnInputChanged($sFile)
    _LogWrite("已选择输入图片: " & $sFile, True)
EndFunc

;  选输出文件夹，起点用上次的目录
Func BrowseOutputDir()
    Local $sStart = $g_sLastOutDir
    If $sStart = "" Or Not FileExists($sStart) Then $sStart = $g_sLastInDir

    Local $sOutDir = FileSelectFolder("选择输出文件夹", $sStart, 1, "", $g_hGUI)
    If @error Then
        _LogWrite("已取消选择输出目录。", True)
        Return
    EndIf

    If StringRight($sOutDir, 1) = "\" Then $sOutDir = StringLeft($sOutDir, StringLen($sOutDir) - 1)
    $g_sLastOutDir = $sOutDir
    _SaveConfig()

    Local $sInput = StringStripWS(GUICtrlRead($g_hInputEdit), 3)
    If $sInput <> "" And FileExists($sInput) Then
        GUICtrlSetData($g_hOutputEdit, _BuildOutputPath($sInput))
    Else
        GUICtrlSetData($g_hOutputEdit, $sOutDir & "\")
    EndIf

    _LogWrite("✅已设置并记忆输出目录: " & $sOutDir, True)
EndFunc

;  选 rembg.exe，顺手去掉拖进来的引号
Func BrowseRembgPath()
    Local $sFile = FileOpenDialog("选择 rembg.exe", @ScriptDir & "\", "可执行文件 (*.exe)", $FD_FILEMUSTEXIST, "", $g_hGUI)
    If @error Then Return

    $sFile = StringReplace($sFile, '"', '')
    GUICtrlSetData($g_hRembgEdit, $sFile)
    $g_sRembg = $sFile
    _LogWrite("已设置 rembg 路径: " & $sFile, True)
    _CheckRembgQuick()
EndFunc

;  选自定义 .onnx 模型并填进下拉框
Func BrowseCustomModel()
    Local $sFile = FileOpenDialog("选择自定义模型文件 (.onnx)", @UserProfileDir & "\", "ONNX 模型 (*.onnx)", $FD_FILEMUSTEXIST, "", $g_hGUI)
    If @error Then
        _LogWrite("已取消选择模型文件。", True)
        Return
    EndIf

    $sFile = StringReplace($sFile, '"', '')
    If Not FileExists($sFile) Then
        _LogWrite("❌ 模型文件不存在: " & $sFile, True, $LOG_ERR)
        Return
    EndIf

    Local $sName = _PathName($sFile)
    DirCreate($g_sModelDir)
    Local $sTarget = $g_sModelDir & "\" & $sName & ".onnx"
    FileCopy($sFile, $sTarget, 1)

    If Not FileExists($sTarget) Then
        _LogWrite("❌ 模型复制失败，请检查目录权限: " & $g_sModelDir, True, $LOG_ERR)
        Return
    EndIf

    _LogWrite("✅ 自定义模型已装入: " & $sTarget & "，模型名 " & $sName, True)
    _ScanAndFillModels()
    GUICtrlSetData($g_hModelCombo, $sName)
    _LogWrite("   已选中该模型，直接点【单张抠图】即可。", True)
    _SetStatus("自定义模型就绪：" & $sName)
EndFunc

; 输入变化：算输出路径、刷新预览与信息
Func _OnInputChanged($sInput)
    $sInput = StringStripWS($sInput, 3)
    If $sInput = "" Then Return

    If Not FileExists($sInput) Then
        _LogWrite("⚠ 输入文件不存在: " & $sInput, True, $LOG_WARN)
        Return
    EndIf

    Local $sUseDir = $g_sLastOutDir
    If $sUseDir = "" Or Not FileExists($sUseDir) Then $sUseDir = _PathDir($sInput)

    GUICtrlSetData($g_hOutputEdit, _BuildOutputPath($sInput))
    $g_sLastInDir = _PathDir($sInput)
    $g_sSrcPath = $sInput
    _MRU_Add($sInput)

    _UpdateImageInfo($sInput)
    _UpdatePreview($sInput)
    _ShowCompare(0)
    _SetStatus("已加载: " & _PathNameExt($sInput))
EndFunc

;---------------------------------------------------------------------
;  拖拽：支持一次拖入多个文件（@GUI_DRAGFILE 用 | 分隔）
;---------------------------------------------------------------------
Func _HandleDrop($sDrag)
    If $sDrag = "" Then Return

    Local $aFiles = StringSplit($sDrag, "|", 2)
    If Not IsArray($aFiles) Or UBound($aFiles) = 0 Then Return

    ; 拖进来的可能是文件夹，展开里层的图片
    Local $aImgs[0], $n
    For $i = 0 To UBound($aFiles) - 1
        Local $sItem = $aFiles[$i]
        If Not FileExists($sItem) Then ContinueLoop
        If StringInStr(FileGetAttrib($sItem), "D") > 0 Then
            Local $aIn = _FileListToArrayRec($sItem, "*.png;*.jpg;*.jpeg;*.bmp;*.webp", 1, 1, 0, 0)
            If IsArray($aIn) Then
                For $j = 1 To $aIn[0]
                    $n = UBound($aImgs)
                    ReDim $aImgs[$n + 1]
                    $aImgs[$n] = $aIn[$j]
                Next
            EndIf
        ElseIf _IsImageFile($sItem) Then
            $n = UBound($aImgs)
            ReDim $aImgs[$n + 1]
            $aImgs[$n] = $sItem
        EndIf
    Next

    If UBound($aImgs) = 0 Then
        _LogWrite("拖入的内容里没有可识别的图片。", True, $LOG_WARN)
        Return
    EndIf

    If UBound($aImgs) > 1 Then
        _BatchAddPaths($aImgs)
        _LogWrite("已通过拖拽加入批量列表 " & UBound($aImgs) & " 张图片。", True)
        _SetStatus("批量列表已新增 " & UBound($aImgs) & " 张")
        Return
    EndIf

    GUICtrlSetData($g_hInputEdit, $aImgs[0])
    _OnInputChanged($aImgs[0])
    _LogWrite("已通过拖拽加载: " & _PathNameExt($aImgs[0]), True)
EndFunc

;=====================================================================
;  图片信息面板
;=====================================================================
Func _UpdateImageInfo($sPath)
    If Not FileExists($sPath) Then
        GUICtrlSetData($g_hInfoSize, "—")
        GUICtrlSetData($g_hInfoWeight, "—")
        GUICtrlSetData($g_hInfoFormat, "—")
        GUICtrlSetData($g_hInfoDpi, "—")
        Return
    EndIf

    GUICtrlSetData($g_hInfoWeight, _FormatBytes(FileGetSize($sPath)))
    GUICtrlSetData($g_hInfoFormat, StringUpper(StringTrimLeft(_PathExt($sPath), 1)))
    If Not $g_bGDIPlusInit Then
        GUICtrlSetData($g_hInfoSize, "GDIPlus 不可用")
        GUICtrlSetData($g_hInfoDpi, "未知")
        Return
    EndIf

    Local $hImg = _GDIPlus_ImageLoadFromFile($sPath)
    If @error Or $hImg = 0 Then
        GUICtrlSetData($g_hInfoSize, "读取失败")
        Return
    EndIf

    GUICtrlSetData($g_hInfoSize, _GDIPlus_ImageGetWidth($hImg) & " × " & _GDIPlus_ImageGetHeight($hImg) & " px")
    Local $fDx = _GDIPlus_ImageGetHorizontalResolution($hImg)
    If $fDx > 0 Then
        GUICtrlSetData($g_hInfoDpi, Round($fDx) & " × " & Round(_GDIPlus_ImageGetVerticalResolution($hImg)) & " dpi")
    Else
        GUICtrlSetData($g_hInfoDpi, "未知")
    EndIf
    _GDIPlus_ImageDispose($hImg)
EndFunc

; 预览：等比缩放到 310×180 的浅灰底画布，透明区域一眼可辨
Func _UpdatePreview($sPath)
    If Not FileExists($sPath) Then
        _LogWrite("⚠ 预览失败：文件不存在 " & $sPath, True, $LOG_WARN)
        Return
    EndIf
    $g_sPreviewPath = $sPath
    _DropOldTempPreview()

    If Not $g_bGDIPlusInit Then
        GUICtrlSetImage($g_hPreview, $sPath)
        GUICtrlSetTip($g_hPreview, $sPath & "（原始尺寸，GDIPlus 不可用，未缩放）")
        Return
    EndIf

    Local $hImg = _GDIPlus_ImageLoadFromFile($sPath)
    Local $iW = 0, $iH = 0
    If Not @error And $hImg <> 0 Then
        $iW = _GDIPlus_ImageGetWidth($hImg)
        $iH = _GDIPlus_ImageGetHeight($hImg)
    EndIf
    If $iW < 1 Or $iH < 1 Then
        If $hImg <> 0 Then _GDIPlus_ImageDispose($hImg)
        _LogWrite("⚠ 预览失败：图片打不开或尺寸为 0，改用原图直显。", True, $LOG_WARN)
        GUICtrlSetImage($g_hPreview, $sPath)
        Return
    EndIf

    ; 等比缩进 310×180 的浅灰画布，透明区一眼可辨
    Local $fScale = _Min(310 / $iW, 180 / $iH)
    If $fScale > 1 Then $fScale = 1
    Local $iNW = _Max(1, Int($iW * $fScale)), $iNH = _Max(1, Int($iH * $fScale))
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iNW, $iNH)
    If $hBmp = 0 Then
        _GDIPlus_ImageDispose($hImg)
        _LogWrite("⚠ 预览失败：位图创建内存不足，改用原图直显。", True, $LOG_WARN)
        GUICtrlSetImage($g_hPreview, $sPath)
        Return
    EndIf
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hGfx = 0 Then
        _GDIPlus_ImageDispose($hBmp)
        _GDIPlus_ImageDispose($hImg)
        _LogWrite("⚠ 预览失败：绘图上下文创建失败，改用原图直显。", True, $LOG_WARN)
        GUICtrlSetImage($g_hPreview, $sPath)
        Return
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, $GDIP_INTERPOLATIONMODE_HIGHQUALITYBICUBIC)
    _GDIPlus_GraphicsClear($hGfx, 0xFFE8E8E8)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hImg, 0, 0, $iNW, $iNH)

    Local $sTmp = $g_sTempDir & "\preview_" & Random(1000, 9999, 1) & ".png"
    Local $bOK = _GDIPlus_ImageSaveToFile($hBmp, $sTmp)
    _GDIPlus_GraphicsDispose($hGfx)
    _GDIPlus_ImageDispose($hBmp)
    _GDIPlus_ImageDispose($hImg)

    If $bOK And FileExists($sTmp) Then
        $g_sLastPreviewTmp = $sTmp
        GUICtrlSetImage($g_hPreview, $sTmp)
        GUICtrlSetTip($g_hPreview, $sPath & @CRLF & $iW & "×" & $iH)
    Else
        _LogWrite("⚠ 预览失败：临时文件未生成。", True, $LOG_WARN)
    EndIf
EndFunc

Func _ShowCompare($iMode)
    If Not FileExists($g_sSrcPath) Then
        GUICtrlSetData($g_hCmpInfo, "还没有选择图片")
        Return
    EndIf

    Local $sDst = StringStripWS(GUICtrlRead($g_hOutputEdit), 3)
    If Not FileExists($sDst) Then $sDst = ""
    If $iMode = 1 And $sDst = "" Then
        GUICtrlSetData($g_hCmpInfo, "结果图还没生成")
        Return
    EndIf

    Local $sImg = $g_sSrcPath
    If $iMode = 1 Then
        $sImg = $sDst
        GUICtrlSetData($g_hCmpInfo, "结果图")
    ElseIf $iMode = 2 Then
        If $sDst = "" Then
            GUICtrlSetData($g_hCmpInfo, "结果图未生成，仅显示原图")
        Else
            $sImg = _BuildCompareImage($g_sSrcPath, $sDst)
            GUICtrlSetData($g_hCmpInfo, "左：原图" & @CRLF & "右：结果")
        EndIf
    EndIf

    If $sImg <> "" And FileExists($sImg) Then GUICtrlSetImage($g_hComparePic, $sImg)
EndFunc

; 把原图与结果拼成一张对比图，高度统一 300，中间留 8px 缝隙
Func _BuildCompareImage($sLeft, $sRight)
    If Not $g_bGDIPlusInit Then Return $sLeft
    _DropOldTempCompare()

    Local $hL = _GDIPlus_ImageLoadFromFile($sLeft)
    Local $hR = _GDIPlus_ImageLoadFromFile($sRight)
    If @error Or $hL = 0 Or $hR = 0 Then
        If $hL <> 0 Then _GDIPlus_ImageDispose($hL)
        If $hR <> 0 Then _GDIPlus_ImageDispose($hR)
        Return $sLeft
    EndIf

    ; 两边都按 300px 高做等比缩放，中间留 8px 白缝
    Local $iLW = _GDIPlus_ImageGetWidth($hL), $iLH = _GDIPlus_ImageGetHeight($hL)
    Local $iRW = _GDIPlus_ImageGetWidth($hR), $iRH = _GDIPlus_ImageGetHeight($hR)
    Local $fL = _Min(1, 300 / $iLH), $fR = _Min(1, 300 / $iRH)
    Local $wL = _Max(1, Int($iLW * $fL)), $hL2 = _Max(1, Int($iLH * $fL))
    Local $wR = _Max(1, Int($iRW * $fR)), $hR2 = _Max(1, Int($iRH * $fR))

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($wL + 8 + $wR, _Max($hL2, $hR2))
    If $hBmp = 0 Then
        _GDIPlus_ImageDispose($hL)
        _GDIPlus_ImageDispose($hR)
        Return $sLeft
    EndIf
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hGfx = 0 Then
        _GDIPlus_ImageDispose($hBmp)
        _GDIPlus_ImageDispose($hL)
        _GDIPlus_ImageDispose($hR)
        Return $sLeft
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, $GDIP_INTERPOLATIONMODE_HIGHQUALITYBICUBIC)
    _GDIPlus_GraphicsClear($hGfx, 0xFFFFFFFF)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hL, 0, 0, $wL, $hL2)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hR, $wL + 8, 0, $wR, $hR2)

    Local $sOut = $g_sTempDir & "\compare_" & Random(1000, 9999, 1) & ".png"
    Local $bOK = _GDIPlus_ImageSaveToFile($hBmp, $sOut)
    _GDIPlus_GraphicsDispose($hGfx)
    _GDIPlus_ImageDispose($hBmp)
    _GDIPlus_ImageDispose($hL)
    _GDIPlus_ImageDispose($hR)

    If $bOK And FileExists($sOut) Then
        $g_sLastCmpTmp = $sOut
        Return $sOut
    EndIf
    Return $sLeft
EndFunc

Func _BuildOutputPath($sIn)
    Local $sDir = $g_sLastOutDir
    If $sDir = "" Or Not FileExists($sDir) Then $sDir = _PathDir($sIn)

    Local $sName = $g_sOutPrefix & _PathName($sIn) & $g_sOutSuffix
    Local $sExt = ".png"
    If GUICtrlRead($g_hFormatCombo) = "JPEG" Then $sExt = ".jpg"

    Return _UniquePath($sDir & "\" & $sName & $sExt)
EndFunc

; 按“重名策略”给出一个可用路径
Func _UniquePath($sPath)
    If Not FileExists($sPath) Then Return $sPath
    If $g_sConflictMode = "跳过" Then Return $sPath
    If $g_sConflictMode <> "自动编号" Then Return $sPath

    Local $sDir = _PathDir($sPath)
    Local $sName = _PathName($sPath)
    Local $sExt = _PathExt($sPath)
    Local $i = 1
    While $i < 9999
        Local $sTry = $sDir & "\" & $sName & "_" & $i & $sExt
        If Not FileExists($sTry) Then Return $sTry
        $i += 1
    WEnd
    Return $sPath
EndFunc

;=====================================================================
;  图像后处理（GDI+）
;  缩放、格式转换（JPEG 先铺白底）、复制到剪贴板
;=====================================================================
Func _ResizeImage($sSrc, $sDst, $iMaxEdge)
    If Not $g_bGDIPlusInit Then
        FileCopy($sSrc, $sDst, 1)
        Return FileExists($sDst)
    EndIf

    Local $hImg = _GDIPlus_ImageLoadFromFile($sSrc)
    If @error Or $hImg = 0 Then
        _LogWrite("⚠ 缩放失败：图片打不开 " & $sSrc, True, $LOG_WARN)
        Return False
    EndIf

    Local $iW = _GDIPlus_ImageGetWidth($hImg), $iH = _GDIPlus_ImageGetHeight($hImg)
    If $iW <= $iMaxEdge And $iH <= $iMaxEdge Then
        _GDIPlus_ImageDispose($hImg)
        FileCopy($sSrc, $sDst, 1)
        Return True
    EndIf

    ; 等比缩到最长边 = $iMaxEdge，保持透明通道
    Local $fScale = $iMaxEdge / _Max($iW, $iH)
    Local $iNW = _Max(1, Int($iW * $fScale)), $iNH = _Max(1, Int($iH * $fScale))
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iNW, $iNH)
    If $hBmp = 0 Then
        _GDIPlus_ImageDispose($hImg)
        _LogWrite("⚠ 缩放失败：位图创建内存不足，改为原样复制。", True, $LOG_WARN)
        FileCopy($sSrc, $sDst, 1)
        Return FileExists($sDst)
    EndIf
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hGfx = 0 Then
        _GDIPlus_ImageDispose($hBmp)
        _GDIPlus_ImageDispose($hImg)
        _LogWrite("⚠ 缩放失败：绘图上下文创建失败，改为原样复制。", True, $LOG_WARN)
        FileCopy($sSrc, $sDst, 1)
        Return FileExists($sDst)
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, $GDIP_INTERPOLATIONMODE_HIGHQUALITYBICUBIC)
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hImg, 0, 0, $iNW, $iNH)

    Local $bOK = _GDIPlus_ImageSaveToFile($hBmp, $sDst)
    _GDIPlus_GraphicsDispose($hGfx)
    _GDIPlus_ImageDispose($hBmp)
    _GDIPlus_ImageDispose($hImg)
    Return ($bOK And FileExists($sDst))
EndFunc

; 格式转换：JPEG 先铺白底（否则透明区会变黑），PNG 直接另存
Func _ConvertImageFormat($sSrc, $sDst, $sFormat)
    If Not $g_bGDIPlusInit Then
        FileCopy($sSrc, $sDst, 1)
        Return FileExists($sDst)
    EndIf

    Local $hImg = _GDIPlus_ImageLoadFromFile($sSrc)
    If @error Or $hImg = 0 Then
        _LogWrite("⚠ 转换失败：图片打不开 " & $sSrc, True, $LOG_WARN)
        Return False
    EndIf

    ; JPEG 不支持透明，先铺一张白底，否则透明区会变黑
    Local $hSave = $hImg, $hCanvas = 0
    If $sFormat = "JPEG" Then
        Local $iW = _GDIPlus_ImageGetWidth($hImg), $iH = _GDIPlus_ImageGetHeight($hImg)
        $hCanvas = _GDIPlus_BitmapCreateFromScan0($iW, $iH)
        If $hCanvas <> 0 Then
            Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hCanvas)
            If $hGfx <> 0 Then
                _GDIPlus_GraphicsClear($hGfx, 0xFFFFFFFF)
                _GDIPlus_GraphicsDrawImageRect($hGfx, $hImg, 0, 0, $iW, $iH)
                _GDIPlus_GraphicsDispose($hGfx)
                $hSave = $hCanvas
            Else
                _GDIPlus_ImageDispose($hCanvas)
                $hCanvas = 0
            EndIf
        EndIf
    EndIf

    Local $sCLSID = _GDIPlus_EncodersGetCLSID(($sFormat = "JPEG") ? "jpg" : "png")
    If $sCLSID = "" Then $sCLSID = _GDIPlus_EncodersGetCLSID("png")
    Local $bOK = _GDIPlus_ImageSaveToFileEx($hSave, $sDst, $sCLSID)

    If $hCanvas <> 0 Then _GDIPlus_ImageDispose($hCanvas)
    _GDIPlus_ImageDispose($hImg)
    Return ($bOK And FileExists($sDst))
EndFunc

;  把图片放进剪贴板，走 GDI+，失败返回 False
Func _CopyImageToClipboard($sPath)
    If Not $g_bGDIPlusInit Then Return False

    Local $hImg = _GDIPlus_ImageLoadFromFile($sPath)
    If @error Or $hImg = 0 Then Return False

    Local $hBmp = _GDIPlus_BitmapCreateHBITMAPFromBitmap($hImg)
    _GDIPlus_ImageDispose($hImg)
    If $hBmp = 0 Then Return False

    If Not _ClipBoard_Open($g_hGUI) Then
        DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hBmp)
        Return False
    EndIf
    _ClipBoard_Empty()
    ; CF_BITMAP 交给剪贴板后由剪贴板持有句柄；写入失败才在本地释放
    Local $hPut = _ClipBoard_SetDataEx($hBmp, 2)
    If $hPut = 0 Then
        DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hBmp)
    EndIf
    _ClipBoard_Close()
    Return ($hPut <> 0)
EndFunc

;=====================================================================
;  运行一次抠图（含后处理）
;  统一入口：rembg 先出临时 PNG，再按设置缩放 / 转格式 / 落到目标路径
;=====================================================================
Func _RunPythonBackend($sIn, $sOut)
    Local $iMaxEdge = Int(StringStripWS(GUICtrlRead($g_hScaleInput), 3))
    If $iMaxEdge < 0 Then $iMaxEdge = 0
    Local $sFormat = GUICtrlRead($g_hFormatCombo)
    If $sFormat = "" Then $sFormat = "PNG"

    ; 先让后端吐一张原始 PNG，再按设置缩放、转格式、落到目标路径
    Local $sWork = _TempFile($g_sTempDir, "koutu_run_", ".png")
    Local $iRet = CallPythonMatting($sIn, $sWork)
    If Not FileExists($sWork) Then Return $iRet

    Local $sStage = $sWork
    If $iMaxEdge > 0 Then
        Local $sRs = _TempFile($g_sTempDir, "koutu_rs_", ".png")
        If _ResizeImage($sWork, $sRs, $iMaxEdge) Then
            $sStage = $sRs
            _LogWrite("   已缩放：最长边 " & $iMaxEdge & " px", False)
        EndIf
    EndIf

    Local $bOK
    If $sFormat = "PNG" Then
        $bOK = FileCopy($sStage, $sOut, 1)
        If Not $bOK Then $bOK = _ConvertImageFormat($sStage, $sOut, "PNG")
    Else
        $bOK = _ConvertImageFormat($sStage, $sOut, $sFormat)
    EndIf

    If $sStage <> $sWork Then FileDelete($sStage)
    FileDelete($sWork)

    If $bOK Then Return 0
    Return $iRet
EndFunc

;=====================================================================
;  调用 Python 后端
;  参数：$sInFile 输入图，$sOutFile 输出图
;  界面上的模型 / Alpha / 阈值会一起传给后端
;=====================================================================
Func CallPythonMatting($sInFile, $sOutFile)
    If Not FileExists($g_sBackendPy) Then
        _LogWrite("❌错误：找不到 backend.py（已在脚本目录 / 工作目录 / 上级目录检索）。", True, $LOG_ERR)
        Local $sPick = FileOpenDialog("请选择与本程序配套的 backend.py", @ScriptDir, "Python 脚本 (*.py)", 0, "", $g_hGUI)
        If Not @error And $sPick <> "" And FileExists($sPick) Then
            $g_sBackendPy = $sPick
            IniWrite($g_sConfigFile, "main", "backend", $sPick)
            _LogWrite("📌已指定后端脚本：" & $sPick, True)
        Else
            Return -1
        EndIf
    EndIf
    If Not FileExists($sInFile) Then
        _LogWrite("❌错误：输入图片不存在 " & $sInFile, True, $LOG_ERR)
        Return -1
    EndIf

    ; 读界面参数
    Local $sSelModel = GUICtrlRead($g_hModelCombo)
    Local $bAlpha = (GUICtrlRead($g_hChkAlphaMatting) = $GUI_CHECKED)
    Local $iFore = _ValidateThreshold($g_hForeInput, $g_DEF_FORE, "前景")
    Local $iBack = _ValidateThreshold($g_hBackInput, $g_DEF_BACK, "背景")

    ; 拼命令行
    Local $sAlphaArg = $bAlpha ? "1" : "0"
    ; 解释器优先用界面上填的路径（可填 rembg.exe 或指定 python），留空则走系统 PATH
    Local $sPy = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sPy = "" Then $sPy = "python"
    If StringInStr($sPy, " ") > 0 And StringLeft($sPy, 1) <> '"' Then $sPy = '"' & $sPy & '"'
    Local $sCmd = $sPy & ' "' & $g_sBackendPy & '" --model "' & $sSelModel & '" --input "' & $sInFile & _
        '" --output "' & $sOutFile & '" --alpha ' & $sAlphaArg & ' --fore ' & $iFore & ' --back ' & $iBack

    _LogWrite("▶启动Python后端，模型：" & $sSelModel, True)
    _LogWrite("命令：" & $sCmd, False)

    Local $hPID = Run(@ComSpec & " /c " & $sCmd, @ScriptDir, @SW_HIDE, BitOR($STDIN_CHILD, $STDOUT_CHILD, $STDERR_CHILD))
    If @error Or $hPID = 0 Then
        _LogWrite("❌无法启动python进程，请确认 python 已加入系统 PATH", True, $LOG_ERR)
        Return -1
    EndIf
    $g_hRunPID = $hPID

    While ProcessExists($hPID)
        Local $sStd = StdoutRead($hPID)
        If $sStd <> "" Then _LogWrite("[PY] " & _CleanOutput($sStd), False)
        Local $sErr = StderrRead($hPID)
        If $sErr <> "" Then _LogWrite("[PY-ERR] " & _CleanOutput($sErr), False)

        ; 保持窗口可响应
        Local $iMsg = GUIGetMsg()
        If $iMsg = $GUI_EVENT_CLOSE Then
            If MsgBox(36, "提示", "抠图正在运行，确定终止？") = 6 Then
                ProcessClose($hPID)
                _LogWrite("⚠用户终止Python后端进程", True, $LOG_WARN)
                $g_bExitRequest = True
                $g_hRunPID = 0
                Return -2
            EndIf
        EndIf
        Sleep(30)
    WEnd

    ; 收尾再读一次，避免最后几行丢掉
    Local $sTail = StdoutRead($hPID)
    If $sTail <> "" Then _LogWrite("[PY] " & _CleanOutput($sTail), False)
    Local $sTailErr = StderrRead($hPID)
    If $sTailErr <> "" Then _LogWrite("[PY-ERR] " & _CleanOutput($sTailErr), False)

    Local $iExit = _GetProcessExitCode($hPID)
    $g_hRunPID = 0
    Return $iExit
EndFunc

;---------------------------------------------------------------------
;  取进程退出码（Run 的返回值拿不到，只能走 API）
;---------------------------------------------------------------------
Func _GetProcessExitCode($iPID)
    Local $hOpen = DllCall("kernel32.dll", "handle", "OpenProcess", _
        "dword", 0x0400, "int", 0, "dword", $iPID)
    If @error Or Not IsArray($hOpen) Or $hOpen[0] = 0 Then Return -1

    Local $aCode = DllCall("kernel32.dll", "int", "GetExitCodeProcess", _
        "handle", $hOpen[0], "dword*", 0)
    DllCall("kernel32.dll", "int", "CloseHandle", "handle", $hOpen[0])

    If @error Or Not IsArray($aCode) Then Return -1
    Return $aCode[2]
EndFunc

;---------------------------------------------------------------------
;  整理子进程输出：统一换行、去空行、去尾随空白
;---------------------------------------------------------------------
Func _CleanOutput($sText)
    $sText = StringReplace($sText, @CRLF, @LF)
    $sText = StringReplace($sText, @CR, @LF)
    $sText = StringReplace($sText, @LF, @CRLF)

    Local $aLines = StringSplit($sText, @CRLF)
    Local $sResult = ""
    For $i = 1 To $aLines[0]
        Local $sLine = StringStripWS($aLines[$i], 2)
        If $sLine <> "" Then $sResult &= $sLine & @CRLF
    Next
    Return $sResult
EndFunc

;---------------------------------------------------------------------
;  阈值校验：超出 0-255 或非数字就回落到默认值
;---------------------------------------------------------------------
Func _ValidateThreshold($hCtrl, $iDefault, $sName)
    Local $sVal = StringStripWS(GUICtrlRead($hCtrl), 3)
    Local $iVal = Int($sVal)
    If $sVal = "" Or $iVal < 0 Or $iVal > 255 Then
        _LogWrite("⚠ " & $sName & "阈值须在 0-255（当前为 " & $sVal & "），已重置为 " & $iDefault, True, $LOG_WARN)
        $iVal = $iDefault
        GUICtrlSetData($hCtrl, String($iVal))
    EndIf
    Return $iVal
EndFunc

;=====================================================================
;  单张抠图
;=====================================================================
Func OnExecute()
    If $g_bRunning Then
        _LogWrite("⚠ 已有任务在执行，请等待完成。", True, $LOG_WARN)
        Return
    EndIf

    $g_sInputFile = StringStripWS(GUICtrlRead($g_hInputEdit), 3)
    If $g_sInputFile = "" Or Not FileExists($g_sInputFile) Then
        _LogWrite("❌ 请先选择一张存在的输入图片！", True, $LOG_ERR)
        Return
    EndIf

    ; 输出路径：手填过就用，否则按命名规则生成
    $g_sOutputFile = StringStripWS(GUICtrlRead($g_hOutputEdit), 3)
    If $g_sOutputFile = "" Or StringRight($g_sOutputFile, 1) = "\" Then
        $g_sOutputFile = _BuildOutputPath($g_sInputFile)
        GUICtrlSetData($g_hOutputEdit, $g_sOutputFile)
    EndIf
    If GUICtrlRead($g_hFormatCombo) = "PNG" And StringLower(_PathExt($g_sOutputFile)) <> ".png" Then
        _LogWrite("⚠ 输出不是 .png，透明通道可能丢失：" & $g_sOutputFile, True, $LOG_WARN)
    EndIf
    Local $sOutDir = _PathDir($g_sOutputFile)
    If $sOutDir <> "" Then DirCreate($sOutDir)

    If FileExists($g_sOutputFile) Then
        If $g_sConflictMode = "跳过" Then
            _LogWrite("⏭ 输出已存在，按“跳过”策略不覆盖：" & $g_sOutputFile, True, $LOG_WARN)
            Return
        EndIf
        $g_sOutputFile = _UniquePath($g_sOutputFile)
    EndIf

    If $g_bPreflight And Not _PreflightCheck() Then
        _LogWrite("❌ 预检未通过，已中止。可取消勾选【处理前预检】后重试。", True, $LOG_ERR)
        Return
    EndIf

    Local $sModel = StringStripWS(GUICtrlRead($g_hModelCombo), 3)
    If $sModel = "" Then $sModel = $g_DEF_MODEL
    $g_iForeThreshold = _ValidateThreshold($g_hForeInput, $g_DEF_FORE, "前景")
    $g_iBackThreshold = _ValidateThreshold($g_hBackInput, $g_DEF_BACK, "背景")
    $g_bAlphaMatting = (GUICtrlRead($g_hChkAlphaMatting) = $GUI_CHECKED)

    _LogWrite("开始单张抠图：模型 " & $sModel & "，Alpha " & ($g_bAlphaMatting ? "开" : "关") & _
        "，阈值 " & $g_iForeThreshold & "/" & $g_iBackThreshold, True)
    _LogWrite("  输入: " & $g_sInputFile & @CRLF & "  输出: " & $g_sOutputFile, False)

    _ResetProgressAll(1)
    $g_bRunning = True
    $g_hRunPID = 0
    _SetBusy(True)
    GUISetCursor(2)

    Local $hTimer = TimerInit()
    Local $iExitCode = _RunPythonBackend($g_sInputFile, $g_sOutputFile)
    Local $iElapsed = TimerDiff($hTimer)

    GUISetCursor(1)
    $g_bRunning = False
    $g_hRunPID = 0
    _SetBusy(False)

    Local $iFileSize = FileGetSize($g_sInputFile)
    If $iFileSize < 1 Then $iFileSize = 100000
    _UpdateTokenSpeed(Int($iFileSize / 1024))

    If Not FileExists($g_sOutputFile) Then
        _LogWrite("❌ 未生成输出文件（退出码 " & $iExitCode & "）。常见原因：rembg 未安装/路径不对、" & _
            "模型下载失败、图片损坏，点【诊断】排查。", True, $LOG_ERR)
        _StatsAdd(False, $g_sInputFile, "", $iElapsed)
        _SetStatus("失败，退出码 " & $iExitCode)
        _PlayDoneSound(False)
        Return
    EndIf

    _LogWrite("✅ 抠图完成！输出：" & $g_sOutputFile & "，耗时 " & _FormatDuration($iElapsed) & _
        "，大小 " & _FormatBytes(FileGetSize($g_sOutputFile)), True)
    _SetSingleProgress(100)
    _StatsAdd(True, $g_sInputFile, $g_sOutputFile, $iElapsed)
    _RandomShowTip()
    _UpdatePreview($g_sOutputFile)
    _ShowCompare(2)
    _SetStatus("完成: " & _PathNameExt($g_sOutputFile))

    If GUICtrlRead($g_hChkClipboard) = $GUI_CHECKED Then
        If _CopyImageToClipboard($g_sOutputFile) Then
            _LogWrite("   已复制到剪贴板。", False)
        Else
            _LogWrite("   ⚠ 复制到剪贴板失败。", True, $LOG_WARN)
        EndIf
    EndIf
    If GUICtrlRead($g_hChkOpenAfter) = $GUI_CHECKED Then _OpenOutputDir()
    _PlayDoneSound(True)
EndFunc

; 跑任务时统一锁/解锁几个入口，避免中途重入
Func _SetBusy($bBusy)
    Local $aCtl[4] = [$g_hBtnExecute, $g_hBtnBatchStart, $g_hBtnResetAll, $g_hBtnBatchAdd]
    For $i = 0 To 3
        GUICtrlSetState($aCtl[$i], $bBusy ? $GUI_DISABLE : $GUI_ENABLE)
    Next
    GUICtrlSetData($g_hBtnExecute, $bBusy ? "执行中..." : "单张抠图  F5")
    If $bBusy Then
        _SetStatus("正在处理，请稍候...")
        _SetSingleProgress(0)
    EndIf
EndFunc

;=====================================================================
;  批量列表
;  ListBox 只负责显示，真正的数据在 $aBatchList 里，两边始终同步
;=====================================================================
Func _BatchAddFiles()
    Local $sSel = FileOpenDialog("选择批量图片（可按住 Ctrl 多选）", $g_sLastInDir, _
        "图片(*.png;*.jpg;*.jpeg;*.bmp;*.webp)", BitOR(1, 4), "", $g_hGUI)
    If @error Then
        _LogWrite("批量添加：已取消选择", True)
        Return
    EndIf

    ; 多选返回 "目录|文件1|文件2"，单选返回完整路径
    Local $aPart = StringSplit($sSel, "|")
    Local $aPaths[0]
    If $aPart[0] <= 1 Then
        ReDim $aPaths[1]
        $aPaths[0] = $sSel
    Else
        For $i = 2 To $aPart[0]
            Local $n = UBound($aPaths)
            ReDim $aPaths[$n + 1]
            $aPaths[$n] = $aPart[1] & "\" & $aPart[$i]
        Next
    EndIf

    _BatchAddPaths($aPaths)
EndFunc

;  一批路径去重后加进列表
Func _BatchAddPaths($aPaths)
    If Not IsArray($aPaths) Then Return
    Local $iAdd = 0, $iSkip = 0

    For $i = 0 To UBound($aPaths) - 1
        Local $sPath = StringStripWS($aPaths[$i], 3)
        If $sPath = "" Or Not FileExists($sPath) Then ContinueLoop

        ; 去重：同一个路径不重复进列表
        Local $bDup = False
        For $j = 0 To UBound($aBatchList) - 1
            If $aBatchList[$j] = $sPath Then
                $bDup = True
                ExitLoop
            EndIf
        Next
        If $bDup Then
            $iSkip += 1
            ContinueLoop
        EndIf

        Local $n = UBound($aBatchList)
        ReDim $aBatchList[$n + 1]
        $aBatchList[$n] = $sPath
        $iAdd += 1
        $g_sLastInDir = _PathDir($sPath)
    Next

    _BatchRefreshList()

    Local $sMsg = "✅已添加 " & $iAdd & " 张图片到批量列表"
    If $iSkip > 0 Then $sMsg &= "（跳过重复 " & $iSkip & " 张）"
    _LogWrite($sMsg, True)
    _SetStatus("批量列表共 " & UBound($aBatchList) & " 张")
EndFunc

;  按镜像数组重画 ListBox
Func _BatchRefreshList()
    GUICtrlSetData($g_hBatchList, "")
    For $i = 0 To UBound($aBatchList) - 1
        _GUICtrlListBox_AddString($g_hListHwnd, ($i + 1) & ". " & _PathNameExt($aBatchList[$i]))
    Next
EndFunc

;  删掉选中的条目
Func _BatchRemoveSelected()
    Local $aSel = _GUICtrlListBox_GetSelItems($g_hListHwnd)
    If $aSel[0] = 0 Then
        _LogWrite("请先在列表中选中要移除的项（Ctrl 可多选）。", True, $LOG_WARN)
        Return
    EndIf

    Local $iDel = 0
    ; 从后往前删，索引才不会错位
    For $i = $aSel[0] To 1 Step -1
        Local $iIdx = $aSel[$i]
        If $iIdx >= 0 And $iIdx < UBound($aBatchList) Then
            _ArrayRemoveAt($aBatchList, $iIdx)
            $iDel += 1
        EndIf
    Next

    _BatchRefreshList()
    _LogWrite("已从批量列表移除 " & $iDel & " 项。", True)
EndFunc

;  把选中项上移或下移一位
Func _BatchMove($iDir)
    Local $aSel = _GUICtrlListBox_GetSelItems($g_hListHwnd)
    If $aSel[0] = 0 Then
        _LogWrite("请先选中要移动的项。", True, $LOG_WARN)
        Return
    EndIf

    Local $n = UBound($aBatchList)
    If $n < 2 Then Return

    ; 选中标记跟着数据一起换位，移动完还能还原选中状态
    Local $aFlag[$n]
    For $i = 0 To $n - 1
        $aFlag[$i] = False
    Next
    For $i = 1 To $aSel[0]
        If $aSel[$i] >= 0 And $aSel[$i] < $n Then $aFlag[$aSel[$i]] = True
    Next

    ; 上移从前往后扫，下移从后往前扫，方向用 $iOth 表示
    Local $iOth = ($iDir < 0) ? -1 : 1
    Local $iStart = ($iDir < 0) ? 1 : $n - 2
    Local $iEnd = ($iDir < 0) ? $n - 1 : 0
    Local $iStep = ($iDir < 0) ? 1 : -1
    Local $sTmp, $bTmp, $iMoved = 0

    For $i = $iStart To $iEnd Step $iStep
        If $aFlag[$i] And Not $aFlag[$i + $iOth] Then
            $sTmp = $aBatchList[$i]
            $aBatchList[$i] = $aBatchList[$i + $iOth]
            $aBatchList[$i + $iOth] = $sTmp
            $bTmp = $aFlag[$i]
            $aFlag[$i] = $aFlag[$i + $iOth]
            $aFlag[$i + $iOth] = $bTmp
            $iMoved += 1
        EndIf
    Next

    _BatchRefreshList()
    For $i = 0 To $n - 1
        If $aFlag[$i] Then _GUICtrlListBox_SetSel($g_hListHwnd, $i)
    Next
    If $iMoved = 0 Then _LogWrite("已经到顶/到底，无法继续移动。", True, $LOG_WARN)
EndFunc

;  清空列表和镜像数组
Func _BatchClearList()
    GUICtrlSetData($g_hBatchList, "")
    ReDim $aBatchList[0]
    GUICtrlSetData($g_hProgressBatch, 0)
    _LogWrite("批量列表已全部清空", True)
EndFunc

;  从 txt/lst/csv 逐行导入路径
Func _BatchImportList()
    Local $sFile = FileOpenDialog("导入图片清单（每行一个路径）", $g_sLastInDir, "清单文件 (*.txt;*.lst;*.csv)", 1, "", $g_hGUI)
    If @error Then Return

    Local $aPaths[0]
    Local $hFile = FileOpen($sFile, $FO_READ)
    If $hFile = -1 Then
        _LogWrite("❌ 清单打不开：" & $sFile, True, $LOG_ERR)
        Return
    EndIf

    While 1
        Local $sLine = FileReadLine($hFile)
        If @error Then ExitLoop
        $sLine = StringStripWS($sLine, 3)
        If $sLine = "" Then ContinueLoop
        If StringLeft($sLine, 1) = ";" Or StringLeft($sLine, 1) = "#" Then ContinueLoop
        ; 相对路径按清单所在目录解析
        If StringInStr($sLine, ":\") = 0 Then $sLine = _PathDir($sFile) & "\" & $sLine
        Local $n = UBound($aPaths)
        ReDim $aPaths[$n + 1]
        $aPaths[$n] = $sLine
    WEnd
    FileClose($hFile)

    _BatchAddPaths($aPaths)
    _LogWrite("已从清单导入：" & $sFile, True)
EndFunc

;  把当前列表导出成清单文件
Func _BatchExportList()
    If UBound($aBatchList) = 0 Then
        MsgBox(48, "提示", "批量列表是空的，没什么可导出。")
        Return
    EndIf

    Local $sDef = "koutu_list_" & @YEAR & @MON & @MDAY & ".txt"
    Local $sFile = FileSaveDialog("导出图片清单", @DesktopDir, "清单文件 (*.txt)", 16, $sDef)
    If @error Or $sFile = "" Then Return

    Local $hFile = FileOpen($sFile, $FO_OVERWRITE + $FO_UTF8)
    If $hFile = -1 Then
        _LogWrite("❌ 清单写入失败：" & $sFile, True, $LOG_ERR)
        Return
    EndIf

    FileWriteLine($hFile, "; 由 " & $APP_TITLE & " 导出，每行一个路径")
    For $i = 0 To UBound($aBatchList) - 1
        FileWriteLine($hFile, $aBatchList[$i])
    Next
    FileClose($hFile)

    _LogWrite("✅清单已导出：" & $sFile & "（" & UBound($aBatchList) & " 项）", True)
EndFunc

;=====================================================================
;  批量抠图
;=====================================================================
Func _BatchStartProcess()
    If $g_bRunning Then
        _LogWrite("⚠ 已有任务正在运行，禁止再次启动批量！", True, $LOG_WARN)
        Return
    EndIf

    Local $iTotal = UBound($aBatchList)
    If $iTotal <= 0 Then
        MsgBox(48, "提示", "批量列表为空，请先添加图片！")
        Return
    EndIf
    If $g_sLastOutDir = "" Or Not FileExists($g_sLastOutDir) Then
        MsgBox(48, "提示", "请先选择输出目录！点【目录...】设置")
        Return
    EndIf
    If $g_bPreflight And Not _PreflightCheck() Then
        _LogWrite("❌ 预检未通过，批量任务已取消。", True, $LOG_ERR)
        Return
    EndIf

    Local $sModel = StringStripWS(GUICtrlRead($g_hModelCombo), 3)
    $g_iForeThreshold = _ValidateThreshold($g_hForeInput, $g_DEF_FORE, "前景")
    $g_iBackThreshold = _ValidateThreshold($g_hBackInput, $g_DEF_BACK, "背景")
    $g_bAlphaMatting = (GUICtrlRead($g_hChkAlphaMatting) = $GUI_CHECKED)

    _ResetProgressAll($iTotal)
    _LogWrite("===== 📦批量抠图开始，总计：" & $iTotal & " 张 =====", True)
    _LogWrite("  模型：" & $sModel & "，Alpha：" & ($g_bAlphaMatting ? "开" : "关") & _
        "，格式：" & GUICtrlRead($g_hFormatCombo) & "，最长边：" & _
        ((Int(GUICtrlRead($g_hScaleInput)) > 0) ? GUICtrlRead($g_hScaleInput) & "px" : "原始"), True)
    _RandomShowTip()

    $g_bRunning = True
    _SetBusy(True)
    _SetStatus("批量处理中...")

    Local $okCnt = 0, $failCnt = 0, $skipCnt = 0
    Local $hAllTimer = TimerInit()

    For $idx = 0 To $iTotal - 1
        If $g_bExitRequest Then ExitLoop

        Local $sIn = $aBatchList[$idx]
        If $sIn = "" Or Not FileExists($sIn) Then
            _LogWrite("[" & ($idx + 1) & "/" & $iTotal & "] ❌文件不存在：" & $sIn, True, $LOG_ERR)
            $failCnt += 1
            _IncBatchProgress()
            ContinueLoop
        EndIf

        Local $sOut = _BuildOutputPath($sIn)
        If FileExists($sOut) And $g_sConflictMode = "跳过" Then
            _LogWrite("[" & ($idx + 1) & "/" & $iTotal & "] ⏭已存在，跳过：" & _PathNameExt($sOut), True, $LOG_WARN)
            $skipCnt += 1
            _IncBatchProgress()
            ContinueLoop
        EndIf

        _SetStatus("批量处理中 " & ($idx + 1) & "/" & $iTotal & "：" & _PathNameExt($sIn))
        Local $hOne = TimerInit()
        Local $iExitCode = _RunPythonBackend($sIn, $sOut)
        Local $iMs = TimerDiff($hOne)

        Local $iFileSize = FileGetSize($sIn)
        If $iFileSize < 1 Then $iFileSize = 100000
        _UpdateTokenSpeed(Int($iFileSize / 1024))

        If FileExists($sOut) Then
            $okCnt += 1
            _StatsAdd(True, $sIn, $sOut, $iMs)
            _LogWrite("[" & ($idx + 1) & "/" & $iTotal & "] ✅" & _PathNameExt($sOut) & _
                "（" & _FormatDuration($iMs) & "）", True)
        Else
            $failCnt += 1
            _StatsAdd(False, $sIn, "", $iMs)
            _LogWrite("[" & ($idx + 1) & "/" & $iTotal & "] ❌处理失败，退出码=" & $iExitCode, True, $LOG_ERR)
        EndIf

        _SetSingleProgress(100)
        _IncBatchProgress()
        GUISetState()
    Next

    $g_bRunning = False
    $g_hRunPID = 0
    _SetBusy(False)

    Local $iTotalMs = TimerDiff($hAllTimer)
    _LogWrite("===== 📦批量抠图结束：成功 " & $okCnt & " / 失败 " & $failCnt & _
        " / 跳过 " & $skipCnt & "，总耗时 " & _FormatDuration($iTotalMs) & " =====", True)
    _RandomShowTip()
    _SetStatus("批量完成：成功" & $okCnt & "，失败" & $failCnt & "，跳过" & $skipCnt)

    If GUICtrlRead($g_hChkOpenAfter) = $GUI_CHECKED Then _OpenOutputDir()
    _PlayDoneSound($failCnt = 0)

    ; 长任务跑完给个汇总，省得去翻日志
    If $iTotal >= 5 Then
        MsgBox(64, "批量抠图完成", "总计 " & $iTotal & " 张" & @CRLF & "成功：" & $okCnt & @CRLF & _
            "失败：" & $failCnt & @CRLF & "跳过：" & $skipCnt & @CRLF & "总耗时：" & _
            _FormatDuration($iTotalMs) & @CRLF & "输出目录：" & $g_sLastOutDir)
    EndIf
EndFunc

;=====================================================================
;  统计
;=====================================================================

Func _StatsAdd($bOK, $sIn, $sOut, $iMs)
    If $bOK Then
        $g_iStatOK += 1
    Else
        $g_iStatFail += 1
    EndIf
    $g_iStatTotalMs += $iMs

    Local $iOutSize = 0
    If FileExists($sIn) Then $g_iStatBytesIn += FileGetSize($sIn)
    If $sOut <> "" And FileExists($sOut) Then
        $iOutSize = FileGetSize($sOut)
        $g_iStatBytesOut += $iOutSize
    EndIf

    Local $n = UBound($g_aJobName)
    ReDim $g_aJobName[$n + 1]
    ReDim $g_aJobStatus[$n + 1]
    ReDim $g_aJobMs[$n + 1]
    ReDim $g_aJobSize[$n + 1]
    $g_aJobName[$n] = _PathNameExt($sIn)
    $g_aJobStatus[$n] = ($bOK ? "成功" : "失败")
    $g_aJobMs[$n] = Round($iMs)
    $g_aJobSize[$n] = $iOutSize

    _RefreshStatLabels()
EndFunc

;  用统计计数刷新右侧标签（含平均耗时）
Func _RefreshStatLabels()
    Local $iTotal = $g_iStatOK + $g_iStatFail
    Local $fAvg = 0
    If $iTotal > 0 Then $fAvg = $g_iStatTotalMs / $iTotal

    GUICtrlSetData($g_hStatOK, String($g_iStatOK))
    GUICtrlSetData($g_hStatFail, String($g_iStatFail))
    GUICtrlSetData($g_hStatTime, _FormatDuration($g_iStatTotalMs))
    GUICtrlSetData($g_hStatAvg, _FormatDuration($fAvg))
EndFunc

;---------------------------------------------------------------------
;  导出报告
;  一份 CSV 逐条明细，一份 TXT 汇总，放在同一目录
;---------------------------------------------------------------------
Func _StatsExport()
    Local $iTotal = $g_iStatOK + $g_iStatFail
    If $iTotal = 0 Then
        MsgBox(48, "提示", "本次运行还没有处理记录。")
        Return
    EndIf

    Local $sDir = FileSelectFolder("选择报告保存目录", @DesktopDir, 1, "", $g_hGUI)
    If @error Then Return

    Local $sStamp = @YEAR & @MON & @MDAY & "_" & @HOUR & @MIN & @SEC
    Local $sCsv = $sDir & "\koutu_report_" & $sStamp & ".csv"
    Local $sTxt = $sDir & "\koutu_report_" & $sStamp & ".txt"

    ; CSV：逐条明细，用 Excel 打开就能对账
    Local $hCsv = FileOpen($sCsv, $FO_OVERWRITE + $FO_UTF8)
    If $hCsv <> -1 Then
        FileWriteLine($hCsv, "序号,文件名,结果,耗时(ms),输出大小(byte)")
        For $i = 0 To UBound($g_aJobName) - 1
            FileWriteLine($hCsv, ($i + 1) & ",""" & $g_aJobName[$i] & """," & $g_aJobStatus[$i] & "," & _
                $g_aJobMs[$i] & "," & $g_aJobSize[$i])
        Next
        FileClose($hCsv)
    EndIf

    ; TXT：一眼能看懂的汇总
    Local $aSum[8] = [ _
        "========== 一键抠图 处理报告 ==========", _
        "生成时间：" & _NowStamp(), _
        "程序版本：" & $VERSION & "    系统：" & @OSVersion & " " & @OSArch, _
        "处理总数：" & $iTotal & "    成功：" & $g_iStatOK & "    失败：" & $g_iStatFail, _
        "成功率：" & StringFormat("%.1f%%", ($g_iStatOK / $iTotal) * 100), _
        "总耗时：" & _FormatDuration($g_iStatTotalMs) & "    平均：" & _FormatDuration($g_iStatTotalMs / $iTotal), _
        "输入总体积：" & _FormatBytes($g_iStatBytesIn) & "    输出总体积：" & _FormatBytes($g_iStatBytesOut), _
        "明细见同名 CSV 文件。" ]
    Local $hTxt = FileOpen($sTxt, $FO_OVERWRITE + $FO_UTF8)
    If $hTxt <> -1 Then
        For $i = 0 To UBound($aSum) - 1
            FileWriteLine($hTxt, $aSum[$i])
        Next
        FileClose($hTxt)
    EndIf

    _LogWrite("✅报告已导出：" & $sTxt, True)
    If MsgBox(64 + 4, "导出完成", "报告已保存到：" & @CRLF & $sDir & @CRLF & @CRLF & "要打开目录看看吗？") = 6 Then ShellExecute("explorer.exe", '"' & $sDir & '"')
EndFunc

;=====================================================================
;  预检与环境体检
;=====================================================================
Func _Pair($bGood, $sGood, $sBad, $iBadLevel = 2)   ; 2 = $LOG_ERR
    If $bGood Then
        _LogWrite("  [√] " & $sGood, False)
        Return True
    EndIf
    _LogWrite("  [×] " & $sBad, False, $iBadLevel)
    Return False
EndFunc

;  处理前预检：每次任务前现检，失败项不会被上一次结果缓存
Func _PreflightCheck()
    _LogWrite("── 处理前预检 ──", True)
    Local $bOK = True

    If Not _Pair(FileExists($g_sBackendPy), "backend.py 已就位：" & $g_sBackendPy, "缺少 backend.py：" & $g_sBackendPy & "（执行时可浏览选择）") Then $bOK = False

    ; 解释器走界面里填的路径（可填 python 或 rembg.exe），留空才回落 PATH
    Local $sPy = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sPy = "" Then $sPy = "python"
    If StringInStr($sPy, " ") > 0 And StringLeft($sPy, 1) <> '"' Then $sPy = '"' & $sPy & '"'
    If Not _Pair(RunWait(@ComSpec & " /c " & $sPy & " --version", "", @SW_HIDE) = 0, "解释器可用", "解释器不可用，请检查路径") Then $bOK = False

    Local $sModel = StringStripWS(GUICtrlRead($g_hModelCombo), 3)
    _Pair(FileExists($g_sModelDir & "\" & $sModel & ".onnx"), "模型已缓存：" & $sModel, _
        "模型未缓存，首次运行会自动下载：" & $sModel, $LOG_WARN)

    ; 输入图读不出来、输出目录写不进去，是运行时最常见的两个坑
    Local $sIn = StringStripWS(GUICtrlRead($g_hInputEdit), 3)
    If $sIn <> "" Then
        Local $hTest = FileOpen($sIn, $FO_READ)
        If $hTest = -1 Then
            $bOK = False
            _LogWrite("  [×] 输入图片读不出来（被占用或无权限）", False, $LOG_ERR)
        Else
            FileClose($hTest)
        EndIf
    EndIf

    Local $sOutDir = $g_sLastOutDir
    If $sOutDir = "" Then $sOutDir = _PathDir($sIn)
    If $sOutDir <> "" Then
        DirCreate($sOutDir)
        Local $sProbe = $sOutDir & "\_koutu_write_test.tmp"
        Local $hW = FileOpen($sProbe, $FO_OVERWRITE)
        If $hW = -1 Then
            $bOK = False
            _LogWrite("  [×] 输出目录不可写：" & $sOutDir, False, $LOG_ERR)
        Else
            FileClose($hW)
            FileDelete($sProbe)
            Local $iFreeMB = DriveSpaceFree(StringLeft($sOutDir, 2))
            If $iFreeMB > 0 And $iFreeMB < 50 Then
                $bOK = False
                _LogWrite("  [×] 磁盘剩余不足 50MB：" & Round($iFreeMB) & "MB", False, $LOG_ERR)
            Else
                _LogWrite("  [√] 输出目录可写，剩余 " & Round($iFreeMB) & " MB", False)
            EndIf
        EndIf
    EndIf

    If $bOK Then
        _LogWrite("预检通过，开始处理。", True)
    Else
        _LogWrite("预检未通过，请先处理上面标 [×] 的项。", True, $LOG_ERR)
    EndIf
    Return $bOK
EndFunc

;=====================================================================
;  环境体检
;  比预检更全：版本、模型清单、目录权限，结果写日志
;=====================================================================
Func _EnvCheck()
    _LogWrite("══════════ 环境体检 ══════════", True)
    Local $iBad = 0
    _LogWrite("【程序】" & $VERSION & " / " & @OSVersion & " " & @OSArch & " / 编译版：" & (@Compiled ? "是" : "否"), True)

    ; 版本号先写进文件再读回来，比读管道稳；解释器走界面填的路径（与后端调用同一入口）
    Local $sTmp = $g_sTempDir & "\env_py.txt"
    Local $sPy = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sPy = "" Then $sPy = "python"
    If StringInStr($sPy, " ") > 0 And StringLeft($sPy, 1) <> '"' Then $sPy = '"' & $sPy & '"'
    Local $sVer = _ProbeVer($sPy & " --version", $sTmp)
    If $sVer = "" Then
        $iBad += 1
        _LogWrite("  [×] python 未找到，请检查 PATH", False, $LOG_ERR)
    Else
        _LogWrite("  [√] " & $sVer, False)
    EndIf

    Local $sRembg = StringStripWS(GUICtrlRead($g_hRembgEdit), 3)
    If $sRembg = "" Then $sRembg = "rembg"
    $sVer = _ProbeVer($sRembg & " --version", $sTmp)
    If $sVer = "" Then
        $iBad += 1
        _LogWrite("  [×] rembg 不可用，请 pip install ""rembg[cpu,cli]""", False, $LOG_ERR)
    Else
        _LogWrite("  [√] " & $sVer, False)
    EndIf

    If Not _Pair(FileExists($g_sBackendPy), "backend.py：" & _FormatBytes(FileGetSize($g_sBackendPy)), _
        "backend.py 缺失：" & $g_sBackendPy & "（可在执行时浏览选择）") Then $iBad += 1

    Local $iModels = 0, $hFind = FileFindFirstFile($g_sModelDir & "\*.onnx")
    If $hFind <> -1 Then
        While FileFindNextFile($hFind) <> ""
            $iModels += 1
        WEnd
        FileClose($hFind)
    EndIf
    _LogWrite("【模型】" & $g_sModelDir & "，共 " & $iModels & " 个", True)

    Local $aDirs[3] = [$g_sConfigDir, $g_sTempDir, $g_sLogDir]
    For $i = 0 To 2
        DirCreate($aDirs[$i])
        Local $hT = FileOpen($aDirs[$i] & "\_t.tmp", $FO_OVERWRITE)
        If $hT = -1 Then
            $iBad += 1
            _LogWrite("  [×] 不可写：" & $aDirs[$i], False, $LOG_ERR)
        Else
            FileClose($hT)
            FileDelete($aDirs[$i] & "\_t.tmp")
            _LogWrite("  [√] " & $aDirs[$i], False)
        EndIf
    Next
    _LogWrite("  GDIPlus：" & ($g_bGDIPlusInit ? "正常" : "异常"), False)
    _LogWrite("══════════ 体检结束，问题项 " & $iBad & " 个 ══════════", True, ($iBad > 0 ? $LOG_WARN : $LOG_INFO))

    If $iBad = 0 Then
        MsgBox(64, "环境体检", "全部检查通过，可以放心开工。详细结果见运行日志。")
    Else
        MsgBox(48, "环境体检", "发现 " & $iBad & " 个问题项，请查看日志中标 [×] 的条目。")
    EndIf
EndFunc

; 把 "xxx --version" 的输出落到临时文件再读，返回去掉首尾空白的版本串
Func _ProbeVer($sCmd, $sTmp)
    DirCreate($g_sTempDir)
    FileDelete($sTmp)
    RunWait(@ComSpec & " /c " & $sCmd & " > """ & $sTmp & """ 2>&1", "", @SW_HIDE)
    Local $sOut = StringStripWS(FileRead($sTmp), 3)
    FileDelete($sTmp)
    Return $sOut
EndFunc

;---------------------------------------------------------------------
;  清理临时文件
;---------------------------------------------------------------------
; 只清理上一轮生成的预览/对比临时图，避免在临时目录里堆积
Func _DropOldTempPreview()
    If $g_sLastPreviewTmp <> "" Then FileDelete($g_sLastPreviewTmp)
    $g_sLastPreviewTmp = ""
EndFunc

Func _DropOldTempCompare()
    If $g_sLastCmpTmp <> "" Then FileDelete($g_sLastCmpTmp)
    $g_sLastCmpTmp = ""
EndFunc

Func _ClearTempFiles()
    If Not FileExists($g_sTempDir) Then
        _LogWrite("临时目录不存在，无需清理。", True)
        Return
    EndIf

    Local $iFreed = 0, $iCount = 0
    Local $hFind = FileFindFirstFile($g_sTempDir & "\*.*")
    If $hFind <> -1 Then
        While 1
            Local $sF = FileFindNextFile($hFind)
            If @error Then ExitLoop
            If @extended = 1 Then ContinueLoop
            Local $sFull = $g_sTempDir & "\" & $sF
            $iFreed += FileGetSize($sFull)
            If FileDelete($sFull) Then $iCount += 1
        WEnd
        FileClose($hFind)
    EndIf

    _LogWrite("✅已清理临时文件 " & $iCount & " 个，释放 " & _FormatBytes($iFreed), True)
    _SetStatus("临时文件已清理")
EndFunc

;=====================================================================
;  打开目录 / 文件
;=====================================================================
Func _OpenOutputDir()
    Local $sOut = StringStripWS(GUICtrlRead($g_hOutputEdit), 3)
    If $sOut = "" Then
        If $g_sLastOutDir <> "" And FileExists($g_sLastOutDir) Then
            ShellExecute("explorer.exe", '"' & $g_sLastOutDir & '"')
            Return
        EndIf
        _LogWrite("⚠ 输出路径为空，请先选择输入图片。", True, $LOG_WARN)
        Return
    EndIf

    Local $sDir = _PathDir($sOut)
    If $sDir = "" Then $sDir = @ScriptDir
    If FileExists($sDir) Then
        ShellExecute("explorer.exe", '"' & $sDir & '"')
    Else
        _LogWrite("⚠ 输出目录不存在: " & $sDir, True, $LOG_WARN)
    EndIf
EndFunc

;  用系统默认程序打开输出图
Func _OpenOutputImage()
    Local $sOut = StringStripWS(GUICtrlRead($g_hOutputEdit), 3)
    If $sOut <> "" And FileExists($sOut) Then
        ShellExecute($sOut)
    Else
        _LogWrite("⚠ 输出图片还不存在，请先执行抠图。", True, $LOG_WARN)
    EndIf
EndFunc

;  打开配置目录
Func _OpenConfigDir()
    DirCreate($g_sConfigDir)
    ShellExecute("explorer.exe", '"' & $g_sConfigDir & '"')
EndFunc

;  把输入路径复制到剪贴板
Func _CopyInputPath()
    Local $sIn = StringStripWS(GUICtrlRead($g_hInputEdit), 3)
    If $sIn = "" Then
        _LogWrite("输入路径是空的。", True, $LOG_WARN)
        Return
    EndIf
    ClipPut($sIn)
    _LogWrite("已复制输入路径到剪贴板。", True)
EndFunc

;---------------------------------------------------------------------
;  完成提示音
;---------------------------------------------------------------------
Func _PlayDoneSound($bOK)
    If GUICtrlRead($g_hChkSound) <> $GUI_CHECKED Then Return
    Local $sWav = @WindowsDir & "\Media\Windows Ding.wav"
    If Not $bOK Then $sWav = @WindowsDir & "\Media\Windows Critical Stop.wav"
    If FileExists($sWav) Then
        SoundPlay($sWav)
    Else
        Beep(880, 120)
    EndIf
EndFunc

; 窗口图标：程序目录放了 koutu.ico 就用它
Func _ApplyWindowIcon()
    Local $sIco = @ScriptDir & "\koutu.ico"
    If FileExists($sIco) Then GUISetIcon($sIco, -1, $g_hGUI)
EndFunc

;=====================================================================
;  弹窗
;  关于 / 使用说明 / 快捷键 / 命令行帮助
;=====================================================================
Func _ModalBegin()
    GUISetState(@SW_DISABLE, $g_hGUI)
EndFunc

;  关掉子窗口，切回主窗口并解禁
Func _ModalEnd($hWnd)
    GUIDelete($hWnd)
    GUISwitch($g_hGUI)
    GUISetState(@SW_ENABLE, $g_hGUI)
    WinActivate($g_hGUI)
EndFunc

;  关于窗口
Func _ShowAbout()
    Local $sMsg = $APP_NAME & "  " & $VERSION & @CRLF & @CRLF & _
        "把 rembg 包成傻瓜界面的小工具：单张/批量抠图、模型切换、Alpha 抠边、预设方案、" & @CRLF & _
        "输出格式与尺寸控制、最近打开、托盘驻留、处理报告导出。" & @CRLF & @CRLF & _
        "后端依赖：Python + rembg（本程序只负责界面与调度）" & @CRLF & _
        "配置文件：%APPDATA%\KoutuTool\config.ini" & @CRLF & "模型目录：%USERPROFILE%\.u2net" & @CRLF & @CRLF & _
        "Copyright (C) 2026  ·  保持热爱，继续抠图"
    MsgBox(64, "关于 " & $APP_NAME, $sMsg)
EndFunc

;  使用说明窗口
Func _ShowHelp()
    _ModalBegin()
    Local $hGUI = GUICreate("使用说明 - " & $APP_NAME, 700, 580, -1, -1, $WS_CAPTION, -1, $g_hGUI)
    GUISetFont(9, 400, 0, "Microsoft YaHei")
    GUISwitch($hGUI)

    Local $sText = "【一、先决条件】" & @CRLF & _
        "1. 装了 Python 3.8 以上，命令行能执行 python --version；2. 安装抠图引擎：pip install ""rembg[cpu,cli]""；" & @CRLF & _
        "3. backend.py 必须和本程序放在同一个目录；4. 首次使用某个模型会自动下载，几十到两百 MB。" & @CRLF & @CRLF & _
        "【二、单张抠图】选图或拖图进窗口 → 确认输出路径 → F5，跑完预览和对比图自动刷新。" & @CRLF & @CRLF & _
        "【三、批量抠图】" & @CRLF & _
        "1. 【添加图片】支持 Ctrl 多选，也可以一次拖多个文件（或文件夹）进窗口；" & @CRLF & _
        "2. 多选后可用【移除选中】【上移】【下移】整理顺序；3. 【导入清单】读 txt（每行一个路径），【导出清单】反着存一份；" & @CRLF & _
        "4. 批量全程可点关闭按钮中止，已处理完的文件不会丢。" & @CRLF & @CRLF & _
        "【四、参数怎么调】" & @CRLF & _
        "· 模型：人像 birefnet-portrait，商品 isnet-general-use，动漫 isnet-anime；" & @CRLF & _
        "· Alpha 抠边：头发丝、毛绒、纱料必开，纯色背景可以关掉换速度；" & @CRLF & _
        "· 前景阈值越大保留越多（抠不干净往上加），背景阈值越小抠得越狠（边缘缺肉往上加）。" & @CRLF & @CRLF & _
        "【五、输出设置】PNG 保留透明，JPEG 体积小但透明区填白；最长边填 0 保持原图，填 2000 等比缩小；" & @CRLF & _
        "重名策略：覆盖 / 自动编号（xxx_1.png）/ 跳过。" & @CRLF & @CRLF & _
        "【六、最近打开与托盘】" & @CRLF & _
        "· 【文件 → 最近打开】记忆最近 8 张图，点一下直接载入，可一键清除；" & @CRLF & _
        "· 勾选【最小化到托盘】后点最小化按钮，窗口收进托盘，双击图标或右键菜单还原。" & @CRLF & @CRLF & _
        "【七、出问题先做什么】" & @CRLF & _
        "1. 点【环境体检】看日志里标 [×] 的项；2. 点【诊断】确认 rembg 版本；3. 还不清楚就导出运行日志，连同截图一起发维护的人。"

    GUICtrlCreateEdit($sText, 18, 16, 664, 486, BitOR($ES_READONLY, $WS_VSCROLL, $ES_MULTILINE))
    GUICtrlSetFont(-1, 9, 400, 0, "Microsoft YaHei")
    Local $hOK = GUICtrlCreateButton("关闭", 300, 516, 100, 32)
    GUISetState(@SW_SHOW, $hGUI)

    While 1
        Local $m = GUIGetMsg()
        If $m = $GUI_EVENT_CLOSE Or $m = $hOK Then ExitLoop
    WEnd
    _ModalEnd($hGUI)
EndFunc

;  快捷键一览窗口
Func _ShowShortcuts()
    Local $sMsg = "Ctrl + O    打开图片" & @CRLF & _
        "F5          单张抠图" & @CRLF & _
        "Ctrl + B    开始批量抠图" & @CRLF & _
        "Ctrl + D    并排对比" & @CRLF & _
        "Ctrl + L    清空日志" & @CRLF & _
        "Ctrl + S    导出日志" & @CRLF & _
        "Ctrl + E    环境体检" & @CRLF & _
        "F1          使用说明" & @CRLF & _
        "Alt + F4    退出" & @CRLF & @CRLF & _
        "快捷键只在窗口激活时生效，不会抢别的程序的键。"
    MsgBox(64, "快捷键一览", $sMsg)
EndFunc

;  命令行参数说明窗口
Func _ShowCommandHelp()
    MsgBox(64, "命令行用法", _
        "KoutuTool.exe /in ""D:\pics\a.jpg"" /out ""D:\out"" /model isnet-anime /silent" & @CRLF & @CRLF & _
        "/in 输入图  /list 清单txt  /out 输出目录  /model 模型" & @CRLF & _
        "/alpha 1|0  /fore 0-255  /back 0-255  /format PNG|JPEG  /scale 最长边" & @CRLF & _
        "/silent 跑完自动退出（0 成功 / 1 有失败 / 2 参数不全）" & @CRLF & @CRLF & _
        "批处理循环：for %%f in (*.jpg) do KoutuTool.exe /in ""%%f"" /out ""out"" /silent")
EndFunc

;=====================================================================
;  命令行解析
;  带参数启动时先套用参数；命中 /silent 就直接跑完退出，用于被别的
;  程序或批处理调度
;=====================================================================
Func _ParseCommandLine()
    If $CmdLine[0] = 0 Then Return

    Local $sIn = "", $sOut = "", $sList = "", $sModel = "", $sFormat = "", $sAlpha = ""
    Local $iFore = -1, $iBack = -1, $iScale = -1, $bSilent = False

    ; 键值成对扫参数，键统一转小写；带值的键吃掉下一个参数，避免值被当成键
    Local $i = 1
    While $i <= $CmdLine[0]
        Local $sKey = StringLower(StringStripWS($CmdLine[$i], 3))
        Local $sVal = ""
        If $i < $CmdLine[0] Then $sVal = StringStripWS($CmdLine[$i + 1], 3)

        Switch $sKey
            Case "/in"
                $sIn = $sVal
                $i += 2
            Case "/out"
                $sOut = $sVal
                $i += 2
            Case "/list"
                $sList = $sVal
                $i += 2
            Case "/model"
                $sModel = $sVal
                $i += 2
            Case "/alpha"
                $sAlpha = $sVal
                $i += 2
            Case "/fore"
                $iFore = Int($sVal)
                $i += 2
            Case "/back"
                $iBack = Int($sVal)
                $i += 2
            Case "/format"
                $sFormat = StringUpper($sVal)
                $i += 2
            Case "/scale"
                $iScale = Int($sVal)
                $i += 2
            Case "/silent"
                $bSilent = True
                $i += 1
            Case Else
                $i += 1
        EndSwitch
    WEnd

    ; 把参数写回界面，后续流程完全复用界面那一套逻辑
    If $sOut <> "" Then
        If StringRight($sOut, 1) = "\" Then $sOut = StringLeft($sOut, StringLen($sOut) - 1)
        DirCreate($sOut)
        $g_sLastOutDir = $sOut
        GUICtrlSetData($g_hOutputEdit, $sOut & "\")
    EndIf
    If $sModel <> "" Then GUICtrlSetData($g_hModelCombo, $sModel)
    If $sAlpha <> "" Then GUICtrlSetState($g_hChkAlphaMatting, ($sAlpha = "1") ? $GUI_CHECKED : $GUI_UNCHECKED)
    If $iFore >= 0 And $iFore <= 255 Then GUICtrlSetData($g_hForeInput, String($iFore))
    If $iBack >= 0 And $iBack <= 255 Then GUICtrlSetData($g_hBackInput, String($iBack))
    If $sFormat = "PNG" Or $sFormat = "JPEG" Then GUICtrlSetData($g_hFormatCombo, $sFormat)
    If $iScale > 0 Then GUICtrlSetData($g_hScaleInput, String($iScale))

    If $sList <> "" Then
        Local $hFile = FileOpen($sList, $FO_READ)
        Local $aPaths[0]
        If $hFile <> -1 Then
            While 1
                Local $sLine = StringStripWS(FileReadLine($hFile), 3)
                If @error Then ExitLoop
                If $sLine = "" Or StringLeft($sLine, 1) = ";" Then ContinueLoop
                Local $n = UBound($aPaths)
                ReDim $aPaths[$n + 1]
                $aPaths[$n] = $sLine
            WEnd
            FileClose($hFile)
        EndIf
        If UBound($aPaths) > 0 Then _BatchAddPaths($aPaths)
    EndIf

    If $sIn <> "" Then
        GUICtrlSetData($g_hInputEdit, $sIn)
        _OnInputChanged($sIn)
    EndIf
    _LogWrite("命令行模式已套用参数（" & $CmdLine[0] & " 项）。", True)

    If Not $bSilent Then Return

    ; 静默：跑完即退，0 成功 / 1 有失败 / 2 参数不全
    _LogWrite("静默模式启动，处理完成后自动退出。", True)
    GUISetState(@SW_HIDE, $g_hGUI)
    If UBound($aBatchList) > 0 Then
        _BatchStartProcess()
        Exit ($g_iStatFail > 0 ? 1 : 0)
    ElseIf $sIn <> "" Then
        OnExecute()
        Exit ($g_iStatFail > 0 ? 1 : 0)
    EndIf
    _LogWrite("❌ 静默模式缺少 /in 或 /list 参数。", True, $LOG_ERR)
    Exit 2
EndFunc

;=====================================================================
;  小工具函数
;=====================================================================
Func _PathDir($sPath)
    Local $iPos = StringInStr($sPath, "\", 0, -1)
    If $iPos <= 1 Then Return ""
    Return StringLeft($sPath, $iPos - 1)
EndFunc

;  取主文件名（去掉扩展名）
Func _PathName($sPath)
    Local $sFile = _PathNameExt($sPath)
    Local $iDot = StringInStr($sFile, ".", 0, -1)
    If $iDot > 1 Then Return StringLeft($sFile, $iDot - 1)
    Return $sFile
EndFunc

;  取文件名（含扩展名）
Func _PathNameExt($sPath)
    Local $iPos = StringInStr($sPath, "\", 0, -1)
    If $iPos = 0 Then Return $sPath
    Return StringMid($sPath, $iPos + 1)
EndFunc

;  取扩展名（含点，可能为空）
Func _PathExt($sPath)
    Local $sFile = _PathNameExt($sPath)
    Local $iDot = StringInStr($sFile, ".", 0, -1)
    If $iDot = 0 Then Return ""
    Return StringMid($sFile, $iDot)
EndFunc

;  按扩展名判断是不是能处理的图片
Func _IsImageFile($sPath)
    Local $sExt = StringLower(_PathExt($sPath))
    If StringInStr(".png.jpg.jpeg.bmp.webp.tif.tiff", $sExt) = 0 Then Return False
    If Not FileExists($sPath) Then Return False
    Return True
EndFunc

;  字节数转 KB / MB / GB
Func _FormatBytes($iBytes)
    If $iBytes < 1024 Then Return $iBytes & " B"
    If $iBytes < 1024 * 1024 Then Return StringFormat("%.1f KB", $iBytes / 1024)
    If $iBytes < 1024 * 1024 * 1024 Then Return StringFormat("%.2f MB", $iBytes / 1024 / 1024)
    Return StringFormat("%.2f GB", $iBytes / 1024 / 1024 / 1024)
EndFunc

;  毫秒转成秒或分，用于统计里的平均耗时
Func _FormatDuration($iMs)
    If $iMs < 1000 Then Return StringFormat("%.0f ms", $iMs)
    If $iMs < 60000 Then Return StringFormat("%.1f s", $iMs / 1000)
    Local $iMin = Int($iMs / 60000)
    Local $iSec = Int(($iMs - $iMin * 60000) / 1000)
    Return $iMin & " 分 " & $iSec & " 秒"
EndFunc

;  当前时间戳 yyyyMMdd_HHmmss，给文件名用
Func _NowStamp()
    Return @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC
EndFunc

;  按下标删数组元素并原地收缩
Func _ArrayRemoveAt(ByRef $aArr, $iIdx)
    Local $n = UBound($aArr)
    If $iIdx < 0 Or $iIdx >= $n Then Return
    For $i = $iIdx To $n - 2
        $aArr[$i] = $aArr[$i + 1]
    Next
    ReDim $aArr[$n - 1]
EndFunc

;=====================================================================
;  最近打开
;  最多记 8 条，去重后新记录排最前，菜单项每次变化后整体重建
;=====================================================================
Func _MRU_Load()
    ReDim $g_aMRU[0]
    For $i = 1 To 8
        Local $sF = IniRead($g_sConfigFile, "recent", "f" & $i, "")
        If $sF = "" Or Not FileExists($sF) Then ContinueLoop
        Local $n = UBound($g_aMRU)
        ReDim $g_aMRU[$n + 1]
        $g_aMRU[$n] = $sF
    Next
    _MRU_Rebuild()
EndFunc

;  把最近打开的 8 条写进 ini 的 [recent]
Func _MRU_Save()
    For $i = 1 To 8
        IniWrite($g_sConfigFile, "recent", "f" & $i, ($i <= UBound($g_aMRU)) ? $g_aMRU[$i - 1] : "")
    Next
EndFunc

;  新路径插到最前，已存在的先删掉，最多留 8 条
Func _MRU_Add($sPath)
    If $sPath = "" Or Not FileExists($sPath) Then Return
    For $i = UBound($g_aMRU) - 1 To 0 Step -1
        If $g_aMRU[$i] = $sPath Then _ArrayRemoveAt($g_aMRU, $i)
    Next

    Local $aNew[1] = [$sPath]
    For $i = 0 To UBound($g_aMRU) - 1
        If UBound($aNew) >= 8 Then ExitLoop
        ReDim $aNew[UBound($aNew) + 1]
        $aNew[UBound($aNew) - 1] = $g_aMRU[$i]
    Next
    $g_aMRU = $aNew
    _MRU_Save()
    _MRU_Rebuild()
EndFunc

;  按数组重建「最近打开」菜单项
Func _MRU_Rebuild()
    For $i = 0 To UBound($g_aMRUItems) - 1
        GUICtrlDelete($g_aMRUItems[$i])
    Next
    ReDim $g_aMRUItems[0]
    If $g_hMenuMRUClear <> 0 Then GUICtrlDelete($g_hMenuMRUClear)
    If $g_hMenuMRUSep <> 0 Then GUICtrlDelete($g_hMenuMRUSep)
    If $g_hMenuMRUNone <> 0 Then GUICtrlDelete($g_hMenuMRUNone)

    If UBound($g_aMRU) = 0 Then
        $g_hMenuMRUNone = GUICtrlCreateMenuItem("（暂无记录）", $g_hMenuMRU)
        GUICtrlSetState($g_hMenuMRUNone, $GUI_DISABLE)
    Else
        For $i = 0 To UBound($g_aMRU) - 1
            Local $n = UBound($g_aMRUItems)
            ReDim $g_aMRUItems[$n + 1]
            $g_aMRUItems[$n] = GUICtrlCreateMenuItem("&" & ($i + 1) & "  " & _PathNameExt($g_aMRU[$i]), $g_hMenuMRU)
            GUICtrlSetTip($g_aMRUItems[$n], $g_aMRU[$i])
        Next
    EndIf

    $g_hMenuMRUSep = GUICtrlCreateMenuItem("", $g_hMenuMRU)
    $g_hMenuMRUClear = GUICtrlCreateMenuItem("清除最近记录", $g_hMenuMRU)
    GUICtrlSetState($g_hMenuMRUClear, (UBound($g_aMRU) > 0) ? $GUI_ENABLE : $GUI_DISABLE)
EndFunc

;  清空记录、落盘、重建菜单
Func _MRU_Clear()
    ReDim $g_aMRU[0]
    _MRU_Save()
    _MRU_Rebuild()
    _LogWrite("已清除最近打开记录。", True)
EndFunc

;  菜单被点时反查是第几条，载入对应文件
Func _MRU_Click($iCtrlId)
    For $i = 0 To UBound($g_aMRUItems) - 1
        If $g_aMRUItems[$i] = $iCtrlId And $i < UBound($g_aMRU) Then
            Local $sPath = $g_aMRU[$i]
            GUICtrlSetData($g_hInputEdit, $sPath)
            _OnInputChanged($sPath)
            _LogWrite("从最近打开载入: " & _PathNameExt($sPath), True)
            Return
        EndIf
    Next
EndFunc

;=====================================================================
;  系统托盘
;  关掉默认的 Pause/Exit 项，保留双击还原；最小化时按勾选决定是否收进托盘
;=====================================================================
Func _TrayInit()
    Opt("TrayMenuMode", 1)
    TraySetToolTip($APP_TITLE)
    Local $sIco = @ScriptDir & "\koutu.ico"
    If FileExists($sIco) Then
        TraySetIcon($sIco)
    Else
        TraySetIcon(@SystemDir & "\shell32.dll", 44)
    EndIf

    $g_hTrayShow = TrayCreateItem("显示主窗口")
    $g_hTrayOut = TrayCreateItem("打开输出目录")
    TrayCreateItem("")
    $g_hTrayExit = TrayCreateItem("退出 " & $APP_NAME)
EndFunc

;  隐藏主窗口并弹一条托盘气泡
Func _HideToTray()
    GUISetState(@SW_HIDE, $g_hGUI)
    _LogWrite("已收进托盘，双击图标或右键菜单可还原。", True)
    TrayTip($APP_NAME, "窗口已最小化到托盘。", 3000)
EndFunc

;  从托盘还原窗口并激活
Func _TrayShow()
    GUISetState(@SW_SHOW, $g_hGUI)
    GUISetState(@SW_RESTORE, $g_hGUI)
    WinActivate($g_hGUI)
EndFunc

;=====================================================================
;  脚本结束
;=====================================================================
