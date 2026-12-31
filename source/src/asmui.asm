; AsmUI - GUI-Framework für PureBasic x64
; Hauptdatei: bindet alle Teile ein und ergibt ein einziges Objekt (asmui.obj).
; Gebaut wird mit tools\Build.ps1.

format MS64 COFF

AUI_VERSION = 11100                               ; 1.11.0 = Major*10000 + Minor*100 + Patch

include 'abi/proc.inc'
include 'abi/api.inc'
include 'abi/sdk.inc'

section '.text' code readable executable align 16

include 'core/core.inc'
include 'gfx/gfx.inc'
include 'gfx/path.inc'
include 'gfx/scale.inc'
include 'gfx/picture.inc'
include 'gfx/photo.inc'
include 'text/text.inc'
include 'text/font.inc'
include 'text/embed.inc'
include 'text/outline.inc'
include 'widget/widget.inc'
include 'widget/control.inc'
include 'widget/fade.inc'
include 'widget/option.inc'
include 'widget/field.inc'
include 'widget/number.inc'
include 'widget/knob.inc'
include 'widget/layout.inc'
include 'widget/board.inc'
include 'widget/bar.inc'
include 'widget/editor.inc'
include 'widget/scroll.inc'
include 'widget/group.inc'
include 'widget/tabs.inc'
include 'widget/list.inc'
include 'widget/combo.inc'
include 'widget/table.inc'
include 'widget/theme.inc'
include 'widget/draw.inc'
include 'widget/custom.inc'
include 'window/window.inc'
include 'window/ime.inc'
include 'window/clip.inc'
include 'window/popup.inc'
include 'window/menu.inc'
include 'window/menubar.inc'
include 'window/letter.inc'
include 'window/tip.inc'
include 'window/drag.inc'
include 'access/access.inc'
include 'access/element.inc'
include 'access/pattern.inc'
include 'access/grid.inc'
include 'access/range.inc'
include 'access/news.inc'

; Liefert die Version des gelinkten Objekts, sie ist gleich AUI::#Version.
; Ausgabe: Version, 10203 bedeutet 1.2.3
api Version:l
  mov    eax,AUI_VERSION
  ret
endp
