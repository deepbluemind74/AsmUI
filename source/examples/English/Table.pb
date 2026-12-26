; Table.pb - table with columns that can be sorted and resized, plus changing and removing rows.
; Run tools\Build.ps1 first.
;
; The items are made up. A click on a heading sorts, dragging the edge of a heading makes the column wider.
; Shift+mouse wheel or the left and right arrow keys scroll horizontally.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

; columns of the table
Enumeration
  #Name
  #Group
  #Price
  #Stock
EndEnumeration

Global view, items, total, sell, remove

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; The value of the whole table, read from its cells
Procedure ShowTotal()
  Protected row, sum.d, price$
  For row = 0 To AUI::ListCount(items) - 1
    price$ = ReplaceString(AUI::TableGetText(items, row, #Price), ",", "")
    sum + ValD(price$) * Val(AUI::TableGetText(items, row, #Stock))
  Next
  AUI::ControlSetText(total, Str(AUI::ListCount(items)) + " items, total " + FormatNumber(sum, 2, ".", ",") + " €")
  AUI::ControlEnable(sell, Bool(AUI::ControlGetValue(items) >= 0))
  AUI::ControlEnable(remove, Bool(AUI::ControlGetValue(items) >= 0))
EndProcedure

; ListSetData remembers the item number for each row. It stays with the row, even when sorting
Procedure AddItem(number, name$, group$, price$, stock)
  AUI::ListAdd(items, name$ + #LF$ + group$ + #LF$ + price$ + #LF$ + Str(stock))
  AUI::ListSetData(items, AUI::ListCount(items) - 1, number)
EndProcedure

Define main, buttons, row, stock

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 520, 380, "Stock", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 340, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 520, 380)

items = AUI::TableCreate(view, 0, 0, 0, 0)
AUI::ControlSetAccessibleName(items, "Item")
AUI::TableAddColumn(items, "Item", 180, AUI::#Column_Left)
AUI::TableAddColumn(items, "Group", 120, AUI::#Column_Left)
AUI::TableAddColumn(items, "Price in €", 100, AUI::#Column_Right | AUI::#Column_Number)
AUI::TableAddColumn(items, "Quantity", 90, AUI::#Column_Right | AUI::#Column_Number)
AddItem(1001, "Hammer", "Tools", "14.90", 12)
AddItem(1002, "Screws M4", "Small parts", "3.49", 250)
AddItem(1003, "Screws M10", "Small parts", "6.95", 80)
AddItem(1004, "Drill", "Machines", "129.00", 4)
AddItem(1005, "Drill press", "Machines", "1,249.00", 1)
AddItem(1006, "Saw", "Tools", "22.50", 9)
AddItem(1007, "Glue", "Small parts", "5.20", 31)
AUI::TableSort(items, #Name, #False)

total = AUI::LabelCreate(view, 0, 0, 0, 0, "", 0)
sell = AUI::ButtonCreate(view, 0, 0, 0, 0, "Sell one")
remove = AUI::ButtonCreate(view, 0, 0, 0, 0, "Remove")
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
            Case AUI::#Event_Click ; double click or Enter
              MessageRequester("Item " + Str(AUI::ListGetData(items, row)), AUI::TableGetText(items, row, #Name) + ", group " + AUI::TableGetText(items, row, #Group))
          EndSelect
        Case sell
          stock = Val(AUI::TableGetText(items, row, #Stock))
          If stock > 0 : AUI::TableSetText(items, row, #Stock, Str(stock - 1)) : EndIf
        Case remove
          AUI::ListRemove(items, row)
        Case view ; #Event_Theme: Windows has changed the theme
          ShowTheme()
      EndSelect
      ShowTotal()
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
