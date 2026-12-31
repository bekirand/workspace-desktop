// Empty fixtures only. No path arguments accepted.
#define UNICODE
#define _UNICODE
#include <windows.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <wrl/client.h>
#include <cstdio>
#include <string>
using namespace Microsoft::WRL;
using namespace std;
static bool folder(const wstring &path){
    auto a=GetFileAttributesW(path.c_str());
    return a!=INVALID_FILE_ATTRIBUTES && (a&FILE_ATTRIBUTE_DIRECTORY) && !(a&FILE_ATTRIBUTE_REPARSE_POINT);
}
static HRESULT modern(UINT op,PCWSTR src,PCWSTR target,PCWSTR name,DWORD extra=0,HWND owner=nullptr){
    ComPtr<IFileOperation> file;
    HRESULT hr=CoCreateInstance(CLSID_FileOperation,nullptr,CLSCTX_INPROC_SERVER,IID_PPV_ARGS(&file));
    if(FAILED(hr))return hr;
    if(owner && FAILED(hr=file->SetOwnerWindow(owner)))return hr;
    hr=file->SetOperationFlags(FOF_SILENT|FOF_NOERRORUI|FOF_NOCONFIRMATION|FOF_NOCONFIRMMKDIR|extra);
    if(FAILED(hr))return hr;
    ComPtr<IShellItem> from,to;
    hr=SHCreateItemFromParsingName(src,nullptr,IID_PPV_ARGS(&from));
    if(FAILED(hr))return hr;
    if(op==FO_MOVE){
        hr=SHCreateItemFromParsingName(target,nullptr,IID_PPV_ARGS(&to));
        if(FAILED(hr))return hr;
        hr=file->MoveItem(from.Get(),to.Get(),nullptr,nullptr);
    }else if(op==FO_RENAME)hr=file->RenameItem(from.Get(),name,nullptr);
    else hr=file->DeleteItem(from.Get(),nullptr);
    if(FAILED(hr))return hr;
    hr=file->PerformOperations();
    BOOL aborted=FALSE;file->GetAnyOperationsAborted(&aborted);
    return aborted?HRESULT_FROM_WIN32(ERROR_CANCELLED):hr;
}
// Fixed disposable fixtures only. The test runner creates these directories.
int wmain(){
    if(FAILED(CoInitializeEx(nullptr,COINIT_APARTMENTTHREADED)))return 5;
    WCHAR buf[MAX_PATH];if(GetModuleFileNameW(nullptr,buf,MAX_PATH)>=MAX_PATH)return 2;
    wstring root=buf;root.resize(root.rfind(L'\\'));
    auto cases=root+L"\\Cases",dst=cases+L"\\Target";
    if(!folder(root)||!folder(cases)||!folder(dst))return 3;
    int failures=0;
    for(auto leaf:{L"Dirty",L"Fresh",L"Private",L"Shared",L"Linked",L"Parent",L"Clean",L"Plain"}){
        auto src=cases+L"\\"+leaf;
        if(!folder(src))return 4;
        bool stop=wcscmp(leaf,L"Clean")&&wcscmp(leaf,L"Plain");

        UINT op=!wcscmp(leaf,L"Fresh")?FO_MOVE:FO_RENAME;
        auto next=wstring(leaf)+L"-Done";
        auto hr=modern(op,src.c_str(),dst.c_str(),next.c_str());
        bool ok=stop?(hr==HRESULT_FROM_WIN32(ERROR_CANCELLED)&&folder(src)):
                     (hr==S_OK&&!folder(src)&&folder(cases+L"\\"+next));
        wprintf(L"%s %s %08lX\n",leaf,ok?L"PASS":L"FAIL",hr);
        if(!ok)++failures;
    }
    CoUninitialize();return failures;
}
