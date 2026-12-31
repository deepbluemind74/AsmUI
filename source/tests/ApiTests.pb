; ApiTests.pb - prüft die öffentlichen Funktionen von AsmUI
;
; GUARD = 1: Testbuild mit ABI-Wächter, GUARD = 0: das Objekt, das ausgeliefert wird.
; tools\Test.ps1 übergibt beide Werte.

CompilerIf Not Defined(GUARD, #PB_Constant)
  #GUARD = 1
CompilerEndIf
XIncludeFile "Test.pbi"
CompilerIf #GUARD
  XIncludeFile "../build/guard/AsmUI.pbi" : XIncludeFile "../build/guard/AsmUI_Svg.pbi" : XIncludeFile "../build/guard/AsmUI_Chart.pbi"
CompilerElse
  XIncludeFile "../build/AsmUI/AsmUI.pbi" : XIncludeFile "../build/AsmUI/AsmUI_Svg.pbi" : XIncludeFile "../build/AsmUI/AsmUI_Chart.pbi"
CompilerEndIf

CheckQuad(AUI::Version(), AUI::#Version, "Version von .pbi und .obj stimmt überein")

; Ausführlich prüft CoreTests.pb, hier geht es um die Schnittstelle selbst
CheckQuad(AUI::Shutdown(), -1, "Shutdown ohne Init")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_NotInitialized, "Shutdown ohne Init, Fehlercode")
CheckQuad(AUI::Init(), 1, "Init")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_None, "Init, Fehlercode")
CheckQuad(AUI::Init(), 0, "zweites Init")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_AlreadyInitialized, "zweites Init, Fehlercode")
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckQuad(AUI::Init(), 1, "erneutes Init")

; View, ausführlich in WindowTests.pb
Define view
OpenWindow(0, 0, 0, 200, 100, "AsmUI-Test", #PB_Window_Invisible)
view = AUI::ViewCreate(WindowID(0), 10, 10, 100, 50)
Check(view, "ViewCreate")
Check(Bool(GetParent_(AUI::ViewWindow(view)) = WindowID(0)), "ViewWindow")
CheckQuad(AUI::ViewResize(view, 0, 0, 200, 100), 1, "ViewResize")
CheckQuad(AUI::ViewSetZoom(view, 150), 1, "ViewSetZoom") : CheckQuad(AUI::ViewGetZoom(view), 150, "ViewGetZoom") ; ausführlich in ZoomTests.pb
CheckQuad(AUI::ObjectFree(view), 1, "ObjectFree")
CheckQuad(AUI::ViewWindow(view), 0, "ViewWindow nach ObjectFree")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidHandle, "ViewWindow nach ObjectFree, Fehlercode")

; Controls, ausführlich in ControlTests.pb
Define control
view = AUI::ViewCreate(WindowID(0), 0, 0, 200, 100)
Check(AUI::LabelCreate(view, 0, 0, 100, 20, "Text", AUI::#Label_Center), "LabelCreate")
control = AUI::ButtonCreate(view, 0, 20, 100, 20, "Text")
Check(control, "ButtonCreate")
Define font = AUI::FontCreate("Arial", 0, 0, 0) ; ausführlich in FontTests.pb
Check(font, "FontCreate") : CheckQuad(AUI::ControlSetFont(control, font, 20), 1, "ControlSetFont") : Check(Bool(AUI::FontTextWidth(font, 20, "Text") > 20), "FontTextWidth") : Check(Bool(AUI::FontTextHeight(font, 20, "Text", 0) > 20), "FontTextHeight")
CheckQuad(AUI::FontFromMemory(0, 0, 0, 0, 0), 0, "FontFromMemory ohne Daten") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidFont, "FontFromMemory, Fehlercode") ; ausführlich in EmbedTests.pb
CheckQuad(AUI::PaintSetFont(font), 0, "PaintSetFont außerhalb von #Custom_Paint") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_NotPainting, "PaintSetFont, Fehlercode") : CheckQuad(AUI::ObjectFree(font), 1, "Schrift freigeben")
CheckQuad(AUI::ControlSetText(control, "Neuer Text"), 1, "ControlSetText")
CheckQuad(AUI::ControlResize(control, 0, 20, 90, 20), 1, "ControlResize")
CheckQuad(AUI::ControlFocus(control), 1, "ControlFocus") : CheckQuad(AUI::ViewGetFocus(view), control, "ViewGetFocus") ; ausführlich in FocusTests.pb
CheckQuad(AUI::ViewEnableFocus(view, #True), 1, "ViewEnableFocus") : CheckQuad(AUI::ViewEnableSubmit(view, #True), 1, "ViewEnableSubmit") : CheckQuad(AUI::ViewEnableLeave(view, #True), 1, "ViewEnableLeave") : AUI::ViewEnableFocus(view, #False) : AUI::ViewEnableSubmit(view, #False) : AUI::ViewEnableLeave(view, #False)
CheckQuad(AUI::ControlEnable(control, #False), 1, "ControlEnable")
CheckQuad(AUI::ControlShow(control, #False), 1, "ControlShow")
CheckQuad(AUI::ControlFocus(control), 0, "ControlFocus, versteckt")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_NotFocusable, "ControlFocus, Fehlercode")
control = AUI::CheckboxCreate(view, 0, 40, 100, 20, "Text")
CheckQuad(AUI::ControlSetValue(control, 1), 1, "ControlSetValue")
CheckQuad(AUI::ControlGetValue(control), 1, "ControlGetValue, Checkbox")
control = AUI::OptionCreate(view, 0, 40, 100, 20, "A", 0) ; ausführlich in OptionTests.pb
Check(AUI::OptionCreate(view, 0, 60, 100, 20, "B", control), "OptionCreate")
Check(AUI::SwitchCreate(view, 0, 60, 100, 20, "Text"), "SwitchCreate")
Check(AUI::ProgressCreate(view, 0, 80, 100, 5, 0, 10), "ProgressCreate")
control = AUI::SliderCreate(view, 100, 0, 100, 20, -10, 10)
CheckQuad(AUI::ControlGetValue(control), -10, "SliderCreate beginnt beim kleinsten Wert")
CheckQuad(AUI::ControlSetRange(control, 5, 7), 1, "ControlSetRange")
CheckQuad(AUI::ControlGetValue(control), 5, "ControlSetRange begrenzt den Wert")

; Scrollbereich, ausführlich in ScrollTests.pb
Define area = AUI::ScrollAreaCreate(view, 100, 50, 100, 40)
Check(area, "ScrollAreaCreate")
control = AUI::ButtonCreate(area, 0, 100, 50, 20, "Unten")
CheckQuad(AUI::ControlReveal(control), 1, "ControlReveal")
CheckQuad(AUI::ControlGetValue(area), 80, "ControlReveal scrollt")
CheckQuad(AUI::ScrollAreaSetHorizontal(area, 1), 1, "ScrollAreaSetHorizontal")
Check(AUI::LabelCreate(area, 0, 0, 200, 10, "Breit", 0), "LabelCreate im Scrollbereich")
CheckQuad(AUI::ControlSetScrollX(area, 30), 1, "ControlSetScrollX")
CheckQuad(AUI::ControlGetScrollX(area), 30, "ControlGetScrollX")

; Reiter, Gruppenrahmen, Zahlenfeld und Drehregler, ausführlich in TabTests.pb und NumberTests.pb
Define tabs = AUI::TabsCreate(view, 0, 0, 100, 80), page = AUI::TabsAdd(tabs, "Größe")
Check(tabs, "TabsCreate")
Check(page, "TabsAdd")
Define second = AUI::TabsAdd(tabs, "Farbe")
Check(Bool(AUI::TabsCount(tabs) = 2 And AUI::TabsGetPage(tabs, 1) = second And AUI::TabsGetIndex(second) = 1), "TabsCount, TabsGetPage und TabsGetIndex")
CheckQuad(AUI::TabsMove(second, 0), 1, "TabsMove") : CheckQuad(AUI::TabsGetIndex(page), 1, "TabsMove, neue Nummer") : AUI::TabsMove(page, 0)
CheckQuad(AUI::TabsSetClosable(tabs, #True), 1, "TabsSetClosable") : CheckQuad(AUI::TabsSetMovable(tabs, #True), 1, "TabsSetMovable") : CheckQuad(AUI::TabsEnableMenu(tabs, #True), 1, "TabsEnableMenu")
CheckQuad(AUI::TabsSetVertical(tabs, #True), 1, "TabsSetVertical") : CheckQuad(AUI::TabsSetVertical(tabs, #False), 1, "TabsSetVertical, wieder oben")
CheckQuad(AUI::AnimationEnable(#True), 1, "AnimationEnable") : AUI::AnimationIsActive() : CheckQuad(AUI::LastError(), 0, "AnimationIsActive") : AUI::AnimationEnable(#False) : CheckQuad(AUI::AnimationIsActive(), 0, "abgeschaltet")
CheckQuad(AUI::DropEnable(page, AUI::#Drop_Text | AUI::#Drop_Files), 1, "DropEnable") : CheckQuad(AUI::DropFormat() + AUI::DropAction() + AUI::DropSource() + AUI::DropX() + AUI::DropY(), 0, "noch nichts abgelegt") : CheckQuad(AUI::DropIndex(), -1, "DropIndex") : Check(Bool(AUI::DropText() = ""), "DropText")
Define still = AUI::LabelCreate(page, 0, 0, 10, 10, "x", 0) : CheckQuad(AUI::DragEnable(still, #True), 1, "DragEnable") : Define Dim keys.a(255) : SetKeyboardState_(@keys(0)) : CheckQuad(AUI::DragStart(still, AUI::#Drop_Text, "x", AUI::#Drag_Copy), AUI::#Drag_None, "DragStart ohne Maustaste")
Check(Bool(AUI::ControlGetText(page) = "Größe"), "ControlGetText einer Seite")
CheckQuad(AUI::ControlGetValue(tabs), 0, "die erste Seite ist zu sehen")
Check(AUI::GroupCreate(page, 0, 0, 50, 40, "Titel"), "GroupCreate")
control = AUI::NumberFieldCreate(page, 0, 0, 80, 30, 5, 20)
Check(control, "NumberFieldCreate")
CheckQuad(AUI::NumberFieldSetDecimals(control, 1), 1, "NumberFieldSetDecimals") ; ausführlich in DecimalTests.pb
CheckQuad(AUI::NumberFieldSetStep(control, 5), 1, "NumberFieldSetStep")
CheckQuad(AUI::NumberFieldSetDecimals(control, 0), 1, "wieder ganze Zahlen") : AUI::NumberFieldSetStep(control, 1)
CheckQuad(AUI::ControlSetValue(control, 12), 1, "ControlSetValue, Zahlenfeld")
Check(Bool(AUI::ControlGetValue(control) = 12 And AUI::ControlGetText(control) = "12"), "Zahlenfeld, Wert und Text")
control = AUI::KnobCreate(view, 0, 0, 40, 40, 0, 10)
Check(control, "KnobCreate")
CheckQuad(AUI::ObjectFree(tabs), 1, "ObjectFree von Reitern")

; Liste, ComboBox, Menü und Tooltip, ausführlich in ListTests.pb und PopupTests.pb
Define list = AUI::ListCreate(view, 0, 0, 100, 60)
Check(list, "ListCreate")
CheckQuad(AUI::ListAdd(list, "Zwei"), 1, "ListAdd")
CheckQuad(AUI::ListInsert(list, 0, "Eins"), 2, "ListInsert")
CheckQuad(AUI::ListSetText(list, 1, "Größe"), 1, "ListSetText")
CheckQuad(AUI::ListCount(list), 2, "ListCount")
Check(Bool(AUI::ListGetText(list, 1) = "Größe"), "ListGetText")
Check(Bool(AUI::ListGetText(list, 2) = ""), "ListGetText hinter dem Ende")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidIndex, "ListGetText, Fehlercode")
CheckQuad(AUI::ListRemove(list, 0), 1, "ListRemove")
CheckQuad(AUI::ListClear(list), 1, "ListClear")
control = AUI::ComboCreate(view, 0, 0, 100, 30)
Check(control, "ComboCreate")
CheckQuad(AUI::ControlSetTooltip(control, "Hinweis"), 1, "ControlSetTooltip")
CheckQuad(AUI::ListAdd(list, "Eins") + AUI::ListAdd(list, "Zwei"), 3, "ListAdd nach ListClear")
CheckQuad(AUI::ListSetMultiSelect(list, 1), 1, "ListSetMultiSelect")
CheckQuad(AUI::ListSelect(list, -1, 1), 1, "ListSelect")
CheckQuad(AUI::ListSelectedCount(list), AUI::ListCount(list), "ListSelectedCount")
CheckQuad(AUI::ListIsSelected(list, 0), 1, "ListIsSelected")
CheckQuad(AUI::ListNextSelected(list, 0), 1, "ListNextSelected")
CheckQuad(AUI::ListEnableMenu(list, #True), 1, "ListEnableMenu") : CheckQuad(AUI::ListMenuRow(list), -1, "ListMenuRow")
CheckQuad(AUI::ListSetPicture(list, 0, 0), 1, "ListSetPicture")
CheckQuad(AUI::ListSetData(list, 1, $123456789), 1, "ListSetData")
CheckQuad(AUI::ListGetData(list, 1), $123456789, "ListGetData")

; Tabelle, ausführlich in TableTests.pb
Define table = AUI::TableCreate(view, 0, 0, 100, 60)
Check(table, "TableCreate")
CheckQuad(AUI::TableAddColumn(table, "Größe", 60, AUI::#Column_Right | AUI::#Column_Number), 1, "TableAddColumn")
CheckQuad(AUI::TableAddColumn(table, "Name", 80, AUI::#Column_Left), 2, "TableAddColumn, zweite Spalte")
CheckQuad(AUI::TableColumnCount(table), 2, "TableColumnCount")
CheckQuad(AUI::ListAdd(table, "10" + #LF$ + "Groß") + AUI::ListAdd(table, "9,5" + #LF$ + "Klein"), 3, "ListAdd mit Spalten")
CheckQuad(AUI::TableSetText(table, 0, 1, "Größer"), 1, "TableSetText")
CheckQuad(AUI::TableSort(table, 0, 0), 1, "TableSort")
Check(Bool(AUI::TableGetText(table, 1, 1) = "Größer"), "TableGetText nach dem Sortieren")
Check(Bool(AUI::TableSortedBy(table) = 0 And AUI::TableIsDescending(table) = 0), "TableSortedBy und TableIsDescending")
CheckQuad(AUI::TableSetColumnTitle(table, 0, "Maß"), 1, "TableSetColumnTitle")
CheckQuad(AUI::TableSetColumnWidth(table, 0, 70), 1, "TableSetColumnWidth")
CheckQuad(AUI::TableGetColumnWidth(table, 0), 70, "TableGetColumnWidth")
Define bar = AUI::MenuBarCreate(view, 0, 0, 100, 30), drop = AUI::MenuAddSub(bar, "&Größe")
Check(Bool(bar And drop), "MenuBarCreate und MenuAddSub")
Check(AUI::MenuAdd(drop, "&Klein"), "Eintrag in der Menüleiste")
Define menu = AUI::MenuCreate(view)
Check(menu, "MenuCreate")
Check(AUI::MenuAdd(menu, "Öffnen"), "MenuAdd")
CheckQuad(AUI::MenuShow(menu, control), 1, "MenuShow")
CheckQuad(AUI::ObjectFree(menu), 1, "offenes Menü freigeben")

; Textfeld, ausführlich in FieldTests.pb
control = AUI::TextFieldCreate(view, 100, 20, 100, 24, "Grüße")
Check(control, "TextFieldCreate")
Check(Bool(AUI::ControlGetText(control) = "Grüße"), "ControlGetText")
CheckQuad(AUI::TextFieldSelect(control, 1, 3), 1, "TextFieldSelect")
CheckQuad(AUI::TextFieldSelectionStart(control), 1, "TextFieldSelectionStart")
CheckQuad(AUI::TextFieldReplace(control, "rüß"), 1, "TextFieldReplace") ; ausführlich in FieldModeTests.pb und EditorModeTests.pb
CheckQuad(AUI::TextFieldReplace(4711, "x"), 0, "TextFieldReplace mit falschem Handle") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidHandle, "TextFieldReplace mit falschem Handle, Fehlercode")
AUI::TextFieldSelect(control, 1, 3)
CheckQuad(AUI::TextFieldSelectionLength(control), 3, "TextFieldSelectionLength")
CheckQuad(AUI::TextFieldSetPassword(control, 1), 1, "TextFieldSetPassword") ; ausführlich in FieldModeTests.pb
CheckQuad(AUI::TextFieldSetReadOnly(control, 1), 1, "TextFieldSetReadOnly")
CheckQuad(AUI::TextFieldSetFrame(control, 0), 1, "TextFieldSetFrame") ; ausführlich in FrameTests.pb

; Mehrzeiliges Textfeld, ausführlich in EditorTests.pb und EditorModeTests.pb
Define editor = AUI::EditorCreate(view, 100, 50, 100, 60, "Grüße" + #CRLF$ + "aus")
Check(editor, "EditorCreate")
Check(Bool(AUI::ControlGetText(editor) = "Grüße" + #LF$ + "aus"), "Zeilenumbrüche als LF")
CheckQuad(AUI::EditorSetWrap(editor, 0), 1, "EditorSetWrap")
CheckQuad(AUI::EditorAppend(editor, " Köln 🙂"), 1, "EditorAppend")
Check(Bool(AUI::ControlGetText(editor) = "Grüße" + #LF$ + "aus Köln 🙂"), "EditorAppend hängt an")
CheckQuad(AUI::EditorAppend(control, "x"), 0, "EditorAppend an ein Textfeld")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_WrongType, "EditorAppend an ein Textfeld, Fehlercode")
CheckQuad(AUI::EditorSetWrap(4711, 1), 0, "EditorSetWrap mit falschem Handle")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidHandle, "EditorSetWrap mit falschem Handle, Fehlercode")
CheckQuad(AUI::EditorCreate(4711, 0, 0, 9, 9, ""), 0, "EditorCreate mit falschem Handle")
CheckQuad(AUI::ObjectFree(editor), 1, "ObjectFree eines Editors")

CheckQuad(AUI::ControlSetAccessibleName(control, "Name"), 1, "ControlSetAccessibleName") ; ausführlich in AccessTests.pb
CheckQuad(AUI::ControlSetAccessibleHeading(control, 1), 1, "ControlSetAccessibleHeading") ; ausführlich in AccessLiveTests.pb
CheckQuad(AUI::ControlSetAccessibleLandmark(control, AUI::#Landmark_Main), 1, "ControlSetAccessibleLandmark")
CheckQuad(AUI::ControlSetAccessibleLive(control, AUI::#Live_Polite), 1, "ControlSetAccessibleLive")
CheckQuad(AUI::ViewSetAccessKeys(view, 1), 1, "ViewSetAccessKeys") : AUI::ViewSetAccessKeys(view, 0) ; ausführlich in LetterTests.pb

CheckQuad(AUI::ViewEnableZoom(view, 1), 1, "ViewEnableZoom") : AUI::ViewEnableZoom(view, 0) ; ausführlich in ViewTests.pb, auch die nächsten
AUI::ControlResize(control, 3, 5, 70, 20) : Check(Bool(AUI::ControlGetX(control) = 3 And AUI::ControlGetY(control) = 5 And AUI::ControlGetWidth(control) = 70 And AUI::ControlGetHeight(control) = 20), "ControlGetX bis ControlGetHeight") : CheckQuad(AUI::ControlGetVisible(control), 1, "ControlGetVisible")

; Layout und Design, ausführlich in LayoutTests.pb
Define row = AUI::RowCreate(view, 5), column = AUI::ColumnCreate(view, 5)
Check(Bool(row And column), "RowCreate und ColumnCreate")
CheckQuad(AUI::LayoutAdd(row, control, 50, 1), 1, "LayoutAdd")
CheckQuad(AUI::LayoutAdd(row, control, 50, 1), 0, "LayoutAdd zweimal")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_LayoutConflict, "LayoutAdd zweimal, Fehlercode")
CheckQuad(AUI::LayoutSpace(row, 0, 1), 1, "LayoutSpace")
CheckQuad(AUI::LayoutFill(row, 10), 1, "LayoutFill")
CheckQuad(AUI::ThemeSet(AUI::#Theme_Dark), 1, "ThemeSet")
Define contrast = AUI::ThemeHighContrast() ; ausführlich in ThemeTests.pb
Check(Bool((contrast = 0 Or contrast = 1) And AUI::LastError() = 0), "ThemeHighContrast")
Check(Bool(contrast Or AUI::ThemeIsDark() = 1), "ThemeIsDark") ; ausführlich in PaletteTests.pb, auch die nächsten
CheckQuad(AUI::ThemeSetColor(AUI::#Theme_Dark, AUI::#Palette_Accent, RGB(10, 200, 30)), 1, "ThemeSetColor")
Check(Bool(contrast Or AUI::ThemeGetColor(AUI::#Palette_Accent) = RGB(10, 200, 30)), "ThemeGetColor")
CheckQuad(AUI::ThemeSetColor(AUI::#Theme_Dark, 6, 0), 0, "ThemeSetColor mit falschem Wert")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidColor, "ThemeSetColor mit falschem Wert, Fehlercode")
CheckQuad(AUI::ThemeSetColor(AUI::#Theme_Dark, AUI::#Palette_Accent, AUI::#Palette_Default), 1, "ThemeSetColor zurück")
Check(Bool(AUI::ThemeContrast(AUI::#Theme_Dark) > 4.5 And AUI::ThemeContrast(AUI::#Theme_Dark) < 21), "ThemeContrast")
CheckQuad(AUI::ThemeTitleBar(WindowID(0)), 1, "ThemeTitleBar")

; Bilder, ausführlich in SvgTests.pb
Define picture = AUISvg::Parse("<svg width='12' height='34'><path d='M0 0h9v9z'/><text y='30' font-family='Arial'>x</text></svg>")
Check(picture, "AUISvg::Parse")
Check(Bool(AUI::PictureWidth(picture) = 12 And AUI::PictureHeight(picture) = 34), "PictureWidth und PictureHeight")
CheckQuad(AUISvg::Load("gibtesnicht.svg"), 0, "AUISvg::Load ohne Datei")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_FileNotFound, "AUISvg::Load ohne Datei, Fehlercode")
Check(Bool(AUISvg::Report() = ""), "AUISvg::Report")
control = AUI::ImageCreate(view, 0, 0, 20, 20, picture)
Check(control, "ImageCreate")
CheckQuad(AUI::ControlSetPicture(control, picture), 1, "ControlSetPicture")
CheckQuad(AUI::ObjectFree(picture), 1, "ObjectFree eines Bildes")
Define photo = AUI::PictureLoad(#PB_Compiler_FilePath + "pictures/rgb.png") ; ausführlich in PhotoTests.pb
Check(Bool(photo And AUI::PictureWidth(photo) = 24 And AUI::PictureHeight(photo) = 16), "PictureLoad") : AUI::ObjectFree(photo) : photo = AUI::PictureFromImage(ImageID(CreateImage(#PB_Any, 7, 5))) : Check(Bool(photo And AUI::PictureWidth(photo) = 7), "PictureFromImage") : CheckQuad(AUI::ControlSetPicture(control, photo) + AUI::ObjectFree(photo), 2, "ControlSetPicture mit einem Foto")

; Eigene Controls, ausführlich in CustomTests.pb. Die Prozedur läuft hier auch im ausgelieferten Objekt mit Optimierer
Global Painted, PaintedOk, Released, Size.f
Procedure.l Custom(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Free : Released + *Info : EndIf
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  Painted + 1 : Size = X * 1000 + Y
  PaintedOk = AUI::PaintBox(0, 0, X, Y, RGB(9, 9, 9), 4, 0) + AUI::PaintCircle(9, 9, 5, 0, 1) + AUI::PaintLine(0, 0, X, Y, 0, 2) + AUI::PaintText(0, 0, X, Y, "Größe", 0, AUI::#Text_Bold, 0) + AUI::PaintFocus() + AUI::PaintClip(0, 0, 20, 20)
  PaintedOk + AUI::PathMove(0, 0) + AUI::PathLine(9, 0) + AUI::PathCurve(9, 5, 5, 9, 0, 9) + AUI::PathArc(20, 20, 5, 0, 90) + AUI::PathClose() + AUI::PathGradient(0, 0, X, Y, 0) + AUI::PathGradientColor(0.5, $FF) + AUI::PathFill(0) + AUI::PathGradientRadial(9, 9, 5, 0) + AUI::PathDash(4, 2, 0) + AUI::PathStroke(0, 1) + Bool(AUI::PaintTextWidth("Größe", 0, 0) > 10)
  If AUI::PaintPicture(0, 0, 9, 9, 4711, 0, 255) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle : PaintedOk + 1 : EndIf
EndProcedure
control = AUI::CustomCreate(view, 0, 0, 60, 20, "Name", AUI::#Role_Slider, @Custom(), 7)
Check(control, "CustomCreate")
CheckQuad(AUI::CustomInfo(control), 7, "CustomInfo")
CheckQuad(AUI::CustomSetCursor(control, AUI::#Cursor_Hand), 1, "CustomSetCursor") ; ausführlich in CustomMouseTests.pb
CheckQuad(AUI::CustomSetCursorHandle(control, LoadCursor_(0, #IDC_UPARROW)), 1, "CustomSetCursorHandle")
CheckQuad(AUI::CustomSetRowCount(control, 5), 0, "CustomSetRowCount ohne #Role_List") : CheckQuad(AUI::CustomRow("Eins", 0, 0, 10, 10), 0, "CustomRow ohne Frage") ; ausführlich in RowTests.pb
CheckQuad(AUI::CustomRedraw(control), 1, "CustomRedraw")
CheckQuad(AUI::CustomState(control), 0, "CustomState")
Check(Bool(AUI::CustomWidth(control) = 60 And AUI::CustomHeight(control) = 20), "CustomWidth und CustomHeight")
CheckQuad(AUI::CustomClick(control), 1, "CustomClick")
CheckQuad(AUI::CustomChange(control, 5), 1, "CustomChange")
CheckQuad(AUI::ControlGetValue(control), 5, "CustomChange setzt den Wert")
CheckQuad(AUI::PaintBox(0, 0, 9, 9, 0, 0, 0), 0, "PaintBox außerhalb")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_NotPainting, "PaintBox außerhalb, Fehlercode")
Define dc = CreateCompatibleDC_(0), bitmap = CreateBitmap_(200, 100, 1, 32, 0), old = SelectObject_(dc, bitmap)
SendMessage_(AUI::ViewWindow(view), #WM_PRINTCLIENT, dc, 4)
SelectObject_(dc, old) : DeleteObject_(bitmap) : DeleteDC_(dc)
Check(Bool(Painted = 1 And PaintedOk = 19 And Size = 60020), "gezeichnet", ": " + Str(Painted) + " " + Str(PaintedOk) + " " + StrF(Size))
CheckQuad(AUI::ObjectFree(control), 1, "ObjectFree eines eigenen Controls")
CheckQuad(Released, 7, "#Custom_Free")

; Oberfläche aus SVG, ausführlich in GuiTests.pb
Define gui = AUISvg::GuiParse(view, "<svg width='120' height='34'><rect id='button-go' width='90' height='30'/><text id='label-a' y='9'>x</text><text x='95' y='30' font-family='Arial'>y</text></svg>")
Check(gui, "AUISvg::GuiParse")
Check(Bool(AUISvg::GuiWidth(gui) = 120 And AUISvg::GuiHeight(gui) = 34), "AUISvg::GuiWidth und GuiHeight")
Check(AUISvg::GuiControl(gui, "button-go"), "AUISvg::GuiControl")
CheckQuad(AUISvg::GuiControl(gui, "button-no"), 0, "AUISvg::GuiControl ohne Treffer")
CheckQuad(AUI::LastError(), AUI::#ErrorCode_NameNotFound, "AUISvg::GuiControl ohne Treffer, Fehlercode")
CheckQuad(AUISvg::GuiLoad(view, "gibtesnicht.svg"), 0, "AUISvg::GuiLoad ohne Datei")
CheckQuad(AUI::ObjectFree(gui), 1, "ObjectFree einer Oberfläche")

; Diagramme, ausführlich in ChartTests.pb
Define chart = AUIChart::Create(view, 0, 0, 200, 100, "Umsatz", AUIChart::#Type_Bar), Dim values.d(1)
Check(chart, "AUIChart::Create")
CheckQuad(AUIChart::SeriesAdd(chart, "Nord"), 1, "AUIChart::SeriesAdd")
CheckQuad(AUIChart::SeriesSetValues(chart, 0, values()), 1, "AUIChart::SeriesSetValues")
CheckQuad(AUIChart::SeriesSetColor(chart, 0, 255), 1, "AUIChart::SeriesSetColor")
CheckQuad(AUIChart::ValueAdd(chart, 0, 5), 3, "AUIChart::ValueAdd")
CheckQuad(AUIChart::ValueSet(chart, 0, 1, 7), 1, "AUIChart::ValueSet")
Check(Bool(AUIChart::ValueGet(chart, 0, 1) = 7 And AUIChart::ValueCount(chart) = 3), "AUIChart::ValueGet und ValueCount")
CheckQuad(AUIChart::LabelSet(chart, 1, "Mai"), 1, "AUIChart::LabelSet")
CheckQuad(AUIChart::RangeSet(chart, 0, 10), 1, "AUIChart::RangeSet")
CheckQuad(AUIChart::FormatSet(chart, 0, "x"), 1, "AUIChart::FormatSet")
Check(Bool(AUIChart::ValueText(chart, 1) = "Mai: 7" + Chr(160) + "x"), "AUIChart::ValueText")
; Darüber melden Diagramme den Zoom. Ausführlich mit Mausrad und Tasten in ChartZoomTests.pb und ChartPieTests.pb
CompilerIf #GUARD
  Import #PB_Compiler_FilePath + "../build/guard/asmui.obj" : CustomPost.l(control.i, type.l) As "AUI_CustomPost" : EndImport
CompilerElse
  Import #PB_Compiler_FilePath + "../build/AsmUI/asmui.obj" : CustomPost.l(control.i, type.l) As "AUI_CustomPost" : EndImport
CompilerEndIf
Define event, zooms, other = AUI::ButtonCreate(view, 0, 0, 40, 20, "x")
Repeat : event = WindowEvent() : Until event = 0
CheckQuad(CustomPost(chart, AUI::#Event_Zoom - #PB_EventType_FirstCustomValue), 1, "CustomPost")
Repeat : event = WindowEvent() : If event = AUI::#Event And EventType() = AUI::#Event_Zoom And EventData() = chart : zooms + 1 : EndIf : Until event = 0
CheckQuad(zooms, 1, "#Event_Zoom kommt an")
CheckQuad(CustomPost(4711, 5), 0, "CustomPost mit falschem Handle") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_InvalidHandle, "CustomPost mit falschem Handle, Fehlercode")
CheckQuad(CustomPost(other, 5), 0, "CustomPost an einen Button") : CheckQuad(AUI::LastError(), AUI::#ErrorCode_WrongType, "CustomPost an einen Button, Fehlercode")
Repeat : event = WindowEvent() : If event = AUI::#Event And EventType() = AUI::#Event_Zoom : zooms + 1 : EndIf : Until event = 0
CheckQuad(zooms, 1, "dann kommt nichts an") : AUI::ObjectFree(other)
CheckQuad(AUIChart::Clear(chart), 1, "AUIChart::Clear")
CheckQuad(AUI::ObjectFree(chart), 1, "ObjectFree eines Diagramms")
CheckQuad(AUI::ThemeGet(), AUI::#Theme_Dark, "ThemeGet")
Check(Bool(contrast Or AUI::ThemeBackground() = RGB($20, $20, $20)), "ThemeBackground")
CheckQuad(AUI::Shutdown(), 0, "erneutes Shutdown")

CompilerIf #GUARD
  CheckAllFunctions()
CompilerEndIf
TestEnd()
