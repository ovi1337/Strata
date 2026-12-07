@echo off
rem Qwen4-35B-A3B-UNCENSORED (dealignai GGUF) with Strata on Windows.  Mac / Linux: ./dealign-qwen4.sh
rem
rem   DEALIGN-QWEN4.bat [Q4_K_M^|Q6_K^|IQ2_XXS^|Q8_0] [setup options, e.g. --port 8095 --context 65536]
rem
rem 1. downloads the quant and the picture reader from huggingface.co/dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF
rem    into %USERPROFILE%\models\qwen4-35b-a3b-dealign (resumable, SHA-256 checked; set DEALIGN_DIR for another folder)
rem 2. runs START-HERE.bat for the Qwen4-35B-A3B family with that ONE file as both shards: setup prepares it and fetches
rem    the ready-made q4_lite engine for the card (NVIDIA CUDA, AMD, Intel Arc) - nothing is compiled.
rem Sizes: Q4_K_M 37 GB (24 GB card), Q6_K 51 GB (32 GB), IQ2_XXS 22 GB (16 GB), Q8_0 59 GB (48 GB).
setlocal EnableExtensions
cd /d "%~dp0"
set "REPO=dealignai/Qwen4-35B-A3B-UNCENSORED-GGUF"
set "QUANT=Q4_K_M"
if /i "%~1"=="Q4_K_M"  (set "QUANT=Q4_K_M"  & shift)
if /i "%~1"=="Q6_K"    (set "QUANT=Q6_K"    & shift)
if /i "%~1"=="IQ2_XXS" (set "QUANT=IQ2_XXS" & shift)
if /i "%~1"=="Q8_0"    (set "QUANT=Q8_0"    & shift)
if "%DEALIGN_DIR%"=="" set "DEALIGN_DIR=%USERPROFILE%\models\qwen4-35b-a3b-dealign"
if not exist "%DEALIGN_DIR%" mkdir "%DEALIGN_DIR%"
where curl.exe >nul 2>nul || (echo curl.exe is missing: Windows 10 1803 or newer ships it. & pause & exit /b 1)

set "FILE=Qwen4-35B-A3B-%QUANT%.gguf"
echo == Qwen4-35B-A3B-UNCENSORED %QUANT% -^> %DEALIGN_DIR%
call :fetch "%FILE%" || (pause & exit /b 1)
if /i not "%DEALIGN_VISION%"=="no" call :fetch "mmproj-Qwen4-35B-A3B-BF16.gguf" || (pause & exit /b 1)

rem the arguments after the quant, passed on to setup
set "REST="
:collect
if "%~1"=="" goto run
set "REST=%REST% %1"
shift
goto collect
:run
rem --model UD-Q4_K_XL names the GGUF build path of the family (one engine, one preparation); the files are the ones given here
call START-HERE.bat --family qwen4-35b-a3b --model UD-Q4_K_XL --gguf-dir "%DEALIGN_DIR%" --gguf-file "shard1=%DEALIGN_DIR%\%FILE%" --gguf-file "shard2=%DEALIGN_DIR%\%FILE%" --mtp off%REST%
exit /b %errorlevel%

:fetch
set "NAME=%~1"
set "DST=%DEALIGN_DIR%\%NAME%"
set "WANT="
for /f "usebackq delims=" %%H in (`powershell -NoProfile -Command "try { (Invoke-RestMethod -Method Post -Uri 'https://huggingface.co/api/models/%REPO%/paths-info/main' -Body @{paths='%NAME%'})[0].lfs.oid } catch { '' }"`) do set "WANT=%%H"
if defined WANT if exist "%DST%.ok" (
  set /p HAVE=<"%DST%.ok"
)
if defined WANT if exist "%DST%.ok" if "%HAVE%"=="%WANT%" (echo   [ok] %NAME% ^(checked before^) & exit /b 0)
echo   downloading %NAME% ...
curl.exe -fL -C - --retry 5 --retry-delay 5 -o "%DST%" "https://huggingface.co/%REPO%/resolve/main/%NAME%" || (echo   [X] download of %NAME% failed - run this again to resume & exit /b 1)
if not defined WANT (echo   [!] no published SHA-256 for %NAME%: not checked & exit /b 0)
echo   checking %NAME% (SHA-256, a few minutes) ...
set "GOT="
for /f "usebackq delims=" %%H in (`powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 -LiteralPath '%DST%').Hash.ToLower()"`) do set "GOT=%%H"
if /i not "%GOT%"=="%WANT%" (echo   [X] %NAME%: SHA-256 %GOT%, expected %WANT% - delete it and run this again & exit /b 1)
> "%DST%.ok" echo %WANT%
echo   [ok] %NAME%
exit /b 0
