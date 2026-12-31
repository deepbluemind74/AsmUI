# Changes

*[Deutsch](CHANGELOG.de.md)*

Programs written for an earlier version 1.x compile unchanged with every later one.

## 1.12.0

- Leaving: after `ViewEnableLeave`, `#Event_Leave` is sent when the user leaves a control, also for a gadget or another view. This way an input can be checked right away
- A dialog or another program does not count as leaving, nor does `ControlFocus`
- To try it out: `Form.pb` reports a missing name as soon as you leave the field

## 1.11.0

- Enter key: after `ViewEnableSubmit` it sends `#Event_Submit` in text fields and number fields, once per key press. A number field accepts its value first
- Focus: after `ViewEnableFocus`, `#Event_Focus` is sent when the user moves to a different control, not for `ControlFocus`
- Without these two functions everything stays as it was

## 1.10.0

- Tabs on the left: with `TabsSetVertical` the tabs stand one below the other on the left, with the page beside them in full height
- Up and Down select the next tab there. Without `TabsSetVertical` everything stays as it was

## 1.9.0

- Context menu for lists and tables: after `ListEnableMenu`, a right click, the menu key and Shift+F10 send `#Event_Menu`, and `ListMenuRow` returns the row
- `MenuShow` then opens at the mouse, or below the row for the keyboard. Without `ListEnableMenu` everything stays as it was

## 1.8.0

- Context menu for tabs: after `TabsEnableMenu`, a right click, the menu key and Shift+F10 on a tab send `#Event_Menu`
- `MenuShow` with the page of a tab now opens below the tab, before it opened below the whole page

## 1.7.2

- Fixed: in `examples\English`, `form.svg` and `settings.svg` were empty, so the English SVG examples did not work
- The library itself is unchanged except for the version number

## 1.7.1

- Fixed: `AsmUI_Chart.pbi` did not compile if `PureUnit.res` from the PureBasic SDK is in the folder `Residents`. The error message was "'Defined' is not a valid operator"
- Otherwise the library is unchanged except for the version number

## 1.7.0

- Font files of your own without installing them: `FontFromMemory` loads TTF, OTF and TTC from memory, also for text in SVG. New error code `#ErrorCode_InvalidFont`
- Color gradients and dashed lines in custom controls: `PathGradient`, `PathGradientRadial`, `PathGradientColor`, `PathDash`
- Query position, size and visibility of any control: `ControlGetX`, `ControlGetY`, `ControlGetWidth`, `ControlGetHeight`, `ControlGetVisible`
- Double click in custom controls: `#Custom_DoubleClick`
- Zoom of a view with Ctrl+mouse wheel: `ViewEnableZoom`, followed by `#Event_Zoom`
- A view as a picture, for saving and printing: `#WM_PRINTCLIENT` is now guaranteed and described in the reference
- Tooltips for the items of menus and menu bars: `ControlSetTooltip` now accepts them, disabled ones too
- Fixed in the example `CustomList.pb`: Ctrl+mouse wheel did not change the zoom. A double click now chooses a photo
- Fixed: a tooltip set by a custom control in `#Custom_MouseMove` appeared only after another mouse movement. This way every spot can have its own, the example `CustomControls.pb` shows it with the color picker

## 1.6.1

- Fixed in the example `CustomList.pb`: the scroll bar did not respond to the mouse
- Fixed in the example `CustomControls.pb`: a click on the right half of a color selected the next one, and on the last color nothing
- The library itself is unchanged except for the version number

## 1.6.0

- Zoom for a whole view, from 25 to 400 %: `ViewSetZoom`, `ViewGetZoom`
- Any installed font for controls and custom drawing, with weight, italics, letter spacing and digits of equal width: `FontCreate`, `ControlSetFont`, `PaintSetFont`, `FontTextWidth`, `FontTextHeight`
- Photos: `PictureLoad` reads JPEG, PNG and other formats from a file, `PictureFromImage` takes over a PureBasic image
- Custom lists and texts that screen readers can read: `#Role_List`, `#Role_Text`, `CustomSetRowCount`, `CustomRow`
- Text fields without their own frame: `TextFieldSetFrame`
- Your own mouse pointers for custom controls: `CustomSetCursorHandle`
- `ViewGetFocus` tells which control has the focus
- New error codes `#ErrorCode_InvalidPicture` and `#ErrorCode_NotAsked`
- All examples now also in English, in `examples\English`. New example: an address book as a custom list

## 1.5.1

- Fixed: the mouse wheel did not change the slider, not even with the focus. The same applied to custom controls with `#Role_Slider`
- A closed combo box with the focus selects the next or previous item with the mouse wheel

## 1.5.0

- Pictures and complete GUIs from SVG also in C, C# and other languages, with `asmui_svg.dll`
- `asmui.dll` now has the functions for pictures, for example `ImageCreate`, `ControlSetPicture` and `ListSetPicture`
- New error code `#ErrorCode_WrongVersion` if the two DLLs do not match

## 1.4.0

- `asmui.dll` for C, C++, C# and other languages

## 1.3.0

- Smooth transitions: `AnimationEnable`
- Tabs the user can close and move: `TabsSetClosable`, `TabsSetMovable`
- Drag and drop of text and files, also with other programs: `DropEnable`, `DragEnable`, `DragStart`

## 1.2.0

- Zoom in pie charts and a time axis for horizontal bars
- New event `#Event_Zoom`
- Screen readers learn how far an editor is scrolled and can scroll it

## 1.1.0

- Charts: stacked and horizontal bars, time axis, zoom

## 1.0.0

- First version with a fixed interface
