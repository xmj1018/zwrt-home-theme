@echo off
chcp 65001 >nul
title ZWRT 主题一键安装到路由器
color 0A
echo ============================================================
echo   ZWRT 首页主题 - Windows 一键安装
echo   用法：双击本文件，输入路由器后台 IP 即可
echo ============================================================
echo.

REM ---- 找到安装脚本：优先用仓库里自带的，否则从 GitHub 下载 ----
set "SCRIPT=%~dp0install-standalone.sh"
if not exist "%SCRIPT%" (
  echo [1/4] 本地没找到 install-standalone.sh，正在从 GitHub 下载...
  curl -L --retry 3 -o "%SCRIPT%" https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-standalone.sh
  if errorlevel 1 (
    echo 下载失败，请把 install-standalone.sh 放到本文件同一目录后重试。
    pause
    exit /b 1
  )
) else (
  echo [1/4] 已找到本地安装脚本：%SCRIPT%
)

REM ---- 让用户输入路由器 IP ----
set "IP="
set /p "IP=请输入路由器后台 IP（就是浏览器登录的那个地址，例如 192.168.1.1 或 192.168.76.1）: "
if "%IP%"=="" (
  echo 没输入 IP，退出。
  pause
  exit /b 1
)

echo.
echo [2/4] 上传脚本到路由器 root@%IP%:/tmp/install-zwrt-home.sh ...
scp "%SCRIPT%" "root@%IP%:/tmp/install-zwrt-home.sh"
if errorlevel 1 (
  echo.
  echo  上传失败！常见原因：
  echo   - IP 填错了（请填浏览器登录后台那个地址）
  echo   - SSH 密码不对（提示 password 时输入路由器的 root 密码）
  echo   - Windows 没装 OpenSSH 客户端（Win10/11 一般自带）
  echo   - 路由器没开 SSH
  pause
  exit /b 1
)

echo.
echo [3/4] 在路由器上执行安装（--set-home 设为默认首页）...
ssh "root@%IP%" "sh /tmp/install-zwrt-home.sh --set-home"
if errorlevel 1 (
  echo.
  echo  执行失败！请把上面的报错截图发出来。
  pause
  exit /b 1
)

echo.
echo [4/4] 完成！打开浏览器访问 http://%IP%/ 登录后台看效果。
echo        左上角应是 Z logo + ZWRT。没变化就清浏览器缓存 / 退出重登。
echo.
pause
