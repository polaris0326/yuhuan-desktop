// 桌面玉环 Windows 通知区域与显式快捷键。所有函数在主线程运行。
#pragma once
#define COBJMACROS
#define UNICODE
#define _UNICODE
#include <windows.h>
#include <stdint.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <wchar.h>
#include <strsafe.h>
#define COUNT(x) (sizeof(x)/sizeof((x)[0]))
#define TRAY_CB (WM_APP + 83)
#define WAKE_CB (WM_APP + 84)
static HWND pet, host;
static HICON badge;
static UINT shell_restarted;
static int hot_play, hot_hide, icon_added, isolated, was_ready;
static wchar_t host_class[90];
static UINT pending_cmd[32], read_pos, write_pos;
static uint64_t flags;
static int64_t next_probe;
static const wchar_t *mark=L"桌面玉环 · 登录后陪伴 (Yuhuan.Desktop.03)";
static const wchar_t *toys_cn[]={L"日常陪伴",L"逗猫绳",L"小球",L"猫抓轮",L"弹簧花",L"肥皂泡",L"发条鼠",L"追蝴蝶"};
static const wchar_t *feelings[]={L"看看周围",L"洗脸",L"踩奶",L"伸懒腰",L"闻一闻",L"追光斑",L"抖抖毛",L"蜷着睡",L"犯困",L"跟着敲键盘",L"玩得起劲",L"等你一起玩",L"打量蝴蝶",L"蹭蹭",L"换个姿势",L"休息中"};
static const wchar_t *activity(void){
    if((flags>>32)&1)return L"桌面巡航";
    if((flags>>28)&1)return L"玉环猫屋";
    if((flags>>29)&1)return L"喝水";
    if((flags>>30)&1)return L"吃饭";
    if((flags>>31)&1)return L"动鼠标";
    unsigned trick=(flags>>34)&15;
    if(trick>=7 && trick<=10){
        static const wchar_t *name[]={L"侧耳听",L"眯眼蹭蹭",L"小爪试探",L"追尾巴"};
        return name[trick-7];
    }
    return feelings[(flags>>20)&15];
}
static void enqueue(UINT id) {
    if(id && write_pos-read_pos<COUNT(pending_cmd)) pending_cmd[(write_pos++)&31]=id;
}
static UINT take_command(void){return read_pos==write_pos ? 0 : pending_cmd[(read_pos++)&31];}

// 透明背景的布偶猫头像。图标由矢量轮廓逐像素取样，适配高分屏。
static HICON cat_icon(void) {
    enum {D=40};
    BITMAPV5HEADER b={0}; b.bV5Size=sizeof(b); b.bV5Width=D;b.bV5Height=-D;
    b.bV5Planes=1; b.bV5BitCount=32; b.bV5Compression=BI_BITFIELDS;
    b.bV5RedMask=0xff0000;b.bV5GreenMask=0xff00;b.bV5BlueMask=0xff;b.bV5AlphaMask=0xff000000;
    uint32_t *bits=NULL;
    HBITMAP bitmap=CreateDIBSection(NULL,(BITMAPINFO*)&b,DIB_RGB_COLORS,(void**)&bits,NULL,0);
    if(!bitmap)return NULL;
    for(int y=0;y<D;y++) for(int x=0;x<D;x++){
        int r=0,g=0,bl=0,n=0;
        for(int k=0;k<16;k++){
            double a=((x+((k&3)+.5)/4.)/D-.5)*2;
            double u=a<0?-a:a, v=(y+(k/4+.5)/4.)/D;
            double q=u*u+6.16*(v-.577)*(v-.577);
            int ear=v>.045 && v<.48 && u>.76-1.90*(v-.045) && u<.84+.021*v;
            if(q>.944 && !ear)continue;
            int c=0x322329;
            if(q<.806 || (ear && u<.775 && u>.774-1.55*(v-.10)))c=0xfff4df;
            if(q<.678 && v<.712 && u>.036+(v-.31)*.74)c=0x67483e;
            if(ear && u>.788-1.25*(v-.090) && u<.727 && v<.333)c=0x9e6152;
            double eye=(u-.394)*(u-.394)+4*(v-.53)*(v-.53);
            if(eye<.026)c=0x201e29;
            if(eye<.016)c=0x70cdf8;
            if(eye<.0051)c=0x263859;
            if((u-.433)*(u-.433)+4*(v-.5)*(v-.5)<.002)c=0xffffff;
            if(u<.123 && v>.627 && v<.71-.56*u)c=0xab5257;
            if(v>.71 && v<.777 && u<.184 && (v-.748+u*.12)*(v-.748+u*.12)<.00025)c=0x533a36;
            r+=c>>16;g+=(c>>8)&255;bl+=c&255;n++;
        }
        bits[y*D+x]=((uint32_t)(n*255/16)<<24)|((r/16)<<16)|((g/16)<<8)|bl/16;
    }
    BYTE maskbits[D*6]={0}; HBITMAP mask=CreateBitmap(D,D,1,1,maskbits);
    ICONINFO ii={.fIcon=TRUE,.hbmMask=mask,.hbmColor=bitmap};
    HICON result=CreateIconIndirect(&ii);DeleteObject(bitmap);DeleteObject(mask);return result;
}

// 只管理带本程序描述标记的当前用户快捷方式。安装、移除仅由托盘中的显式操作触发。
static int link_path(wchar_t *dest, size_t len, int test) {
    if(test){
        wchar_t temp[MAX_PATH]; if(!GetTempPathW(COUNT(temp),temp))return 0;
        return SUCCEEDED(StringCchPrintfW(dest,len,L"%sYuhuan-check-%lu-%p.lnk",temp,GetCurrentProcessId(),host));
    }
    PWSTR folder=NULL;
    if(FAILED(SHGetKnownFolderPath(&FOLDERID_Startup,0,NULL,&folder)))return 0;
    HRESULT hr=StringCchPrintfW(dest,len,L"%s\\桌面玉环.lnk",folder);
    CoTaskMemFree(folder);
    return SUCCEEDED(hr);
}
static int shortcut(int action,int test) {
    wchar_t path[2048],exe[2048],dir[2048],target[2048],desc[128];
    if(!link_path(path,COUNT(path),test))return -1;
    DWORD len=GetModuleFileNameW(NULL,exe,COUNT(exe));if(!len||len>=COUNT(exe))return -1;
    StringCchCopyW(dir,COUNT(dir),exe);wchar_t *end=wcsrchr(dir,L'\\');if(end)*end=0;
    HRESULT init=CoInitializeEx(NULL,COINIT_APARTMENTTHREADED);
    IShellLinkW *lnk=NULL;IPersistFile *file=NULL;
    int status=-1;
    if(FAILED(CoCreateInstance(&CLSID_ShellLink,NULL,CLSCTX_INPROC_SERVER,&IID_IShellLinkW,(void**)&lnk)))goto done;
    if(FAILED(IShellLinkW_QueryInterface(lnk,&IID_IPersistFile,(void**)&file)))goto done;
    DWORD attr=GetFileAttributesW(path);
    if(attr!=INVALID_FILE_ATTRIBUTES){
        if(attr&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))goto done;
        if(FAILED(IPersistFile_Load(file,path,STGM_READ)))goto done;
        if(FAILED(IShellLinkW_GetDescription(lnk,desc,COUNT(desc)))||wcscmp(desc,mark)!=0)goto done;
        if(action==2){status=DeleteFileW(path)?0:-1;goto done;}
        if(FAILED(IShellLinkW_GetPath(lnk,target,COUNT(target),NULL,SLGP_RAWPATH)))goto done;
        status=lstrcmpiW(exe,target)?2:1;
        if(action!=1)goto done;
    }else{
        if(GetLastError()!=ERROR_FILE_NOT_FOUND)goto done;
        if(action!=1){status=0;goto done;}
    }
    if(FAILED(IShellLinkW_SetPath(lnk,exe))||FAILED(IShellLinkW_SetArguments(lnk,L""))||
       FAILED(IShellLinkW_SetWorkingDirectory(lnk,dir))||FAILED(IShellLinkW_SetDescription(lnk,mark))||
       FAILED(IShellLinkW_SetShowCmd(lnk,SW_SHOWNOACTIVATE)))goto done;
    status=SUCCEEDED(IPersistFile_Save(file,path,TRUE))?1:-1;
done:
    if(file)IPersistFile_Release(file);
    if(lnk)IShellLinkW_Release(lnk);
    if(SUCCEEDED(init))CoUninitialize();
    return status;
}
static int autostart_choice=-1;
static void toggle_startup(void) {
    if(isolated)return;
    int current=shortcut(0,0);
    int next=current==1?2:1;
    if(current<0 || shortcut(next,0)<0 || shortcut(0,0)!=(next==1)){
        MessageBoxW(host,L"无法修改当前用户的启动快捷方式。请检查启动文件夹权限或同名文件。",L"桌面玉环",MB_OK|MB_ICONWARNING);
    }
    autostart_choice=shortcut(0,0);
}
static int bit(int shift){return (flags>>shift)&1;}
static unsigned field(int shift,int mask){return (flags>>shift)&mask;}
static BOOL tray_icon(DWORD op) {
    if(!host)return FALSE;
    NOTIFYICONDATAW n={0};n.cbSize=sizeof(n);n.hWnd=host;n.uID=1;
    n.uFlags=NIF_MESSAGE|NIF_ICON|NIF_TIP; n.uCallbackMessage=TRAY_CB;n.hIcon=badge;
    StringCchPrintfW(n.szTip,COUNT(n.szTip),L"玉环 · %s  |  %s\n%s%s",
        bit(28)?L"追逐游戏":bit(1)?L"已隐藏":(bit(0)?L"互动中":L"可拖动 · 长按陪玩"),
        field(16,7)?toys_cn[field(16,7)]:activity(),
        hot_play?L"Ctrl+Alt+Y 切换手势":L"右击管理手势",hot_hide?L"   Ctrl+Alt+H 显隐":L"");
    BOOL ok=Shell_NotifyIconW(op,&n);
    if(op==NIM_ADD)icon_added=!!ok;
    if(op==NIM_DELETE)icon_added=0;
    return ok;
}
static void ensure_icon(void){
    if(!host || GetTickCount64()<(ULONGLONG)next_probe)return;
    next_probe=GetTickCount64()+5000;
    if(!icon_added || !tray_icon(NIM_MODIFY))tray_icon(NIM_ADD);
}
// 猫身及通知区域共用同一张菜单，交给 Godot 按屏幕位置和缩放绘制。
static void show_menu(void){
    if (!isolated) SetForegroundWindow(host);
    enqueue(126);
}
