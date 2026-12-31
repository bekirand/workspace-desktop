// Opt-in Git guard for Explorer. No Git code runs in the shell process.
#define UNICODE
#define _UNICODE
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <strsafe.h>
#include <new>
#include <cstring>

#include "Warning.h"
#ifdef WD_INSTALLED
static const GUID clsid={0xc6ff5128,0x4460,0x488b,{0x8f,0x02,0xd1,0x94,0x6a,0x75,0x32,0xc0}};
#define INSPECT_NAME L"%sGitInspect.exe"
#define CONFIG_NAME L"%sGitGuard.txt"
#else
static const GUID clsid={0x397874a9,0x4e06,0x434c,{0xba,0x33,0xf0,0x89,0xce,0xf2,0x99,0x7d}};
#define INSPECT_NAME L"%sInspect.exe"
#define CONFIG_NAME L"%sScope.txt"
#endif
static LONG live=0;
static HMODULE module;
BOOL WINAPI DllMain(HMODULE h,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) module=h;
    return TRUE;
}

static bool same(PCWSTR a,PCWSTR b) {
    return CompareStringOrdinal(a,-1,b,-1,TRUE)==CSTR_EQUAL;
}
static bool baseDir(WCHAR (&path)[MAX_PATH]) {
    const auto n=GetModuleFileNameW(module,path,MAX_PATH);
    if(!n || n>=MAX_PATH) return false;
    auto last=wcsrchr(path,L'\\');
    if(!last) return false;
    last[1]=0;
    return true;
}
static bool active(PCWSTR root) {
    WCHAR path[MAX_PATH];
#ifdef WD_INSTALLED
    if(FAILED(StringCchPrintfW(path,MAX_PATH,L"%sInstalled-WD1.json",root)))return false;
    return GetFileAttributesW(path)!=INVALID_FILE_ATTRIBUTES;
#else
    if(FAILED(StringCchPrintfW(path,MAX_PATH,L"%sActive.lab",root))) return false;
    WIN32_FILE_ATTRIBUTE_DATA data{};
    if(!GetFileAttributesExW(path,GetFileExInfoStandard,&data))return false;
    FILETIME now;GetSystemTimeAsFileTime(&now);
    auto ticks=[](FILETIME f){return (ULONGLONG(f.dwHighDateTime)<<32)|f.dwLowDateTime;};
    return ticks(now)-ticks(data.ftLastWriteTime)<15ULL*60*10000000;
#endif
}
static bool folder(PCWSTR path){
    DWORD a=GetFileAttributesW(path);
    return a!=INVALID_FILE_ATTRIBUTES && (a&FILE_ATTRIBUTE_DIRECTORY) && !(a&FILE_ATTRIBUTE_REPARSE_POINT);
}

struct Handle {
    HANDLE h;
    explicit Handle(HANDLE value):h(value){}
    ~Handle(){if(h && h!=INVALID_HANDLE_VALUE)CloseHandle(h);}
    Handle(const Handle&)=delete;
};
static DWORD inspect(PCWSTR home,PCWSTR scope,PCWSTR src,bool ru,WCHAR (&out)[2048]){
    GUID g{}; WCHAR token[48],cmd[1300],exe[MAX_PATH];
    if(FAILED(CoCreateGuid(&g))||!StringFromGUID2(g,token,48))return 10;
    Handle map(CreateFileMappingW(INVALID_HANDLE_VALUE,nullptr,PAGE_READWRITE,0,sizeof(out),token));
    if(!map.h||GetLastError()==ERROR_ALREADY_EXISTS)return 10;
    Handle job(CreateJobObjectW(nullptr,nullptr));
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION li{};
    li.BasicLimitInformation.LimitFlags=JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    if(!job.h||!SetInformationJobObject(job.h,JobObjectExtendedLimitInformation,&li,sizeof(li)))return 10;
    if(FAILED(StringCchPrintfW(exe,MAX_PATH,INSPECT_NAME,home))||
       FAILED(StringCchPrintfW(cmd,1300,L"\"%s\" \"%s\" \"%s\" %s %s",exe,scope,src,ru?L"ru":L"en",token)))return 10;
    STARTUPINFOW si{};si.cb=sizeof(si);PROCESS_INFORMATION pi{};
    if(!CreateProcessW(exe,cmd,nullptr,nullptr,FALSE,CREATE_NO_WINDOW|CREATE_SUSPENDED,nullptr,home,&si,&pi))return 10;
    Handle process(pi.hProcess),thread(pi.hThread);
    if(!AssignProcessToJobObject(job.h,process.h)){TerminateProcess(process.h,10);return 10;}
    if(ResumeThread(thread.h)==DWORD(-1)||WaitForSingleObject(process.h,4000)!=WAIT_OBJECT_0)return 10;
    DWORD code=10;
    if(!GetExitCodeProcess(process.h,&code))return 10;
    if(code==0)return 0;
    auto msg=MapViewOfFile(map.h,FILE_MAP_READ,0,0,sizeof(out));
    if(msg){CopyMemory(out,msg,sizeof(out));out[2047]=0;UnmapViewOfFile(msg);}
    return (code==1||code==2)&&out[0]?code:10;
}
static bool scopeFor(PCWSTR home,WCHAR (&scope)[MAX_PATH],bool &ru){
    WCHAR path[MAX_PATH];
    if(FAILED(StringCchPrintfW(path,MAX_PATH,CONFIG_NAME,home)))return false;
    Handle file(CreateFileW(path,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,FILE_FLAG_OPEN_REPARSE_POINT,nullptr));
    if(file.h==INVALID_HANDLE_VALUE)return false;
    DWORD n=0;
    if(!ReadFile(file.h,scope,sizeof(scope),&n,nullptr)||n<10||n>=sizeof(scope)||n%2)return false;
    scope[n/2]=0;
    if(scope[0]!=L'R'&&scope[0]!=L'E'&&scope[0]!=L'A')return false;
    ru=scope[0]==L'R'||(scope[0]==L'A'&&PRIMARYLANGID(GetUserDefaultUILanguage())==LANG_RUSSIAN);
    MoveMemory(scope,scope+1,n-2);scope[n/2-1]=0;
    return scope[1]==L':'&&scope[2]==L'\\'&&!wcschr(scope,L'"');
}
class Probe final : public ICopyHookW {
    LONG refs=1;
public:
    Probe(){InterlockedIncrement(&live);}
    ~Probe(){InterlockedDecrement(&live);}
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id,void** pp) override{
        if(!pp)return E_POINTER;
        *pp=nullptr;
        if(id!=IID_IUnknown && id!=__uuidof(ICopyHookW))return E_NOINTERFACE;
        *pp=static_cast<ICopyHookW*>(this);AddRef();return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override {return InterlockedIncrement(&refs);}
    ULONG STDMETHODCALLTYPE Release() override {auto n=InterlockedDecrement(&refs);if(!n)delete this;return n;}
    UINT STDMETHODCALLTYPE CopyCallback(HWND owner,UINT op,UINT,PCWSTR src,DWORD,PCWSTR,DWORD) override {
        if(!src || (op!=FO_RENAME && op!=FO_MOVE && op!=FO_DELETE))return IDYES;
        WCHAR home[MAX_PATH],scope[MAX_PATH],host[MAX_PATH];bool ru=false;
        DWORD len=GetModuleFileNameW(nullptr,host,MAX_PATH);
        if(!len||len>=MAX_PATH||!baseDir(home))return IDYES;
        auto name=wcsrchr(host,L'\\');
#ifdef WD_INSTALLED
        constexpr bool automated=false;
#else
        WCHAR test[MAX_PATH];
        if(FAILED(StringCchPrintfW(test,MAX_PATH,L"%sExercise.exe",home)))return IDYES;
        bool automated=same(test,host);
#endif
        if(!automated&&(!name||!same(name+1,L"explorer.exe")))return IDYES;
        if(!active(home)||!scopeFor(home,scope,ru))return IDYES;
        const int n=lstrlenW(scope);
        if(lstrlenW(src)<n||CompareStringOrdinal(src,n,scope,n,TRUE)!=CSTR_EQUAL||
           (src[n]!=0&&src[n]!=L'\\')||!folder(src)||wcschr(src,L'"'))return IDYES;
#ifdef WD_INSTALLED
        // Location history can change the language while Explorer keeps this DLL loaded.
        WCHAR langPath[MAX_PATH];
        if(SUCCEEDED(StringCchPrintfW(langPath,MAX_PATH,L"%sLanguage.txt",home))){
            Handle lang(CreateFileW(langPath,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_DELETE,nullptr,
                                    OPEN_EXISTING,FILE_FLAG_OPEN_REPARSE_POINT,nullptr));
            char mode[8]{};DWORD count=0;
            if(lang.h!=INVALID_HANDLE_VALUE && ReadFile(lang.h,mode,sizeof(mode)-1,&count,nullptr)){
                if(!strcmp(mode,"ru"))ru=true;
                else if(!strcmp(mode,"en"))ru=false;
                else if(!strcmp(mode,"auto"))ru=PRIMARYLANGID(GetUserDefaultUILanguage())==LANG_RUSSIAN;
            }
        }
#endif
        WCHAR result[2048]{},question[2700];
        DWORD code=inspect(home,scope,src,ru,result);
        if(!code)return IDYES;
#ifndef WD_INSTALLED
        if(automated)return code==1?IDCANCEL:IDNO;
#endif
        if(code==10)StringCchCopyW(result,2048,ru?L"Не удалось завершить проверку Git.":L"Git check could not finish.");
        const INT_PTR answer=WarnGit(module,owner,op,ru,src,code,result);
        if(answer!=-1)return answer==IDYES?IDYES:IDCANCEL;
        PCWSTR action=op==FO_RENAME?(ru?L"Переименовать":L"Rename"):
                      op==FO_MOVE?(ru?L"Переместить":L"Move"):(ru?L"Удалить":L"Delete");
        PCWSTR reason=op==FO_DELETE?(ru?L"Можно потерять локальные данные.":L"Local work may be lost."):
                                   (ru?L"Ссылки на прежний путь могут перестать работать.":L"References to the old path may break.");
        StringCchPrintfW(question,2700,L"%s «%s»?\n%s\n\n%s\n\n%s",action,src,reason,result,
                         ru?L"Да — продолжить. Нет — отменить.":L"Yes to continue. No to cancel.");
        return MessageBoxW(owner,question,L"Workspace Desktop | Git",MB_YESNO|MB_DEFBUTTON2|MB_ICONWARNING|MB_SETFOREGROUND)==IDYES?IDYES:IDCANCEL;
    }
};
class Factory final : public IClassFactory {
    LONG refs=1;
public:
    Factory(){InterlockedIncrement(&live);}
    ~Factory(){InterlockedDecrement(&live);}
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id,void** pp) override{
        if(!pp)return E_POINTER;
        *pp=nullptr;if(id!=IID_IUnknown && id!=IID_IClassFactory)return E_NOINTERFACE;
        *pp=static_cast<IClassFactory*>(this);AddRef();return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override{return InterlockedIncrement(&refs);}
    ULONG STDMETHODCALLTYPE Release() override{auto n=InterlockedDecrement(&refs);if(!n)delete this;return n;}
    HRESULT STDMETHODCALLTYPE CreateInstance(IUnknown* outer,REFIID id,void** pp) override{
        if(!pp)return E_POINTER;
        *pp=nullptr;if(outer)return CLASS_E_NOAGGREGATION;
        auto obj=new(std::nothrow) Probe;
        if(!obj)return E_OUTOFMEMORY;
        auto hr=obj->QueryInterface(id,pp);obj->Release();return hr;
    }
    HRESULT STDMETHODCALLTYPE LockServer(BOOL lock) override{InterlockedExchangeAdd(&live,lock?1:-1);return S_OK;}
};
STDAPI DllCanUnloadNow(){
    return InterlockedCompareExchange(&live,0,0)==0?S_OK:S_FALSE;
}
STDAPI DllGetClassObject(REFCLSID c,REFIID i,void** pp){
    if(!pp)return E_POINTER;
    *pp=nullptr;if(c!=clsid)return CLASS_E_CLASSNOTAVAILABLE;
    auto f=new(std::nothrow) Factory;
    if(!f)return E_OUTOFMEMORY;
    auto hr=f->QueryInterface(i,pp);f->Release();return hr;
}
