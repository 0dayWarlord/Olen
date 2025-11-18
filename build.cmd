@echo off
REMolen framework - windows build script

echo === Building Olen Framework ===
echo.

REMcheck if cobc is installed
where cobc >nul 2>&1
if %errorlevel% neq 0 (
    echo Error: GnuCOBOL ^(cobc^) not found. Please install GnuCOBOL first.
    echo   Download from: https://sourceforge.net/projects/gnucobol/
    exit /b 1
)

cobc --version | findstr /C:"cobc"
echo.

REMcreate output directory
if not exist build mkdir build
cd build

echo 1. Compiling C HTTP Runtime...
gcc -c ..\c-runtime\olen_http_runtime.c -o olen_http_runtime.o -lws2_32
if %errorlevel% neq 0 (
    echo Error compiling C runtime
    exit /b 1
)
echo   + olen_http_runtime.o

echo.
echo 2. Compiling COBOL Framework Modules...
cobc -c -free ..\olen\olen-main.cbl -I ..\olen
echo   + olen-main.o

cobc -c -free ..\olen\olen-routing.cbl -I ..\olen
echo   + olen-routing.o

cobc -c -free ..\olen\olen-middleware.cbl -I ..\olen
echo   + olen-middleware.o

cobc -c -free ..\olen\olen-http.cbl -I ..\olen
echo   + olen-http.o

cobc -c -free ..\olen\olen-validation.cbl -I ..\olen
echo   + olen-validation.o

cobc -c -free ..\olen\olen-plugin.cbl -I ..\olen
echo   + olen-plugin.o

echo.
echo === Build Complete! ===
echo.
echo Framework compiled successfully in 'build' directory.
echo.
echo To build your application:
echo   cobc -x -free your-app.cbl ^
echo     build\olen-main.o build\olen-routing.o build\olen-middleware.o ^
echo     build\olen-http.o build\olen-validation.o build\olen-plugin.o ^
echo     build\olen_http_runtime.o -I olen -o your-app.exe -lws2_32

cd ..

