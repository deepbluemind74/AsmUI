/* HalloWelt.c - AsmUI in C, nur mit asmui.dll. Vorher tools\Build.ps1 ausführen, dann in diesem Ordner:

   gcc HalloWelt.c -municode -mwindows -I..\..\..\build\AsmUI\dll ..\..\..\build\AsmUI\dll\asmui.lib -o HalloWelt.exe
   cl /utf-8 HalloWelt.c /I..\..\..\build\AsmUI\dll ..\..\..\build\AsmUI\dll\asmui.lib user32.lib

   Zum Starten gehört asmui.dll neben HalloWelt.exe. */

#ifndef UNICODE
#define UNICODE
#endif
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <wchar.h>
#include "asmui.h"

static intptr_t view, name, button, label;

/* AsmUI rechnet in Einheiten, die mit der Skalierung wachsen, Windows in Pixeln */
static void resize_view(HWND window)
{
    RECT client;
    int dpi = (int)GetDpiForWindow(window);
    GetClientRect(window, &client);
    AUI_ViewResize(view, 0, 0, MulDiv(client.right, 96, dpi), MulDiv(client.bottom, 96, dpi));
}

static void greet(void)
{
    wchar_t text[300] = L"";
    const wchar_t *typed = AUI_ControlGetText(name); /* gehört AsmUI */
    swprintf(text, 300, L"Hallo %ls!", typed && *typed ? typed : L"Welt");
    AUI_ControlSetText(label, text);
}

/* Bekommt alle Ereignisse, sobald die Schleife in wWinMain Nachrichten abholt */
static void on_event(intptr_t window, int32_t event, intptr_t handle, intptr_t info)
{
    (void)window;
    (void)info;
    if (event == AUI_Event_Click && handle == button) greet();
}

static LRESULT CALLBACK window_proc(HWND window, UINT message, WPARAM wparam, LPARAM lparam)
{
    switch (message) {
    case WM_SIZE:
        if (view) resize_view(window);
        return 0;
    case WM_SETFOCUS: /* sonst käme die Tastatur nach Alt+Tab nicht wieder an */
        if (view) SetFocus((HWND)AUI_ViewWindow(view));
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(window, message, wparam, lparam);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR command, int show)
{
    WNDCLASSW window_class;
    HWND window;
    MSG message;
    intptr_t column, row;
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
    window_class.lpszClassName = L"HalloWelt";
    RegisterClassW(&window_class);
    dpi = (int)GetDpiForSystem();
    window = CreateWindowExW(0, L"HalloWelt", L"AsmUI in C", WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT,
                             MulDiv(380, dpi, 96), MulDiv(220, dpi, 96), NULL, NULL, instance, NULL);
    if (!window) return 1;
    AUI_ThemeTitleBar((intptr_t)window);

    view = AUI_ViewCreate((intptr_t)window, 0, 0, 100, 100);
    column = AUI_ColumnCreate(view, 12);
    row = AUI_RowCreate(view, 8);
    AUI_LayoutAdd(row, AUI_LabelCreate(view, 0, 0, 0, 0, L"Dein Name", 0), 80, 0);
    name = AUI_TextFieldCreate(view, 0, 0, 0, 0, L"");
    AUI_LayoutAdd(row, name, 100, 1);
    AUI_LayoutAdd(column, row, 32, 0);
    button = AUI_ButtonCreate(view, 0, 0, 0, 0, L"Grüßen");
    AUI_LayoutAdd(column, button, 40, 0);
    label = AUI_LabelCreate(view, 0, 0, 0, 0, L"", AUI_Label_Center);
    AUI_LayoutAdd(column, label, 28, 0);
    AUI_LayoutFill(column, 20);
    resize_view(window);
    AUI_ControlFocus(name);

    ShowWindow(window, show);
    while (GetMessageW(&message, NULL, 0, 0) > 0) {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    AUI_Shutdown();
    return (int)message.wParam;
}
