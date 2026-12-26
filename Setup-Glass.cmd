@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not exist "Practice.dproj" goto :wrong
if not exist "DB\base.accdb" goto :wrong
if not exist "UI\Cinema.html" goto :wrong
set "TMPGLASS=%TEMP%\CinemaEdge-%RANDOM%-%RANDOM%"
mkdir "%TMPGLASS%" || goto :problem
echo Downloading Microsoft.Web.WebView2 x64 loader from NuGet...
curl.exe --fail --silent --show-error --location --proto "=https" --proto-redir "=https" "https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.2903.40/microsoft.web.webview2.1.0.2903.40.nupkg" -o "%TMPGLASS%\sdk.zip" || goto :problem
tar.exe -xf "%TMPGLASS%\sdk.zip" -C "%TMPGLASS%" runtimes/win-x64/native/WebView2Loader.dll || goto :problem
set "GLASSDLL=%TMPGLASS%\runtimes\win-x64\native\WebView2Loader.dll"
powershell.exe -NoProfile -Command "$s=Get-AuthenticodeSignature -LiteralPath $env:GLASSDLL; if($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation,'){exit 1};$b=[IO.File]::ReadAllBytes($env:GLASSDLL);if([BitConverter]::ToUInt16($b,([BitConverter]::ToInt32($b,60)+4)) -ne 34404){exit 1};exit 0" || goto :signature
for %%D in (Debug Release) do (
  if not exist "Win64\%%D\" mkdir "Win64\%%D" || goto :problem
  if exist "Win64\%%D\WebView2Loader.dll" (
    echo Existing %%D loader preserved.
  ) else (
    copy /b "%GLASSDLL%" "Win64\%%D\WebView2Loader.dll" >nul || goto :problem
    echo Installed Win64\%%D\WebView2Loader.dll
  )
)
del "%TMPGLASS%\sdk.zip"
del "%GLASSDLL%"
rmdir "%TMPGLASS%\runtimes\win-x64\native"
rmdir "%TMPGLASS%\runtimes\win-x64"
rmdir "%TMPGLASS%\runtimes"
rmdir "%TMPGLASS%"
echo Ready. Open Practice.dproj and build Win64.
popd
pause
exit /b 0
:signature
echo Could not verify Microsoft signature or x64 architecture. Nothing installed.
goto :stop
:wrong
echo Extract this update next to Practice.dproj inside the test copy of Cinema.
goto :stop
:problem
echo Setup failed. Check the network and see Glass-Edition.md for manual setup.
:stop
popd
pause
exit /b 1
