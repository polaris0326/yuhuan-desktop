Unicode true
RequestExecutionLevel user
ManifestDPIAware true
SetFont "Microsoft YaHei UI" 9
!ifdef QUICK
 SetCompress off
!else
 SetCompressor /SOLID lzma
 SetCompressorDictSize 16
!endif
!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "LogicLib.nsh"
!include "Win\COM.nsh"
!include "x64.nsh"
!include "nsDialogs.nsh"

!define APP "桌面玉环"
!define VERSION "0.10.2"
!define APPFILE "桌面玉环.exe"
!define REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\YuhuanDesktop"
!define MARK "桌面玉环 · 登录后陪伴 (Yuhuan.Desktop.03)"
!define LINKDESC "桌面玉环 · 桌面伙伴"
!ifndef APPDIR
 !define APPDIR ".."
!endif
!ifndef PACKAGE
 !define PACKAGE "..\..\桌面玉环-0.10.2-安装版.exe"
!endif
Name "${APP} ${VERSION}"
OutFile "${PACKAGE}"
InstallDir "$LOCALAPPDATA\Programs\桌面玉环"
InstallDirRegKey HKCU "${REGKEY}" "InstallLocation"
BrandingText "桌面玉环   ·   Windows x64"
ShowInstDetails nevershow
ShowUninstDetails nevershow
VIProductVersion "0.10.2.0"
VIAddVersionKey /LANG=2052 "ProductName" "桌面玉环"
VIAddVersionKey /LANG=2052 "FileDescription" "桌面玉环安装程序"
VIAddVersionKey /LANG=2052 "ProductVersion" "0.10.2"
VIAddVersionKey /LANG=2052 "FileVersion" "0.10.2.0"
VIAddVersionKey /LANG=2052 "LegalCopyright" "桌面玉环"
!define MUI_ICON "Yuhuan.ico"
!define MUI_UNICON "Yuhuan.ico"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "header.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP "welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "welcome.bmp"
!define MUI_WELCOMEPAGE_TITLE "欢迎安装桌面玉环"
!define MUI_WELCOMEPAGE_TEXT "五套外观、七种玩具和六个猫屋场景都已备好。$\r$\n$\r$\n为当前 Windows 用户安装。你可以选择安装位置、桌面快捷方式和开机启动。$\r$\n$\r$\n旧版运行中？右击托盘猫脸，先点「退出玉环」。"
!define MUI_DIRECTORYPAGE_TEXT_TOP "选择一个可写的安装目录。个人偏好独立保存在当前用户的应用数据目录中。"
!define MUI_FINISHPAGE_TITLE "玉环准备好了"
!define MUI_FINISHPAGE_TEXT "右击玉环打开菜单，长按它就能互动。$\r$\n$\r$\n换电脑后，在「桌面设置」里点「导入设置」。"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APPFILE}"
!define MUI_FINISHPAGE_RUN_TEXT "现在启动桌面玉环"
!define MUI_UNCONFIRMPAGE_TEXT_TOP "将移除本次安装的程序、卸载入口及指向此程序的快捷方式。已导出的文件、个人设置和其他目录里的便携版会保留。$\r$\n请先在托盘右击猫脸，选择「退出玉环」。"
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE ValidateFolder
!insertmacro MUI_PAGE_DIRECTORY
Page custom Options ReadOptions
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "SimpChinese"

Var DesktopFlag
Var StartupFlag
Var DeskControl
Var StartControl
Var ExistingPath
Var LinkPath
Var LinkTarget
Var LinkComment
Var InstallProblem
Var Scratch
Var StageOnly

; 仅识别指向本次安装的自有快捷方式。其他目录下的便携版不受卸载影响。
!macro Util PREFIX
Function ${PREFIX}Inspect
  StrCpy $LinkTarget ""
  StrCpy $LinkComment ""
  IfFileExists "$LinkPath" 0 done
  !insertmacro ComHlpr_CreateInProcInstance ${CLSID_ShellLink} ${IID_IShellLink} r0 ""
  ${If} $0 P<> 0
    ${IUnknown::QueryInterface} $0 '("${IID_IPersistFile}",.r1)'
    ${If} $1 P<> 0
      ${IPersistFile::Load} $1 '("$LinkPath",0).r2'
      ${If} $2 = 0
        ${IShellLink::GetPath} $0 '(.r3,${NSIS_MAX_STRLEN},0,4).r2'
        ${If} $2 = 0
          StrCpy $LinkTarget "$3"
        ${EndIf}
        ${IShellLink::GetDescription} $0 '(.r3,${NSIS_MAX_STRLEN}).r2'
        ${If} $2 = 0
          StrCpy $LinkComment "$3"
        ${EndIf}
      ${EndIf}
      ${IUnknown::Release} $1 ""
    ${EndIf}
    ${IUnknown::Release} $0 ""
  ${EndIf}
done:
FunctionEnd

Function ${PREFIX}CheckRunning
again:
  FindWindow $0 "Yuhuan.Notification.03.0" "玉环通知区域"
  ${If} $0 P<> 0
    System::Call 'user32::GetWindowThreadProcessId(p r0,*i.r1)'
    System::Call 'kernel32::OpenProcess(i 0x1000,i 0,i r1)p.r2'
    ${If} $2 P<> 0
      StrCpy $4 ${NSIS_MAX_STRLEN}
      System::Call 'kernel32::QueryFullProcessImageNameW(p r2,i 0,w .r3,*i r4)i.r5'
      System::Call 'kernel32::CloseHandle(p r2)'
      ${If} $5 <> 0
      ${AndIf} $3 == "$INSTDIR\${APPFILE}"
        MessageBox MB_RETRYCANCEL|MB_ICONINFORMATION "玉环正在运行。请右击托盘猫脸，选择「退出玉环」，然后点「重试」。" /SD IDCANCEL IDRETRY again
        SetErrorLevel 32
        Quit
      ${EndIf}
    ${EndIf}
  ${EndIf}
FunctionEnd
!macroend
!insertmacro Util ""
!insertmacro Util "un."

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "桌面玉环需要 64 位 Windows。" /SD IDOK
    SetErrorLevel 10
    Abort
  ${EndIf}
  SetShellVarContext current
  SetRegView 64
  StrCpy $StageOnly 0
  ${If} ${Silent}
    ${GetParameters} $0
    ClearErrors
    ${GetOptions} "$0" "/YUHUANSTAGE" $1
    ${IfNot} ${Errors}
      StrCpy $StageOnly 1
      Return
    ${EndIf}
  ${EndIf}
  ReadRegStr $ExistingPath HKCU "${REGKEY}" "InstallLocation"
  StrCpy $DesktopFlag 1
  StrCpy $StartupFlag 0
  ${If} $ExistingPath != ""
    IfFileExists "$ExistingPath\卸载玉环.exe" 0 unregistered
    StrCpy $LinkPath "$DESKTOP\桌面玉环.lnk"
    Call Inspect
    ${If} $LinkTarget != "$ExistingPath\${APPFILE}"
      StrCpy $DesktopFlag 0
    ${EndIf}
    StrCpy $LinkPath "$SMSTARTUP\桌面玉环.lnk"
    Call Inspect
    ${If} $LinkTarget == "$ExistingPath\${APPFILE}"
    ${AndIf} $LinkComment == "${MARK}"
      StrCpy $StartupFlag 1
    ${EndIf}
    Goto configure
unregistered:
    StrCpy $ExistingPath ""
  ${EndIf}
configure:
  ${GetParameters} $0
  ${GetOptions} "$0" "/DESKTOP=" $1
  ${If} $1 == 0
  ${OrIf} $1 == 1
    StrCpy $DesktopFlag "$1"
  ${EndIf}
  ${GetOptions} "$0" "/AUTOSTART=" $1
  ${If} $1 == 0
  ${OrIf} $1 == 1
    StrCpy $StartupFlag "$1"
  ${EndIf}
FunctionEnd

Function Options
  !insertmacro MUI_HEADER_TEXT "选择启动方式" "可以稍后在玉环的桌面设置中修改开机启动。"
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}
  ${NSD_CreateLabel} 0 0 100% 22u "将为当前用户创建开始菜单快捷方式。"
  Pop $0
  ${NSD_CreateCheckbox} 4u 28u 95% 14u "创建桌面快捷方式"
  Pop $DeskControl
  ${NSD_SetState} $DeskControl $DesktopFlag
  ${NSD_CreateCheckbox} 4u 55u 95% 14u "开机启动（登录 Windows 后自动运行）"
  Pop $StartControl
  ${NSD_SetState} $StartControl $StartupFlag
  ${NSD_CreateLabel} 4u 88u 94% 36u "桌面巡航默认关闭。右击玉环，点「桌面巡航」让它出发。"
  Pop $0
  nsDialogs::Show
FunctionEnd

Function ReadOptions
  ${NSD_GetState} $DeskControl $DesktopFlag
  ${NSD_GetState} $StartControl $StartupFlag
FunctionEnd

Function ValidateFolder
  StrCpy $InstallProblem ""
  ${If} $ExistingPath != ""
  ${AndIf} $ExistingPath != "$INSTDIR"
    StrCpy $InstallProblem "已安装在 $ExistingPath。请在原目录更新，或先卸载再换位置。个人设置将保留。"
  ${ElseIf} $ExistingPath == ""
    ${If} ${FileExists} "$INSTDIR\${APPFILE}"
    ${OrIf} ${FileExists} "$INSTDIR\YuhuanPulse.dll"
    ${OrIf} ${FileExists} "$INSTDIR\YuhuanUpdate.exe"
    ${OrIf} ${FileExists} "$INSTDIR\卸载玉环.exe"
    ${OrIf} ${FileExists} "$INSTDIR\使用指南.txt"
    ${OrIf} ${FileExists} "$INSTDIR\GODOT-LICENSES.txt"
      StrCpy $InstallProblem "该目录已有同名文件。请选择其他文件夹。"
    ${EndIf}
  ${EndIf}
  ${If} $InstallProblem != ""
    MessageBox MB_ICONEXCLAMATION "$InstallProblem" /SD IDOK
    SetErrorLevel 12
    Abort
  ${EndIf}
FunctionEnd

!macro ManageLink DEST COMMENT FLAG
  StrCpy $LinkPath "${DEST}\桌面玉环.lnk"
  Call Inspect
  ${If} ${FLAG} == 1
    ${IfNot} ${FileExists} "$LinkPath"
    ${OrIf} $LinkComment == "${COMMENT}"
      ClearErrors
      CreateShortcut "$LinkPath" "$INSTDIR\${APPFILE}" "" "$INSTDIR\${APPFILE}" 0 SW_SHOWNORMAL "" "${COMMENT}"
      IfErrors link_error
    ${Else}
      MessageBox MB_ICONEXCLAMATION "已有其他程序的同名快捷方式，已保留原文件。$\r$\n$LinkPath" /SD IDOK
    ${EndIf}
  ${ElseIf} $LinkTarget == "$INSTDIR\${APPFILE}"
  ${AndIf} $LinkComment == "${COMMENT}"
    Delete "$LinkPath"
  ${EndIf}
!macroend

!macro Publish FILE
  StrCpy $6 "${FILE}"
  Call ReplaceFile
!macroend

; 在安装盘解包完毕后才替换，各文件保持完整。允许刚退出的程序释放句柄。
Function ReplaceFile
  StrCpy $7 40
retry:
  System::Call 'kernel32::MoveFileExW(w "$Scratch\$6",w "$INSTDIR\$6",i 1)i.r8'
  ${If} $8 = 0
    IntOp $7 $7 - 1
    ${If} $7 > 0
      Sleep 150
      Goto retry
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "无法更新 $6。请关闭正在使用该文件的程序，并检查目录权限。" /SD IDCANCEL IDRETRY reset
    Call ClearScratch
    SetErrorLevel 15
    Abort
reset:
    StrCpy $7 40
    Goto retry
  ${EndIf}
FunctionEnd

Function ClearScratch
  ${If} $Scratch != ""
    SetOutPath "$INSTDIR"
    Delete "$Scratch\${APPFILE}"
    Delete "$Scratch\YuhuanPulse.dll"
    Delete "$Scratch\YuhuanUpdate.exe"
    Delete "$Scratch\使用指南.txt"
    Delete "$Scratch\GODOT-LICENSES.txt"
    Delete "$Scratch\卸载玉环.exe"
    RMDir "$Scratch"
    StrCpy $Scratch ""
  ${EndIf}
FunctionEnd

Section "桌面玉环"
  ${If} $StageOnly == 1
    ; 仅在更新组件预先建立的空 pending 目录解包，绝不修改系统登记和快捷方式。
    ${GetFileName} "$INSTDIR" $0
    ${GetParent} "$INSTDIR" $1
    ${GetFileName} "$1" $2
    StrCpy $2 "$2" 8
    ${If} $0 != "pending"
    ${OrIf} $2 != ".yuhuan-"
    ${OrIfNot} ${FileExists} "$INSTDIR\."
      SetErrorLevel 16
      Abort
    ${EndIf}
    ClearErrors
    FindFirst $0 $1 "$INSTDIR\*.*"
    IfErrors write_error
stage_check:
    ${If} $1 != "."
    ${AndIf} $1 != ".."
      FindClose $0
      SetErrorLevel 17
      Abort
    ${EndIf}
    FindNext $0 $1
    IfErrors stage_empty stage_check
stage_empty:
    FindClose $0
    StrCpy $Scratch "$INSTDIR"
    Goto extract_payload
  ${EndIf}
  ; 升级助手未提供正确参数时，禁止误入普通安装流程。
  ${GetFileName} "$INSTDIR" $0
  ${GetParent} "$INSTDIR" $1
  ${GetFileName} "$1" $2
  StrCpy $2 "$2" 8
  ${If} $0 == "pending"
  ${AndIf} $2 == ".yuhuan-"
    SetErrorLevel 18
    Abort
  ${EndIf}
  Call ValidateFolder
  Call CheckRunning
  ClearErrors
  SetOutPath "$INSTDIR"
  IfErrors write_error
  GetTempFileName $9 "$INSTDIR"
  IfErrors write_error
  Delete "$9"
  IfErrors write_error
  SetOutPath "$9"
  IfErrors write_error
  StrCpy $Scratch "$9"
extract_payload:
  SetOutPath "$Scratch"
  SetOverwrite on
  ClearErrors
  File "${APPDIR}\YuhuanUpdate.exe"
  File "${APPDIR}\桌面玉环.exe"
  File "${APPDIR}\YuhuanPulse.dll"
  File "${APPDIR}\GODOT-LICENSES.txt"
  File "${APPDIR}\使用指南.txt"
  IfErrors write_error
  WriteUninstaller "$Scratch\卸载玉环.exe"
  IfErrors write_error
  ${If} $StageOnly == 1
    SetErrorLevel 0
    Goto finished
  ${EndIf}
  SetOutPath "$INSTDIR"
  !insertmacro Publish "${APPFILE}"
  !insertmacro Publish "YuhuanPulse.dll"
  !insertmacro Publish "YuhuanUpdate.exe"
  !insertmacro Publish "GODOT-LICENSES.txt"
  !insertmacro Publish "使用指南.txt"
  !insertmacro Publish "卸载玉环.exe"
  Call ClearScratch
  ClearErrors
  WriteRegStr HKCU "${REGKEY}" "DisplayName" "桌面玉环"
  WriteRegStr HKCU "${REGKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${REGKEY}" "Publisher" "桌面玉环"
  WriteRegStr HKCU "${REGKEY}" "DisplayIcon" "$INSTDIR\${APPFILE},0"
  WriteRegStr HKCU "${REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${REGKEY}" "UninstallString" '"$INSTDIR\卸载玉环.exe"'
  WriteRegStr HKCU "${REGKEY}" "QuietUninstallString" '"$INSTDIR\卸载玉环.exe" /S'
  WriteRegDWORD HKCU "${REGKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${REGKEY}" "NoRepair" 1
  IfErrors write_error
  ${GetSize} "$INSTDIR" "/S=0K /G=0" $0 $1 $2
  WriteRegDWORD HKCU "${REGKEY}" "EstimatedSize" $0
  !insertmacro ManageLink "$SMPROGRAMS" "${LINKDESC}" 1
  !insertmacro ManageLink "$DESKTOP" "${LINKDESC}" "$DesktopFlag"
  !insertmacro ManageLink "$SMSTARTUP" "${MARK}" "$StartupFlag"
  SetErrorLevel 0
  Goto finished
write_error:
  Call ClearScratch
  MessageBox MB_ICONSTOP "写入失败。请确认安装目录可写，并检查磁盘剩余空间。" /SD IDOK
  SetErrorLevel 13
  Abort
link_error:
  MessageBox MB_ICONEXCLAMATION "程序已复制，但以下快捷方式创建失败。可以再次运行安装程序修复。$\r$\n$LinkPath" /SD IDOK
  SetErrorLevel 14
  Abort
finished:
SectionEnd

Function un.onInit
  SetShellVarContext current
  SetRegView 64
  ReadRegStr $ExistingPath HKCU "${REGKEY}" "InstallLocation"
  ${If} $ExistingPath != "$INSTDIR"
    MessageBox MB_ICONSTOP "此卸载程序与当前安装目录不匹配。请通过 Windows 的「已安装的应用」卸载。" /SD IDOK
    SetErrorLevel 21
    Abort
  ${EndIf}
FunctionEnd

!macro RemoveOwned DEST COMMENT
  StrCpy $LinkPath "${DEST}\桌面玉环.lnk"
  Call un.Inspect
  ${If} $LinkTarget == "$INSTDIR\${APPFILE}"
  ${AndIf} $LinkComment == "${COMMENT}"
    Delete "$LinkPath"
  ${EndIf}
!macroend

Section "Uninstall"
  Call un.CheckRunning
  SetOutPath "$TEMP"
  !insertmacro RemoveOwned "$DESKTOP" "${LINKDESC}"
  !insertmacro RemoveOwned "$SMSTARTUP" "${MARK}"
  !insertmacro RemoveOwned "$SMPROGRAMS" "${LINKDESC}"
  ClearErrors
  StrCpy $7 40
remove_main:
  ClearErrors
  Delete "$INSTDIR\${APPFILE}"
  IfErrors 0 removed_main
  IntOp $7 $7 - 1
  ${If} $7 <= 0
    Goto still_in_use
  ${EndIf}
  Sleep 150
  Goto remove_main
removed_main:
  Delete "$INSTDIR\YuhuanPulse.dll"
  Delete "$INSTDIR\YuhuanUpdate.exe"
  Delete "$INSTDIR\GODOT-LICENSES.txt"
  Delete "$INSTDIR\使用指南.txt"
  IfErrors still_in_use
  DeleteRegKey HKCU "${REGKEY}"
  Delete "$INSTDIR\卸载玉环.exe"
  RMDir "$INSTDIR"
  SetErrorLevel 0
  Goto finished
still_in_use:
  MessageBox MB_ICONEXCLAMATION "部分程序文件仍在使用中。请退出玉环后重新卸载。" /SD IDOK
  SetErrorLevel 22
  Abort
finished:
SectionEnd

