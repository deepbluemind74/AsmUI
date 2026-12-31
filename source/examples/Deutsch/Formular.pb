; Formular.pb - Zeilen und Spalten, helles und dunkles Design. Vorher tools\Build.ps1 ausführen.
;
; Kein Control hat hier eine feste Position. Das Fenster lässt sich vergrößern, die Textfelder wachsen mit. Alt und der
; unterstrichene Buchstabe führen zu einem Feld oder lösen einen Button aus. Verlässt man den Namen leer, steht unten ein Hinweis.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, page

; Eine Zeile aus Beschriftung und Textfeld, Ergebnis: das Textfeld
Procedure AddField(title$, text$)
  Protected row = AUI::RowCreate(view, 10), field
  AUI::LayoutAdd(row, AUI::LabelCreate(view, 0, 0, 0, 0, title$, AUI::#Label_Left), 80, 0)
  field = AUI::TextFieldCreate(view, 0, 0, 0, 0, text$)
  AUI::LayoutAdd(row, field, 100, 1)
  AUI::LayoutAdd(page, row, 30, 0)
  ProcedureReturn field
EndProcedure

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Fenster und Titelleiste gehören dem Programm, die Views färben sich selbst
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

Define name, city, password, row, post, pickup, news, mail, dark, status, save, cancel, buttons, text$

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 460, 410, "Formular", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 360, 410, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 410)
AUI::ViewSetAccessKeys(view, #True) ; ab jetzt unterstreicht & den Buchstaben danach
page = AUI::ColumnCreate(view, 10)

name = AddField("&Name", "")
city = AddField("&Ort", "")
password = AddField("&Passwort", "")
AUI::TextFieldSetPassword(password, #True)
row = AUI::RowCreate(view, 10)
AUI::LayoutAdd(row, AUI::LabelCreate(view, 0, 0, 0, 0, "Versand", AUI::#Label_Left), 80, 0)
post = AUI::OptionCreate(view, 0, 0, 0, 0, "per Post", 0)      ; 0 beginnt eine neue Gruppe
pickup = AUI::OptionCreate(view, 0, 0, 0, 0, "Abholung", post) ; gehört zur selben Gruppe wie post
AUI::ControlSetValue(post, 1)
AUI::LayoutAdd(row, post, 110, 0)
AUI::LayoutAdd(row, pickup, 110, 0)
AUI::LayoutAdd(page, row, 28, 0)
news = AUI::CheckboxCreate(view, 0, 0, 0, 0, "Neuigkeiten schicken")
AUI::LayoutAdd(page, news, 28, 0)
mail = AUI::TextFieldCreate(view, 0, 0, 0, 0, "E-Mail-Adresse")
AUI::LayoutAdd(page, mail, 30, 0)
AUI::ControlSetAccessibleName(mail, "E-Mail-Adresse") ; für Screenreader, denn daneben steht keine Beschriftung
AUI::ControlShow(mail, #False) ; belegt so keinen Platz
dark = AUI::SwitchCreate(view, 0, 0, 0, 0, "Dunkles Design")
AUI::LayoutAdd(page, dark, 28, 0)
status = AUI::LabelCreate(view, 0, 0, 0, 0, "", AUI::#Label_Wrap)
AUI::LayoutAdd(page, status, 20, 1)
AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite) ; ein Screenreader liest jede Meldung vor

buttons = AUI::RowCreate(view, 10)
AUI::LayoutSpace(buttons, 0, 1) ; schiebt die Buttons nach rechts
save = AUI::ButtonCreate(view, 0, 0, 0, 0, "&Speichern")
AUI::LayoutAdd(buttons, save, 120, 0)
cancel = AUI::ButtonCreate(view, 0, 0, 0, 0, "S&chließen")
AUI::LayoutAdd(buttons, cancel, 120, 0)
AUI::LayoutAdd(page, buttons, 34, 0)

AUI::LayoutFill(page, 20)
AUI::ControlFocus(name)
AUI::ViewEnableLeave(view, #True) ; meldet das Verlassen eines Controls
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      If EventType() = AUI::#Event_Leave
        If EventData() = name
          If Trim(AUI::ControlGetText(name)) = "" : text$ = "Der Name fehlt noch." : Else : text$ = "" : EndIf
          AUI::ControlSetText(status, text$)
        EndIf
        Continue ; alles andere unten meint einen Klick oder eine Änderung
      EndIf
      Select EventData()
        Case news
          AUI::ControlShow(mail, AUI::ControlGetValue(news)) ; die anderen rücken nach
        Case dark
          AUI::ThemeSet(AUI::ControlGetValue(dark))
          ShowTheme()
        Case view ; #Event_Theme: der hohe Kontrast von Windows ging an oder aus
          ShowTheme()
        Case save
          text$ = AUI::ControlGetText(name)
          If text$ = ""
            AUI::ControlSetText(status, "Bitte einen Namen eingeben.")
            AUI::ControlFocus(name)
          Else
            text$ + ", " + AUI::ControlGetText(city)
            If AUI::ControlGetValue(pickup) : text$ + ", Abholung" : Else : text$ + ", per Post" : EndIf
            AUI::ControlSetText(status, "Gespeichert: " + text$)
          EndIf
        Case cancel
          Break
      EndSelect
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
