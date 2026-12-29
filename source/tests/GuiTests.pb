; GuiTests.pb - Oberflächen aus SVG: Namen, Lage, Ränder, Hintergrund, Beschriftung, Bedienung
;
; Ein Hintergrund, der mitgewachsen ist, muss so aussehen wie ein SVG, das gleich in dieser Größe
; gezeichnet ist. Die Lage der Controls rechnet ein Modell bei zufälligen Rändern und Größen mit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Global Report$, ThreadResult, gui

Procedure.s Q(text$, w = 200, h = 100) ; einfache Anführungszeichen lesen sich in PureBasic besser
  ProcedureReturn "<svg xmlns='http://www.w3.org/2000/svg' xmlns:inkscape='x' xmlns:xlink='y' width='" + Str(w) + "' height='" + Str(h) + "'>" + text$ + "</svg>"
EndProcedure

; Ersetzt die Oberfläche durch eine neue
Procedure Gui(text$, w = 200, h = 100)
  If gui : AUI::ObjectFree(gui) : EndIf
  gui = AUISvg::GuiParse(view, Q(text$, w, h)) : Report$ = ReplaceString(AUISvg::Report(), #LF$, "; ")
  ProcedureReturn gui
EndProcedure

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

; Lage in Pixeln bei 96 DPI: links, oben, rechts, unten
Procedure CheckBox(control$, expected$, name$)
  Protected box$ = BoxOf(AUISvg::GuiControl(gui, control$))
  Check(Bool(box$ = expected$), name$, ": " + box$ + " statt " + expected$ + " " + Report$)
EndProcedure

Procedure CheckReport(name$, text$, expected$)
  Gui(text$) : Check(Bool(gui And Report$ = expected$), name$, ": '" + Report$ + "'")
EndProcedure

Procedure CheckText(control$, expected$, name$)
  Protected text$ = AUI::ControlGetText(AUISvg::GuiControl(gui, control$))
  Check(Bool(text$ = expected$), name$, ": '" + text$ + "'")
EndProcedure

Procedure Bad(name$, svg$, error)
  Protected before = AUI::TestCounter(0), result = AUISvg::GuiParse(view, svg$), code = AUI::LastError()
  Check(Bool(result = 0 And code = error And AUI::TestCounter(0) = before), name$, ": " + Str(result) + ", Fehler " + Str(code))
EndProcedure

; Der Entwurf auf w x h gebracht muss wie large$ aussehen, das gleich so groß ist, und nicht wie einfach größer
Procedure Grown(name$, small$, large$, w, h, tolerance = 1)
  Protected i, delta, worst, filled, *one = AllocateMemory(#Wide * #High * 4)
  Gui(small$) : AUI::ControlResize(gui, 0, 0, w, h) : ShotAway() : CopyMemory(*Image, *one, #Wide * #High * 4)
  Protected first$ = Report$
  Gui(large$, w, h) : ShotAway()
  For i = 0 To #Wide * #High * 4 - 1
    delta = PeekA(*one + i) - PeekA(*Image + i) : If delta < 0 : delta = -delta : EndIf
    If delta > worst : worst = delta : EndIf
  Next
  For i = 0 To #Wide * #High - 1 : filled + Bool(PeekL(*Image + i * 4) & $FFFFFF <> Ground) : Next
  FreeMemory(*one)
  Check(Bool(worst <= tolerance And filled > 100 And first$ + Report$ = ""), name$, ": Abweichung " + Str(worst) + ", gefüllt " + Str(filled) + " " + first$ + Report$)
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUISvg::GuiParse(view, Q("")) + AUISvg::GuiLoad(view, "x") + AUISvg::GuiControl(gui, "x") + AUISvg::GuiWidth(gui) + AUISvg::GuiHeight(gui)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; Fremder Code, der läuft, während die Oberfläche gerade verschwindet: ein Hook gibt noch mehr frei
Global FreeInside, FreeCalls
Procedure FreeHook(code, wParam, *message.CWPSTRUCT)
  Protected target = FreeInside
  If code >= 0 And *message\message = #WM_CAPTURECHANGED And target
    FreeInside = 0 : FreeCalls + AUI::ObjectFree(target)
  EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

Define i, j, k, n, w, h, x, y, x2, y2, ok, dpi, s$, t$, name$, button, field, slider, row, other, reference, before, file$, thread, value, edges, extraX, extraY
Define box.RECT, second.RECT
Dim places.RECT(19) : Dim sides(19)

OpenTestWindow(0, #W, #H)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))

; --- Fehler ---

Check(Bool(AUISvg::GuiParse(1, Q("")) = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "GuiParse ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
; Schrift und Farben der View entstehen beim ersten Mal und zählen sonst als Rest
gui = AUISvg::GuiParse(view, Q("<rect id='field-a' width='9' height='9'/><text id='label-b'>x</text>")) : ShotAway() : AUI::ObjectFree(gui) : gui = 0
Check(Bool(AUISvg::GuiParse(0, Q("")) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "GuiParse ohne View")
Check(Bool(AUISvg::GuiLoad(view + 1 << 32, "x") = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "GuiLoad mit falscher View")
Check(Bool(AUISvg::GuiLoad(view, "gibt es nicht.svg") = 0 And AUI::LastError() = AUI::#ErrorCode_FileNotFound), "GuiLoad ohne Datei")
Bad("kein SVG", "Hallo", AUI::#ErrorCode_InvalidSvg) : Bad("leerer Text", "", AUI::#ErrorCode_InvalidSvg)
Bad("abgeschnitten", Left(Q("<rect id='button-a' width='9' height='9'/>"), 120), AUI::#ErrorCode_InvalidSvg)
Bad("Größe 0", "<svg width='0' height='5'/>", AUI::#ErrorCode_InvalidSvg)
Bad("zu tief geschachtelt", Q("<rect id='button-a' width='9' height='9'/>" + ReplaceString(Space(500), " ", "<g>") + ReplaceString(Space(500), " ", "</g>")), AUI::#ErrorCode_PictureTooBig)
s$ = "<path id='a0' d='M0 0h1'/>" : For i = 1 To 30 : s$ + "<g id='a" + Str(i) + "'><use href='#a" + Str(i - 1) + "'/><use href='#a" + Str(i - 1) + "'/></g>" : Next
Bad("Control, das sich endlos verdoppelt", Q("<defs>" + s$ + "</defs><use id='button-a' href='#a30'/>"), AUI::#ErrorCode_PictureTooBig)
Bad("Textfeld mit zu langem Inhalt", Q("<rect id='button-a' width='9' height='9'/><rect id='field-a' width='9' height='9'><title>" + ReplaceString(Space(32768), " ", "x") + "</title></rect>"), AUI::#ErrorCode_TextTooLong)

button = AUI::ButtonCreate(view, 0, 0, 10, 10, "") : row = AUI::RowCreate(view, 0)
For i = 0 To 3
  Select i : Case 0 : k = 0 : Case 1 : k = button : Case 2 : k = row : Case 3 : k = view : EndSelect
  ok = Bool(AUISvg::GuiControl(k, "button-a") = 0 And AUI::LastError() <> 0)
  ok = Bool(ok And AUISvg::GuiWidth(k) = 0 And AUI::LastError() <> 0) : ok = Bool(ok And AUISvg::GuiHeight(k) = 0 And AUI::LastError() <> 0)
  Check(ok, "kein Handle einer Oberfläche " + Str(i))
Next
AUI::ObjectFree(row) : AUI::ObjectFree(button)

; --- Alle Arten ---

Gui("<rect id='label-a' x='1' y='2' width='30' height='10'><title>L</title></rect><rect id='button-b' x='1' y='20' width='30' height='10'><title>B</title></rect>" +
    "<rect id='checkbox-c' x='1' y='40' width='30' height='10'><title>C</title></rect><rect id='switch-d' x='1' y='60' width='30' height='10'><title>D</title></rect>" +
    "<rect id='slider-e' x='41' y='2' width='30' height='10'/><rect id='progress-f' x='41' y='20' width='30' height='10'/>" +
    "<rect id='field-g' x='41' y='40' width='30' height='10'><title>G</title></rect><rect id='image-h' x='41' y='60' width='30' height='10' fill='red'/>")
Check(Bool(gui And AUI::LastError() = 0 And Report$ = ""), "alle Arten", ": " + Report$)
CheckQuad(AUISvg::GuiWidth(gui), 200, "Breite des Entwurfs") : CheckQuad(AUISvg::GuiHeight(gui), 100, "Höhe des Entwurfs")
CheckBox("label-a", "1,2,31,12", "Label") : CheckBox("button-b", "1,20,31,30", "Button") : CheckBox("checkbox-c", "1,40,31,50", "Checkbox") : CheckBox("switch-d", "1,60,31,70", "Schalter")
CheckBox("slider-e", "41,2,71,12", "Slider") : CheckBox("progress-f", "41,20,71,30", "Fortschritt") : CheckBox("field-g", "41,40,71,50", "Textfeld") : CheckBox("image-h", "41,60,71,70", "Bild")
CheckText("label-a", "L", "Text des Labels") : CheckText("button-b", "B", "Text des Buttons") : CheckText("checkbox-c", "C", "Text der Checkbox") : CheckText("switch-d", "D", "Text des Schalters") : CheckText("field-g", "G", "Inhalt des Textfelds")
slider = AUISvg::GuiControl(gui, "slider-e") : AUI::ControlSetValue(slider, 1000) : CheckQuad(AUI::ControlGetValue(slider), 100, "Slider bis 100")
AUI::ControlSetValue(slider, -5) : CheckQuad(AUI::ControlGetValue(slider), 0, "Slider ab 0")
slider = AUISvg::GuiControl(gui, "progress-f") : AUI::ControlSetValue(slider, 1000) : CheckQuad(AUI::ControlGetValue(slider), 100, "Fortschritt bis 100")
CheckQuad(AUISvg::GuiControl(gui, "BUTTON-B"), AUISvg::GuiControl(gui, "button-b"), "Groß- und Kleinschreibung ist egal")
For i = 1 To 5
  s$ = StringField("button-c|button-|button-bb||checkbox-b", i, "|")
  Check(Bool(AUISvg::GuiControl(gui, s$) = 0 And AUI::LastError() = AUI::#ErrorCode_NameNotFound), "kein Control '" + s$ + "'")
Next
ShotAway() : CheckPixel(56, 65, $FF0000, "Bild-Control zeigt seinen Teil der Zeichnung")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "fremder Thread")

; --- Namen ---

s$ = "' width='9' height='9'/>"
CheckReport("doppelter Name", "<rect id='button-a" + s$ + "<rect id='button-a" + s$ + "<rect id='Button-A-rb" + s$ + "<rect id='field-a" + s$, "doppelter Name button-a: 2; ")
CheckReport("vertippte Art", "<rect id='buton-save" + s$, "unbekannter Name buton-save: 1; ")
CheckReport("falsches Trennzeichen", "<rect id='button_save" + s$, "unbekannter Name button_save: 1; ")
CheckReport("Name fehlt", "<rect id='button" + s$, "unbekannter Name button: 1; ") : CheckReport("Name fehlt nach dem Strich", "<rect id='button-" + s$, "unbekannter Name button-: 1; ")
CheckReport("übliche Namen sind keine Tippfehler", "<g id='layer-main'><rect id='rect-1" + s$ + "<rect id='rect12" + s$ + "<rect id='icon-save" + s$ + "<rect id='path_x" + s$ + "<rect id='Frame 1" + s$ + "<rect id='image_2" + s$ + "<rect id='back" + s$ + "</g>", "")
CheckReport("Control in einem Control", "<g id='button-a'><rect id='button-b" + s$ + "</g>", "Name in einem Control button-b: 1; ") : CheckQuad(AUISvg::GuiControl(gui, "button-b"), 0, "das innere entsteht nicht")
CheckReport("ohne Fläche", "<g id='button-a'/>", "ohne Fläche button-a: 1; ") : CheckReport("zu klein", "<rect id='button-a' width='.3' height='9'/>", "ohne Fläche button-a: 1; ")
CheckReport("Text ohne Namen", "<text x='5' y='9'>x</text>", "") : CheckReport("eingebettetes Bild", "<image width='5' height='9'/>", "image: 1; ")
CheckReport("Name aus Inkscape geht vor", "<rect id='button-a' inkscape:label='field-b' x='3" + s$ + "<rect id='button-c' inkscape:label='Mein Knopf' x='30" + s$, "")
CheckBox("field-b", "3,0,12,9", "Name aus Inkscape") : CheckBox("button-c", "30,0,39,9", "sonst zählt die ID") : CheckQuad(AUISvg::GuiControl(gui, "button-a"), 0, "die ID gilt dann nicht")
Gui("<rect id='button_x2D_save_x2d_all" + s$) : CheckBox("button-save-all", "0,0,9,9", "Schreibweise von Illustrator")
Gui("<rect id='button-save-rl" + s$ + "<rect id='button-save-as" + s$ + "<rect id='button-rb" + s$ + "<rect id='button-go-ll" + s$)
Check(Bool(AUISvg::GuiControl(gui, "button-save") And AUISvg::GuiControl(gui, "button-save-as") And AUISvg::GuiControl(gui, "button-rb") And AUISvg::GuiControl(gui, "button-go-ll")), "nur gültige Ränder gehören nicht zum Namen")
Gui("<g display='none'><rect id='button-a" + s$ + "</g><rect style='display:none' id='button-b" + s$ + "<rect visibility='hidden' id='button-c" + s$ + "<rect opacity='0' id='button-d" + s$ + "<rect fill='none' id='button-e" + s$)
Check(Bool(AUISvg::GuiControl(gui, "button-a") = 0 And AUISvg::GuiControl(gui, "button-b") = 0 And AUISvg::GuiControl(gui, "button-c") = 0), "ausgeblendet ergibt kein Control")
CheckBox("button-d", "0,0,9,9", "durchsichtiger Platzhalter") : CheckBox("button-e", "0,0,9,9", "Platzhalter ohne Füllung")
Gui("<defs><g id='g'><rect id='button-in' width='20' height='8'/><text>Hallo</text></g><rect id='button-defs" + s$ + "</defs><use href='#g'/><use id='button-out' href='#g' x='50' y='4'/>")
CheckBox("button-out", "50,4,70,12", "benanntes use") : CheckText("button-out", "Hallo", "Text aus dem Ziel von use")
Check(Bool(AUISvg::GuiControl(gui, "button-in") = 0 And AUISvg::GuiControl(gui, "button-defs") = 0), "Namen in use und defs zählen nicht")

; --- Lage ---

Gui("<g transform='translate(10 5) scale(2)'><g id='button-a'><circle cx='10' cy='10' r='5'/><path d='M5 10h20'/></g></g>") : CheckBox("button-a", "20,15,60,35", "Gruppe mit transform")
Gui("<rect id='button-a' x='20' y='10' width='40' height='10' transform='rotate(90 20 10)'/>") : CheckBox("button-a", "10,10,20,50", "gedreht")
Gui("<rect id='button-a' x='20.5' y='9.4' width='40' height='10' stroke='red' stroke-width='8'/>") : CheckBox("button-a", "21,9,61,19", "gerundet, ohne Kontur")
Gui("<clipPath id='c'><rect x='10' y='10' width='20' height='20'/></clipPath><g clip-path='url(#c)'><rect id='button-a' width='90' height='90'/></g>") : CheckBox("button-a", "10,10,30,30", "Ausschnitt")
Gui("<image id='button-a' x='5' y='6' width='30' height='20'/>") : CheckBox("button-a", "5,6,35,26", "eingebettetes Bild als Platzhalter")
CheckQuad(Bool(Report$ = ""), 1, "und ohne Meldung")
other = AUISvg::GuiParse(view, "<svg width='400' viewBox='0 0 100 50'><rect id='button-a' x='10' y='10' width='20' height='5'/></svg>") : AUI::ObjectFree(gui) : gui = other
CheckBox("button-a", "40,40,120,60", "viewBox") : CheckQuad(AUISvg::GuiHeight(gui), 200, "Höhe aus der viewBox")
Gui("<rect id='image-a' x='20' y='20' width='20' height='10' fill='#00f' stroke='red' stroke-width='4'/>") : CheckBox("image-a", "18,18,42,32", "Bild samt Kontur")
ShotAway() : CheckPixel(18, 18, $FF0000, "Kontur des Bilds") : CheckPixel(41, 31, $FF0000, "Kontur unten rechts") : CheckPixel(30, 25, $0000FF, "Fläche des Bilds") : CheckPixel(17, 25, #Ground, "links daneben nichts")
Gui("<g opacity='.5'><g opacity='.5'><rect id='image-a' width='20' height='10'/></g></g><rect x='30' opacity='.25' width='20' height='10'/><rect id='image-b' x='60' width='20' height='10' fill='red'/>") : ShotAway() : CheckPixel(65, 5, $FF0000, "danach gilt sie nicht mehr")
i = (Pixel(5, 5) & 255) - (Pixel(35, 5) & 255) : Check(Bool(i >= -2 And i <= 2 And Pixel(5, 5) <> Ground), "Bild übernimmt die Deckkraft seiner Gruppen", ": $" + Hex(Pixel(5, 5)) + " und $" + Hex(Pixel(35, 5)))

; --- Beschriftung ---

Gui("<g id='button-a'><title>  Titel " + #LF$ + "  geht vor </title><rect width='50' height='20'/><text>Text</text></g>" +
    "<g id='button-b'><rect width='50' height='20'/><g><text>Zwei <tspan font-weight='bold'>W</tspan>orte &amp; <![CDATA[<x>]]></text></g></g>" +
    "<g id='button-c'><rect width='50' height='20'/><text><tspan x='0' y='0'>eins</tspan><tspan x='0' y='9'>zwei</tspan></text><text>drei</text></g>" +
    "<g id='button-d'><title/><rect width='50' height='20'/><text>Text</text></g><g id='slider-e'><rect width='50' height='20'/><text>Text</text></g>")
CheckText("button-a", "Titel geht vor", "Titel") : CheckText("button-b", "Zwei Worte & <x>", "Text mit Teilen") : CheckText("button-c", "eins zwei drei", "mehrere Zeilen") : CheckText("button-d", "", "leerer Titel")
Check(Bool(Report$ = "" And AUISvg::GuiControl(gui, "slider-e")), "Text im Platzhalter wird nicht gemeldet", ": " + Report$)

; Ein Text als Label steht dort, wo er gezeichnet ist, und passt ganz hinein
Gui("<text id='label-l' x='20' y='30' font-size='12'>Vorname</text><text id='label-m' x='300' y='60' style='font-size:12px;text-anchor:middle'>Vorname</text>" +
    "<g font-size='6' text-anchor='end' transform='scale(2)'><text id='label-r'><tspan x='150' y='45'>Vorname</tspan></text></g>" +
    "<g id='label-box'><rect x='10' y='120' width='200' height='20'/><text text-anchor='end'>Rechts</text></g>", 400, 200)
ShotAway() : Ink(0, 14, 400, 38, Ground, @box) : Check(Bool(box\left >= 19 And box\left <= 23 And box\bottom >= 29 And box\bottom <= 32 And box\right > 50), "Label an der Stelle des Textes", Edges(@box)) : w = box\right - box\left
Ink(0, 44, 400, 68, Ground, @box) : Check(Bool(Abs(box\left + box\right - 600) <= 4 And Abs(box\right - box\left - w) <= 1), "mittiger Text", Edges(@box) + ", Breite " + Str(w))
Ink(0, 74, 400, 98, Ground, @box) : Check(Bool(box\right <= 301 And box\right >= 296 And box\bottom >= 89 And box\bottom <= 92 And Abs(box\right - box\left - w) <= 1), "rechtsbündiger Text", Edges(@box))
Ink(0, 110, 400, 150, Ground, @box) : Check(Bool(box\right <= 210 And box\right >= 205 And box\left > 150), "Rechteck mit Text: Ausrichtung vom Text", Edges(@box)) : CheckBox("label-box", "10,120,210,140", "Lage vom Rechteck")
Gui("<g font-size='10'><text id='label-a' y='40' font-size='2em'>x</text><text id='label-b' y='40' font-size='200%'>x</text><text id='label-c' y='40' font-size='20'>x</text></g>")
Check(Bool(BoxOf(AUISvg::GuiControl(gui, "label-a")) = BoxOf(AUISvg::GuiControl(gui, "label-c")) And BoxOf(AUISvg::GuiControl(gui, "label-b")) = BoxOf(AUISvg::GuiControl(gui, "label-c"))), "Schriftgröße in em und Prozent")

s$ = "<text id='label-a' x='0' y='40' font-size='12'>Eine längere Beschriftung</text>"
Gui(s$) : t$ = BoxOf(AUISvg::GuiControl(gui, "label-a")) : AUI::TestSetDpi(view, 192) : Gui(s$) : AUI::TestSetDpi(view, 96)
w = AUI::TestGet(AUISvg::GuiControl(gui, "label-a"), 3) - Val(StringField(t$, 3, ",")) : Check(Bool(w >= -4 And w <= 4), "Platz für den Text bei 200 %", ": " + Str(w) + " mehr als " + t$)

; --- Größe ändern ---

Gui("<rect id='button-a' x='10' y='10' width='50' height='20'/><rect id='button-b-lr' x='10' y='40' width='50' height='20'/><rect id='button-c-rb' x='100' y='70' width='50' height='20'/>" +
    "<rect id='button-d-tb' x='70' y='10' width='20' height='20'/><rect id='button-e-lrtb' x='100' y='10' width='50' height='20'/><rect id='button-f-b' x='1' y='90' width='5' height='5'/>")
AUI::ControlResize(gui, 0, 0, 300, 150)
CheckBox("button-a", "10,10,60,30", "ohne Ränder links oben") : CheckBox("button-b", "10,40,160,60", "lr wird breiter") : CheckBox("button-c", "200,120,250,140", "rb rückt mit") : CheckBox("button-d", "70,10,90,80", "tb wird höher") : CheckBox("button-e", "100,10,250,80", "lrtb") : CheckBox("button-f", "1,140,6,145", "nur b")
AUI::ControlResize(gui, 30, 20, 50, 10) : CheckBox("button-c", "130,90,180,110", "kleiner als der Entwurf wird nichts") : CheckBox("button-b", "40,60,90,80", "auch nicht die Breite")
CheckQuad(AUI::LayoutFill(gui, 20), 1, "LayoutFill") : CheckBox("button-c", Str(#Wide - 120) + "," + Str(#High - 50) + "," + Str(#Wide - 70) + "," + Str(#High - 30), "füllt die View mit Rand")
AUI::ViewResize(view, 0, 0, 400, 300) : CheckBox("button-c", "280,250,330,270", "wächst mit der View") : AUI::ViewResize(view, 0, 0, #Wide, #High)
row = AUI::RowCreate(view, 0) : CheckQuad(AUI::LayoutAdd(row, gui, 100, 1), 1, "in eine Zeile") : AUI::LayoutAdd(row, AUI::LabelCreate(view, 0, 0, 0, 0, "", 0), 200, 0) : AUI::LayoutFill(row, 0)
CheckBox("button-b", "10,40," + Str(#Wide - 340) + ",60", "in einer Zeile neben einem Label")
Check(Bool(AUI::LayoutAdd(gui, AUI::LabelCreate(view, 0, 0, 0, 0, "", 0), 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutAdd in eine Oberfläche")
Check(Bool(AUI::LayoutSpace(gui, 5, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongType), "LayoutSpace in eine Oberfläche")
Check(Bool(AUI::LayoutAdd(row, AUISvg::GuiControl(gui, "button-a"), 0, 0) = 0 And AUI::LastError() = AUI::#ErrorCode_LayoutConflict), "ein Control daraus in eine Zeile")
Check(Bool(AUI::ControlShow(AUISvg::GuiControl(gui, "button-a"), 0) And AUI::ControlShow(AUISvg::GuiControl(gui, "button-a"), 1)), "verstecken und zeigen") : CheckBox("button-b", "10,40," + Str(#Wide - 340) + ",60", "die übrigen bleiben dabei stehen")
AUI::ObjectFree(row) : CheckBox("button-a", "10,10,60,30", "bleibt ohne die Zeile stehen")
Gui("<rect id='back-lrtb' width='200' height='100' fill='red'/>") : other = AUI::RowCreate(view, 0) : AUI::LayoutAdd(other, gui, 50, 1) : AUI::LayoutAdd(other, AUI::LabelCreate(view, 0, 0, 0, 0, "", 0), 200, 0) : AUI::LayoutFill(other, 0) : ShotAway()
CheckPixel(#Wide - 210, 50, $FF0000, "ohne Controls hat sie auch einen Platz in der Zeile") : CheckPixel(#Wide - 190, 50, #Ground, "aber nicht mehr")
AUI::ObjectFree(other)

; Zufällige Ränder, Größen und DPI. reference zeigt, wohin AsmUI dieselbe Lage ohne Oberfläche legt
RandomSeed(9) : ok = #True : reference = AUI::ButtonCreate(view, 0, 0, 0, 0, "")
For n = 1 To 40
  s$ = "" : w = 50 + Random(300) : h = 50 + Random(200)
  For i = 0 To 19
    sides(i) = Random(15) : t$ = ""
    places(i)\left = Random(300) - 20 : places(i)\top = Random(200) - 20 : places(i)\right = 1 + Random(100) : places(i)\bottom = 1 + Random(60)
    For j = 0 To 3 : If sides(i) & (1 << j) : t$ + Mid("lrtb", j + 1, 1) : EndIf : Next
    If t$ : t$ = "-" + t$ : EndIf
    s$ + "<rect id='" + StringField("button,field,switch,progress", 1 + i % 4, ",") + "-n" + Str(i) + t$ + "' x='" + Str(places(i)\left) + "' y='" + Str(places(i)\top) + "' width='" + Str(places(i)\right) + "' height='" + Str(places(i)\bottom) + "'/>"
  Next
  Gui(s$, w, h) : If Report$ : ok = #False : EndIf
  For k = 1 To 4
    x = Random(40) : y = Random(40) : x2 = Random(700) : y2 = Random(500) : dpi = 96 + 24 * Random(6)
    If k % 2 : AUI::TestSetDpi(view, dpi) : AUI::ControlResize(gui, x, y, x2, y2) : Else : AUI::ControlResize(gui, x, y, x2, y2) : AUI::TestSetDpi(view, dpi) : EndIf
    extraX = x2 - w : If extraX < 0 : extraX = 0 : EndIf : extraY = y2 - h : If extraY < 0 : extraY = 0 : EndIf
    For i = 0 To 19
      box\left = x + places(i)\left : box\top = y + places(i)\top : box\right = places(i)\right : box\bottom = places(i)\bottom
      Select sides(i) & 3 : Case 2 : box\left + extraX : Case 3 : box\right + extraX : EndSelect
      Select sides(i) >> 2 : Case 2 : box\top + extraY : Case 3 : box\bottom + extraY : EndSelect
      AUI::ControlResize(reference, box\left, box\top, box\right, box\bottom)
      If BoxOf(reference) <> BoxOf(AUISvg::GuiControl(gui, StringField("button,field,switch,progress", 1 + i % 4, ",") + "-n" + Str(i))) : ok = #False : EndIf
    Next
  Next
Next
AUI::ObjectFree(reference) : AUI::TestSetDpi(view, 96) : Check(ok, "3.200 zufällige Lagen wie im Modell")

; --- Hintergrund ---

s$ = "<linearGradient id='g' x2='1' y2='1'><stop stop-color='#f00'/><stop offset='1' stop-color='#00f'/></linearGradient><radialGradient id='r'><stop stop-color='#ff0'/><stop offset='1' stop-color='#080'/></radialGradient>"
Grown("wird breiter und höher", "<rect id='back-a-lrtb' x='10' y='10' width='180' height='80' rx='12' fill='#abc' stroke='#123' stroke-width='3'/>", "<rect x='10' y='10' width='380' height='180' rx='12' fill='#abc' stroke='#123' stroke-width='3'/>", 400, 200)
Grown("nur breiter", "<rect id='back-lr' x='10' y='10' width='180' height='80' rx='12'/>", "<rect x='10' y='10' width='380' height='80' rx='12'/>", 400, 200)
Grown("nur höher", "<ellipse id='back-tb' cx='50' cy='50' rx='20' ry='20'/>", "<path d='M30 50a20 20 0 0 1 40 0v100a20 20 0 0 1 -40 0z'/>", 400, 200)
Grown("Kreis mit Kontur in beide Richtungen", "<circle id='back-lrtb' cx='50' cy='50' r='20' fill='#abc' stroke='#123' stroke-width='6'/>", "<rect x='30' y='30' width='240' height='140' rx='20' fill='#abc' stroke='#123' stroke-width='6'/>", 400, 200)
Grown("Kreis, umgekehrt gezeichnet, unter einer Drehung", "<path id='back-lr' transform='rotate(90 50 50)' d='M50 30a20 20 0 0 0 0 40a20 20 0 0 0 0-40z' fill='#abc' stroke='#123' stroke-width='6'/>", "<rect x='30' y='30' width='240' height='40' rx='20' fill='#abc' stroke='#123' stroke-width='6'/>", 400, 200)
Grown("Raute mit spitzen Ecken bei gleicher Größe", "<path id='back-lrtb' d='M50 10L90 50 50 90 10 50z' fill='#abc' stroke='#123' stroke-width='8'/>", "<path d='M50 10L90 50 50 90 10 50z' fill='#abc' stroke='#123' stroke-width='8'/>", 200, 100)
Grown("Raute gewachsen", "<path id='back-lr' d='M50 10L90 50 50 90 10 50z' fill='#abc'/>", "<path d='M50 10L250 10 290 50 250 90 50 90 10 50z' fill='#abc'/>", 400, 100)
Grown("offene Linie mit Punkt auf der Mitte", "<path id='back-lr' d='M10 10H50L90 50' fill='none' stroke='#123' stroke-width='4'/>", "<path d='M10 10H250L290 50' fill='none' stroke='#123' stroke-width='4'/>", 400, 100)
Grown("rückt nach rechts unten", "<circle id='back-rb' cx='150' cy='50' r='30' fill='url(#r)'/>" + s$, "<circle cx='350' cy='150' r='30' fill='url(#r)'/>" + s$, 400, 200)
Grown("bleibt links oben", "<circle id='back-lt' cx='150' cy='50' r='30'/>", "<circle cx='150' cy='50' r='30'/>", 400, 200)
Grown("ohne back- bleibt alles stehen", "<rect id='rect-lr' x='10' y='10' width='180' height='80'/>", "<rect x='10' y='10' width='180' height='80'/>", 400, 200)
Grown("Verlauf streckt sich mit", "<rect id='back-a-lrtb' x='10' y='10' width='180' height='80' fill='url(#g)'/>" + s$, "<rect x='10' y='10' width='380' height='180' fill='url(#g)'/>" + s$, 400, 200, 2)
Grown("runder Verlauf in der Kontur", "<rect id='back-a-lr' x='20' y='20' width='160' height='60' fill='none' stroke-width='9' stroke='url(#r)'/>" + s$, "<rect x='20' y='20' width='360' height='60' fill='none' stroke-width='9' stroke='url(#r)'/>" + s$, 400, 200, 2)
Grown("mit transform", "<rect id='back-a-lrtb' transform='translate(10 10) scale(2)' width='90' height='40' rx='5' fill='#abc' stroke='#123' stroke-width='2'/>", "<rect x='10' y='10' width='380' height='180' rx='10' fill='#abc' stroke='#123' stroke-width='4'/>", 400, 200)
Grown("Gruppe wächst als Ganzes", "<g id='back-a-lr' opacity='.5'><rect x='10' y='10' width='180' height='80' fill='#abc'/><path d='M20 30h160' stroke='red'/><circle cx='170' cy='60' r='9'/><circle cx='30' cy='60' r='9'/></g>",
      "<g opacity='.5'><rect x='10' y='10' width='380' height='80' fill='#abc'/><path d='M20 30h360' stroke='red'/><circle cx='370' cy='60' r='9'/><circle cx='30' cy='60' r='9'/></g>", 400, 200)
Grown("Gruppe in einer Gruppe", "<g id='back-a-lr'><rect x='10' y='10' width='180' height='80' fill='#abc'/><circle id='back-fest' cx='170' cy='60' r='9'/><circle id='back-c-r' cx='30' cy='60' r='9'/><circle cx='150' cy='60' r='9' fill='red'/></g>",
      "<rect x='10' y='10' width='380' height='80' fill='#abc'/><circle cx='170' cy='60' r='9'/><circle cx='230' cy='60' r='9'/><circle cx='350' cy='60' r='9' fill='red'/>", 400, 200)
Grown("flache Linie mit Verlauf, nicht gewachsen", "<linearGradient id='u' gradientUnits='userSpaceOnUse' x1='50' x2='130'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><path id='back-lrtb' d='M50 10h80' stroke='url(#u)' stroke-width='8'/>",
      "<linearGradient id='u' gradientUnits='userSpaceOnUse' x1='50' x2='130'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><path d='M50 10h80' stroke='url(#u)' stroke-width='8'/>", 200, 100)
Grown("Ausschnitt geht mit", "<clipPath id='c'><rect x='20' y='20' width='160' height='60'/></clipPath><rect id='back-a-lr' clip-path='url(#c)' x='10' y='10' width='180' height='80'/>", "<rect x='20' y='20' width='360' height='60'/>", 400, 200)
Grown("senkrechte Linie", "<path id='back-a-tb' d='M50 10v80' stroke='#000' stroke-width='4'/>", "<path d='M50 10v180' stroke='#000' stroke-width='4'/>", 400, 200)
Grown("waagerechte Linie ohne Höhe mit tb", "<path id='back-a-tb' d='M50 10h80' stroke='#000' stroke-width='4'/>", "<path d='M50 10h80' stroke='#000' stroke-width='4'/>", 400, 200)
CheckReport("Messen meldet nichts doppelt", "<rect id='back-a-lr' filter='url(#f)' width='50' height='50'/><rect id='image-a' filter='url(#f)' width='50' height='50'/>", "filter: 2; ")
CheckReport("verzerrte Kontur wird gemeldet", "<rect id='back-a-lr' transform='scale(2 1)' width='50' height='50' stroke='red'/>", "verzerrte Kontur in back-…: 1; ")

Gui("<g id='back-a-lrtb'><rect x='10' y='10' width='180' height='80' fill='#abc'/><rect id='button-a' x='20' y='20' width='20' height='10'/><rect id='button-b' x='150' y='70' width='20' height='10'/>" +
    "<g id='back-innen-lr'><path d='M0 0h1v1z'/></g><rect id='button-c' x='20' y='40' width='160' height='20'/><rect id='button-d-lt' x='150' y='70' width='20' height='10'/></g><rect id='button-e' x='150' y='70' width='20' height='10'/><g id='back-b-rb'><rect id='button-f' x='1' y='2' width='20' height='10'/></g>")
AUI::ControlResize(gui, 0, 0, 300, 150)
CheckBox("button-a", "20,20,40,30", "Control links oben in der Gruppe") : CheckBox("button-b", "250,120,270,130", "rechts unten") : CheckBox("button-c", "20,40,280,110", "über die Mitte") : CheckBox("button-d", "150,70,170,80", "eigene Ränder gehen vor") : CheckBox("button-e", "150,70,170,80", "außerhalb der Gruppe") : CheckBox("button-f", "101,52,121,62", "Gruppe, die nur mitrückt")

; Über den Entwurf hinaus ist nichts zu sehen, gewachsen aber schon
Gui("<rect x='-50' y='-50' width='900' height='900' fill='red'/>", 200, 100) : AUI::ControlResize(gui, 50, 40, 250, 130) : ShotAway()
Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\left = 50 And box\top = 40 And box\right = 300 And box\bottom = 170), "Hintergrund endet mit der Oberfläche", Edges(@box))
AUI::TestSetDpi(view, 144) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\left = 75 And box\top = 60 And box\right = 450 And box\bottom = 255), "auch bei 150 %", Edges(@box)) : AUI::TestSetDpi(view, 96)
Gui("<rect id='button-a' width='40' height='30'/><rect id='back-lrtb' width='200' height='100' fill='#00f'/>") : ShotAway() : CheckPixel(20, 15, #Fill, "der Hintergrund liegt immer unter den Controls") : CheckPixel(100, 50, $0000FF, "und ist da")
Gui("<rect id='button-a' width='40' height='30' fill='red'/>") : AUI::ControlShow(AUISvg::GuiControl(gui, "button-a"), 0) : ShotAway() : CheckPixel(20, 15, #Ground, "Platzhalter werden nicht gezeichnet")

; Text im Hintergrund wächst nicht. Er rückt mit dem Rand, auf dessen Seite er steht, über der Mitte um die Hälfte
Grown("Text links, mittig und rechts", "<g id='back-a-lr'><rect width='200' height='100' fill='#eee'/><text x='10' y='40' font-size='20'>ab</text><text x='100' y='60' font-size='20' text-anchor='middle'>Mitte</text><text x='190' y='40' font-size='20' text-anchor='end'>yz</text></g>",
      "<rect width='400' height='100' fill='#eee'/><text x='10' y='40' font-size='20'>ab</text><text x='200' y='60' font-size='20' text-anchor='middle'>Mitte</text><text x='390' y='40' font-size='20' text-anchor='end'>yz</text>", 400, 100)
Grown("auch senkrecht, mit Verlauf und gedreht", "<g id='back-a-lrtb'><rect width='200' height='100' fill='#eee'/><text x='100' y='58' font-size='24' text-anchor='middle' fill='url(#g)'>Mitte</text><text transform='translate(190 95) rotate(-90)' font-size='14'>rechts</text></g>" + s$,
      "<rect width='400' height='200' fill='#eee'/><text x='200' y='108' font-size='24' text-anchor='middle' fill='url(#g)'>Mitte</text><text transform='translate(390 195) rotate(-90)' font-size='14'>rechts</text>" + s$, 400, 200, 2)
Grown("Striche am Text gehen mit", "<g id='back-a-lr'><rect width='200' height='100' fill='#eee'/><text x='100' y='60' font-size='20' text-anchor='middle' text-decoration='underline line-through'>Mitte</text><text x='190' y='40' font-size='20' text-anchor='end' text-decoration='overline'>yz</text></g>",
                                "<rect width='400' height='100' fill='#eee'/><text x='200' y='60' font-size='20' text-anchor='middle' text-decoration='underline line-through'>Mitte</text><text x='390' y='40' font-size='20' text-anchor='end' text-decoration='overline'>yz</text>", 400, 100)
Grown("Verlauf aus Farben des Designs wächst mit", "<linearGradient id='v'><stop stop-color='var(--theme-accent)'/><stop offset='1' stop-color='var(--theme-surface)'/></linearGradient><rect id='back-a-lrtb' x='10' y='10' width='180' height='80' rx='8' fill='url(#v)' stroke='var(--theme-border)'/>",
                                              "<linearGradient id='v'><stop stop-color='#0067c0'/><stop offset='1' stop-color='#fdfdfd'/></linearGradient><rect x='10' y='10' width='380' height='180' rx='8' fill='url(#v)' stroke='#c4c4c4'/>", 400, 200)
Gui("<text id='image-u' x='50.5' y='60' font-size='40' text-decoration='underline'>aaa</text>") : t$ = BoxOf(AUISvg::GuiControl(gui, "image-u")) : Gui("<text id='image-u' x='50.5' y='60' font-size='40'>aaa</text>") : s$ = BoxOf(AUISvg::GuiControl(gui, "image-u"))
Check(Bool(Val(StringField(t$, 4, ",")) > Val(StringField(s$, 4, ",")) + 3 And Val(StringField(t$, 1, ",")) = 50), "ein Bild-Control reicht bis zum Strich", ": " + t$ + " statt " + s$)
Grown("Text allein bestimmt den Platz seiner Gruppe", "<text id='back-a-r' x='100' y='60' font-size='30'>frei</text>", "<text x='300' y='60' font-size='30'>frei</text>", 400, 100)
Grown("ohne back- bleibt Text stehen", "<text x='100' y='60' font-size='30'>frei</text>", "<text x='100' y='60' font-size='30'>frei</text>", 400, 100)
; Gestrichelt: Die Striche behalten ihre Länge, es werden mehr
Procedure GrownDashed(name$, sides$, shape$, small$, large$, attributes$ = "stroke-dasharray='12 5'")
  Protected frame$ = " fill='none' stroke='red' stroke-width='3' " + attributes$ + "/>"
  Grown("gestrichelt, " + name$, "<g id='back-x-" + sides$ + "'><" + shape$ + " " + small$ + frame$ + "</g>", "<" + shape$ + " " + large$ + frame$, 317, 171)
EndProcedure
GrownDashed("Rechteck", "lrtb", "rect", "x='10' y='10' width='180' height='80'", "x='10' y='10' width='297' height='151'") : GrownDashed("abgerundet", "lrtb", "rect", "x='10' y='10' width='180' height='80' rx='9'", "x='10' y='10' width='297' height='151' rx='9'")
GrownDashed("Linie", "lr", "path", "d='M10 50H190'", "d='M10 50H307'") : GrownDashed("Linie nach links", "lr", "path", "d='M190 50H10'", "d='M307 50H10'", "stroke-dasharray='12 5' stroke-dashoffset='7'")
GrownDashed("mit runden Enden", "lrtb", "path", "d='M10 20V90H190V20'", "d='M10 20V161H307V20'", "stroke-dasharray='0 7' stroke-linecap='round'") : GrownDashed("Länge des Pfads", "lr", "path", "d='M10 50H190'", "d='M10 50H307'", "stroke-dasharray='1' pathLength='11'")
GrownDashed("vergrößert mit Länge des Pfads", "lr", "path", "d='M5 25H95' transform='scale(2)' style='stroke-width:1.5'", "d='M10 50H307'", "stroke-dasharray='1' pathLength='11'")
GrownDashed("vergrößert", "lrtb", "rect", "x='5' y='5' width='90' height='40' transform='scale(2)' style='stroke-width:1.5;stroke-dasharray:6 2.5'", "x='10' y='10' width='297' height='151'")
Gui("<g id='image-a'><rect x='10' y='10' width='30' height='30' fill='red'/><text x='30' y='70' font-size='40' fill='#00f'>HH</text></g>") : t$ = BoxOf(AUISvg::GuiControl(gui, "image-a")) : ShotAway() : Ink(0, 0, 200, 100, Ground, @box)
Check(Bool(Val(StringField(t$, 1, ",")) = 10 And Val(StringField(t$, 3, ",")) > 80 And Val(StringField(t$, 4, ",")) >= 70 And Abs(box\right - Val(StringField(t$, 3, ","))) <= 1), "Bild reicht bis ans Ende seines Textes", ": " + t$ + Edges(@box))

; --- Die übrigen Arten ---

Gui("<g id='option-farbe-rot'><rect width='60' height='20'/><text>Rot</text></g><rect id='option-farbe-blau' x='60' width='60' height='20'><title>Blau</title></rect><rect id='option-a' y='20' width='20' height='20'/><rect id='option-b' y='20' x='20' width='20' height='20'/>" +
    "<rect id='password-p' y='40' width='60' height='20'><title>Kennwort</title></rect><rect id='readonly-r' x='60' y='40' width='60' height='20'><title>fest</title></rect><rect id='number-n' y='60' width='60' height='20'/><circle id='knob-k' cx='80' cy='80' r='10'/><rect id='list-l' x='130' width='50' height='40'/><rect id='combo-c' x='130' y='50' width='50' height='20'/><rect id='menubar-m' x='130' y='75' width='50' height='20'/><rect id='table-t' x='60' y='20' width='60' height='20'/><g id='editor-e'><rect x='0' y='100' width='90' height='40'/><text x='4' y='112'>Notiz</text></g>")
Check(Bool(gui And Report$ = ""), "alle neuen Arten", ": Fehler " + Str(AUI::LastError()) + " " + Report$)
CheckBox("option-farbe-rot", "0,0,60,20", "Optionsfeld") : CheckBox("knob-k", "70,70,90,90", "Drehregler") : CheckBox("combo-c", "130,50,180,70", "ComboBox") : CheckBox("list-l", "130,0,180,40", "Liste") : CheckBox("number-n", "0,60,60,80", "Zahlenfeld") : CheckBox("table-t", "60,20,120,40", "Tabelle") : CheckBox("editor-e", "0,100,90,140", "Editor")
CheckText("option-farbe-rot", "Rot", "Text des Optionsfelds") : CheckText("option-farbe-blau", "Blau", "Titel des Optionsfelds") : CheckText("readonly-r", "fest", "Inhalt des Nur-Lesen-Felds") : CheckText("password-p", "", "ein Passwort steht nicht im SVG") : CheckText("editor-e", "Notiz", "Inhalt des Editors") : Check(AUI::EditorAppend(AUISvg::GuiControl(gui, "editor-e"), "!"), "er nimmt Text an")
i = AUISvg::GuiControl(gui, "option-farbe-rot") : j = AUISvg::GuiControl(gui, "option-farbe-blau") : k = AUISvg::GuiControl(gui, "option-a") : n = AUISvg::GuiControl(gui, "option-b")
AUI::ControlSetValue(i, 1) : AUI::ControlSetValue(k, 1) : AUI::ControlSetValue(j, 1)
Check(Bool(AUI::ControlGetValue(i) = 0 And AUI::ControlGetValue(j) = 1 And AUI::ControlGetValue(k) = 1), "Optionsfelder mit gleichem Mittelteil gehören zusammen") : AUI::ControlSetValue(n, 1) : Check(Bool(AUI::ControlGetValue(k) = 0 And AUI::ControlGetValue(j) = 1), "und die ohne Mittelteil")
i = AUISvg::GuiControl(gui, "number-n") : AUI::ControlSetValue(i, 1000) : CheckQuad(AUI::ControlGetValue(i), 100, "Zahlenfeld bis 100") : i = AUISvg::GuiControl(gui, "knob-k") : AUI::ControlSetValue(i, 1000) : CheckQuad(AUI::ControlGetValue(i), 100, "Drehregler bis 100")
CheckBox("menubar-m", "130,75,180,95", "Menüleiste") : i = AUISvg::GuiControl(gui, "menubar-m") : j = AUI::MenuAddSub(i, "&Datei") : Check(Bool(j And AUI::MenuAdd(j, "x")), "Menü in der Menüleiste") : i = AUISvg::GuiControl(gui, "list-l") : AUI::ListAdd(i, "x") : CheckQuad(AUI::ListCount(i), 1, "Liste") : i = AUISvg::GuiControl(gui, "combo-c") : AUI::ListAdd(i, "x") : CheckQuad(AUI::ListCount(i), 1, "Einträge der ComboBox") : i = AUISvg::GuiControl(gui, "table-t") : AUI::TableAddColumn(i, "A", 30, 0) : AUI::ListAdd(i, "x") : Check(Bool(AUI::TableGetText(i, 0, 0) = "x"), "Zelle der Tabelle")
field = AUISvg::GuiControl(gui, "readonly-r") : AUI::ControlFocus(field) : SendMessage_(window, #WM_CHAR, 'x', 1) : CheckText("readonly-r", "fest", "nur lesen") : field = AUISvg::GuiControl(gui, "password-p") : AUI::ControlSetText(field, "lll") : ShotAway() : Ink(4, 44, 56, 56, #White, @box)
AUI::ControlSetText(field, "WWW") : ShotAway() : Ink(4, 44, 56, 56, #White, @second) : Check(Bool(box\right = second\right And box\top = second\top And box\right > 10), "Passwort zeigt nur Punkte", Edges(@box) + Edges(@second))

; --- Behälter ---

s$ = "' width='20' height='10'/>"
t$ = "<g id='group-g'><rect x='10' y='20' width='100' height='60' stroke='red'/><text x='14' y='30'>Kunde</text><rect id='back-f' x='20' y='50' width='10' height='10' fill='red'/><rect id='button-in' x='40' y='50" + s$ + "<rect x='60' y='30' width='20' height='10' fill='red'/></g><rect id='button-out' x='120' y='50" + s$
Gui(t$) : ShotAway() : CheckBox("group-g", "10,20,110,80", "Rahmen, so groß wie sein Rechteck") : CheckText("group-g", "Kunde", "Titel des Rahmens") : CheckBox("button-in", "40,50,60,60", "Button im Rahmen, an seiner Stelle in der Zeichnung") : CheckBox("button-out", "120,50,140,60", "daneben")
Check(Bool(Report$ = ""), "ohne Meldung", ": " + Report$) : CheckPixel(25, 55, $FF0000, "back- im Rahmen wird gezeichnet") : CheckPixel(70, 35, #Ground, "was keinen Namen hat, ist nur Platzhalter")
CheckQuad(AUI::ControlShow(AUISvg::GuiControl(gui, "group-g"), 0), 1, "Rahmen verstecken") : ShotAway() : CheckPixel(25, 55, #Ground, "damit verschwindet auch sein Hintergrund") : AUI::ControlShow(AUISvg::GuiControl(gui, "group-g"), 1)
AUI::ControlResize(gui, 5, 5, 200, 100) : CheckBox("button-in", "45,55,65,65", "geht mit der Oberfläche") : AUI::TestSetDpi(view, 192) : CheckBox("button-in", "90,110,130,130", "auch bei 200 %") : AUI::TestSetDpi(view, 96)
i = AUISvg::GuiControl(gui, "button-in") : AUI::ObjectFree(i) : Check(Bool(AUISvg::GuiControl(gui, "button-in") = 0 And AUI::LastError() = AUI::#ErrorCode_NameNotFound), "Control im Rahmen freigegeben")
i = AUISvg::GuiControl(gui, "group-g") : AUI::ObjectFree(i) : Check(Bool(AUISvg::GuiControl(gui, "group-g") = 0 And AUISvg::GuiControl(gui, "button-out")), "Rahmen freigegeben")
Gui("<g opacity='.5'>" + t$ + "</g><rect x='150' y='50' width='10' height='10' fill='red' opacity='.5'/>") : ShotAway() : CheckPixel(25, 55, Pixel(155, 55), "back- im Rahmen übernimmt die Deckkraft darum")

Gui("<g id='group-g-lrtb'><rect x='10' y='10' width='180' height='80'/><rect id='button-a' x='20' y='30" + s$ + "<rect id='button-b-rb' x='160' y='70" + s$ + "<rect id='button-c-lr' x='50' y='30" + s$ + "<g id='group-h-r'><rect x='100' y='50' width='50' height='40'/><rect id='button-d' x='110' y='70" + s$ + "</g></g>")
AUI::ControlResize(gui, 0, 0, 300, 150) : ShotAway() : CheckBox("group-g", "10,10,290,140", "Rahmen wächst") : CheckBox("button-a", "20,30,40,40", "darin bleibt links oben stehen") : CheckBox("button-b", "260,120,280,130", "darin haftet rechts unten") : CheckBox("button-c", "50,30,170,40", "darin wird breiter") : CheckBox("group-h", "200,50,250,90", "Rahmen im Rahmen") : CheckBox("button-d", "210,70,230,80", "und was darin liegt")
AUI::ControlResize(gui, 0, 0, 200, 100) : ShotAway() : CheckBox("button-b", "160,70,180,80", "wieder wie im Entwurf") : CheckText("group-g", "", "Rahmen ohne Titel")
Gui("<g id='group-g'><rect id='button-a' x='20' y='30" + s$ + "<rect id='button-b' x='70' y='60" + s$ + "</g>") : CheckBox("group-g", "20,30,90,70", "ohne eigene Form umfasst er seinen Inhalt")
Gui("<g id='group-g'><rect width='100' height='60'/><g><g><text>innen</text></g></g><rect id='back-f' x='20' y='30' width='10' height='10' fill='red'/></g>") : ShotAway() : CheckText("group-g", "innen", "Titel tiefer in der Zeichnung") : CheckPixel(25, 35, $FF0000, "Rahmen nur mit Hintergrund")
Gui("<rect id='group-g' width='100' height='60'><title>leer</title></rect>") : row = AUI::ColumnCreate(AUISvg::GuiControl(gui, "group-g"), 0) : CheckQuad(AUI::LayoutFill(row, 0), 1, "ein leerer Rahmen nimmt ein Layout des Programms")

t$ = "<g id='tabs-t-lrtb'><rect x='10' y='10' width='180' height='80' fill='red'/><text x='20' y='20'>Reiter</text><g id='page-eins'><title>Erste</title><rect id='button-a' x='20' y='60" + s$ + "<rect id='back-f-lr' x='50' y='60' width='20' height='10' fill='#00f'/></g>" +
     "<g id='page-zwei' display='none'><text>Zweite</text><rect id='button-b-r' x='160' y='70" + s$ + "</g><g style='visibility:hidden' inkscape:label='page-drei'><rect id='checkbox-c' x='20' y='60" + s$ + "</g></g>"
Gui(t$) : ShotAway() : Check(Bool(gui And Report$ = ""), "Reiter", ": Fehler " + Str(AUI::LastError()) + " " + Report$)
CheckBox("tabs-t", "10,10,190,90", "Lage der Reiter") : CheckText("page-eins", "Erste", "Titel der Seite") : CheckText("page-zwei", "Zweite", "Text der Seite") : CheckText("page-drei", "drei", "ohne beides der Name")
CheckBox("button-a", "20,60,40,70", "Button auf der ersten Seite") : CheckPixel(55, 65, $0000FF, "Hintergrund der ersten Seite") : i = AUISvg::GuiControl(gui, "tabs-t")
AUI::ControlSetValue(i, 1) : ShotAway() : CheckBox("button-b", "160,70,180,80", "Button auf der ausgeblendeten zweiten Seite") : CheckPixel(55, 65, #Ground, "die erste ist jetzt weg")
AUI::ControlSetValue(i, 2) : ShotAway() : Clicks = 0 : k = AUISvg::GuiControl(gui, "checkbox-c") : Click(25, 65) : CheckEvents(1, AUI::#Event_Change, k, "Klick auf der dritten Seite") : AUI::ControlSetValue(i, 1) : Click(25, 65) : CheckEvents(0, 0, 0, "auf der zweiten ist dort nichts")
AUI::ControlResize(gui, 0, 0, 300, 100) : ShotAway() : CheckBox("button-b", "260,70,280,80", "Seiten wachsen mit")
CheckReport("Seite ohne Reiter", "<g id='page-1'><rect id='button-a" + s$ + "</g>", "Seite ohne tabs page-1: 1; ") : Check(AUISvg::GuiControl(gui, "button-a"), "ihr Inhalt zählt trotzdem")
CheckReport("Control neben den Seiten", "<g id='tabs-t'><rect width='90' height='90'/><rect id='button-a" + s$ + "<rect id='back-x" + s$ + "</g>", "keine Seite in tabs button-a: 1; ")
CheckReport("zu niedrig für Seiten", "<g id='tabs-t'><rect width='90' height='30'/><g id='page-a'/></g>", "ohne Fläche page-a: 1; ")
CheckReport("doppelt in einem Behälter", "<rect id='button-a" + s$ + "<g id='group-g'><rect id='button-a" + s$ + "</g>", "doppelter Name button-a: 1; ")
CheckReport("Tippfehler in einem Behälter", "<g id='group-g'><rect width='90' height='90'/><rect id='buton-a" + s$ + "<foreignObject/></g>", "unbekannter Name buton-a: 1; ") : CheckReport("übliche Namen von Gruppen", "<g id='Group 5'><g id='group'/><g id='page'/><g id='Page 1'/></g>", "")

Gui("<g id='scroll-s'><rect x='10' y='10' width='114' height='80'/><rect id='button-a' x='20' y='20" + s$ + "<rect id='button-z-r' x='90' y='200" + s$ + "</g>") : i = AUISvg::GuiControl(gui, "scroll-s") : CheckBox("scroll-s", "10,10,124,90", "Scrollbereich") : CheckBox("button-a", "20,20,40,30", "Button darin")
CheckBox("button-z", "90,200,110,210", "Button unterhalb, neben der Leiste") : AUI::ControlSetValue(i, 9999) : CheckQuad(AUI::ControlGetValue(i), 200 - 80, "so weit lässt er sich scrollen") : CheckBox("button-z", "90,80,110,90", "dann ist der letzte Button zu sehen")

Gui("<g id='scroll-s-lr'><rect x='10' y='10' width='114' height='80'/><rect id='back-f' x='20' y='190' width='20' height='20' fill='red'/><rect id='button-z-r' x='90' y='150" + s$ + "</g>") : AUI::ControlResize(gui, 0, 0, 300, 100) : AUI::ControlSetValue(AUISvg::GuiControl(gui, "scroll-s"), 9999) : ShotAway()
CheckBox("button-z", "190,30,210,40", "Scrollbereich wächst, der Rand darin zählt bis zur Leiste") : CheckPixel(25, 80, $FF0000, "Hintergrund bis ganz unten")

Gui(t$ + "<rect id='button-e' x='1' y='1' width='5' height='5'/>") : AUI::ControlFocus(AUISvg::GuiControl(gui, "button-a")) : Clicks = 0 : Key(#VK_TAB) : Key(#VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Click, AUISvg::GuiControl(gui, "button-e"), "Tab überspringt verborgene Seiten")
AUI::ObjectFree(gui) : gui = 0

; --- Bedienung ---

Gui("<rect id='back-lrtb' width='200' height='100' fill='#fff'/><rect id='field-c' x='10' y='70' width='80' height='24'/><rect id='button-a' x='10' y='10' width='80' height='20'/><rect id='checkbox-b' x='10' y='40' width='80' height='20'/>")
Clicks = 0 : button = AUISvg::GuiControl(gui, "button-a") : Click(50, 20) : CheckEvents(1, AUI::#Event_Click, button, "Klick auf den Button")
Click(150, 50) : CheckEvents(0, 0, 0, "Klick auf den Hintergrund")
i = AUISvg::GuiControl(gui, "checkbox-b") : Click(18, 50) : CheckEvents(1, AUI::#Event_Change, i, "Klick auf die Checkbox") : CheckQuad(AUI::ControlGetValue(i), 1, "Checkbox ist an")
field = AUISvg::GuiControl(gui, "field-c") : AUI::ControlFocus(field) : SendMessage_(window, #WM_CHAR, 'x', 1) : CheckText("field-c", "x", "Tippen im Textfeld") : Pump() : Clicks = 0
Key(#VK_TAB) : Key(#VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Click, button, "Tab folgt der Reihenfolge in der Datei")
Key(#VK_TAB) : Key(#VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckQuad(AUI::ControlGetValue(i), 0, "danach die Checkbox")

; --- Lebensdauer ---

AUI::ObjectFree(gui) : gui = 0 : before = AUI::TestCounter(0)
Gui("<rect id='button-a' width='40' height='30'/><rect id='image-b' width='40' height='30'/><rect id='field-c' width='40' height='30'/>")
button = AUISvg::GuiControl(gui, "button-a") : AUI::ObjectFree(button)
Check(Bool(AUISvg::GuiControl(gui, "button-a") = 0 And AUI::LastError() = AUI::#ErrorCode_NameNotFound And AUISvg::GuiControl(gui, "field-c")), "ein einzelnes Control freigeben")
field = AUISvg::GuiControl(gui, "field-c") : AUI::ControlFocus(field) : ShotAway() : other = gui
CheckQuad(AUI::ObjectFree(gui), 1, "Oberfläche freigeben") : gui = 0
Check(Bool(AUI::ControlSetText(field, "") = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle And AUISvg::GuiWidth(other) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidHandle), "danach sind alle Handles ungültig")
CheckQuad(AUI::TestCounter(0), before, "nichts bleibt übrig")
i = AUI::ViewCreate(WindowID(0), 0, 0, 50, 50) : other = AUISvg::GuiParse(i, Q("<rect id='button-a' width='40' height='30'/>")) : AUI::LayoutFill(other, 0) : AUI::ObjectFree(i) : CheckQuad(AUISvg::GuiWidth(other), 0, "verschwindet mit der View")

; Der Slider hält die Maus fest. Sie loszulassen ruft den Hook, da sind button-a und die Fläche noch da
SetFocus_(WindowID(0)) : Pump() : before = AUI::TestCounter(0) : ok = #True : i = SetWindowsHookEx_(#WH_CALLWNDPROC, @FreeHook(), 0, GetCurrentThreadId_())
For n = 0 To 3
  other = AUI::ViewCreate(WindowID(0), 0, 0, 200, 100) : AUI::TestSetDpi(other, 96) : row = AUI::RowCreate(other, 0)
  k = AUISvg::GuiParse(other, Q("<rect id='slider-s' width='80' height='30'/><rect id='button-a' y='40' width='40' height='30'/><rect id='button-b' y='70' width='40' height='30'/>"))
  AUI::LayoutAdd(row, k, 50, 1) : AUI::LayoutFill(row, 0) : Pump() : Mouse(other, #WM_LBUTTONDOWN, 20, 15)
  If GetCapture_() <> AUI::ViewWindow(other) : ok = #False : EndIf
  Select n : Case 0 : FreeInside = AUISvg::GuiControl(k, "button-b") : Case 1 : FreeInside = AUISvg::GuiControl(k, "button-a") : Case 2 : FreeInside = row : Case 3 : FreeInside = other : EndSelect
  AUI::ObjectFree(k) : If FreeInside : ok = #False : FreeInside = 0 : EndIf
  If n < 3 : AUI::ObjectFree(other) : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
UnhookWindowsHookEx_(i) : Check(Bool(ok And FreeCalls = 4), "fremder Code gibt währenddessen weitere Objekte frei", ": " + Str(FreeCalls) + " Aufrufe")

s$ = Q("<g id='back-a-lr' opacity='.5'><rect width='9' height='9' stroke='red'/></g><rect id='image-b' width='9' height='9'/><rect id='button-c' width='9' height='9'><title>x</title></rect><text id='label-d'>x</text><rect id='field-e' width='9' height='9'/><g id='tabs-t'><rect width='50' height='50'/><g id='page-a'><g id='group-g'><title>x</title><rect width='9' height='9'/><rect id='back-z' width='9' height='9'/><rect id='password-e' width='9' height='9'/></g></g></g><text>x</text>")
other = AUISvg::GuiParse(view, s$) : ShotAway() : AUI::ObjectFree(other) : ok = #True : before = AUI::TestCounter(0) : j = 0
For n = 1 To 200
  AUI::TestFailAlloc(n) : other = AUISvg::GuiParse(view, s$) : i = AUI::LastError() : AUI::TestFailAlloc(0)
  If other : AUI::ObjectFree(other) : Else : j + 1 : If i <> AUI::#ErrorCode_OutOfMemory : ok = #False : EndIf : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(Bool(ok And j > 40 And j < 200), "Speichermangel an jeder Stelle", ": " + Str(j) + " Fehler")
Gui("<rect id='back-lrtb' width='100' height='90' fill='red'/>") : AUI::ControlResize(gui, 0, 0, 300, 200) : ShotAway()
For n = 1 To 6 : AUI::TestFailAlloc(n) : InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : AUI::TestFailAlloc(0) : Next
InvalidateRect_(window, 0, 0) : ShotAway() : CheckPixel(150, 150, $FF0000, "Zeichnen nach Speichermangel")

; --- Dateien ---

file$ = #PB_Compiler_FilePath + "svg\form-inkscape.svg"
AUI::ObjectFree(gui) : gui = AUISvg::GuiLoad(view, file$) : Report$ = ReplaceString(AUISvg::Report(), #LF$, "; ")
Check(Bool(gui And AUI::LastError() = 0), "Formular aus Inkscape", ": " + Str(AUI::LastError()) + " " + Report$)
CheckBox("field-name", "110,81,399,111", "Textfeld aus Inkscape") : CheckBox("button-save", "280,210,400,244", "Button aus Inkscape")
CheckQuad(AUISvg::GuiWidth(gui), 420, "Breite aus Inkscape")
For i = 1 To 4 ; die Beispiele: gültiges SVG ohne eine einzige Meldung, und jeden Namen aus dem Code gibt es darin
  t$ = StringField("Deutsch\formular,Deutsch\einstellungen,English\form,English\settings", i, ",")
  name$ = StringField("Deutsch\SvgFormular,Deutsch\SvgReiter,English\SvgForm,English\SvgTabs", i, ",") : s$ = "" : k = 0
  other = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "..\examples\" + t$ + ".svg")
  Check(Bool(other And AUISvg::Report() = ""), "Beispiel " + t$ + ".svg", " Fehler " + Str(AUI::LastError()) + " " + AUISvg::Report())
  If ReadFile(0, #PB_Compiler_FilePath + "..\examples\" + name$ + ".pb") : s$ = ReadString(0, #PB_UTF8 | #PB_File_IgnoreEOL) : CloseFile(0) : EndIf
  For j = 2 To CountString(s$, "GuiControl(gui, ") + 1
    file$ = StringField(StringField(ReplaceString(s$, "GuiControl(gui, ", Chr(1)), j, Chr(1)), 2, #DQUOTE$) : k + 1
    Check(AUISvg::GuiControl(other, file$), "Beispiel " + name$ + ".pb: " + file$)
  Next
  Check(Bool(k >= 8), "Beispiel " + name$ + ".pb: Namen gefunden", ": " + Str(k)) : AUI::ObjectFree(other)
Next
; Beschädigte Dateien: jedes Mal ein Fehlercode oder eine Oberfläche, nie ein Absturz oder ein Leck
If ReadFile(0, #PB_Compiler_FilePath + "..\examples\Deutsch\formular.svg") : s$ = ReadString(0, #PB_UTF8 | #PB_File_IgnoreEOL) : CloseFile(0) : EndIf
AUI::ObjectFree(gui) : gui = 0 : before = AUI::TestCounter(0) : ok = Bool(Len(s$) > 1000) : k = 0
For n = 1 To 300
  t$ = s$
  For i = 0 To Random(3)
    Select Random(2)
      Case 0 : t$ = Left(t$, Random(Len(t$)))+ Mid(t$, Random(Len(t$), 1)) ; Stück fehlt oder doppelt
      Case 1 : t$ = ReplaceString(t$, Str(Random(9)), Str(Random(99999)), 0, Random(Len(t$), 1), 1 + Random(5))
      Case 2 : t$ = ReplaceString(t$, StringField("rect,lr,<g,</g>,back,text,-", 1 + Random(6), ","), StringField("circle,b,<use,</use>,image,label,", 1 + Random(6), ","), 0, Random(Len(t$), 1), 1 + Random(5))
    EndSelect
  Next
  other = AUISvg::GuiParse(view, t$)
  If other : k + 1 : AUI::ControlResize(other, 0, 0, Random(600), Random(400)) : If k % 8 = 0 : ShotAway() : EndIf : AUI::ObjectFree(other) : ElseIf AUI::LastError() = 0 : ok = #False : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(Bool(ok And k > 20), "300 beschädigte Dateien", ": " + Str(k) + " gelesen")

; Eine Oberfläche in einem Scrollbereich: Sie füllt ihn und wird nie niedriger als ihr Entwurf
Define scroll = AUI::ScrollAreaCreate(view, 20, 20, 214, 100), inside, press
before = AUI::TestCounter(0) : inside = AUISvg::GuiParse(scroll, "<svg width='200' height='300'><rect id='button-a' x='10' y='250' width='80' height='30'/></svg>")
press = AUISvg::GuiControl(inside, "button-a") : Check(press, "Oberfläche in einem Scrollbereich", " Fehler " + Str(AUI::LastError()))
AUI::ControlSetValue(scroll, 999) : CheckQuad(AUI::ControlGetValue(scroll), 200, "Oberfläche in einem Scrollbereich scrollt")
CheckQuad(AUI::TestGet(press, 2), 20 + 250 - 200, "der Button geht mit") : CheckQuad(AUI::TestGet(press, 1), 30, "neben der Leiste bleibt die Breite des Entwurfs")
AUI::ObjectFree(inside) : CheckQuad(AUI::ControlGetValue(scroll), 0, "Oberfläche im Scrollbereich freigegeben") : CheckQuad(AUI::TestCounter(0), before, "und kein Leck") : AUI::ObjectFree(scroll)

AUI::ObjectFree(view) : CloseWindow(0)
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ControlSetFont,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,ViewSetAccessKeys,ControlSetAccessible,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ControlSetAccessible,List,Combo,Menu,ControlSetTooltip,ControlReveal,Option,Test,Theme,TextField,Version,Event,ControlSetRange,ControlSetPicture,ControlEnable,Column,Picture,Table,ScrollAreaSetHorizontal,ControlSetScrollX,ControlGetScrollX,Editor")
TestEnd()
