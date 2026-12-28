; CustomList.pb - an address book as a custom drawn list, with photos, fonts, a search field without a frame and zoom.
; Run tools\Build.ps1 first.
;
; The people are made up, the program draws their pictures. The button, a double click or Enter in the list inserts a
; photo from a file. Ctrl+Plus, Ctrl+Minus and Ctrl+0 change the zoom, and so does Ctrl+mouse wheel.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

#Row = 56 ; height of a row
#Bar = 12 ; width of the scroll bar for the mouse, it is drawn narrower

Structure PERSON
  name$
  town$
  phone$
  picture.i
EndStructure

Global view, frame, search, list, title, change, bold, digits, focused, count, scrolled.f
Global dragging, grip.f ; the mouse is dragging the thumb of the scroll bar, grip = where it holds the thumb, measured from its top edge
Global NewList People.PERSON(), Dim *Found.PERSON(0) ; *Found() are those that match the search, count is their number

; Width and height of the view stay the same when zooming, but less or more fits inside
Procedure Arrange()
  Protected w = WindowWidth(0) * 100 / AUI::ViewGetZoom(view), h = WindowHeight(0) * 100 / AUI::ViewGetZoom(view)
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0)) ; this already works while the user is dragging the window border
  AUI::ControlResize(frame, 12, 12, w - 24, 36)
  AUI::ControlResize(search, 44, 20, w - 72, 20)
  AUI::ControlResize(list, 12, 60, w - 24, h - 124)
  AUI::ControlResize(title, 12, h - 52, w - 154, 40)
  AUI::ControlResize(change, w - 132, h - 48, 120, 34)
EndProcedure

Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; --- Frame around the search field: the field itself does not draw one ---

Procedure.l SearchFrame(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected color = AUI::ThemeGetColor(AUI::#Palette_Border)
  If Event = AUI::#Custom_Paint
    If focused : color = AUI::ThemeGetColor(AUI::#Palette_Accent) : EndIf
    AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Field), 18, 0)
    AUI::PaintBox(0, 0, X, Y, color, 18, 1 + focused)
    AUI::PaintCircle(18, 17, 5, color, 2) : AUI::PaintLine(22, 21, 26, 25, color, 2) ; a magnifying glass
  EndIf
EndProcedure

; --- Large text at the bottom: the selected name, as large as the width allows ---

Procedure.l Title(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected text$, size.f = 28
  If Event = AUI::#Custom_Paint
    text$ = AUI::ControlGetText(Control)
    While size > 10 And AUI::FontTextWidth(bold, size, text$) > X : size - 1 : Wend
    AUI::PaintSetFont(bold)
    AUI::PaintText(0, 0, X, Y, text$, AUI::ThemeGetColor(AUI::#Palette_Text), 0, size)
  EndIf
EndProcedure

; --- The list ---

; Scrolls only so far that no gap appears below the last row
Procedure ScrollTo(position.f)
  Protected most.f = count * #Row - AUI::CustomHeight(list)
  If position > most : position = most : EndIf
  If position < 0 : position = 0 : EndIf
  If position <> scrolled : scrolled = position : AUI::CustomRedraw(list) : EndIf
EndProcedure

Procedure ShowRow(row)
  If row * #Row < scrolled : ScrollTo(row * #Row) : EndIf
  If (row + 1) * #Row > scrolled + AUI::CustomHeight(list) : ScrollTo((row + 1) * #Row - AUI::CustomHeight(list)) : EndIf
EndProcedure

Procedure.l PeopleList(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected row, top.f, text, *person.PERSON, height.f, total.f = count * #Row
  Select Event
    Case AUI::#Custom_Paint ; only the rows that are visible
      AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Field), 6, 0)
      For row = Int(scrolled / #Row) To count - 1
        top = row * #Row - scrolled
        If top >= Y : Break : EndIf
        *person = *Found(row) : text = AUI::ThemeGetColor(AUI::#Palette_Text)
        If row = AUI::ControlGetValue(Control)
          AUI::PaintBox(4, top + 2, X - 14, #Row - 4, AUI::ThemeGetColor(AUI::#Palette_Accent), 6, 0)
          text = AUI::ThemeGetColor(AUI::#Palette_AccentText)
        EndIf
        AUI::PaintPicture(12, top + 8, 40, 40, *person\picture, 0, 255)
        AUI::PaintSetFont(bold)
        AUI::PaintText(64, top + 7, X - 204, 24, *person\name$, text, 0, 15)
        AUI::PaintSetFont(0) ; the font of the controls again
        AUI::PaintText(64, top + 30, X - 204, 18, *person\town$, text, 0, 0)
        AUI::PaintSetFont(digits) ; digits of equal width line up exactly
        AUI::PaintText(X - 140, top, 122, #Row, *person\phone$, text, AUI::#Text_Right, 0)
      Next
      If total > Y ; the scroll bar shows the current position
        text = AUI::ThemeGetColor(AUI::#Palette_Border) : If dragging : text = AUI::ThemeGetColor(AUI::#Palette_Text) : EndIf
        AUI::PaintBox(X - 8, scrolled / total * Y, 6, Y * Y / total, text, 3, 0)
      EndIf
      AUI::PaintFocus()

    Case AUI::#Custom_Row ; a screen reader asks what a row says and where it is
      *person = *Found(Value)
      AUI::CustomRow(*person\name$ + ", " + *person\town$ + ", " + *person\phone$, 0, Value * #Row - scrolled, AUI::CustomWidth(Control), #Row)

    Case AUI::#Custom_RowShow ; keys or a screen reader have selected a row
      ShowRow(Value)

    Case AUI::#Custom_MouseDown
      height = AUI::CustomHeight(Control)
      If total > height And X >= AUI::CustomWidth(Control) - #Bar
        dragging = #True : grip = Y - scrolled / total * height
        If grip < 0 Or grip > height * height / total ; outside the thumb: its center jumps to the mouse
          grip = height * height / total / 2 : ScrollTo((Y - grip) / height * total)
        EndIf
        AUI::CustomRedraw(Control)
      Else
        row = Int((scrolled + Y) / #Row)
        If row < count : AUI::CustomChange(Control, row) : EndIf
      EndIf
      ProcedureReturn 1

    Case AUI::#Custom_MouseMove ; Value = 1 while the button is down, also outside the list
      If dragging And Value : ScrollTo((Y - grip) / AUI::CustomHeight(Control) * total) : EndIf

    Case AUI::#Custom_MouseUp, AUI::#Custom_MouseCancel
      If dragging : dragging = #False : AUI::CustomRedraw(Control) : ProcedureReturn 1 : EndIf

    Case AUI::#Custom_MouseWheel
      ScrollTo(scrolled - Value * #Row / 120)
      ProcedureReturn 1

    Case AUI::#Custom_DoubleClick ; sent after the second #Custom_MouseDown
      If Int((scrolled + Y) / #Row) < count And (total <= AUI::CustomHeight(Control) Or X < AUI::CustomWidth(Control) - #Bar)
        AUI::CustomClick(Control) ; sends #Event_Click like the Enter key
      EndIf

    Case AUI::#Custom_KeyDown ; the role already handles arrows, Home, End and Enter
      If count And (Value = #VK_PRIOR Or Value = #VK_NEXT)
        row = Int(AUI::CustomHeight(Control) / #Row) : If Value = #VK_PRIOR : row = -row : EndIf
        row + AUI::ControlGetValue(Control)
        If row >= count : row = count - 1 : EndIf
        If row < 0 : row = 0 : EndIf
        AUI::CustomChange(Control, row) : ShowRow(row)
        ProcedureReturn 1
      EndIf
  EndSelect
EndProcedure

; --- Data ---

; A picture of two colors, drawn with PureBasic
Procedure Portrait(color)
  Protected image = CreateImage(#PB_Any, 96, 96, 32, #PB_Image_Transparent), picture
  If image = 0 : ProcedureReturn 0 : EndIf
  If StartDrawing(ImageOutput(image))
    DrawingMode(#PB_2DDrawing_AllChannels)
    Circle(48, 48, 46, color | $FF000000)
    DrawingMode(#PB_2DDrawing_AlphaBlend)
    Circle(48, 38, 16, RGBA(255, 255, 255, 220)) : Ellipse(48, 78, 26, 18, RGBA(255, 255, 255, 220))
    StopDrawing()
  EndIf
  picture = AUI::PictureFromImage(ImageID(image)) ; a copy, also for images from CatchImage()
  FreeImage(image)
  ProcedureReturn picture
EndProcedure

Procedure AddPerson(name$, town$, phone$, color)
  AddElement(People()) : People()\name$ = name$ : People()\town$ = town$ : People()\phone$ = phone$ : People()\picture = Portrait(color)
EndProcedure

Procedure ShowTitle()
  Protected row = AUI::ControlGetValue(list), text$ = "Nobody selected"
  If row >= 0 : text$ = *Found(row)\name$ : EndIf
  If count = 0 : text$ = "Nothing found" : EndIf
  AUI::ControlSetText(title, text$)
  AUI::ControlEnable(change, Bool(row >= 0))
EndProcedure

; Shows everyone whose name or town contains the search text
Procedure Find()
  Protected text$ = LCase(Trim(AUI::ControlGetText(search)))
  count = 0 : ReDim *Found(ListSize(People()))
  ForEach People()
    If text$ = "" Or FindString(LCase(People()\name$ + " " + People()\town$), text$) : *Found(count) = @People() : count + 1 : EndIf
  Next
  AUI::ControlSetValue(list, -1) : scrolled = 0
  AUI::CustomSetRowCount(list, count) : AUI::CustomRedraw(list) ; the count for screen readers and keys, the redraw for everyone
  ShowTitle()
EndProcedure

Procedure ChangePicture()
  Protected row = AUI::ControlGetValue(list), file$, picture
  If row < 0 : ProcedureReturn : EndIf
  file$ = OpenFileRequester("Choose a photo", "", "Photos|*.jpg;*.jpeg;*.png;*.bmp;*.gif;*.tif;*.tiff", 0)
  If file$ = "" : ProcedureReturn : EndIf
  picture = AUI::PictureLoad(file$)
  If picture = 0 : MessageRequester("Photo", "This picture cannot be read, error " + Str(AUI::LastError())) : ProcedureReturn : EndIf
  AUI::ObjectFree(*Found(row)\picture) : *Found(row)\picture = picture
  AUI::CustomRedraw(list)
EndProcedure

; --- Program ---

Define event, zoom

If AUI::Init() = 0 : End 1 : EndIf
AUI::ThemeSet(AUI::#Theme_System)
OpenWindow(0, 0, 0, 460, 520, "Address book", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 360, 300, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 520)
AUI::ViewEnableZoom(view, #True) ; with Ctrl+mouse wheel
ShowTheme()

bold = AUI::FontCreate("", 600, 0, 0)                      ; "" = the font of the controls, semibold
digits = AUI::FontCreate("", 0, 0, AUI::#Font_Tabular)

frame = AUI::CustomCreate(view, 0, 0, 0, 0, "", AUI::#Role_Image, @SearchFrame(), 0) ; without text a screen reader skips it
search = AUI::TextFieldCreate(view, 0, 0, 0, 0, "")        ; created after the frame, so it lies on top
AUI::TextFieldSetFrame(search, #False)
AUI::ControlSetFont(search, 0, 14)
AUI::ControlSetAccessibleName(search, "Search")
list = AUI::CustomCreate(view, 0, 0, 0, 0, "People", AUI::#Role_List, @PeopleList(), 0)
AUI::CustomSetCursorHandle(list, LoadCursor_(0, 32672))    ; a mouse pointer from Windows: arrow with a person
title = AUI::CustomCreate(view, 0, 0, 0, 0, "", AUI::#Role_Text, @Title(), 0)
AUI::ControlSetAccessibleLive(title, AUI::#Live_Polite)    ; a screen reader reads every change aloud
change = AUI::ButtonCreate(view, 0, 0, 0, 0, "Choose photo …")

AddPerson("Anna Berger", "Lübeck", "0451 111 222", RGB(0, 103, 192)) : AddPerson("Ben Çelik", "Cologne", "0221 908 117", RGB(16, 124, 16))
AddPerson("Clara Dubois", "Strasbourg", "0033 388 121", RGB(136, 23, 152)) : AddPerson("David Eriksen", "Flensburg", "0461 700 411", RGB(202, 80, 16))
AddPerson("Emilia Fischer-Hohenstein", "Garmisch-Partenkirchen", "08821 11 71", RGB(0, 120, 130)) : AddPerson("Felix Grün", "Graz", "0043 316 787", RGB(196, 43, 28))
AddPerson("Greta Hansen", "Husum", "04841 171 11", RGB(80, 90, 200)) : AddPerson("Hugo Imhof", "Bern", "0041 31 117", RGB(120, 110, 0))
AddPerson("Ida Jansen", "Emden", "04921 91 11", RGB(0, 103, 192)) : AddPerson("Jonas Kovač", "Munich", "089 711 171", RGB(16, 124, 16))

Arrange() : Find()
AUI::ControlFocus(search)
BindEvent(#PB_Event_SizeWindow, @Arrange(), 0)
AddKeyboardShortcut(0, #PB_Shortcut_Control | #PB_Shortcut_Add, 1) : AddKeyboardShortcut(0, #PB_Shortcut_Control | #VK_OEM_PLUS, 1)
AddKeyboardShortcut(0, #PB_Shortcut_Control | #PB_Shortcut_Subtract, 2) : AddKeyboardShortcut(0, #PB_Shortcut_Control | #VK_OEM_MINUS, 2)
AddKeyboardShortcut(0, #PB_Shortcut_Control | #PB_Shortcut_0, 3)
AddWindowTimer(0, 0, 50)

Repeat
  event = WaitWindowEvent()
  Select event
    Case AUI::#Event
      Select EventData()
        Case search : Find()
        Case list
          If EventType() = AUI::#Event_Click : ChangePicture() : Else : ShowTitle() : EndIf
        Case change : ChangePicture()
        Case view
          If EventType() = AUI::#Event_Zoom : Arrange() : ScrollTo(scrolled) ; Ctrl+mouse wheel
          Else : ShowTheme() : EndIf                                         ; #Event_Theme: Windows has changed the theme
      EndSelect
    Case #PB_Event_Menu
      zoom = AUI::ViewGetZoom(view)
      Select EventMenu()
        Case 1 : zoom + 10
        Case 2 : zoom - 10
        Case 3 : zoom = 100
      EndSelect
      AUI::ViewSetZoom(view, zoom) ; limited to 25 to 400 %
      Arrange() : ScrollTo(scrolled)
    Case #PB_Event_Timer ; no event reports when the focus changes
      If focused <> Bool(AUI::ViewGetFocus(view) = search)
        focused = 1 - focused : AUI::CustomRedraw(frame)
      EndIf
  EndSelect
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
