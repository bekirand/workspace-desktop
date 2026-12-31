// Render only this test process's own hidden controls. No Explorer registration.
#define UNICODE
#define _UNICODE
#include <windows.h>
#include <shellapi.h>
#include <strsafe.h>
#include <cstdio>
#include "Warning.h"

static void check(bool ok){if(!ok)ExitProcess(3);}
static void render(HWND h,PCWSTR file){
    RECT r;GetClientRect(h,&r);
    BITMAPINFO bi{};
    auto& head=bi.bmiHeader;
    head.biSize=sizeof(head);head.biWidth=r.right;head.biHeight=-r.bottom;
    head.biPlanes=1;head.biBitCount=32;head.biSizeImage=r.right*r.bottom*4;
    void* bits=nullptr;
    auto dc=CreateCompatibleDC(nullptr);
    auto bmp=CreateDIBSection(dc,&bi,DIB_RGB_COLORS,&bits,nullptr,0);
    check(bmp&&dc);
    auto prev=SelectObject(dc,bmp);
    auto brush=reinterpret_cast<HBRUSH>(SendMessage(h,WM_CTLCOLORDLG,reinterpret_cast<WPARAM>(dc),0));
    FillRect(dc,&r,brush);
    SendMessage(h,WM_PRINTCLIENT,reinterpret_cast<WPARAM>(dc),PRF_CLIENT);
    for(HWND c=GetWindow(h,GW_CHILD);c;c=GetWindow(c,GW_HWNDNEXT)){
        if(!(GetWindowLong(c,GWL_STYLE)&WS_VISIBLE))continue;
        RECT b;GetWindowRect(c,&b);MapWindowPoints(nullptr,h,reinterpret_cast<POINT*>(&b),2);
        check(b.bottom<=r.bottom&&b.right<=r.right);
        int saved=SaveDC(dc);
        IntersectClipRect(dc,b.left,b.top,b.right,b.bottom);
        SetViewportOrgEx(dc,b.left,b.top,nullptr);
        SendMessage(c,WM_PRINT,reinterpret_cast<WPARAM>(dc),PRF_CLIENT|PRF_NONCLIENT|PRF_ERASEBKGND);
        RestoreDC(dc,saved);
    }
    GdiFlush();
    BITMAPFILEHEADER f{};f.bfType=0x4d42;f.bfOffBits=sizeof(f)+sizeof(head);f.bfSize=f.bfOffBits+head.biSizeImage;
    FILE* out=nullptr;check(!_wfopen_s(&out,file,L"wb"));
    fwrite(&f,sizeof(f),1,out);fwrite(&head,sizeof(head),1,out);fwrite(bits,head.biSizeImage,1,out);fclose(out);
    SelectObject(dc,prev);DeleteObject(bmp);DeleteDC(dc);
}
static UINT key;
static INT_PTR CALLBACK test(HWND h,UINT msg,WPARAM wp,LPARAM lp){
    if(msg==WM_INITDIALOG){
        auto s=reinterpret_cast<wd::Warning*>(lp);
        wd::Warning::proc(h,msg,wp,lp);
        check(GetFocus()==s->cancel);
        check(s->layout(96,nullptr));
        if(key){
            MSG m{};m.hwnd=s->cancel;m.message=WM_KEYDOWN;m.wParam=key;
            check(IsDialogMessageW(h,&m)!=FALSE);
            return FALSE;
        }
        if(s->op==FO_DELETE){
            render(h,L"delete.bmp");
            SendMessage(s->more,BM_CLICK,0,0);
            check(s->expanded);
            render(h,L"details.bmp");
            SendMessage(s->more,BM_CLICK,0,0);
            check(!s->expanded);
            SendMessage(h,WM_CLOSE,0,0);
        }else if(s->op==FO_MOVE){
            render(h,L"move.bmp");
            s->path=L"D:\\Projects\\Research\\Documents\\Archive\\2026\\Long path with spaces\\Examples\\Projects\\Atlas";
            SetWindowTextW(s->location,s->path);
            check(s->layout(144,nullptr));
            render(h,L"long.bmp");
            SendMessage(s->proceed,BM_CLICK,0,0);
        }else{
            check(s->layout(120,nullptr));
            render(h,L"incomplete.bmp");
            SendMessage(s->cancel,BM_CLICK,0,0);
        }
        return FALSE;
    }
    return wd::Warning::proc(h,msg,wp,lp);
}
int main(){
    WCHAR report[2048]=L"Atlas\n• Незакоммиченные изменения: 1 (src/main.cpp)\n• Неотслеживаемые файлы: 2 (notes.md, draft.txt)\n• Ветки с коммитами вне известных удалённых веток: 1 (feature/search)\n• Связанные рабочие деревья: 1 (D:\\Projects\\Atlas-test)";
    int data[]={0x57443131,1,2,1,1,0};
    CopyMemory(report+1500,data,sizeof(data));
    for(UINT op:{FO_DELETE,FO_MOVE,FO_RENAME}){
        wd::Warning s{GetModuleHandle(nullptr),op,op!=FO_MOVE,op!=FO_DELETE,L"D:\\Projects\\Atlas",
            op==FO_RENAME?10u:1u,op==FO_RENAME?L"Не удалось завершить проверку Git.":report};
        struct alignas(4) Empty{DLGTEMPLATE dlg; WORD menu,cls,title;} box{};
        box.dlg.style=WS_POPUP|WS_CAPTION|WS_SYSMENU|DS_MODALFRAME;
        if(op==FO_DELETE){
            for(UINT vk:{VK_ESCAPE,VK_RETURN}){
                key=vk;
                wd::Warning k{s.instance,op,true,false,s.path,1,report};
                check(DialogBoxIndirectParamW(s.instance,&box.dlg,nullptr,test,reinterpret_cast<LPARAM>(&k))==IDCANCEL);
            }
            key=0;
        }
        auto code=DialogBoxIndirectParamW(s.instance,&box.dlg,nullptr,test,reinterpret_cast<LPARAM>(&s));
        check(code==(op==FO_MOVE?IDYES:IDCANCEL));
    }
    puts("PASS Enter, Escape, warning controls, details, close, cancel, proceed");
}
