; Pictures.pb - SVG as a picture and as an icon in buttons.
; Run tools\Build.ps1 first.
;
; Here the pictures are text inside the program, AUISvg::Load("picture.svg") reads them from a file.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

; An icon made of lines. currentColor is the text color of the control, so it follows the theme
Procedure Icon(path$)
  ProcedureReturn AUISvg::Parse("<svg viewBox='0 0 24 24'><path d='" + path$ + "' fill='none' stroke='currentColor' " +
                                "stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/></svg>")
EndProcedure

; Creates a button with an icon. The picture then belongs to the button
Procedure IconButton(view, y, text$, path$)
  Protected button = AUI::ButtonCreate(view, 260, y, 160, 36, text$), icon = Icon(path$)
  AUI::ControlSetPicture(button, icon)
  AUI::ObjectFree(icon)
  ProcedureReturn button
EndProcedure

Define view, picture, image, size, dark, save, remove, search, status, event, edge

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 440, 300, "Pictures", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
view = AUI::ViewCreate(WindowID(0), 0, 0, 440, 300)

picture = AUISvg::Parse("<svg viewBox='0 0 100 100'><defs>" +
                        "<linearGradient id='sky' x2='0' y2='1'><stop stop-color='#1b3b6f'/><stop offset='1' stop-color='#f2a65a'/></linearGradient>" +
                        "<radialGradient id='sun'><stop stop-color='#fff3b0'/><stop offset='1' stop-color='#ffb703'/></radialGradient></defs>" +
                        "<rect width='100' height='100' rx='16' fill='url(#sky)'/><circle cx='66' cy='40' r='13' fill='url(#sun)'/>" +
                        "<path d='M0 74L28 42 46 62 60 50 100 82V84A16 16 0 0 1 84 100H16A16 16 0 0 1 0 84Z' fill='#16324f'/>" +
                        "<path d='M20 51l8-9 9 10-6-2-4 4-3-4z' fill='#fff'/></svg>")
If picture = 0 : Debug "Error " + Str(AUI::LastError()) : End 1 : EndIf
image = AUI::ImageCreate(view, 20, 20, 200, 200, picture)
AUI::ObjectFree(picture)
AUI::ControlSetAccessibleName(image, "Landscape with sun and mountains") ; what a screen reader reads aloud

AUI::LabelCreate(view, 20, 226, 50, 24, "Size", AUI::#Label_Left)
size = AUI::SliderCreate(view, 70, 226, 150, 24, 16, 200)
AUI::ControlSetValue(size, 200)
save = IconButton(view, 20, "Save", "M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2zM17 21v-8H7v8M7 3v5h8")
search = IconButton(view, 66, "Search", "M11 3a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM21 21l-4.3-4.3")
remove = IconButton(view, 112, "Delete", "M3 6h18M8 6V4h8v2M19 6l-1 15H6L5 6M10 11v6M14 11v6")
AUI::ControlEnable(remove, #False)
dark = AUI::SwitchCreate(view, 260, 184, 160, 28, "Dark theme")
status = AUI::LabelCreate(view, 20, 262, 400, 24, "", AUI::#Label_Left)

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event
    Select EventData()
      Case size
        edge = AUI::ControlGetValue(size)
        AUI::ControlResize(image, 20, 20, edge, edge)
      Case dark
        AUI::ThemeSet(AUI::ControlGetValue(dark))
      Case save
        AUI::ControlSetText(status, "Saved, now you can also delete")
        AUI::ControlEnable(remove, #True)
      Case search
        AUI::ControlSetText(status, "Nothing found")
      Case remove
        AUI::ControlSetText(status, "Deleted")
        AUI::ControlEnable(remove, #False)
    EndSelect
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
