; Tabelle.pb - Tabelle mit Spalten, die sich sortieren und ziehen lassen, dazu Ändern und Entfernen von Zeilen.
; Vorher tools\Build.ps1 ausführen.
;
; Die Artikel sind erfunden. Ein Klick auf eine Überschrift sortiert, am Rand einer Überschrift zieht man die
; Spalte breiter. Umschalt+Mausrad oder Pfeil links und rechts scrollen waagerecht.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

; Spalten der Tabelle
Enumeration
  #Name
  #Group
  #Price
  #Stock
EndEnumeration

Global view, items, total, sell, remove

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Der Wert der ganzen Tabelle, gelesen aus ihren Zellen
Procedure ShowTotal()
  Protected row, sum.d, price$
  For row = 0 To AUI::ListCount(items) - 1
    price$ = ReplaceString(ReplaceString(AUI::TableGetText(items, row, #Price), ".", ""), ",", ".")
    sum + ValD(price$) * Val(AUI::TableGetText(items, row, #Stock))
  Next
  AUI::ControlSetText(total, Str(AUI::ListCount(items)) + " Artikel, zusammen " + FormatNumber(sum, 2, ",", ".") + " €")
  AUI::ControlEnable(sell, Bool(AUI::ControlGetValue(items) >= 0))
  AUI::ControlEnable(remove, Bool(AUI::ControlGetValue(items) >= 0))
EndProcedure

; ListSetData merkt sich zu jeder Zeile die Artikelnummer. Sie bleibt bei der Zeile, auch beim Sortieren
Procedure AddItem(number, name$, group$, price$, stock)
  AUI::ListAdd(items, name$ + #LF$ + group$ + #LF$ + price$ + #LF$ + Str(stock))
  AUI::ListSetData(items, AUI::ListCount(items) - 1, number)
EndProcedure

Define main, buttons, row, stock

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 520, 380, "Lager", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 340, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 520, 380)

items = AUI::TableCreate(view, 0, 0, 0, 0)
AUI::ControlSetAccessibleName(items, "Artikel")
AUI::TableAddColumn(items, "Artikel", 180, AUI::#Column_Left)
AUI::TableAddColumn(items, "Gruppe", 120, AUI::#Column_Left)
AUI::TableAddColumn(items, "Preis in €", 100, AUI::#Column_Right | AUI::#Column_Number)
AUI::TableAddColumn(items, "Bestand", 90, AUI::#Column_Right | AUI::#Column_Number)
AddItem(1001, "Hammer", "Werkzeug", "14,90", 12)
AddItem(1002, "Schrauben M4", "Kleinteile", "3,49", 250)
AddItem(1003, "Schrauben M10", "Kleinteile", "6,95", 80)
AddItem(1004, "Bohrmaschine", "Maschinen", "129,00", 4)
AddItem(1005, "Standbohrmaschine", "Maschinen", "1.249,00", 1)
AddItem(1006, "Säge", "Werkzeug", "22,50", 9)
AddItem(1007, "Leim", "Kleinteile", "5,20", 31)
AUI::TableSort(items, #Name, #False)

total = AUI::LabelCreate(view, 0, 0, 0, 0, "", 0)
sell = AUI::ButtonCreate(view, 0, 0, 0, 0, "Eins verkaufen")
remove = AUI::ButtonCreate(view, 0, 0, 0, 0, "Entfernen")
buttons = AUI::RowCreate(view, 8)
AUI::LayoutAdd(buttons, total, 100, 1)
AUI::LayoutAdd(buttons, sell, 120, 0)
AUI::LayoutAdd(buttons, remove, 100, 0)
main = AUI::ColumnCreate(view, 10)
AUI::LayoutAdd(main, items, 100, 1)
AUI::LayoutAdd(main, buttons, 32, 0)
AUI::LayoutFill(main, 12)

ShowTheme() : ShowTotal()
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlFocus(items)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      row = AUI::ControlGetValue(items)
      Select EventData()
        Case items
          Select EventType()
            Case AUI::#Event_Click ; Doppelklick oder Eingabetaste
              MessageRequester("Artikel " + Str(AUI::ListGetData(items, row)), AUI::TableGetText(items, row, #Name) + ", Gruppe " + AUI::TableGetText(items, row, #Group))
          EndSelect
        Case sell
          stock = Val(AUI::TableGetText(items, row, #Stock))
          If stock > 0 : AUI::TableSetText(items, row, #Stock, Str(stock - 1)) : EndIf
        Case remove
          AUI::ListRemove(items, row)
        Case view ; #Event_Theme: Windows hat das Design gewechselt
          ShowTheme()
      EndSelect
      ShowTotal()
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
