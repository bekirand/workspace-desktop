#pragma once
#include <dwmapi.h>
#include <initializer_list>

// Per-dialog state only. The copy hook can run on multiple Explorer threads.
namespace wd {
struct Warning {
    HINSTANCE instance;
    UINT op;
    bool ru, dark;
    PCWSTR path;
    DWORD status;
    PCWSTR report;
    int counts[5]{};
    HWND win{}, details{}, more{}, cancel{}, proceed{}, heading{}, location{}, reason{}, rows[5]{}, values[5]{};
    HFONT normal{}, bold{}, large{};
    HBRUSH paper{};
    HICON icon{};
    int dpi=96, n=0;
    bool expanded=false, incomplete=false;
    COLORREF bg{}, ink{}, muted{}, accent{}, risk{}, edge{}, tint{};
    ~Warning(){
        for(auto f:{normal,bold,large})if(f)DeleteObject(f);
        if(paper)DeleteObject(paper);
        if(icon)DestroyIcon(icon);
    }
    PCWSTR t(PCWSTR r,PCWSTR e)const{return ru?r:e;}
    int px(int v)const{return MulDiv(v,dpi,96);}
    HFONT font(int size,int weight){
        return CreateFontW(-px(size),0,0,0,weight,FALSE,FALSE,FALSE,DEFAULT_CHARSET,
            OUT_DEFAULT_PRECIS,CLIP_DEFAULT_PRECIS,CLEARTYPE_QUALITY,DEFAULT_PITCH,L"Segoe UI");
    }
    HWND child(PCWSTR cls,PCWSTR text,DWORD style,int id){
        return CreateWindowExW(0,cls,text,WS_CHILD|WS_VISIBLE|style,0,0,1,1,win,
            reinterpret_cast<HMENU>(static_cast<INT_PTR>(id)),instance,nullptr);
    }
    HWND label(PCWSTR text,DWORD style=0){return child(L"STATIC",text,SS_NOPREFIX|style,-1);}
    HWND button(PCWSTR name,int id){return child(L"BUTTON",name,BS_OWNERDRAW|WS_TABSTOP,id);}
    bool init(HWND h){
        win=h;
        bg=dark?RGB(19,31,48):RGB(255,255,255);
        ink=dark?RGB(242,247,252):RGB(19,38,64);
        muted=dark?RGB(184,203,223):RGB(66,89,116);
        accent=dark?RGB(116,222,207):RGB(18,99,201);
        edge=dark?RGB(65,86,112):RGB(204,216,230);
        tint=dark?RGB(32,55,80):RGB(234,243,255);
        if(status!=10 && report[1500]==0x3131 && report[1501]==0x5744)
            CopyMemory(counts,report+1502,sizeof(counts));
        for(auto count:counts)if(count<0)return false;
        incomplete=status!=1;
        bool del=op==FO_DELETE, move=op==FO_MOVE;
        risk=del?(dark?RGB(255,165,154):RGB(176,48,48)):
            move||incomplete||counts[3]||counts[4]?(dark?RGB(255,202,112):RGB(145,82,0)):accent;
        paper=CreateSolidBrush(bg);
        if(!paper)return false;
        BOOL theme=dark;
        DwmSetWindowAttribute(win,20,&theme,sizeof(theme));
        SetWindowTextW(win,L"Workspace Desktop  ·  GitGuard");
        heading=label(del?t(L"Удалить папку?",L"Delete this folder?"):
            move?t(L"Переместить папку?",L"Move this folder?"):t(L"Переименовать папку?",L"Rename this folder?"));
        location=label(path,SS_PATHELLIPSIS);
        reason=label(incomplete?t(L"Проверка Git не завершена. Продолжая, вы рискуете потерять данные или нарушить связи между проектами.",L"Git check incomplete. Continuing could lose local work or break project links."):del?t(L"При удалении можно потерять локальные изменения или историю Git.",L"Deleting this folder could remove local work or Git history."):
            t(L"Ссылки на прежний путь могут перестать работать.",L"References to the current path may stop working."));
        if(!heading||!location||!reason)return false;
        PCWSTR labels[]={t(L"Файлы с незакоммиченными изменениями",L"Files with uncommitted changes"),
            t(L"Неотслеживаемые файлы",L"Untracked files"),
            t(L"Ветки с коммитами вне известных удалённых веток",L"Branches with commits absent from known remote branches"),
            t(L"Связанные рабочие деревья Git",L"Linked Git worktrees"),
            t(L"Отдельные хранилища или служебные папки Git",L"Separate Git storage or metadata directories")};
        for(int i=0;i<5;i++)if(counts[i]){
            WCHAR value[16];StringCchPrintfW(value,16,L"%d",counts[i]);
            rows[n]=label(labels[i]);values[n]=label(value,SS_RIGHT);
            if(!rows[n]||!values[n])return false;
            n++;
        }
        expanded=!n && status!=10;
        WCHAR body[2600];
        size_t j=0;
        for(auto p=report;*p;p++){
            if(j+2>=2600)return false;
            if(*p==L'\n')body[j++]=L'\r';
            body[j++]=*p;
        }
        body[j]=0;
        cancel=button(t(L"Отмена",L"Cancel"),IDCANCEL);
        proceed=button(del?t(L"Всё равно удалить",L"Delete anyway"):
            move?t(L"Всё равно переместить",L"Move anyway"):t(L"Всё равно переименовать",L"Rename anyway"),IDYES);
        more=button(t(L"Подробнее",L"Show details"),100);
        details=child(L"EDIT",body,ES_READONLY|ES_MULTILINE|WS_VSCROLL|WS_TABSTOP,101);
        if(!cancel||!proceed||!more||!details)return false;
        SendMessageW(win,DM_SETDEFID,IDCANCEL,0);
        return layout(GetDpiForWindow(win),nullptr);
    }
    bool layout(int scale,const RECT* suggested){
        dpi=scale?scale:96;
        for(auto f:{normal,bold,large})if(f)DeleteObject(f);
        normal=font(14,400);bold=font(14,600);large=font(22,600);
        if(!normal||!bold||!large)return false;
        HICON next=static_cast<HICON>(LoadImageW(instance,MAKEINTRESOURCEW(101),IMAGE_ICON,px(32),px(32),0));
        if(!next)return false;
        SendMessageW(win,WM_SETICON,ICON_SMALL,reinterpret_cast<LPARAM>(next));
        if(icon)DestroyIcon(icon);
        icon=next;
        MONITORINFO mi{sizeof(mi)};
        auto monitor=suggested?MonitorFromRect(suggested,MONITOR_DEFAULTTONEAREST):
            MonitorFromWindow(GetWindow(win,GW_OWNER),MONITOR_DEFAULTTOPRIMARY);
        if(!GetMonitorInfoW(monitor,&mi))return false;
        RECT area=mi.rcWork;
        int w=550, foot=(n?142:132)+29*n;
        RECT r{0,0,px(w),px(foot+76)};
        AdjustWindowRectExForDpi(&r,GetWindowLongW(win,GWL_STYLE),FALSE,GetWindowLongW(win,GWL_EXSTYLE),dpi);
        int width=r.right-r.left,height=r.bottom-r.top;
        int space=area.bottom-area.top-height-8;
        if(space<0||width>area.right-area.left)return false;
        int extra=min(158,MulDiv(space,96,dpi));
        if(extra<60 && status!=10)return false;
        if(expanded)height+=px(extra);
        RECT old{};GetWindowRect(win,&old);
        int x=suggested?suggested->left:(area.left+area.right-width)/2;
        int y=suggested?suggested->top:(area.top+area.bottom-height)/2;
        if(!suggested && IsWindowVisible(win)){x=old.left;y=old.top;}
        SetWindowPos(win,nullptr,max(area.left,min(x,area.right-width)),max(area.top,min(y,area.bottom-height)),
            width,height,SWP_NOZORDER|SWP_NOACTIVATE);
        auto place=[&](HWND c,int left,int top,int cx,int cy,HFONT face){
            SendMessageW(c,WM_SETFONT,reinterpret_cast<WPARAM>(face),FALSE);
            MoveWindow(c,px(left),px(top),px(cx),px(cy),TRUE);
        };
        place(heading,66,19,w-90,32,large);
        place(location,24,56,w-48,21,bold);
        place(reason,24,86,w-48,42,normal);
        for(int i=0;i<n;i++){
            place(rows[i],24,132+i*29,w-120,24,normal);
            place(values[i],w-93,132+i*29,68,24,bold);
        }
        ShowWindow(details,expanded?SW_SHOW:SW_HIDE);
        if(expanded){
            WCHAR body[2600];
            HDC dc=GetDC(location);auto oldFace=SelectObject(dc,bold);
            SIZE size{};GetTextExtentPoint32W(dc,path,lstrlenW(path),&size);
            SelectObject(dc,oldFace);ReleaseDC(location,dc);
            if(size.cx>px(w-48)){
                GetWindowTextW(details,body,2600);
                if(wcsncmp(body,path,wcslen(path))!=0){
                    WCHAR full[2600];
                    if(FAILED(StringCchPrintfW(full,2600,L"%s\r\n\r\n%s",path,body)))return false;
                    SetWindowTextW(details,full);
                }
            }
            place(details,24,foot,w-48,extra-12,normal);
            foot+=extra;
        }
        SetWindowTextW(more,expanded?t(L"Свернуть",L"Hide details"):t(L"Подробнее",L"Show details"));
        place(more,16,foot+18,116,38,bold);
        ShowWindow(more,n?SW_SHOW:SW_HIDE);
        place(proceed,194,foot+18,218,38,bold);
        place(cancel,422,foot+18,104,38,bold);
        InvalidateRect(win,nullptr,TRUE);
        return true;
    }
    void draw(const DRAWITEMSTRUCT& d){
        bool primary=d.hwndItem==cancel, quiet=d.hwndItem==more;
        RECT r=d.rcItem;
        FillRect(d.hDC,&r,paper);
        bool hot=(d.itemState&(ODS_SELECTED|ODS_HOTLIGHT))!=0;
        COLORREF fill=primary?accent:hot?tint:bg;
        COLORREF fg=primary?(dark?RGB(7,30,48):RGB(255,255,255)):quiet?accent:op==FO_DELETE?risk:ink;
        int saved=SaveDC(d.hDC);
        SelectObject(d.hDC,GetStockObject(DC_BRUSH));SetDCBrushColor(d.hDC,fill);
        SelectObject(d.hDC,GetStockObject(DC_PEN));SetDCPenColor(d.hDC,primary||quiet?fill:edge);
        RoundRect(d.hDC,0,0,r.right,r.bottom,px(12),px(12));
        SelectObject(d.hDC,bold);SetTextColor(d.hDC,fg);SetBkMode(d.hDC,TRANSPARENT);
        WCHAR text[80];GetWindowTextW(d.hwndItem,text,80);
        if(d.itemState&ODS_SELECTED)OffsetRect(&r,0,px(1));
        DrawTextW(d.hDC,text,-1,&r,DT_SINGLELINE|DT_CENTER|DT_VCENTER|DT_NOPREFIX);
        if(d.itemState&ODS_FOCUS){InflateRect(&r,-px(4),-px(4));DrawFocusRect(d.hDC,&r);}
        RestoreDC(d.hDC,saved);
    }
    static INT_PTR CALLBACK proc(HWND h,UINT msg,WPARAM wp,LPARAM lp){
        auto s=reinterpret_cast<Warning*>(GetWindowLongPtrW(h,DWLP_USER));
        if(msg==WM_INITDIALOG){
            s=reinterpret_cast<Warning*>(lp);
            SetWindowLongPtrW(h,DWLP_USER,lp);
            if(!s->init(h))EndDialog(h,-1);
            else SetFocus(s->cancel);
            return FALSE;
        }
        if(!s)return FALSE;
        switch(msg){
        case WM_DPICHANGED:
            if(!s->layout(LOWORD(wp),reinterpret_cast<RECT*>(lp)))EndDialog(h,-1);
            return TRUE;
        case WM_PRINTCLIENT:
        case WM_PAINT:{
            PAINTSTRUCT ps{};
            auto dc=msg==WM_PAINT?BeginPaint(h,&ps):reinterpret_cast<HDC>(wp);
            if(s->icon)DrawIconEx(dc,s->px(22),s->px(17),s->icon,s->px(32),s->px(32),0,nullptr,DI_NORMAL);
            RECT client;GetClientRect(h,&client);
            client.top=client.bottom-s->px(76);client.bottom=client.top+1;
            SetDCBrushColor(dc,s->edge);FillRect(dc,&client,static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
            if(msg==WM_PAINT)EndPaint(h,&ps);
            return TRUE;
        }
        case WM_CTLCOLORDLG:return reinterpret_cast<INT_PTR>(s->paper);
        case WM_CTLCOLORSTATIC:{
            auto dc=reinterpret_cast<HDC>(wp);
            auto item=reinterpret_cast<HWND>(lp);
            SetBkColor(dc,s->bg);
            SetTextColor(dc,item==s->heading?s->risk:item==s->reason||item==s->details?s->muted:s->ink);
            return reinterpret_cast<INT_PTR>(s->paper);
        }
        case WM_DRAWITEM:s->draw(*reinterpret_cast<DRAWITEMSTRUCT*>(lp));return TRUE;
        case WM_CLOSE:EndDialog(h,IDCANCEL);return TRUE;
        case WM_COMMAND:
            if(HIWORD(wp)!=BN_CLICKED)return FALSE;
            switch(LOWORD(wp)){
            case IDYES:EndDialog(h,IDYES);return TRUE;
            case IDCANCEL:EndDialog(h,IDCANCEL);return TRUE;
            case 100:s->expanded=!s->expanded;if(!s->layout(s->dpi,nullptr))EndDialog(h,-1);return TRUE;
            }
        }
        return FALSE;
    }
    INT_PTR show(HWND owner){
        struct alignas(4) Empty {DLGTEMPLATE dlg; WORD menu,cls,title;} box{};
        box.dlg.style=WS_POPUP|WS_CAPTION|WS_SYSMENU|DS_MODALFRAME|DS_CENTER;
        return DialogBoxIndirectParamW(instance,&box.dlg,owner,proc,reinterpret_cast<LPARAM>(this));
    }
};
}
inline INT_PTR WarnGit(HINSTANCE instance,HWND owner,UINT op,bool ru,PCWSTR src,DWORD status,PCWSTR result){
    HIGHCONTRASTW hc{sizeof(hc)};
    if(!SystemParametersInfoW(SPI_GETHIGHCONTRAST,sizeof(hc),&hc,0)||(hc.dwFlags&HCF_HIGHCONTRASTON))return -1;
    DWORD light=1,bytes=sizeof(light);
    RegGetValueW(HKEY_CURRENT_USER,L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
        L"AppsUseLightTheme",RRF_RT_REG_DWORD,nullptr,&light,&bytes);
    wd::Warning dialog{instance,op,ru,!light,src,status,result};
    return dialog.show(owner);
}
