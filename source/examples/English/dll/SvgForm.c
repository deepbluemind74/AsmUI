/* SvgForm.c - a form from form.svg in C, with asmui.dll and asmui_svg.dll. Run tools\Build.ps1 first. Compile in this folder:

   gcc SvgForm.c -municode -mwindows -I..\..\..\build\AsmUI\dll ..\..\..\build\AsmUI\dll\asmui_svg.lib ..\..\..\build\AsmUI\dll\asmui.lib -o SvgForm.exe
   cl /utf-8 SvgForm.c /I..\..\..\build\AsmUI\dll ..\..\..\build\AsmUI\dll\asmui_svg.lib ..\..\..\build\AsmUI\dll\asmui.lib user32.lib

   To run it, put asmui.dll, asmui_svg.dll and examples\English\form.svg next to SvgForm.exe. */

#ifndef UNICODE
#define UNICODE
#endif
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <wchar.h>
#include "asmui_svg.h"

static HWND window;
static intptr_t view, gui, name, mail, size, amount, progress, status, save, cancel;

static void on_event(intptr_t parent, int32_t event, intptr_t handle, intptr_t info)
{
    wchar_t text[40];
    (void)parent;
    (void)event;
    (void)info;
    if (handle == size) {
        swprintf(text, 40, L"%d GB", (int)AUI_ControlGetValue(size));
        AUI_ControlSetText(amount, text);
    }
    if (handle == name || handle == mail) {
        int done = (*AUI_ControlGetText(name) ? 50 : 0) + (*AUI_ControlGetText(mail) ? 50 : 0);
        AUI_ControlSetValue(progress, done);
        AUI_ControlEnable(save, done == 100);
    }
    if (handle == save) AUI_ControlSetText(status, L"Account created");
    if (handle == cancel) PostMessageW(window, WM_CLOSE, 0, 0);
    if (handle == view) AUI_ThemeTitleBar((intptr_t)window); /* AUI_Event_Theme: the theme changed in Windows */
}

static LRESULT CALLBACK window_proc(HWND target, UINT message, WPARAM wparam, LPARAM lparam)
{
    RECT area;
    int dpi = (int)GetDpiForWindow(target);
    switch (message) {
    case WM_SIZE: /* AsmUI uses units that grow with the scaling, Windows uses pixels */
        GetClientRect(target, &area);
        if (view) AUI_ViewResize(view, 0, 0, MulDiv(area.right, 96, dpi), MulDiv(area.bottom, 96, dpi));
        return 0;
    case WM_GETMINMAXINFO: /* not smaller than the design */
        if (!gui) break;
        SetRect(&area, 0, 0, MulDiv(AUISvg_GuiWidth(gui), dpi, 96), MulDiv(AUISvg_GuiHeight(gui), dpi, 96));
        AdjustWindowRectExForDpi(&area, WS_OVERLAPPEDWINDOW, FALSE, 0, (UINT)dpi);
        ((MINMAXINFO *)lparam)->ptMinTrackSize.x = area.right - area.left;
        ((MINMAXINFO *)lparam)->ptMinTrackSize.y = area.bottom - area.top;
        return 0;
    case WM_SETFOCUS:
        if (view) SetFocus((HWND)AUI_ViewWindow(view));
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(target, message, wparam, lparam);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR command, int show)
{
    WNDCLASSW window_class;
    MSG message;
    int dpi;

    (void)previous;
    (void)command;
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    if (AUI_Version() != AUI_VERSION || !AUI_Init()) return 1;
    AUI_EventSetCallback(on_event, 0);
    AUI_ThemeSet(AUI_Theme_System);

    ZeroMemory(&window_class, sizeof window_class);
    window_class.lpfnWndProc = window_proc;
    window_class.hInstance = instance;
    window_class.hCursor = LoadCursorW(NULL, (LPCWSTR)IDC_ARROW);
    window_class.lpszClassName = L"SvgForm";
    RegisterClassW(&window_class);
    dpi = (int)GetDpiForSystem();
    window = CreateWindowExW(0, L"SvgForm", L"Form from SVG in C", WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT,
                             MulDiv(480, dpi, 96), MulDiv(380, dpi, 96), NULL, NULL, instance, NULL);
    if (!window) return 1;
    AUI_ThemeTitleBar((intptr_t)window);

    view = AUI_ViewCreate((intptr_t)window, 0, 0, 100, 100);
    gui = AUISvg_GuiLoad(view, L"form.svg");
    if (!gui) {
        MessageBoxW(window, L"form.svg cannot be loaded.", L"Form", MB_ICONERROR);
        return 1;
    }
    OutputDebugStringW(AUISvg_Report()); /* mistyped and duplicate names */
    name = AUISvg_GuiControl(gui, L"field-name");
    mail = AUISvg_GuiControl(gui, L"field-mail");
    size = AUISvg_GuiControl(gui, L"slider-storage");
    amount = AUISvg_GuiControl(gui, L"label-amount");
    progress = AUISvg_GuiControl(gui, L"progress-level");
    status = AUISvg_GuiControl(gui, L"label-status");
    cancel = AUISvg_GuiControl(gui, L"button-cancel");
    save = AUISvg_GuiControl(gui, L"button-create");
    AUI_LayoutFill(gui, 0);
    AUI_ControlSetValue(size, 50);
    AUI_ControlSetText(amount, L"50 GB");
    AUI_ControlEnable(save, 0);
    AUI_ControlFocus(name);
    SendMessageW(window, WM_SIZE, 0, 0);

    ShowWindow(window, show);
    while (GetMessageW(&message, NULL, 0, 0) > 0) {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    AUI_Shutdown();
    return (int)message.wParam;
}
