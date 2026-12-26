; AccessBackTests.pb - prüft mit einem echten Client für UI Automation, ob er gezeichneten Text einer SVG-Oberfläche findet
;
; Wo ein Text steht, sagen die Pixel: Der Umriss von allem, was sich vom Grund abhebt, muss in der gemeldeten Lage
; liegen und sie in der Breite fast ausfüllen. Wie der Client läuft, steht in AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "UiaClient.pbi"
UiaClientRun()
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Access.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 40
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

Global gui, Report$

; Art und Name eines Elements, das ein Provider geliefert hat, und gibt es frei
Procedure.s NameOf(found.IUnknown)
  Protected simple.IRawElementProviderSimple, value.UiaVariant, a$
  If found = 0 : ProcedureReturn "nichts" : EndIf
  found\QueryInterface(?Guid_IRawElementProviderSimple, @simple) : found\Release()
  simple\GetPropertyValue(#UIA_ControlTypePropertyId, @value) : a$ = UiaTypeName(value\l)
  value\p = 0 : simple\GetPropertyValue(#UIA_NamePropertyId, @value) : If value\vt = #VT_BSTR : a$ + " " + UiaBstr(value\p) : EndIf
  simple\Release()
  ProcedureReturn a$
EndProcedure

; Was unter einer Stelle der View liegt, warum so, steht in AccessTableTests.pb
Procedure.s At(x, y)
  Protected object.IUnknown = AUI::TestProvider(view, -1), root.IRawElementProviderFragmentRoot, found, point.POINT, ax.d, ay.d
  point\x = x : point\y = y : ClientToScreen_(window, @point) : ax = point\x : ay = point\y
  object\QueryInterface(?Guid_IRawElementProviderFragmentRoot, @root) : object\Release()
  root\ElementProviderFromPoint(ax, ay, @found) : root\Release()
  ProcedureReturn NameOf(found)
EndProcedure

Procedure Gui(text$, w = 300, h = 200) ; einfache Anführungszeichen lesen sich in PureBasic besser
  If gui : AUI::ObjectFree(gui) : EndIf
  gui = AUISvg::GuiParse(view, "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' font-family='Segoe UI' font-size='14' width='" + Str(w) + "' height='" + Str(h) + "'>" + text$ + "</svg>")
  Report$ = ReplaceString(AUISvg::Report(), #LF$, "; ") : Pump()
  ProcedureReturn gui
EndProcedure

Procedure CheckGui(name$, text$, tree$)
  Gui(text$) : CheckText(Tree() + Report$, "Pane" + tree$, name$)
EndProcedure

; Lage eines Elements in der View, ohne Element bleibt *box leer
Procedure Bounds(element, *box.RECT)
  Protected value$ = Get(element, #UIA_BoundingRectanglePropertyId), origin.POINT
  ClientToScreen_(window, @origin) : ClearStructure(*box, RECT)
  If CountString(value$, ",") <> 3 : ProcedureReturn : EndIf
  *box\left = Val(StringField(value$, 1, ",")) - origin\x : *box\top = Val(StringField(value$, 2, ",")) - origin\y
  *box\right = *box\left + Val(StringField(value$, 3, ",")) : *box\bottom = *box\top + Val(StringField(value$, 4, ","))
EndProcedure

; Stimmt die Lage mit den Pixeln überein? sides = so viel darf links und rechts frei bleiben, height = oben und unten.
; Ausgabe: leer oder was nicht stimmt
Procedure.s Misplaced(element, sides, height)
  Protected box.RECT, ink.RECT
  Bounds(element, @box) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @ink)
  ; Geglättete Ränder reichen einen Pixel weiter
  If ink\right And ink\left >= box\left - 1 And ink\right <= box\right + 1 And ink\top >= box\top - 1 And ink\bottom <= box\bottom + 1 And ink\left - box\left <= sides And box\right - ink\right <= sides And ink\top - box\top <= height And box\bottom - ink\bottom <= height : ProcedureReturn "" : EndIf
  ProcedureReturn "gemeldet" + Edges(@box) + ", gezeichnet" + Edges(@ink)
EndProcedure

Procedure CheckPlace(name$, text$, spoken$, sides = 3, height = 12)
  Protected e, a$
  Gui(text$) : e = Find(spoken$, #UIA_TextControlTypeId) : a$ = Misplaced(e, sides, height)
  Check(Bool(e > 0 And a$ = "" And Report$ = ""), name$, ": " + a$ + " " + Report$ + " " + Tree())
EndProcedure

Procedure Hold(menuDown)
  Protected Dim board.a(255) : board(#VK_MENU) = menuDown * $80 : SetKeyboardState_(@board(0))
EndProcedure

Define i, k, n, ok, e, before, start, box.RECT, a$, b$, s$, detail$, value, field, w, h
AUI::Init() : OpenTestWindow(0, #W, #H) : value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump() : StartClient()

; --- Inhalt ---

Define button$ = "<rect id='button-a' x='10' y='50' width='80' height='30'><title>Los</title></rect>"
CheckGui("Reihenfolge der Datei", "<text x='10' y='30'>Oben</text>" + button$ + "<text x='10' y='120'>Unten</text>", "[Text Oben,Button Los,Text Unten]")
CheckText(Tree(0, "content"), "Pane[Text Oben,Button Los,Text Unten]", "auch in der Ansicht des Inhalts")
a$ = Describe(Find("Oben")) : CheckText(ReplaceString(a$, StringField(StringField(a$, 3, "="), 1, " "), ""), "Name=Oben Lage= +benutzbar", "nur Name und Lage")
CheckGui("ohne Controls", "<text x='10' y='30'>Nur Text</text>", "[Text Nur Text]")
CheckGui("Leerraum und Entities", "<text x='10' y='30'>  Größe " + #LF$ + #TAB$ + " &lt;&#x20AC;&gt;  &amp; mehr </text>", "[Text Größe <€> & mehr]")
CheckGui("Leerzeichen am Ende, wie Inkscape sie schreibt", "<text x='10' y='30' xml:space='preserve'> Text </text><text x='10' y='60'>Eins <tspan visibility='hidden'>weg</tspan></text>", "[Text Text,Text Eins]")
CheckGui("mehrere Zeilen", "<text x='10' y='30'><tspan x='10'>Erste</tspan><tspan x='10' dy='20'>zweite</tspan><tspan x='10' y='70'>dritte</tspan></text>", "[Text Erste zweite dritte]")
CheckGui("neue Zeile ohne Rücksprung", "<text x='10' y='30'>Erste<tspan dy='20'>zweite</tspan></text>", "[Text Erste zweite]")
CheckGui("Unterschneiden trennt keine Wörter", "<text x='10' y='30'>A<tspan dx='-1'>V</tspan><tspan dx='.5'>A</tspan></text>", "[Text AVA]")
CheckGui("Hochstellen auch nicht", "<text x='10' y='30'>10<tspan dy='-4' font-size='9'>2</tspan></text>", "[Text 102]")
CheckGui("eine Lücke trennt", "<text x='10' y='30'>Links<tspan x='150'>Rechts</tspan></text>", "[Text Links Rechts]")
CheckGui("jedes Zeichen mit eigener Stelle", "<text x='10 18 26 34' y='30'>Test</text>", "[Text Test]")
CheckGui("Teile in anderer Farbe", "<text x='10' y='30'>Es sind <tspan fill='red' font-weight='bold'>drei</tspan> Fehler</text>", "[Text Es sind drei Fehler]")
CheckGui("zweimal über use", "<defs><text id='t' x='10' y='30'>Doppelt</text></defs><use xlink:href='#t'/><use xlink:href='#t' y='50'/>", "[Text Doppelt,Text Doppelt]")
CheckGui("in Gruppen und Verweisen", "<g><a><g transform='translate(5 5)'><text x='10' y='30'>Tief</text></g></a></g>", "[Text Tief]")
CheckGui("Zeichen aus Symbolschriften", "<text x='10' y='30'>&#xE001;</text><text x='10' y='60'>&#xE72A; Weiter</text>", "[Text Weiter]")
CheckGui("nur als Umriss", "<text x='10' y='30' fill='none' stroke='red'>Umriss</text>", "[Text Umriss]")
CheckGui("mit Verlauf", "<linearGradient id='g'><stop stop-color='red'/><stop offset='1'/></linearGradient><text x='10' y='30' fill='url(#g)'>Verlauf</text>", "[Text Verlauf]")
CheckGui("wie aus Figma", "<text fill='black' xml:space='preserve' style='white-space: pre' font-size='16' letter-spacing='0em'><tspan x='10' y='30.8182'>Konto er&#246;ffnen&#10;</tspan><tspan x='10' y='50.8182'>in Minuten</tspan></text>", "[Text Konto eröffnen in Minuten]")
CheckGui("wie aus Illustrator", "<style type='text/css'>.st0{font-family:'MyriadPro-Regular', 'Segoe UI';} .st1{font-size:12px;letter-spacing:-1;}</style><text transform='matrix(1 0 0 1 10 30)'><tspan x='0' y='0' class='st0 st1'>P</tspan><tspan x='7' y='0' class='st0 st1'>reis</tspan><tspan x='0' y='14.4' class='st0 st1'>ab 5 €</tspan></text>", "[Text Preis ab 5 €]")
a$ = "" : For i = 1 To 300 : a$ + "Wort" + Str(i) + " " : Next : Gui("<text x='10' y='30'>" + a$ + "</text>") : CheckText(Get(Find(Trim(a$)), #UIA_NamePropertyId), Trim(a$), "langer Text")

; Was niemand sieht, wird auch nicht vorgelesen
s$ = "display='none'|visibility='hidden'|opacity='0'|fill='none'|fill-opacity='0'|fill='transparent'|font-size='0'|x='400'|x='-200'|y='-20'|y='260'|clip-path='url(#c)'|fill='none' stroke='red' stroke-width='0'|fill='none' stroke='red' stroke-opacity='0'"
For i = 1 To CountString(s$, "|") + 1
  a$ = StringField(s$, i, "|") : b$ = " x='10'" : If FindString(a$, "x='") : b$ = "" : EndIf : If FindString(a$, "y='") = 0 Or FindString(a$, "opacity") : b$ + " y='30'" : EndIf
  CheckGui("unsichtbar: " + a$, "<clipPath id='c'><rect x='100' y='100' width='50' height='50'/></clipPath><text" + b$ + " " + a$ + ">Weg</text>" + button$, "[Button Los]")
Next
CheckGui("in unsichtbaren Gruppen", "<g display='none'><text x='10' y='30'>Weg</text></g><g opacity='0'><text x='10' y='30'>Weg</text></g><g visibility='hidden'><text x='10' y='30'>Weg <tspan visibility='visible'>Da</tspan></text></g><defs><text x='10' y='30'>Weg</text></defs>", "[Text Da]")
CheckGui("leer", "<text x='10' y='30'/><text x='10' y='30'>  </text><text x='10' y='30'><title>Weg</title></text>", "")

; --- Text und Controls ---

CheckGui("ganz hinter einem Button", "<text x='20' y='70'>Muster</text>" + button$, "[Button Los]")
CheckGui("ragt darunter heraus", "<text x='60' y='70'>Ein langer Text</text>" + button$, "[Text Ein langer Text,Button Los]")
CheckGui("hinter einem Schieberegler ist er zu sehen", "<text x='20' y='70'>Laut</text><rect id='slider-a' x='10' y='50' width='100' height='30'/>", "[Text Laut,Slider]")
CheckGui("Text eines Controls zählt nur einmal", "<g id='button-a'><rect x='10' y='50' width='80' height='30'/><text x='20' y='70'>Los</text></g><text id='label-b' x='10' y='120'>Name:</text>", "[Button Los,Text Name:]")
CheckGui("Text in einem Bild gehört zum Bild", "<g id='image-a'><title>Logo</title><rect width='90' height='30' fill='red'/><text x='10' y='20'>Firma</text></g>", "[Image Logo]")
CheckGui("er benennt kein Feld", "<text x='10' y='30'>Ort</text><rect id='field-a' x='60' y='10' width='80' height='28'/>", "[Text Ort,Edit]")
CheckGui("das Label davor schon", "<text id='label-a' x='10' y='30'>Ort</text><text x='10' y='90'>Hinweis</text><text x='10' y='120'>Noch einer</text><rect id='field-a' x='60' y='10' width='80' height='28'/>", "[Text Ort,Text Hinweis,Text Noch einer,Edit Ort]")

Gui("<text id='label-a' x='10' y='30'>&amp;Ort</text><text x='10' y='90'>Hinweis</text><rect id='field-a' x='60' y='10' width='80' height='28'/><rect id='button-b' x='10' y='150' width='80' height='28'><title>Zu</title></rect><rect id='button-c' x='100' y='150' width='80' height='28'/>")
field = AUISvg::GuiControl(gui, "field-a") : AUI::ViewSetAccessKeys(view, 1) : AUI::ControlFocus(AUISvg::GuiControl(gui, "button-b")) : Pump()
Hold(1) : PostMessage_(GetFocus_(), #WM_SYSCHAR, 'o', 1 | 1 << 29) : Pump() : Hold(0) : CheckQuad(AUI::TestFocus(view), field, "Alt+Buchstabe geht über den Text hinweg")
AUI::ControlEnable(field, 0) : AUI::ControlFocus(AUISvg::GuiControl(gui, "button-c")) : Hold(1) : PostMessage_(GetFocus_(), #WM_SYSCHAR, 'o', 1 | 1 << 29) : Pump() : Hold(0) : CheckQuad(AUI::TestFocus(view), AUISvg::GuiControl(gui, "button-c"), "zu einem gesperrten Feld geht er nicht") : AUI::ViewSetAccessKeys(view, 0)
Gui("<text x='60' y='70'>Ein langer Text</text>" + button$) : Clicks = 0 : Click(75, 65) : CheckEvents(1, AUI::#Event_Click, AUISvg::GuiControl(gui, "button-a"), "ein Klick trifft den Button")

; Was liegt unter der Maus?
CheckText(At(70, 65) + "|" + At(130, 65) + "|" + At(250, 150), "Button Los|Text Ein langer Text|Pane", "Element unter einem Punkt")
Gui("<g id='group-a'><title>Rahmen</title><rect x='10' y='10' width='200' height='150'/><g id='back-x'><text x='30' y='60'>Darin</text></g></g><text x='100' y='100'>Darunter</text>")
CheckText(Tree(), "Pane[Group Rahmen[Text Darin],Text Darunter]", "in einem Gruppenrahmen") : CheckText(At(35, 55) + "|" + At(110, 95) + "|" + At(190, 140), "Text Darin|Group Rahmen|Group Rahmen", "Element unter einem Punkt im Rahmen")
Bounds(Find("Darin"), @box) : Check(Bool(Abs(box\left - 30) <= 2 And box\top < 55 And box\bottom >= 60 And box\bottom < 70), "er steht, wo er gezeichnet ist", Edges(@box))

Gui("<text x='20' y='60'>Unten drunter</text><text x='22' y='62'>Oben drauf</text>") : CheckText(At(40, 57), "Text Oben drauf", "zwei Texte übereinander: der obere")
CheckGui("ein Control an anderer Stelle verdeckt nichts", "<g id='group-a'><rect x='150' y='10' width='140' height='150'/><g id='back-x'><text x='180' y='70'>Darin</text></g></g><rect id='button-c' x='20' y='40' width='110' height='40'/>", "[Group[Text Darin],Button]")

; Seiten und Scrollbereich
Gui("<g id='tabs-t'><rect x='10' y='10' width='250' height='170'/><g id='page-a'><title>Eins</title><g id='back-1'><text x='30' y='90'>Seite eins</text></g></g><g id='page-b' display='none'><title>Zwei</title><g id='back-2'><text x='30' y='90'>Seite zwei</text></g></g></g>")
CheckText(Tree(), "Pane[Tab[TabItem Eins,TabItem Zwei,Pane Eins[Text Seite eins]]]", "nur Text der sichtbaren Seite") : AUI::ControlSetValue(AUISvg::GuiControl(gui, "tabs-t"), 1) : Pump() : CheckText(Tree(), "Pane[Tab[TabItem Eins,TabItem Zwei,Pane Zwei[Text Seite zwei]]]", "danach die andere")
Gui("<g id='scroll-s'><rect x='10' y='10' width='200' height='100'/><g id='back-1'><rect x='10' y='10' width='180' height='300' fill='#eee'/><text x='30' y='50'>Anfang</text><text x='30' y='290'>Ende</text></g></g>")
e = Find("Ende") : CheckText(Get(e, #UIA_IsOffscreenPropertyId) + Get(Find("Anfang"), #UIA_IsOffscreenPropertyId), "10", "im Scrollbereich") : AUI::ControlSetValue(AUISvg::GuiControl(gui, "scroll-s"), 999) : Pump()
Bounds(e, @box) : CheckText(Get(e, #UIA_IsOffscreenPropertyId) + Get(Find("Anfang"), #UIA_IsOffscreenPropertyId), "01", "nach dem Scrollen") : i = 290 - AUI::ControlGetValue(AUISvg::GuiControl(gui, "scroll-s")) : Check(Bool(i < 290 And box\top > i - 20 And box\top < i - 5 And box\bottom >= i And box\bottom < i + 8), "der Text ist mitgegangen", Edges(@box) + " statt " + Str(i))

; --- Lage ---

CheckPlace("links", "<text x='20' y='60'>Hamburg</text>", "Hamburg") : CheckPlace("mittig", "<text x='150' y='60' text-anchor='middle'>Hamburg</text>", "Hamburg") : CheckPlace("rechts", "<text x='280' y='60' text-anchor='end'>Hamburg</text>", "Hamburg")
CheckPlace("groß", "<text x='20' y='90' font-size='40'>Hamburg</text>", "Hamburg", 6, 30) : CheckPlace("vergrößert", "<g transform='translate(10 5) scale(2.5)'><text x='4' y='20'>Hamburg</text></g>", "Hamburg", 6, 30) : CheckPlace("senkrecht", "<text transform='rotate(-90 100 150)' x='100' y='150'>Hamburg</text>", "Hamburg", 12, 3)
CheckPlace("schräg", "<text transform='rotate(30 100 80)' x='100' y='80'>Hamburg</text>", "Hamburg", 20, 20) : CheckPlace("zwei Zeilen", "<text x='20' y='60'>Hamburg<tspan x='20' dy='20'>Bremen</tspan></text>", "Hamburg Bremen") : CheckPlace("vom Rand abgeschnitten", "<text x='270' y='60'>Hamburg</text>", "Hamburg", 6)
CheckPlace("vom Ausschnitt abgeschnitten", "<clipPath id='c'><rect x='30' y='51' width='30' height='6'/></clipPath><text x='20' y='60' clip-path='url(#c)'>Hamburg</text>", "Hamburg", 3, 3)

; Ein Hintergrund, der mit der Größe mitgeht, nimmt seinen Text mit
RandomSeed(#SEED) : ok = #True : detail$ = ""
For n = 1 To #ROUNDS
  a$ = StringField("l,r,lr,t,b,tb,lrtb,rb,lrb,tbr,lt,", 1 + Random(11), ",") : i = 20 + Random(180) : k = 30 + Random(150) : b$ = StringField("start,middle,end", 1 + Random(2), ",")
  If b$ = "middle" : i + 40 : ElseIf b$ = "end" : i + 80 : EndIf
  AUI::TestSetDpi(view, 96 + 24 * Random(2)) : s$ = "<g id='back-x" + Mid("-", 1 + Bool(a$ = "")) + a$ + "'><rect x='10' y='10' width='280' height='180' fill='none'/><text x='" + Str(i) + "' y='" + Str(k) + "' text-anchor='" + b$ + "'>Hamburg</text></g>"
  Gui(s$) : AUI::ControlResize(gui, Random(9), Random(9), 300 + Random(80), 200 + Random(50)) : b$ = Misplaced(Find("Hamburg"), 5, 20)
  If b$ Or Report$ : ok = #False : detail$ + #LF$ + a$ + " " + b$ + " " + Report$ : EndIf
Next
AUI::TestSetDpi(view, 96) : Check(ok, Str(#ROUNDS) + " zufällige Größen: Die Lage stimmt mit den Pixeln überein", detail$)

; --- Freigabe, Speichermangel, Grenzen ---

Gui("<g id='group-a'><rect x='10' y='10' width='200' height='150'/><g id='back-x'><text x='30' y='60'>Darin</text></g></g><text x='10' y='190'>Oben</text>") : e = Find("Oben")
AUI::ControlShow(AUISvg::GuiControl(gui, "group-a"), 0) : CheckText(Tree(), "Pane[Text Oben]", "mit dem Rahmen versteckt") : AUI::ControlShow(AUISvg::GuiControl(gui, "group-a"), 1) : CheckText(Tree(), "Pane[Group[Text Darin],Text Oben]", "und wieder da")
AUI::ObjectFree(gui) : gui = 0 : CheckText(Get(e, #UIA_NamePropertyId) + Tree(), #Gone + "Pane", "freigegeben") : before = AUI::TestCounter(0) : ok = #True : k = 0
For n = 1 To 60
  AUI::TestFailAlloc(n) : Gui("<text x='10' y='30'>Oben</text>" + button$ + "<text x='10' y='130'>Unten</text>") : i = AUI::LastError() : AUI::TestFailAlloc(0)
  If gui : CheckText(Tree(), "Pane[Text Oben,Button Los,Text Unten]", "genug Speicher") : Break : EndIf
  k + 1 : If i <> AUI::#ErrorCode_OutOfMemory Or AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(Bool(ok And k > 5 And gui), "Speichermangel an jeder Stelle ohne Rest", ": " + Str(k))
s$ = "" : For i = 1 To 2003 : s$ + "<text x='" + Str(i % 50 * 5) + "' y='" + Str(10 + i / 50 * 4) + "'>T" + Str(i) + "</text>" : Next
start = ElapsedMilliseconds() : Gui(s$ + button$) : start = ElapsedMilliseconds() - start : CheckText(Report$, "mehr als 2000 Texte, für Screenreader fehlt der Rest: 3; ", "zu viele Texte") : PrintN("      2003 Texte in " + Str(start) + " ms")
CheckText(Get(Find("T2000"), #UIA_NamePropertyId) + Str(Find("T2001")), "T2000-1", "die ersten 2000 sind da") : Check(Bool(Find("Los") > 0), "und die Controls")

AUI::ObjectFree(gui) : CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : StopClient()
i = ElapsedMilliseconds() : While AUI::TestCounter(3) And ElapsedMilliseconds() - i < 3000 : Pump() : Wend : CheckQuad(AUI::TestCounter(3), 0, "kein COM-Objekt übrig")
TestEnd()
