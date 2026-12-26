; DllSvgTests.pb - prüft asmui_svg.dll zusammen mit asmui.dll, so wie beide ausgeliefert werden
;
; Dieses Programm enthält AsmUI zweimal: statisch gelinkt in den Modulen AUI und AUISvg und als DLL. Beide müssen aus
; derselben Datei dasselbe Bild, dieselbe Oberfläche und dieselben Meldungen machen. Dass der SVG-Leser selbst stimmt,
; prüfen SvgTests, SvgTextTests und GuiTests. Jeder Aufruf der DLL läuft über den ABI-Wächter.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/AsmUI/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"

Import "../build/test/asmui_svg.lib"
EndImport

Import "../build/test/SvgDllFixture.obj"
  SvgLoad.i(file.s) As "AUI_SvgLoad"
  SvgParse.i(svg.s) As "AUI_SvgParse"
  SvgParseAt.i(*svg) As "AUI_SvgParse"
  SvgLoadAt.i(*file) As "AUI_SvgLoad"
  SvgGuiLoad.i(view.i, file.s) As "AUI_SvgGuiLoad"
  SvgGuiParse.i(view.i, svg.s) As "AUI_SvgGuiParse"
  SvgGuiParseAt.i(view.i, *svg) As "AUI_SvgGuiParse"
  SvgGuiControl.i(gui.i, name.s) As "AUI_SvgGuiControl"
  SvgGuiControlAt.i(gui.i, *name) As "AUI_SvgGuiControl"
  SvgGuiWidth.l(gui.i) As "AUI_SvgGuiWidth"
  SvgGuiHeight.l(gui.i) As "AUI_SvgGuiHeight"
  SvgReport.i() As "AUI_SvgReport"
EndImport

; asmui.dll. Ihre Namen gibt es schon im statischen asmui.obj, deshalb nicht über Import
Prototype.l ProtoLong(a.i = 0, b.l = 0)
Prototype.i ProtoHandle(a.i = 0)
Prototype.f ProtoFloat(a.i)
Prototype.i ProtoView(parent.i, x.l, y.l, w.l, h.l)
Prototype.i ProtoImage(view.i, x.l, y.l, w.l, h.l, picture.i)

Procedure Find(name$)
  Protected *name = Ascii("AUI_" + name$), result = GetProcAddress_(GetModuleHandle_("asmui.dll"), *name)
  FreeMemory(*name)
  Check(result, "asmui.dll hat " + name$)
  ProcedureReturn result
EndProcedure

Global DInit.ProtoLong = Find("Init"), DShutdown.ProtoLong = Find("Shutdown"), DError.ProtoLong = Find("LastError")
Global DTheme.ProtoLong = Find("ThemeSet"), DView.ProtoView = Find("ViewCreate"), DWindow.ProtoHandle = Find("ViewWindow")
Global DFree.ProtoLong = Find("ObjectFree"), DFill.ProtoLong = Find("LayoutFill"), DImage.ProtoImage = Find("ImageCreate")
Global DWidth.ProtoFloat = Find("PictureWidth"), DHeight.ProtoFloat = Find("PictureHeight"), DText.ProtoHandle = Find("ControlGetText")

#Wide = 500 : #High = 360
#Svg = "<svg xmlns='http://www.w3.org/2000/svg' width='40' height='20'><rect width='40' height='20' fill='red'/><filter/><blub/></svg>"
Global View, Twin, *Mine = AllocateMemory(#Wide * #High * 4), Stop, Refused, Other, Quiet, *Shared

Procedure.s Told() ; Report() der DLL
  Protected *text = SvgReport()
  If *text = 0 : ProcedureReturn "NULL" : EndIf
  ProcedureReturn PeekS(*text)
EndProcedure

Procedure CheckTwin(expected, name$)
  CheckQuad(DError(), expected, name$ + ", Fehlercode der DLL")
EndProcedure

; Beide Views abbilden und vergleichen. Ein leeres Bild zählt nicht
Procedure Compare(name$)
  Protected i, filled, first
  Pump(2)
  Capture(AUI::ViewWindow(View), #Wide, #High, #True) : CopyMemory(*Image, *Mine, #Wide * #High * 4)
  Capture(DWindow(Twin), #Wide, #High, #True)
  first = PeekL(*Mine)
  For i = 1 To #Wide * #High - 1 : filled + Bool(PeekL(*Mine + i * 4) <> first) : Next
  Check(Bool(CompareMemory(*Mine, *Image, #Wide * #High * 4) And filled > 100), name$ + ", Pixel für Pixel gleich", ": gefüllt " + Str(filled))
EndProcedure

Procedure File(folder$, name$)
  Protected file$ = #PB_Compiler_FilePath + folder$ + name$, one, two, image, copy, gui, board, note$
  one = AUISvg::Load(file$) : note$ = AUISvg::Report() : two = SvgLoad(file$)
  Check(Bool(one And two), name$ + " gelesen", ": " + Str(AUI::LastError()) + " und " + Str(DError()))
  Check(Bool(Told() = note$), name$ + ", Bild, gleicher Report", ": " + Told() + " statt " + note$)
  Check(Bool(AUI::PictureWidth(one) = DWidth(two) And AUI::PictureHeight(one) = DHeight(two) And DWidth(two) > 0), name$ + ", gleiche Größe")
  image = AUI::ImageCreate(View, 0, 0, #Wide, #High, one) : copy = DImage(Twin, 0, 0, #Wide, #High, two)
  AUI::ObjectFree(one) : DFree(two)
  Compare(name$ + " als Bild")
  AUI::ObjectFree(image) : DFree(copy)
  gui = AUISvg::GuiLoad(View, file$) : note$ = AUISvg::Report() : board = SvgGuiLoad(Twin, file$)
  Check(Bool(gui And board), name$ + " als Oberfläche", ": " + Str(AUI::LastError()) + " und " + Str(DError()))
  Check(Bool(Told() = note$), name$ + ", Oberfläche, gleicher Report", ": " + Told() + " statt " + note$)
  Check(Bool(AUISvg::GuiWidth(gui) = SvgGuiWidth(board) And AUISvg::GuiHeight(gui) = SvgGuiHeight(board) And SvgGuiWidth(board) > 0), name$ + ", gleicher Entwurf")
  AUI::LayoutFill(gui, 0) : DFill(board, 0)
  Compare(name$ + " als Oberfläche")
  AUI::ObjectFree(gui) : DFree(board)
EndProcedure

Procedure Bad(name$, svg$)
  Protected one = AUISvg::Parse(svg$), two = SvgParse(svg$)
  Check(Bool(one = 0 And two = 0 And DError() = AUI::LastError() And DError()), name$ + " wie statisch abgelehnt", ": " + Str(AUI::LastError()) + " und " + Str(DError()))
EndProcedure

; Hält sich an fertigen Speicher, damit nur die DLL mit Texten zu tun hat
Procedure Foreign(unused)
  Repeat
    If SvgParseAt(*Shared) = 0 And DError() = AUI::#ErrorCode_WrongThread : Refused + 1 : Else : Other + 1 : EndIf
    If SvgReport() And PeekC(SvgReport()) = 0 : Quiet + 1 : Else : Other + 1 : EndIf
  Until Stop
EndProcedure

Structure MemoryCounters ; PROCESS_MEMORY_COUNTERS_EX
  cb.l
  faults.l
  other.i[8]
  privateUsage.i
EndStructure

Procedure.q PrivateBytes()
  Protected info.MemoryCounters
  GetProcessMemoryInfo_(GetCurrentProcess_(), @info, SizeOf(MemoryCounters))
  ProcedureReturn info\privateUsage
EndProcedure

Prototype.i ProtoParse(svg.s)
Prototype.i ProtoGui(view.i, svg.s)
Prototype.i ProtoName(gui.i, name.s)
Procedure FindIn(library, name$)
  Protected *name = Ascii("AUISvg_" + name$), result = GetProcAddress_(library, *name)
  FreeMemory(*name) : ProcedureReturn result
EndProcedure

Define i, thread, picture, gui, before.q, bytes.q, text$, library, parse.ProtoParse, load.ProtoParse, guiParse.ProtoGui, guiLoad.ProtoGui, search.ProtoName, report.ProtoHandle, size.ProtoLong
Define image, form$ = #PB_Compiler_FilePath + "../examples/Deutsch/formular.svg", *text, folder$ = GetPathPart(ProgramFilename()), gone

; --- Fehler ---

CheckQuad(SvgParse(#Svg), 0, "Parse ohne Init") : CheckTwin(AUI::#ErrorCode_NotInitialized, "Parse ohne Init")
CheckQuad(SvgGuiLoad(1, form$), 0, "GuiLoad ohne Init") : CheckTwin(AUI::#ErrorCode_NotInitialized, "GuiLoad ohne Init")
Check(Bool(Told() = ""), "Report vor allem anderen ist leer, nicht NULL")
AUI::Init() : CheckQuad(DInit(), 1, "Init der DLL")
AUI::ThemeSet(AUI::#Theme_Light) : DTheme(AUI::#Theme_Light)
OpenTestWindow(0, #Wide, #High) : OpenTestWindow(1, #Wide, #High)
View = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : Twin = DView(WindowID(1), 0, 0, #Wide, #High)
Check(Bool(View And Twin), "Views")

CheckQuad(SvgLoad("gibtesnicht.svg"), 0, "Load ohne Datei") : CheckTwin(AUI::#ErrorCode_FileNotFound, "Load ohne Datei")
CheckQuad(SvgLoadAt(0), 0, "Load mit NULL") : CheckTwin(AUI::#ErrorCode_FileNotFound, "Load mit NULL")
CheckQuad(SvgParseAt(0), 0, "Parse mit NULL") : CheckTwin(AUI::#ErrorCode_InvalidSvg, "Parse mit NULL")
CheckQuad(SvgGuiParseAt(Twin, 0), 0, "GuiParse mit NULL") : CheckTwin(AUI::#ErrorCode_InvalidSvg, "GuiParse mit NULL")
CheckQuad(SvgGuiLoad(4711, form$), 0, "GuiLoad mit falscher View") : CheckTwin(AUI::#ErrorCode_InvalidHandle, "GuiLoad mit falscher View")
CheckQuad(SvgGuiWidth(4711), 0, "GuiWidth mit falschem Handle") : CheckTwin(AUI::#ErrorCode_InvalidHandle, "GuiWidth mit falschem Handle")
CheckQuad(SvgGuiHeight(4711), 0, "GuiHeight mit falschem Handle") : CheckTwin(AUI::#ErrorCode_InvalidHandle, "GuiHeight mit falschem Handle")
CheckQuad(SvgGuiControl(4711, "x"), 0, "GuiControl mit falschem Handle") : CheckTwin(AUI::#ErrorCode_InvalidHandle, "GuiControl mit falschem Handle")
Bad("Leerer Text", "") : Bad("Kein XML", "<svg") : Bad("Kein SVG", "<html/>") : Bad("Größe 0", "<svg width='0' height='5'/>")
text$ = "" : For i = 1 To 3000 : text$ + "<g>" : Next
Bad("Unvollständig verschachtelt", "<svg>" + text$)
Bad("Zu tief verschachtelt", "<svg>" + text$ + ReplaceString(text$, "<", "</") + "</svg>")

; --- Report ---

picture = SvgParse(#Svg)
Check(picture, "Parse") : CheckTwin(0, "Parse")
AUI::ObjectFree(AUISvg::Parse(#Svg))
Check(Bool(FindString(Told(), "blub: 1") And Told() = AUISvg::Report()), "Report nennt, was fehlt", ": " + Told())
SvgLoadAt(0) : Told() : CheckTwin(AUI::#ErrorCode_FileNotFound, "Report lässt den Fehler stehen")
DFree(picture)
picture = SvgParse("<svg width='9' height='9'><text y='9'>Größe Ω</text><grün/></svg>") : *text = SvgReport() : text$ = PeekS(*text)
Check(Bool(FindString(text$, "grün: 1")), "Report mit Umlaut", ": " + text$)
DFree(SvgParse(#Svg)) : SvgGuiWidth(1)
Check(Bool(PeekS(*text) = text$), "sein Text gilt bis zum nächsten Report") : DFree(picture)

; --- Alles wie statisch ---

For i = 0 To 1
  File("svg/", "form-inkscape.svg") : File("svg/", "form-plain.svg")
  File("svg/", "logo-inkscape.svg") : File("svg/", "logo-paths.svg") : File("svg/", "logo-plain.svg")
  File("../examples/Deutsch/", "formular.svg") : File("../examples/Deutsch/", "einstellungen.svg")
  AUI::ThemeSet(AUI::#Theme_Dark) : DTheme(AUI::#Theme_Dark)
Next

gui = SvgGuiLoad(Twin, form$)
i = SvgGuiControl(gui, "BUTTON-Anlegen")
Check(Bool(i And PeekS(DText(i)) = "Anlegen"), "GuiControl findet den Button")
CheckQuad(SvgGuiControl(gui, "button-gibtesnicht"), 0, "GuiControl ohne Treffer") : CheckTwin(AUI::#ErrorCode_NameNotFound, "GuiControl ohne Treffer")
CheckQuad(SvgGuiControlAt(gui, 0), 0, "GuiControl mit NULL") : CheckTwin(AUI::#ErrorCode_NameNotFound, "GuiControl mit NULL")
DFree(gui)
gui = SvgGuiParse(Twin, "<svg width='90' height='40'><rect id='button-größe' width='80' height='30'/></svg>")
Check(Bool(gui And SvgGuiControl(gui, "button-größe")), "GuiParse, Name mit Umlaut") : DFree(gui)

; --- Ein fremder Thread stört nicht, auch wenn er gleichzeitig ruft ---

*Shared = AllocateMemory(StringByteLength(#Svg) + 2) : PokeS(*Shared, #Svg)
thread = CreateThread(@Foreign(), 0) : before = ElapsedMilliseconds() : gone = 0
While ElapsedMilliseconds() - before < 500
  picture = SvgParse(#Svg) : If picture = 0 Or FindString(Told(), "blub: 1") = 0 : gone + 1 : EndIf : DFree(picture)
Wend
Stop = #True : WaitThread(thread)
Check(Bool(Refused > 100 And Quiet = Refused And Other = 0), "fremder Thread wird abgewiesen", ": " + Str(Refused) + ", " + Str(Quiet) + ", " + Str(Other))
CheckQuad(gone, 0, "der eigene arbeitet dabei weiter")

; --- Kein Speicher geht verloren ---

For i = 1 To 400
  If i = 101 : before = PrivateBytes() : EndIf
  DFree(SvgLoad(#PB_Compiler_FilePath + "../examples/Deutsch/einstellungen.svg")) : Told()
Next
bytes = PrivateBytes() - before
Check(Bool(bytes < 1000000), "300-mal laden ohne Verlust", ": " + Str(bytes) + " Byte") ; 23 KB je Laden wären 7 MB

; --- Entladen: Was die DLL angelegt hat, gehört asmui.dll und bleibt ---

CopyFile(folder$ + "asmui_svg.dll", folder$ + GetFilePart(ProgramFilename(), #PB_FileSystem_NoExtension) + "_svg.dll")
text$ = folder$ + GetFilePart(ProgramFilename(), #PB_FileSystem_NoExtension) + "_svg.dll" : gone = 0
For i = 1 To 20
  library = LoadLibrary_(text$) : If library = 0 : Break : EndIf
  guiLoad = FindIn(library, "GuiLoad") : DFree(gui) : gui = guiLoad(Twin, form$)
  FreeLibrary_(library) : If gui And GetModuleHandle_(text$) = 0 : gone + 1 : EndIf
Next
CheckQuad(gone, 20, "20-mal geladen, benutzt und entladen")
AUI::LayoutFill(AUISvg::GuiLoad(View, form$), 0) : DFill(gui, 0)
Compare("Oberfläche nach dem Entladen")

; --- Zwei Versionen durcheinander ---

library = LoadLibrary_(folder$ + "asmui_svg_alt.dll")
Check(library, "asmui_svg.dll einer anderen Version")
If library
  parse = FindIn(library, "Parse") : load = FindIn(library, "Load") : guiParse = FindIn(library, "GuiParse") : guiLoad = FindIn(library, "GuiLoad")
  search = FindIn(library, "GuiControl") : report = FindIn(library, "Report")
  CheckQuad(parse(#Svg), 0, "Parse, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "Parse, andere Version")
  SvgGuiWidth(gui) : CheckQuad(load(form$), 0, "Load, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "Load, andere Version")
  SvgGuiWidth(gui) : CheckQuad(guiParse(Twin, #Svg), 0, "GuiParse, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "GuiParse, andere Version")
  SvgGuiWidth(gui) : CheckQuad(guiLoad(Twin, form$), 0, "GuiLoad, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "GuiLoad, andere Version")
  SvgGuiWidth(gui) : CheckQuad(search(gui, "button-anlegen"), 0, "GuiControl, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "GuiControl, andere Version")
  size = FindIn(library, "GuiWidth") : SvgGuiWidth(gui) : CheckQuad(size(gui), 0, "GuiWidth, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "GuiWidth, andere Version")
  size = FindIn(library, "GuiHeight") : SvgGuiWidth(gui) : CheckQuad(size(gui), 0, "GuiHeight, andere Version") : CheckTwin(AUI::#ErrorCode_WrongVersion, "GuiHeight, andere Version")
  Check(Bool(report() And PeekC(report()) = 0), "Report, andere Version, ist leer")
EndIf

CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck") : CheckQuad(DShutdown(), 0, "Shutdown der DLL ohne Leck")
CheckQuad(SvgParse(#Svg), 0, "Parse nach Shutdown") : CheckTwin(AUI::#ErrorCode_NotInitialized, "Parse nach Shutdown")
CheckAllFunctions()
TestEnd()
