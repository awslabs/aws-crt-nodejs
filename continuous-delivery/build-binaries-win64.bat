set AWS_CRT_WINDOWS_SDK_VERSION=10.0.17763.0

rem Use the Node.js version from builder.json.
for /f "delims=" %%i in ('powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-node.ps1"') do set "NODE_DIR=%%i"
if not defined NODE_DIR (
    echo Node.js setup failed.
    exit /b 1
)
set "PATH=%NODE_DIR%;%PATH%"

npm install || goto error

:error
echo Failed with error #%errorlevel%.
exit /b %errorlevel%
