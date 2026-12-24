!define APP_NAME "Dead Reckoning"
!define APP_VERSION "1.0.0"
!define APP_PUBLISHER "Koundinya-Git"
!define APP_EXE "DeadReckoning.exe"

Name "${APP_NAME} ${APP_VERSION}"
OutFile "DeadReckoning-${APP_VERSION}-Windows-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\${APP_NAME}"
RequestExecutionLevel user

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "Install"
  SetOutPath "$INSTDIR"
  File "DeadReckoning.exe"
  File "DeadReckoning.pck"
  File "README.md"
  File "LICENSE"
  File "NOTICE"
  File "TERMS_AND_CONDITIONS.md"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortcut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
  CreateShortcut "$SMPROGRAMS\${APP_NAME}\Uninstall ${APP_NAME}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\${APP_NAME}.lnk"
  RMDir /r "$SMPROGRAMS\${APP_NAME}"
  RMDir /r "$INSTDIR"
SectionEnd
