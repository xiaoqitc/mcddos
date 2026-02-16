@echo off
REM ============================================================================
REM UDP 测试工具打包为 EXE 脚本
REM 需要先安装 pyinstaller: pip install pyinstaller
REM ============================================================================

echo ============================================================
echo UDP 测试工具打包为 EXE
echo ============================================================
echo.

REM 检查 Python 是否安装
python --version >nul 2>&1
if errorlevel 1 (
    echo [ERROR] 未检测到 Python，请先安装 Python
    pause
    exit /b 1
)

echo [INFO] 检测到 Python 环境
python --version
echo.

REM 检查是否安装了 pyinstaller
echo [INFO] 检查 pyinstaller...
pip show pyinstaller >nul 2>&1
if errorlevel 1 (
    echo [WARNING] 未检测到 pyinstaller，正在安装...
    pip install pyinstaller
    if errorlevel 1 (
        echo [ERROR] pyinstaller 安装失败
        pause
        exit /b 1
    )
) else (
    echo [SUCCESS] pyinstaller 已安装
)
echo.

REM 开始打包
echo [INFO] 开始打包 UDP 测试工具...
echo.

pyinstaller --onefile ^
    --windowed ^
    --name "UDP网络性能测试工具" ^
    --icon=NONE ^
    --add-data "udp_stress_test_gui.py;." ^
    udp_stress_test_gui.py

if errorlevel 1 (
    echo [ERROR] 打包失败
    pause
    exit /b 1
)

echo.
echo ============================================================
echo [SUCCESS] 打包完成！
echo ============================================================
echo.
echo EXE 文件位置: dist\UDP网络性能测试工具.exe
echo.
echo 您可以将此 EXE 文件复制到任何 Windows 电脑上运行
echo 无需安装 Python 环境
echo.
pause