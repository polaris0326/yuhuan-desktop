// 桌面窗口必须保留完整的 Godot 消息处理。另建不可见的普通辅助窗口收取托盘通知。
#include "desktop.h"
// 每帧只传两个短计数。按下时加一，抬起不计，不提取键值、字符或设备身份。
static unsigned taps, presses, listening;
// Godot 也为本进程注册鼠标与键盘。暂存原有设备配置，离开桌面时原样还给引擎。
// 不接管其他进程的窗口，始终保留系统常规按键和鼠标消息。
static RAWINPUTDEVICE previous_input[2];
static unsigned saved_flags;
static int status;
static void rhythm(int on) {
    taps=presses=0;
    status=0;
    RAWINPUTDEVICE registered[64]={0};
    UINT len=64, n=GetRegisteredRawInputDevices(registered,&len,sizeof(RAWINPUTDEVICE));
    if(n==(UINT)-1){status=-(int)GetLastError();if(on)return;n=0;}
    for(unsigned i=0;i<2;i++){
        unsigned bitmask=1u<<i;
        RAWINPUTDEVICE device={1,i==0?6:2,on?RIDEV_INPUTSINK:RIDEV_REMOVE,on?host:NULL};
        const RAWINPUTDEVICE* curr=NULL;
        for(UINT j=0;j<n;j++)if(registered[j].usUsagePage==1 && registered[j].usUsage==device.usUsage){curr=&registered[j];break;}
        if(on && !(listening&bitmask)){
            if(curr) {
                DWORD pid=0;
                if(curr->hwndTarget && (!GetWindowThreadProcessId(curr->hwndTarget,&pid) || pid!=GetCurrentProcessId()))continue;
                previous_input[i]=*curr;
                saved_flags|=bitmask;
                device.dwFlags|=(curr->dwFlags&RIDEV_DEVNOTIFY);
            }
            if(RegisterRawInputDevices(&device,1,sizeof(device)))listening|=bitmask;
            else {status=-(int)GetLastError();saved_flags&=~bitmask;}
        }else if(!on && (listening&bitmask)){
            if(!curr || curr->hwndTarget==host){
                if(saved_flags&bitmask)device=previous_input[i];
                if(!RegisterRawInputDevices(&device,1,sizeof(device)))status=-(int)GetLastError();
            }
            listening&=~bitmask;
            saved_flags&=~bitmask;
            SecureZeroMemory(&previous_input[i],sizeof(device));
        }
    }
}
static void aggregate(const RAWINPUT *input) {
    if(input->header.dwType==RIM_TYPEKEYBOARD && (listening&1) && !(input->data.keyboard.Flags&RI_KEY_BREAK) && taps<127)++taps;
    if(input->header.dwType==RIM_TYPEMOUSE && (listening&2)){
        USHORT f=input->data.mouse.usButtonFlags;
        presses+=(!!(f&RI_MOUSE_LEFT_BUTTON_DOWN))+(!!(f&RI_MOUSE_RIGHT_BUTTON_DOWN))+(!!(f&RI_MOUSE_MIDDLE_BUTTON_DOWN));
        if(presses>127)presses=127;
    }
}
static void count_beat(HRAWINPUT handle){
    RAWINPUT input; UINT size=sizeof(input);
    if(GetRawInputData(handle,RID_INPUT,&input,&size,sizeof(RAWINPUTHEADER))!=(UINT)-1){
        aggregate(&input);
    }
    SecureZeroMemory(&input,sizeof input);
}
static LRESULT CALLBACK tray_proc(HWND w, UINT msg, WPARAM wp, LPARAM lp){
    if(msg==WM_INPUT_DEVICE_CHANGE && saved_flags){
        HWND sent=NULL;
        for(int i=0;i<2;i++)if(saved_flags&(1<<i)){
            HWND dst=previous_input[i].hwndTarget;
            if(dst && dst!=sent && dst!=host && IsWindow(dst)){PostMessageW(dst,msg,wp,lp);sent=dst;}
        }
    }
    if(msg==WM_INPUT && listening)count_beat((HRAWINPUT)lp);
    if(msg==TRAY_CB){
        if(lp==NIN_BALLOONUSERCLICK)enqueue(127);
        if(lp==WM_LBUTTONUP)enqueue(61);
        if(lp==WM_RBUTTONUP)show_menu();
        return 0;
    }
    if(msg==WM_HOTKEY) {
        if(wp==1 && hot_play)enqueue(60);
        else if(wp==2 && hot_hide)enqueue(61);
        return 0;
    }
    if(msg==WAKE_CB){enqueue(68);return 0;}
    if(shell_restarted && msg==shell_restarted){icon_added=0;next_probe=0;ensure_icon();return 0;}
    return DefWindowProcW(w,msg,wp,lp);
}
static int original_layered;
static void tool_style(void){
    LONG_PTR old=GetWindowLongPtrW(pet,GWL_EXSTYLE);
    LONG_PTR ex=(old|WS_EX_TOOLWINDOW)&~WS_EX_APPWINDOW;
    // 旁观只关闭额外手势，鼠标始终可以命中玉环本身。
    ex&=~WS_EX_TRANSPARENT;
    if(!original_layered)ex&=~WS_EX_LAYERED;
    if(ex!=old) {
        int visible=IsWindowVisible(pet) && ((old^ex)&(WS_EX_TOOLWINDOW|WS_EX_APPWINDOW));
        if(visible)ShowWindow(pet,SW_HIDE);
        SetWindowLongPtrW(pet,GWL_EXSTYLE,ex);
        if((ex&WS_EX_LAYERED) && !(old&WS_EX_LAYERED))SetLayeredWindowAttributes(pet,0,255,LWA_ALPHA);
        SetWindowPos(pet,NULL,0,0,0,0,SWP_NOACTIVATE|SWP_NOSIZE|SWP_NOMOVE|SWP_NOZORDER|SWP_FRAMECHANGED);
        if(visible)ShowWindow(pet,SW_SHOWNOACTIVATE);
    }
}
static void tray_stop(void) {
    rhythm(0);
    if(host){
        if(hot_play)UnregisterHotKey(host,1);
        if(hot_hide)UnregisterHotKey(host,2);
        tray_icon(NIM_DELETE);DestroyWindow(host);
        UnregisterClassW(host_class,GetModuleHandleW(NULL));
    }
    if(badge)DestroyIcon(badge);
    host=pet=NULL;badge=NULL;hot_play=hot_hide=icon_added=was_ready=0;
    read_pos=write_pos=0;
}
static int start_tray(HWND wnd, int test){
    if(host)return 1;
    DWORD pid=0;
    if(!IsWindow(wnd) || !GetWindowThreadProcessId(wnd,&pid) || pid!=GetCurrentProcessId())return 0;
    isolated=test;
    StringCchPrintfW(host_class,COUNT(host_class),L"Yuhuan.Notification.03.%lu",test?pid:0);
    HWND other=FindWindowW(host_class,NULL);
    if(other && !test){PostMessageW(other,WAKE_CB,0,0);return -1;}
    WNDCLASSW wc={.lpfnWndProc=tray_proc,.hInstance=GetModuleHandleW(NULL),.lpszClassName=host_class};
    if(!RegisterClassW(&wc))return 0;
    shell_restarted=RegisterWindowMessageW(L"TaskbarCreated");
    host=CreateWindowExW(WS_EX_TOOLWINDOW,host_class,L"玉环通知区域",WS_POPUP,0,0,1,1,NULL,NULL,wc.hInstance,NULL);
    if(!host)return 0;
    pet=wnd;badge=cat_icon();original_layered=!!(GetWindowLongPtrW(pet,GWL_EXSTYLE)&WS_EX_LAYERED);
    hot_play=!!RegisterHotKey(host,1,MOD_CONTROL|MOD_ALT|MOD_NOREPEAT,'Y');
    hot_hide=!!RegisterHotKey(host,2,MOD_CONTROL|MOD_ALT|MOD_NOREPEAT,'H');
    if(!test)autostart_choice=shortcut(0,0);
    if(!badge || !tray_icon(NIM_ADD)){
        tray_stop();return 0;
    }
    tool_style();was_ready=1;return 1;
}
// 只比较前台窗口和显示器的矩形，不读取标题、文档或屏幕内容。
static int other_fullscreen(void){
    HWND front=GetForegroundWindow();
    if(!front || front==pet || front==host || front==GetShellWindow() || front==GetDesktopWindow() || IsIconic(front))return 0;
    wchar_t cls[65];
    if(GetClassNameW(front,cls,COUNT(cls)) &&
       (!lstrcmpW(cls,L"Progman") || !lstrcmpW(cls,L"WorkerW") || !lstrcmpW(cls,L"Shell_TrayWnd")))return 0;
    RECT r;
    MONITORINFO m={.cbSize=sizeof(m)};
    HMONITOR monitor=MonitorFromWindow(front,MONITOR_DEFAULTTONEAREST);
    if(!GetMonitorInfoW(monitor,&m)||!GetWindowRect(front,&r))return 0;
    return monitor==MonitorFromWindow(pet,MONITOR_DEFAULTTONEAREST) &&
        r.left<=m.rcMonitor.left && r.top<=m.rcMonitor.top && r.right>=m.rcMonitor.right && r.bottom>=m.rcMonitor.bottom;
}
static int64_t desktop(int64_t op,int64_t arg){
    if(op==1 || op==2)return start_tray((HWND)(uintptr_t)arg,op==2);
    if(op==9){tray_stop();return 0;}
    if(!host || !was_ready)return 0;
    switch(op) {
        case 3:
            if(flags!=(uint64_t)arg){flags=arg;tray_icon(NIM_MODIFY);}
            tool_style();return 1;
        case 4:
            ensure_icon();
            return take_command();
        case 5:
            if(arg)ShowWindow(pet,SW_HIDE);
            else ShowWindow(pet,SW_SHOWNOACTIVATE);
            return !IsWindowVisible(pet);
        case 6:
            show_menu();return 1;
        case 7:{
            LONG_PTR ex=GetWindowLongPtrW(pet,GWL_EXSTYLE);
            return icon_added | (hot_play<<1) | (hot_hide<<2) | ((!!(ex&WS_EX_TOOLWINDOW) && !(ex&WS_EX_APPWINDOW))<<3) |
                (!!IsWindowVisible(pet)<<4) | (!!(ex&WS_EX_TRANSPARENT)<<5) | (!!(ex&WS_EX_LAYERED)<<6);
        }
        case 8: // 仅测试程序可用。链接往返始终指向临时文件夹，绝不写入真实启动目录。
            if(isolated){
                int ok=shortcut(0,1)==0 && shortcut(1,1)==1 && shortcut(0,1)==1;
                if(shortcut(0,1)==1)ok&=shortcut(2,1)==0;
                return ok && shortcut(0,1)==0;
            }
            break;
        case 10:
            if(isolated){
                SendMessageW(host,TRAY_CB,1,WM_RBUTTONUP);
                if(hot_play)SendMessageW(host,WM_HOTKEY,1,0);
                return 1;
            }
            break;
        case 18: return isolated ? 0 : shortcut(0,0);
        case 20:{
            if(isolated || !host || !icon_added)return 0;
            NOTIFYICONDATAW n={0};
            n.cbSize=sizeof(n);n.hWnd=host;n.uID=1;n.uFlags=NIF_INFO;
            n.dwInfoFlags=NIIF_INFO|NIIF_NOSOUND|NIIF_RESPECT_QUIET_TIME;
            StringCchCopyW(n.szInfoTitle,COUNT(n.szInfoTitle),L"桌面玉环有新版本");
            StringCchCopyW(n.szInfo,COUNT(n.szInfo),L"点这里看看更新内容。由你决定何时下载。");
            return Shell_NotifyIconW(NIM_MODIFY,&n);
        }
        case 19:
            if (!isolated) toggle_startup();
            return isolated ? 0 : autostart_choice;
        case 11:
            if(isolated)SendMessageW(host,TRAY_CB,1,WM_LBUTTONUP);
            return 0;
        case 12: return other_fullscreen();
        case 13: rhythm(arg!=0);return listening;
        case 15: return isolated?status:0;
        case 17:{
            HWND room=(HWND)(uintptr_t)arg;
            DWORD pid=0;
            if(!IsWindow(room) || !GetWindowThreadProcessId(room,&pid) || pid!=GetCurrentProcessId() || room==pet)return 0;
            LONG_PTR before=GetWindowLongPtrW(room,GWL_EXSTYLE);
            LONG_PTR after=(before|WS_EX_TOOLWINDOW)&~WS_EX_APPWINDOW;
            if(before!=after){
                int shown=IsWindowVisible(room);
                if(shown)ShowWindow(room,SW_HIDE);
                SetWindowLongPtrW(room,GWL_EXSTYLE,after);
                SetWindowPos(room,NULL,0,0,0,0,SWP_NOACTIVATE|SWP_NOZORDER|SWP_NOMOVE|SWP_NOSIZE|SWP_FRAMECHANGED);
                if(shown)ShowWindow(room,SW_SHOW);
            }
            return !!(GetWindowLongPtrW(room,GWL_EXSTYLE)&WS_EX_TOOLWINDOW);
        }
        case 16:{
            if(!isolated)return 0;
            RAWINPUT r={0};taps=presses=0;
            r.header.dwType=RIM_TYPEKEYBOARD;
            for(int j=0;j<12;j++){r.data.keyboard.Flags=0;aggregate(&r);r.data.keyboard.Flags=RI_KEY_BREAK;aggregate(&r);}
            r.header.dwType=RIM_TYPEMOUSE;
            r.data.mouse.usButtonFlags=RI_MOUSE_LEFT_BUTTON_DOWN|RI_MOUSE_MIDDLE_BUTTON_DOWN;aggregate(&r);
            r.data.mouse.usButtonFlags=RI_MOUSE_LEFT_BUTTON_UP;aggregate(&r);
            return 1;
        }
        case 14:{
            int total=taps|(presses<<8);
            taps=presses=0;return total;
        }
    }
    return 0;
}

