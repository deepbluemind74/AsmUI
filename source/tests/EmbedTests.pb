; EmbedTests.pb - prüft Schriften aus dem Speicher (FontFromMemory)
;
; Die Testschrift entsteht hier aus Georgia: Im Speicher bekommt sie einen Namen, den es auf keinem Rechner gibt. Dann
; muss alles, was AsmUI damit misst und zeichnet, genau so aussehen wie mit der installierten Georgia.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Name$ = "AsmUIqx" ; so lang wie Georgia und Verdana
#Text$ = "Größe 123 WAVE fi"

Global ThreadResult, *Kept = AllocateMemory(#Wide * #High * 4)

; Liest eine Schrift von Windows, auch wenn ein anderes Programm sie gerade offen hat, und gibt ihr in der Datei einen gleich langen anderen Namen, dort steht er als UTF-16BE
Procedure Patched(file$, old$, new$)
  Protected file = ReadFile(#PB_Any, GetEnvironmentVariable("WINDIR") + "\Fonts\" + file$, #PB_File_SharedRead | #PB_File_SharedWrite), *data, i, k, found
  If file = 0 : PrintN("      nicht lesbar: " + file$) : ProcedureReturn 0 : EndIf
  *data = AllocateMemory(Lof(file)) : ReadData(file, *data, MemorySize(*data)) : CloseFile(file)
  If old$ = new$ : ProcedureReturn *data : EndIf
  For i = 0 To MemorySize(*data) - Len(old$) * 2 - 1
    For k = 0 To Len(old$) - 1
      If PeekA(*data + i + k * 2) Or PeekA(*data + i + k * 2 + 1) <> Asc(Mid(old$, k + 1, 1)) : Break : EndIf
    Next
    If k = Len(old$) : found + 1 : For k = 0 To Len(new$) - 1 : PokeA(*data + i + k * 2 + 1, Asc(Mid(new$, k + 1, 1))) : Next : EndIf
  Next
  Check(Bool(found), file$ + " umbenannt in " + new$) : ProcedureReturn *data
EndProcedure

Procedure Load(*data, weight = 0, spacing.f = 0, flags = 0) : ProcedureReturn AUI::FontFromMemory(*data, MemorySize(*data), weight, spacing, flags) : EndProcedure

; Breite in einer Schrift, die es nur dafür gibt
Procedure.s Named(name$, weight = 0, flags = 0, text$ = #Text$)
  Protected font = AUI::FontCreate(name$, weight, 0, flags), result$ = StrF(AUI::FontTextWidth(font, 20, text$), 4)
  AUI::ObjectFree(font) : ProcedureReturn result$
EndProcedure

Procedure.s Wide(font, text$ = #Text$) : ProcedureReturn StrF(AUI::FontTextWidth(font, 20, text$), 4) : EndProcedure

Procedure CheckText(is$, expected$, name$) : Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$) : EndProcedure

Procedure ForeignThread(*data)
  ThreadResult = Bool(Load(*data) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread)
EndProcedure

Procedure Keep() : Shot() : CopyMemory(*Image, *Kept, #Wide * #High * 4) : EndProcedure
Procedure IsKept() : Shot() : ProcedureReturn CompareMemory(*Image, *Kept, #Wide * #High * 4) : EndProcedure

Procedure.s Svg(family$, more$ = "") : ProcedureReturn "<svg width='300' height='60'><text x='5' y='40' font-size='30' font-family='" + family$ + "'" + more$ + ">Größe 12</text></svg>" : EndProcedure

Define *regular = Patched("georgia.ttf", "Georgia", #Name$), *bold = Patched("georgiab.ttf", "Georgia", #Name$), *italic = Patched("georgiai.ttf", "Georgia", #Name$), *verdana = Patched("georgia.ttf", "Georgia", "Verdana")
Define font, second, other, a, b, i, j, n, d, ok, error, before, count, thread, width$, text$, *copy, box.RECT, style

OpenTestWindow(0, #W, #H)

Check(Bool(*regular And *bold And *italic And *verdana), "die Schriften von Windows sind da") : If TestFailed : TestEnd() : EndIf

; --- Fehler und Grenzen ---

CheckQuad(Load(*regular), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
thread = CreateThread(@ForeignThread(), *regular) : WaitThread(thread) : CheckQuad(ThreadResult, 1, "im fremden Thread")
AUI::FontTextWidth(0, 12, "a") : before = AUI::TestCounter(0)
CheckQuad(AUI::FontFromMemory(0, 100, 0, 0, 0), 0, "Adresse 0") : CheckError(AUI::#ErrorCode_InvalidFont, "Adresse 0")
CheckQuad(AUI::FontFromMemory(*regular, 0, 0, 0, 0), 0, "Länge 0") : CheckError(AUI::#ErrorCode_InvalidFont, "Länge 0")
CheckQuad(AUI::FontFromMemory(*regular, -1, 0, 0, 0), 0, "Länge -1") : CheckError(AUI::#ErrorCode_InvalidFont, "Länge -1")
CheckQuad(AUI::TestCounter(0), before, "bis hier ist nichts belegt")
*copy = AllocateMemory(5000) : ok = #True
For n = 1 To 40 ; Nullen, Zufall, und Zufall hinter einem richtigen Anfang
  If n > 1 : RandomData(*copy, 5000) : EndIf : If n > 20 : CopyMemory(*regular, *copy, 12 + n * 8) : EndIf
  font = AUI::FontFromMemory(*copy, Random(5000, 1), 0, 0, 0) : If font Or AUI::LastError() <> AUI::#ErrorCode_InvalidFont : ok = #False : text$ = ": Runde " + Str(n) + ", Fehlercode " + Str(AUI::LastError()) : EndIf
Next
Check(ok, "was keine Schrift ist, wird abgelehnt", text$) : FreeMemory(*copy)
ok = #True : For n = 1 To 60 ; abgeschnitten: eine Schrift oder ein Fehler, aber nie ein Absturz
  i = MemorySize(*regular) * n / 61 : font = AUI::FontFromMemory(*regular, i, 0, 0, 0) : error = AUI::LastError()
  If font : j + 1 : AUI::FontTextWidth(font, 20, #Text$) : AUI::ObjectFree(font) : ElseIf error <> AUI::#ErrorCode_InvalidFont : ok = #False : EndIf
Next
Check(ok, "abgeschnittene Dateien", ": Fehlercode " + Str(error)) : PrintN("      davon trotzdem lesbar: " + Str(j)) : AUI::ObjectFree(view) : CheckQuad(AUI::Shutdown(), 0, "danach keine Lecks")

; --- Eine Schrift ---

AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
width$ = Named("Georgia") : Check(Bool(Named(#Name$) <> width$), "vorher gibt es sie nicht") : other = AUI::FontCreate(#Name$, 0, 0, 0) : AUI::FontTextWidth(other, 20, #Text$)
*copy = AllocateMemory(MemorySize(*regular)) : CopyMemory(*regular, *copy, MemorySize(*regular))
font = Load(*copy) : Check(font, "FontFromMemory") : CheckError(0, "FontFromMemory") : FillMemory(*copy, MemorySize(*copy), $FF) : FreeMemory(*copy)
CheckText(Wide(font), width$, "so breit wie Georgia, obwohl der Speicher schon frei ist") : CheckText(Named(#Name$), width$, "FontCreate findet sie") : CheckText(Named(LCase(#Name$)), width$, "Groß- und Kleinschreibung ist egal")
CheckText(Wide(other), width$, "auch eine Schrift, die FontCreate schon vorher anlegte") : AUI::ObjectFree(other) : CheckText(Named("Georgia"), width$, "Georgia selbst bleibt") : CheckText(Named(""), Named("Segoe UI"), "die Schrift der Controls auch")
CheckText(Wide(font, "漢字 🙂 ก"), Named("Georgia", 0, 0, "漢字 🙂 ก"), "fehlende Zeichen kommen aus denselben anderen Schriften")
second = Load(*regular, 0, 2) : Check(Bool(AUI::FontTextWidth(second, 20, "abcd") > AUI::FontTextWidth(font, 20, "abcd") + 7.9), "Abstand") : AUI::ObjectFree(second)
*copy = Patched("calibri.ttf", "Calibri", "AsmUIcb") ; Georgia hat keine gleich breiten Ziffern
If *copy
  second = Load(*copy, 0, 0, AUI::#Font_Tabular) : CheckText(Wide(second, "1111 0077"), Named("Calibri", 0, AUI::#Font_Tabular, "1111 0077"), "gleich breite Ziffern") : AUI::ObjectFree(second) : FreeMemory(*copy)
Else : PrintN("NOT TESTED  #Font_Tabular, calibri.ttf fehlt") : EndIf
before = AUI::TestCounter(0) : second = Load(*regular) : CheckQuad(AUI::TestCounter(0), before + 2, "dieselbe Datei wird nicht noch einmal geladen") : Check(Bool(second <> font), "das Handle ist ein eigenes") : AUI::ObjectFree(second) : CheckQuad(AUI::TestCounter(0), before, "und frei")
CheckQuad(AUI::ControlSetText(font, "a"), 0, "Schrift als Control") : CheckError(AUI::#ErrorCode_WrongType, "Schrift als Control")

; Bilder: Label, eigenes Handle und Name
b = AUI::FontCreate("Georgia", 0, 0, 0) : a = AUI::LabelCreate(view, 10, 10, 400, 60, #Text$, 0) : AUI::ControlSetFont(a, b, 30) : Keep() : AUI::ControlSetFont(a, 0, 30) : Check(Bool(IsKept() = 0), "das Bild hängt von der Schrift ab")
AUI::ControlSetFont(a, font, 30) : Check(IsKept(), "Label mit dem Handle gleich Georgia") : AUI::ObjectFree(font) : CheckText(Named(#Name$), width$, "ohne Handle gilt der Name weiter") : AUI::ControlSetFont(a, 0, 0) : font = AUI::FontCreate(#Name$, 0, 0, 0) : AUI::ControlSetFont(a, font, 30) : Check(IsKept(), "Label mit dem Namen gleich Georgia")
AUI::TestSetDpi(view, 144) : AUI::ControlSetFont(a, b, 30) : Keep() : AUI::ControlSetFont(a, font, 30) : Check(IsKept(), "auch bei 144 DPI") : AUI::TestSetDpi(view, 96) : AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(font)

; Text in SVG
a = AUI::ImageCreate(view, 10, 10, 300, 60, 0) : b = AUISvg::Parse(Svg("Georgia")) : AUI::ControlSetPicture(a, b) : AUI::ObjectFree(b) : Keep()
b = AUISvg::Parse(Svg(#Name$)) : CheckText(AUISvg::Report(), "", "SVG findet die Schrift") : AUI::ControlSetPicture(a, b) : AUI::ObjectFree(b) : Check(IsKept(), "SVG-Text gleich Georgia")
b = AUISvg::Parse(Svg("AsmUIgibtsnicht")) : Check(Bool(FindString(AUISvg::Report(), "AsmUIgibtsnicht")), "eine fehlende nennt Report weiter") : AUI::ControlSetPicture(a, b) : AUI::ObjectFree(b) : Check(Bool(IsKept() = 0), "und sieht anders aus")

; --- Mehrere Stärken ---

text$ = Named(#Name$, 700) : font = AUI::FontCreate(#Name$, 700, 0, 0) : CheckText(Wide(font), text$, "fett ohne fette Datei")
second = Load(*bold) : CheckText(Wide(second), Named("Georgia", 700), "die fette Datei ist von selbst fett") : CheckText(Wide(font), Named("Georgia", 700), "eine schon angelegte bekommt die richtige") : Check(Bool(Wide(font) <> text$), "vorher war sie künstlich fett")
CheckText(Named(#Name$), width$, "normal bleibt normal") : AUI::ObjectFree(font) : AUI::ObjectFree(second)
second = Load(*bold, 400) : CheckText(Wide(second), width$, "Stärke 400 aus der fetten Datei ist die normale") : AUI::ObjectFree(second)
second = Load(*italic) : CheckText(Wide(second), Named("Georgia", 0, AUI::#Font_Italic), "die kursive Datei ist von selbst kursiv") : AUI::ObjectFree(second) : CheckText(Named(#Name$, 0, AUI::#Font_Italic), Named("Georgia", 0, AUI::#Font_Italic), "kursiv über den Namen") : CheckText(Named(#Name$), width$, "und gerade")
second = Load(*regular, 700) : CheckText(Wide(second), Named("Georgia", 700), "Stärke 700 aus der normalen Datei") : AUI::ObjectFree(second)
b = AUISvg::Parse(Svg("Georgia", " font-weight='bold' font-style='normal'")) : AUI::ControlSetPicture(a, b) : AUI::ObjectFree(b) : Keep() : b = AUISvg::Parse(Svg(#Name$ + " Bold")) : AUI::ControlSetPicture(a, b) : AUI::ObjectFree(b) : Check(IsKept(), "SVG-Text fett") : AUI::ObjectFree(a)

; Vorrang vor einer installierten
Check(Bool(Named("Verdana") <> width$), "Verdana ist breiter") : AUI::ObjectFree(Load(*verdana)) : CheckText(Named("Verdana"), width$, "die geladene geht vor") : CheckText(Named(#Name$), width$, "die anderen bleiben")

; TTC mit mehreren Familien und eine Schrift mit vielen Stärken in einer Datei
*copy = Patched("cambria.ttc", "Cambria", "AsmUIcm")
If *copy
  font = Load(*copy) : CheckText(Wide(font), Named("Cambria"), "TTC: die erste Familie") : AUI::ObjectFree(font) : CheckText(Named("AsmUIcm Math"), Named("Cambria Math"), "TTC: die zweite über den Namen") : FreeMemory(*copy)
Else : PrintN("NOT TESTED  TTC, cambria.ttc fehlt") : EndIf
*copy = Patched("bahnschrift.ttf", "Bahnschrift", "AsmUIbahnqx")
If *copy
  font = Load(*copy) : CheckText(Wide(font), Named("Bahnschrift"), "variable Schrift") : AUI::ObjectFree(font) : CheckText(Named("AsmUIbahnqx", 700), Named("Bahnschrift", 700), "variable Schrift, fett") : FreeMemory(*copy)
Else : PrintN("NOT TESTED  variable Schrift, bahnschrift.ttf fehlt") : EndIf
CheckQuad(AUI::Shutdown(), 0, "Shutdown mit geladenen Schriften, keine Lecks")

; --- Neuer Anfang ---

AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
Check(Bool(Named(#Name$) <> width$), "nach Shutdown ist sie weg") : Check(Bool(Named("Verdana") <> width$), "Verdana ist wieder die installierte") : font = Load(*regular) : CheckText(Wide(font), width$, "sie lässt sich wieder laden")
a = AUI::EditorCreate(view, 10, 10, 200, 60, "Text") : AUI::ControlSetFont(a, font, 20) : Pump() : CheckQuad(AUI::Shutdown(), 0, "Shutdown, während ein Control sie benutzt")

; --- Speichermangel und Fehler von DirectWrite an jeder Stelle, beim ersten und beim zweiten Laden ---
; Scheitert erst das Handle, bleibt die Datei geladen, das ist der eine Block mehr

For j = 0 To 1 : For d = 0 To 1
  ok = #True : n = 0
  Repeat
    n + 1 : AUI::Init() : If d : AUI::ObjectFree(Load(*regular)) : EndIf : count = AUI::TestCounter(0)
    If j : AUI::TestFailCom(n) : Else : AUI::TestFailAlloc(n) : EndIf
    font = Load(*bold) : error = AUI::LastError() : i = AUI::TestFailCom(0) | AUI::TestFailAlloc(0)
    If i = 0 And (font Or error = 0) : ok = #False : EndIf : If i And font = 0 : ok = #False : EndIf
    If font = 0 : If d : If AUI::TestCounter(0) < count Or AUI::TestCounter(0) > count + 1 Or Named(#Name$) <> width$ : ok = #False : EndIf : EndIf : font = Load(*bold) : EndIf ; danach geht es
    If Wide(font) <> Named("Georgia", 700) : ok = #False : EndIf : If AUI::Shutdown() : ok = #False : EndIf
  Until i Or n > 100 Or ok = #False
  Check(Bool(ok And n > 2 And n < 100), StringField("Speichermangel|Fehler von DirectWrite", j + 1, "|") + StringField(" bei der ersten Schrift| bei der zweiten", d + 1, "|"), ": Schritt " + Str(n)) : PrintN("      " + Str(n - 1) + " Stellen")
Next : Next

CheckMask("FontFromMemory", 0, "FontFromMemory hält die ABI ein") : CheckMask("FontCreate", 0, "FontCreate hält die ABI ein") : CheckMask("OutlineFamily", 0, "OutlineFamily hält die ABI ein") : CheckMask("OutlineCreate", 0, "OutlineCreate hält die ABI ein")
TestEnd()
