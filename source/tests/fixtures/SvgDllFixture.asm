; SvgDllFixture.asm - ruft die Funktionen von asmui_svg.dll über den ABI-Wächter auf
;
; asmui_svg.dll übersetzt PureBasic. C und C# verlassen sich darauf, dass auch sie jedes Register sichert, das die ABI
; verlangt, zum Beispiel xmm6 bis xmm15. Hier entsteht je Funktion ein AUI_Svg..., das sie wie im Testbuild mit
; Füllwerten umgibt. Wird immer mit GUARD=1 gebaut, die Auswertung steht in tests\DllSvgTests.pb.

format MS64 COFF

include '../../src/abi/proc.inc'
include '../../src/abi/api.inc'

macro outer name,[param]
{ common
    extrn '__imp_AUISvg_'#`name as imp_#name:qword
    api_Svg#name:
      jmp    [imp_#name]
    api@export Svg#name,param }

section '.text' code readable executable align 16

outer Load,file:s
outer Parse,svg:s
outer GuiLoad,view:i,file:s
outer GuiParse,view:i,svg:s
outer GuiControl,gui:i,name:s
outer GuiWidth,gui:i
outer GuiHeight,gui:i
outer Report
