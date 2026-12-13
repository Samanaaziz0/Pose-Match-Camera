@echo off
cd /d "%~dp0"
echo Creating Android build files (your lib folder is kept)...
call flutter create --platforms=android --org com.posematch --project-name posematch_camera . || goto :fail
call flutter pub get || goto :fail
call flutter test || goto :fail
echo.
echo Setup finished. Connect your phone and type: flutter run
pause
exit /b 0
:fail
echo.
echo Setup stopped. Copy the messages above and send them in the chat.
pause
exit /b 1
