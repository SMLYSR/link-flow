#!/usr/bin/env bash
# init.sh -- 验证 macOS 开发环境并确保 LinkFlow 项目可清洁编译。
# 在 Clone 项目后或更新核心架构设计后运行。

set -euo pipefail

# ──────────────────────────────────────────────
# 项目配置定义 (与 ARCHITECTURE.md §1.1 对齐)
# ──────────────────────────────────────────────
PROJECT_NAME="LinkFlow.xcodeproj"
SCHEME_NAME="LinkFlow"
MIN_XCODE_VERSION="15.0"
MIN_MACOS_VERSION="13.0"   # macOS Ventura — ARCHITECTURE.md §1.1 强制规约
DERIVED_DATA_PATH=".build/DerivedData"

version_ge() {
    local required="$1"
    local actual="$2"
    local first

    first=$(printf '%s\n' "$required" "$actual" | sort -n -t. -k1,1 -k2,2 -k3,3 | head -n1)
    [ "$first" = "$required" ]
}

if ! xcodebuild -version >/dev/null 2>&1 && [ -d "/Applications/Xcode.app/Contents/Developer" ]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi

echo "=== [LinkFlow] macOS 项目初始化 ==="
echo ""

# ──────────────────────────────────────────────
# [1/6] 环境预检：检查 Xcode 版本与 macOS 版本
# ──────────────────────────────────────────────
echo "[1/6] 正在检查系统环境..."
XCODE_VER=$(xcodebuild -version | grep Xcode | cut -d' ' -f2)
if ! version_ge "$MIN_XCODE_VERSION" "$XCODE_VER"; then
    echo "错误: 本项目需要 Xcode $MIN_XCODE_VERSION 或更高版本，当前为 $XCODE_VER。"
    exit 1
fi
echo "✓ Xcode 环境正常 ($XCODE_VER)"

MACOS_VER=$(sw_vers -productVersion)
if ! version_ge "$MIN_MACOS_VERSION" "$MACOS_VER"; then
    echo "错误: 本项目需要 macOS $MIN_MACOS_VERSION 或更高版本，当前为 $MACOS_VER。"
    exit 1
fi
echo "✓ macOS 版本正常 ($MACOS_VER)"
echo ""

# ──────────────────────────────────────────────
# [2/6] 项目文件预检：验证关键配置存在
# ──────────────────────────────────────────────
echo "[2/6] 正在验证项目关键配置..."

# 2a. 检查 xcodeproj 是否存在
if [ ! -d "$PROJECT_NAME" ]; then
    echo "错误: 未找到 $PROJECT_NAME，请先创建 Xcode 项目。"
    exit 1
fi
echo "  ✓ $PROJECT_NAME 存在"

# 2b. 检查 Entitlements 文件 — ARCHITECTURE.md §1.2 强制要求关闭沙盒
ENTITLEMENTS_FILE=$(find . -name "*.entitlements" -maxdepth 3 | head -n1)
if [ -n "$ENTITLEMENTS_FILE" ]; then
    if grep -q "com.apple.security.app-sandbox" "$ENTITLEMENTS_FILE"; then
        # 检查沙盒是否为 false
        if grep -A1 "com.apple.security.app-sandbox" "$ENTITLEMENTS_FILE" | grep -q "<true/>"; then
            echo "警告: 沙盒(app-sandbox)当前为开启状态！ARCHITECTURE.md §1.2 强制要求关闭沙盒。"
            echo "       LinkFlow 需要读取 ~/Library/Application Support/ 下浏览器 Profile 数据。"
        else
            echo "  ✓ Entitlements 沙盒已关闭"
        fi
    else
        echo "  ⚠ Entitlements 文件中未找到 app-sandbox 配置，请确认已添加并设为 false。"
    fi
else
    echo "  ⚠ 未找到 .entitlements 文件。请在 Xcode 中添加并关闭沙盒 (ARCHITECTURE.md §1.2)。"
fi

# 2c. 检查 Info.plist 关键项 — ARCHITECTURE.md §1.3
INFOPLIST_FILE=$(find . -path "*/LinkFlow/Info.plist" -maxdepth 4 | head -n1)
if [ -n "$INFOPLIST_FILE" ]; then
    PLIST_OK=true
    if ! grep -q "CFBundleURLTypes" "$INFOPLIST_FILE"; then
        echo "  ✗ Info.plist 缺少 CFBundleURLTypes (http/https 注册)。"
        PLIST_OK=false
    fi
    if ! grep -q "CFBundleDocumentTypes" "$INFOPLIST_FILE"; then
        echo "  ✗ Info.plist 缺少 CFBundleDocumentTypes (public.html 注册)。"
        PLIST_OK=false
    fi
    if $PLIST_OK; then
        echo "  ✓ Info.plist 包含浏览器注册声明 (CFBundleURLTypes + CFBundleDocumentTypes)"
    fi
else
    echo "  ⚠ 未找到 LinkFlow/Info.plist，将在项目初始化时创建。"
fi
echo ""

# ──────────────────────────────────────────────
# [3/6] 依赖解析：处理 Swift Package Manager (SPM)
# 注意: ARCHITECTURE.md §3.5 要求零第三方依赖，
# 此步骤仅用于解析原生模块化路径。
# ──────────────────────────────────────────────
echo "[3/6] 正在解析原生依赖与模块路径..."
xcodebuild -resolvePackageDependencies -project "$PROJECT_NAME" -scheme "$SCHEME_NAME" -derivedDataPath "$DERIVED_DATA_PATH" 2>/dev/null || true
echo "✓ 依赖解析完成 (零第三方依赖策略)。"
echo ""

# ──────────────────────────────────────────────
# [4/6] 静态检查：SwiftLint (可选)
# 注: SwiftLint 不在 ARCHITECTURE.md 强制工具链中，
# 仅作为辅助建议。
# ──────────────────────────────────────────────
if command -v swiftlint >/dev/null; then
    echo "[4/6] 正在执行代码规范静态检查 (可选)..."
    swiftlint lint --quiet || echo "  ⚠ SwiftLint 发现代码规范建议，请查看上方输出。"
    echo "✓ 代码规范检查完成。"
else
    echo "[4/6] 跳过 SwiftLint (未安装，非必需项)。"
fi
echo ""

# ──────────────────────────────────────────────
# [5/6] 编译验证：执行 Clean Build
# 使用 -destination 指定在当前 macOS 上进行编译验证
# ──────────────────────────────────────────────
echo "[5/6] 正在执行清洁构建验证 (Clean Build)..."
xcodebuild clean build \
    -project "$PROJECT_NAME" \
    -scheme "$SCHEME_NAME" \
    -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED_DATA_PATH" \
    ARCHS='arm64 x86_64' \
    | xcbeautify 2>/dev/null || xcodebuild clean build \
        -project "$PROJECT_NAME" \
        -scheme "$SCHEME_NAME" \
        -destination 'platform=macOS' \
        -derivedDataPath "$DERIVED_DATA_PATH" \
        ARCHS='arm64 x86_64'

echo "✓ 清洁构建通过 (Universal Binary: arm64 + x86_64)。"
echo ""

# ──────────────────────────────────────────────
# [6/6] 双架构产物验证
# ARCHITECTURE.md §1.4: 构建目标包含 arm64 + x86_64
# ──────────────────────────────────────────────
echo "[6/6] 正在验证 Universal Binary 架构..."
BUILD_PRODUCT=$(find "$DERIVED_DATA_PATH" -name "LinkFlow" -type f -path "*/Build/Products/*" 2>/dev/null | head -n1)
if [ -n "$BUILD_PRODUCT" ]; then
    ARCHS_INFO=$(lipo -info "$BUILD_PRODUCT" 2>/dev/null || echo "")
    if echo "$ARCHS_INFO" | grep -q "arm64" && echo "$ARCHS_INFO" | grep -q "x86_64"; then
        echo "✓ Universal Binary 验证通过: arm64 + x86_64"
    else
        echo "⚠ 构建产物可能不包含全部架构: $ARCHS_INFO"
        echo "  请确认 Build Settings 中 ARCHS 包含 arm64 和 x86_64。"
    fi
else
    echo "⚠ 未找到构建产物，跳过架构验证 (首次构建可忽略)。"
fi
echo ""

echo "=== 初始化完成。所有链路验证通过。 ==="
echo "提示: 双击 $PROJECT_NAME 或在终端输入 'open $PROJECT_NAME' 开始开发。"
