; Prüfkörper für src\window und src\widget: das ganze Framework und dazu ein Test-Control, das
; Nachrichten protokolliert. Als PureBasic-Seite dient src\AsmUI.pbi, alles liegt also im Modul AUI.
; Mit ABI-Wächter für die Tests, ohne ihn für Messungen.

include '../../src/asmui.asm'

TEST_LOG = 256

struct TESTWIDGET
  base  WIDGET
  tag   dd ?
  color dd ?
  draws dd ?                                     ; Aufrufe von draw
  eats  dd ?                                     ; 1 = benutzt Tasten
  grow  dd ?                                     ; zeichnet so viele Pixel über den Rand hinaus
  show  dd ?                                     ; für die Demo: Eckenradius, zeigt auch den Zustand
ends

struct TESTENTRY
  tag   dd ?
  event dd ?
  a     dq ?
  b     dq ?
ends

; Ausgabe: Handle
api TestCreate:i uses rbx, view:i, tag:l, x:l, y:l, width:l, height:l, color:l, focusable:l
  fastcall wgt_Host,[view]
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  mov    [view],rdx
  mov    ecx,WGT_FOCUSABLE
  xor    eax,eax
  cmp    [focusable],0
  cmovne eax,ecx
  mov    [focusable],eax
  fastcall wgt_Create,addr test_class,sizeof.TESTWIDGET,rbx,[x],[y],[width],[height],[focusable],[view]
  test   rax,rax
  jz     .failed
  mov    ecx,[tag]
  mov    [rax+TESTWIDGET.tag],ecx
  mov    ecx,[color]
  mov    [rax+TESTWIDGET.color],ecx
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

func test_Draw uses rbx, widget:i, canvas:i
  locals
    .paint GFXPAINT
  endl
  mov    rbx,[widget]
  inc    [rbx+TESTWIDGET.draws]
  cmp    [rbx+TESTWIDGET.show],0
  jne    .show
  mov    [.paint.type],GFX_SOLID
  mov    eax,[rbx+TESTWIDGET.color]
  mov    [.paint.color1],eax
  mov    ecx,[rbx+TESTWIDGET.grow]
  mov    eax,[rbx+WIDGET.rect.left]
  sub    eax,ecx
  mov    [widget],rax
  mov    r8d,[rbx+WIDGET.rect.top]
  sub    r8d,ecx
  lea    r9d,[rcx*2]
  add    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,[rbx+WIDGET.rect.left]
  lea    eax,[rcx*2]
  add    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  fastcall gfx_Shape,[canvas],dword [widget],r8d,r9d,eax,0,GFX_FILL,addr .paint
  ret
.show:                                           ; mit Maus heller, gedrückt dunkler, gesperrt grau
  mov    eax,[rbx+TESTWIDGET.color]
  mov    ecx,eax
  shr    ecx,1
  and    ecx,0x7F7F7F
  mov    edx,[rbx+WIDGET.flags]
  test   edx,WGT_HOVER
  jz     .no_hover
  lea    eax,[rcx+0x808080]
  or     eax,0xFF000000
.no_hover:
  test   edx,WGT_PRESSED
  jz     .no_press
  mov    eax,ecx
  or     eax,0xFF000000
.no_press:
  test   edx,WGT_ENABLED
  jnz    .enabled
  mov    eax,0xFFC8C8C8
.enabled:
  mov    [.paint.type],GFX_SOLID
  mov    [.paint.color1],eax
  fastcall test_Shape,rbx,[canvas],GFX_FILL,addr .paint
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jz     .done
  mov    [.paint.color1],0xFF101010
  fastcall test_Shape,rbx,[canvas],3,addr .paint
.done:
  ret
endp

func test_Shape uses rbx, widget:i, canvas:i, thickness:l, paint:i
  mov    rbx,[widget]
  mov    r9d,[rbx+WIDGET.rect.right]
  sub    r9d,[rbx+WIDGET.rect.left]
  mov    eax,[rbx+WIDGET.rect.bottom]
  sub    eax,[rbx+WIDGET.rect.top]
  fastcall gfx_Shape,[canvas],[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],r9d,eax,\
           [rbx+TESTWIDGET.show],[thickness],[paint]
  ret
endp

func test_Event uses rbx, widget:i, event:l, a:i, b:i
  mov    rbx,[widget]
  cmp    [event],WGT_ON_HOVER                    ; käme bei jeder Bewegung, ListTests.pb prüft es
  je     .done
  mov    eax,[test_count]
  cmp    eax,TEST_LOG
  jae    .full
  inc    [test_count]
  imul   eax,sizeof.TESTENTRY
  lea    rcx,[test_log]
  add    rcx,rax
  mov    eax,[rbx+TESTWIDGET.tag]
  mov    [rcx+TESTENTRY.tag],eax
  mov    eax,[event]
  mov    [rcx+TESTENTRY.event],eax
  mov    rax,[a]
  mov    [rcx+TESTENTRY.a],rax
  mov    rax,[b]
  mov    [rcx+TESTENTRY.b],rax
.full:
  cmp    [event],WGT_ON_UP
  jne    .done
  test   [rbx+WIDGET.flags],WGT_HOVER
  jz     .done
  fastcall wgt_Post,rbx,AUI_EVENT_CLICK
.done:
  mov    eax,[rbx+TESTWIDGET.eats]
  ret
endp

func test_Free, widget:i
  inc    [test_freed]
  ret
endp

; what: 0 = flags, 1-4 = Kanten in Pixeln, 5 = Aufrufe von draw seit der letzten Abfrage
api TestGet:l, handle:i, what:l
  fastcall wgt_Get,[handle]
  test   rax,rax
  jz     .failed
  mov    ecx,[what]
  cmp    ecx,5
  je     .draws
  test   ecx,ecx
  jz     .flags
  mov    eax,[rax+rcx*4-4+WIDGET.rect]
  ret
.flags:
  mov    eax,[rax+WIDGET.flags]
  ret
.draws:
  xor    ecx,ecx
  xchg   ecx,[rax+TESTWIDGET.draws]
  mov    eax,ecx
.failed:
  ret
endp

; what: 0 = Farbe, 1 = eats, 2 = grow, 3 = sichtbar, 4 = bedienbar, 5 = Fokus geben, 6 = show
api TestSet:l uses rbx, handle:i, what:l, value:l
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall wgt_Get,[handle]
  test   rax,rax
  jz     .failed
  mov    rbx,rax
  mov    ecx,[value]
  cmp    [what],1
  jb     .color
  je     .eats
  cmp    [what],3
  jb     .grow
  je     .visible
  cmp    [what],5
  jb     .enabled
  ja     .show
  fastcall win_FocusWidget,rbx
  jmp    .done
.show:
  mov    [rbx+TESTWIDGET.show],ecx
  fastcall wgt_Invalidate,rbx
  jmp    .done
.color:
  mov    [rbx+TESTWIDGET.color],ecx
  fastcall wgt_Invalidate,rbx
  jmp    .done
.eats:
  mov    [rbx+TESTWIDGET.eats],ecx
  jmp    .done
.grow:
  mov    [rbx+TESTWIDGET.grow],ecx
  jmp    .done
.visible:
  fastcall wgt_Allow,rbx,WGT_VISIBLE,[value]
  jmp    .done
.enabled:
  fastcall wgt_Allow,rbx,WGT_ENABLED,[value]
.done:
  mov    eax,1
.failed:
  ret
endp

api TestResize:l, handle:i, x:l, y:l, width:l, height:l
  fastcall wgt_Get,[handle]
  test   rax,rax
  jz     .failed
  fastcall wgt_Resize,rax,[x],[y],[width],[height]
  mov    eax,1
.failed:
  ret
endp

; Handle des Controls, das in der View den Fokus hat oder wieder bekommt
api TestFocus:i, view:i
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  mov    rax,[rax+VIEW.focus]
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

; Handle der Bildlaufleiste eines Scrollbereichs oder einer Liste, 0 = gerade nicht zu sehen
api TestBar:i uses rbx, area:i
  fastcall ctl_Get,[area],CTL_VALUE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    rcx,[rbx+LIST.bar]
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST
  cmovz  rcx,[rbx+SCROLL.bar]
  mov    rbx,rcx
  fastcall bar_Shown,rbx
  test   eax,eax
  jz     .failed
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; Dasselbe für die waagerechte Leiste eines Scrollbereichs oder einer Tabelle
api TestAcross:i uses rbx, area:i
  fastcall scr_GetWide,[area]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    [area],rdx
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    rcx,[rbx+SCROLL.across]
  cmp    dword [area],0
  cmovne rcx,[rbx+TABLE.across]
  mov    rbx,rcx
  fastcall bar_Shown,rbx
  test   eax,eax
  jz     .failed
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; Scrollt eine Liste oder Tabelle senkrecht an eine Stelle, wie mit der Leiste
api TestScroll:l, list:i, value:l
  fastcall ctl_Get,[list],CTL_LIST
  test   rax,rax
  jz     .failed
  movsxd rdx,[value]
  fastcall lst_ScrollTo,rax,rdx
.failed:
  ret
endp

; what: 0 = Überschrift unter der Maus, 1 = Spalte mit dem Rand unter der Maus, 2 = hält die Maus etwas?,
; 3 = gesetzte Zellen, 4 = linke Kante der Spalte column in Pixeln der View
api TestTable:l uses rbx, table:i, what:l, column:l
  fastcall ctl_Get,[table],CTL_TABLE
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    eax,[rbx+TABLE.over]
  cmp    [what],1
  jb     .failed
  mov    eax,[rbx+TABLE.edge]
  je     .failed
  mov    eax,[rbx+TABLE.grip]
  cmp    [what],3
  jb     .failed
  je     .cells
  fastcall tbl_Side,rbx,[column]
  ret
.cells:
  mov    rdx,[rbx+TABLE.cells]
  imul   ecx,[rbx+TABLE.count],LST_CACHE
  xor    eax,eax
.next:
  sub    ecx,1
  jc     .failed
  cmp    qword [rdx+rcx*8],1
  cmc
  adc    eax,0
  jmp    .next
.failed:
  ret
endp

; what: 0 = Stelle einer Liste, 1 = Zeile unter der Maus, 2 = gesetzte Zeilen, 3 = gerasterte Bilder,
; 4 = Einträge mit Bild, 5 = Anker der Mehrfachauswahl
api TestList:l uses rbx, list:i, what:l
  fastcall ctl_Get,[list],CTL_LIST
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  cmp    [what],1
  mov    eax,[rbx+LIST.top]
  cmove  eax,[rbx+LIST.hot]
  jbe    .failed
  mov    eax,[rbx+LIST.pictures]
  cmp    [what],4
  cmova  eax,[rbx+LIST.anchor]
  jae    .failed
  lea    rdx,[rbx+LIST.layouts]
  lea    rcx,[rbx+LIST.rasters]
  cmp    [what],3
  cmove  rdx,rcx
  xor    eax,eax
  xor    ecx,ecx
.next:
  cmp    qword [rdx+rcx*8],0
  je     .step
  inc    eax
.step:
  inc    ecx
  cmp    ecx,LST_CACHE
  jb     .next
.failed:
  ret
endp

; Eine Zahl aus einem Editor.
; what: 0 = oberste Reihe, 1 = alle Reihen, 2 = Reihen im Bild, 3 = Verschiebung zur Seite, 4 = Abschnitte,
; 5 = Breite des Texts, 6 = Höhe einer Reihe, 7 = nie gesetzte Abschnitte, 8 = Zeichen in allen Layouts,
; 9 = 1, wenn die Abschnitte genau so liegen wie bei frisch gesetztem Text
api TestEditor:l uses rbx rsi rdi, editor:i, what:l
  fastcall ctl_Get,[editor],CTL_LINES
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Settle,[rbx+WIDGET.view]
  fastcall edt_Sum,rbx
  mov    ecx,[what]
  cmp    ecx,1
  jb     .top
  je     .rows
  cmp    ecx,3
  jb     .page
  mov    eax,[rbx+FIELD.scroll]
  je     .failed
  mov    eax,[rbx+EDITOR.count]
  cmp    ecx,5
  jb     .failed
  mov    eax,[rbx+EDITOR.wide]
  je     .failed
  mov    eax,[rbx+EDITOR.row_height]
  cmp    ecx,7
  jb     .failed
  je     .unset
  mov    eax,[rbx+EDITOR.cached]
  cmp    ecx,9
  jb     .failed

  xor    esi,esi                                 ; esi = Abschnitt, edi = wo er beginnen muss
  xor    edi,edi
.check:
  fastcall edt_Part,rbx,esi
  cmp    [rax+EDTPART.start],edi
  jne    .wrong
  fastcall edt_Cut,[rbx+CONTROL.text],edi,[rbx+FIELD.length]
  mov    edi,eax
  inc    esi
  cmp    esi,[rbx+EDITOR.count]
  jb     .check
  cmp    edi,[rbx+FIELD.length]
  jne    .wrong
  fastcall edt_Part,rbx,esi
  cmp    [rax+EDTPART.start],edi
  jne    .wrong
  fastcall edt_Count,[rbx+CONTROL.text],0,edi
  cmp    eax,esi
  jne    .wrong
  xor    eax,eax                                 ; eax = Zeichen in allen Layouts
  xor    ecx,ecx
.slot:
  cmp    [rbx+rcx*4+EDITOR.keys],-1
  je     .free
  add    eax,[rbx+rcx*4+EDITOR.sizes]
.free:
  inc    ecx
  cmp    ecx,EDT_SLOTS
  jb     .slot
  cmp    eax,[rbx+EDITOR.cached]
  jne    .wrong
  mov    eax,1
.failed:
  ret
.wrong:
  xor    eax,eax
  ret
.top:
  fastcall edt_Part,rbx,[rbx+EDITOR.top_part]
  mov    eax,[rax+EDTPART.row]
  add    eax,[rbx+EDITOR.top_row]
  ret
.rows:
  fastcall edt_Part,rbx,[rbx+EDITOR.count]
  mov    eax,[rax+EDTPART.row]
  ret
.page:
  fastcall edt_Page,rbx
  ret
.unset:
  mov    rdx,[rbx+EDITOR.parts]
  mov    ecx,[rbx+EDITOR.count]
  xor    eax,eax
.part:
  cmp    [rdx+EDTPART.width],-1
  jne    .set
  inc    eax
.set:
  add    rdx,sizeof.EDTPART
  dec    ecx
  jnz    .part
  ret
endp

; Handle der senkrechten oder waagerechten Leiste eines Editors, 0 = gerade nicht zu sehen
api TestEditorBar:i uses rbx, editor:i, across:l
  fastcall ctl_Get,[editor],CTL_LINES
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_Settle,[rbx+WIDGET.view]
  mov    rcx,[rbx+EDITOR.bar]
  cmp    [across],0
  cmovne rcx,[rbx+EDITOR.across]
  mov    rbx,rcx
  fastcall bar_Shown,rbx
  test   eax,eax
  jz     .failed
  mov    rax,[rbx+OBJECT.handle]
.failed:
  ret
endp

; what: 0 = offenes Aufklappfenster (HWND), 1 = Eintrag darin unter Maus oder Tastatur, 2 = LIST darin,
; 3 = Tooltip der View (HWND), 4 = Zahl ihrer Aufklappfenster, 5 = wartet sie mit einem Timer?
; ab 16 = Controls im offenen Aufklappfenster der Reihe nach
api TestPopup:i uses rbx, view:i, what:l
  mov    rbx,[pop_view]
  mov    rax,qword [pop_mouse]
  cmp    [what],6
  je     .done
  cmp    [what],16
  jae    .widget
  cmp    [what],3
  jae    .of_view
  test   rbx,rbx
  jz     .none
  mov    rax,[rbx+VIEW.window]
  cmp    [what],1
  jb     .done
  mov    rax,[rbx+VIEW.hover]
  je     .handle
  mov    rax,[rbx+VIEW.first]
.handle:
  test   rax,rax
  jz     .done
  mov    rax,[rax+OBJECT.handle]
  ret
.widget:
  test   rbx,rbx
  jz     .none
  mov    rax,[rbx+VIEW.first]
  mov    ecx,[what]
.forward:
  test   rax,rax
  jz     .done
  sub    ecx,1
  cmp    ecx,16
  jl     .handle
  mov    rax,[rax+WIDGET.next]
  jmp    .forward
.of_view:
  fastcall win_Get,[view]
  mov    rbx,rax
  test   rax,rax
  jz     .done
  cmp    [what],4
  je     .count
  ja     .timer
  cmp    [rbx+VIEW.tip_state],TIP_SHOWN
  jne    .none
  fastcall pop_Find,rbx,POP_TIP
  mov    rax,[rax+VIEW.window]
  ret
.timer:
  xor    eax,eax
  cmp    [rbx+VIEW.tip],0
  je     .done
  cmp    [rbx+VIEW.tip_state],TIP_WAITS
  sete   al
  ret
.count:
  mov    rcx,[rbx+VIEW.popups]
  xor    eax,eax
.next:
  test   rcx,rcx
  jz     .done
  inc    eax
  mov    rcx,[rcx+VIEW.sibling]
  jmp    .next
.none:
  xor    eax,eax
.done:
  ret
endp

; what: 0 = Zahl der offenen Menüs, 1 = woran das Menü einer Ebene hängt (Handle des Eintrags oder des Menüs),
; 2 = markierter Eintrag darin, 3 = sein HWND, 4 = wartet darin die Maus?, 5 = markierter Eintrag der
; Menüleiste, 6 = Unterstriche, 7 = Hook der Leiste + 2 * Hook der Menüs + 4 * Meldung vom Vordergrund;
; beim obersten 8 = Höhe der Pfeile, 9 = so weit gescrollt, 10 = so weit geht es, 11 = scrollt es von selbst?
; dann wieder je Ebene 12 = HWND seines Tooltips, 13 = wartet einer?
api TestMenu:i uses rbx, what:l, level:l
  xor    ecx,ecx
  mov    rbx,[pop_view]
.count:
  test   rbx,rbx
  jz     .counted
  inc    ecx
  mov    rbx,[rbx+VIEW.below]
  jmp    .count
.counted:
  mov    eax,ecx
  cmp    [what],0
  je     .done
  cmp    [what],12
  jae    .level
  cmp    [what],8
  jae    .roll
  cmp    [what],5
  jae    .bar
.level:
  sub    ecx,[level]                             ; Ebene 1 = das unterste
  js     .none
  cmp    [level],1
  jl     .none
  mov    rbx,[pop_view]
.search:
  dec    ecx
  js     .found
  mov    rbx,[rbx+VIEW.below]
  jmp    .search
.found:
  cmp    [what],12
  je     .tip
  ja     .tip_waits
  mov    rax,[rbx+VIEW.window]
  cmp    [what],3
  je     .done
  ja     .waiting
  mov    rax,[rbx+VIEW.hover]
  cmp    [what],2
  je     .handle
  mov    rax,[rbx+VIEW.entry]
  test   rax,rax
  cmovz  rax,rbx
  jmp    .handle
.waiting:
  xor    eax,eax
  cmp    [rbx+VIEW.waiting],0
  setne  al
  ret
.tip:
  cmp    [rbx+VIEW.tip_state],TIP_SHOWN
  jne    .none
  fastcall pop_Find,rbx,POP_TIP
  mov    rax,[rax+VIEW.window]
  ret
.tip_waits:
  cmp    [rbx+VIEW.tip],0
  je     .none
  xor    eax,eax
  cmp    [rbx+VIEW.tip_state],TIP_WAITS
  sete   al
  ret
.roll:
  mov    rbx,[pop_view]
  test   rbx,rbx
  jz     .none
  mov    ecx,[what]
  assert VIEW.roll = VIEW.band+4 & VIEW.roll_end = VIEW.band+8 & VIEW.rolling = VIEW.band+12
  movsxd rax,dword [rbx+rcx*4+VIEW.band-8*4]
  ret
.bar:
  cmp    [what],5
  mov    rax,[mbr_mark]
  je     .handle
  mov    eax,[mnu_cues]
  cmp    [what],6
  je     .done
  xor    eax,eax
  cmp    [mbr_hook],0
  setne  al
  xor    ecx,ecx
  cmp    [pop_hook],0
  setne  cl
  lea    eax,[rax+rcx*2]
  cmp    [pop_watch],0
  setne  cl
  lea    eax,[rax+rcx*4]
  ret
.handle:
  test   rax,rax
  jz     .done
  mov    rax,[rax+OBJECT.handle]
  ret
.none:
  xor    eax,eax
.done:
  ret
endp

; Setzt das Zeichen vor den Nachkommastellen eines Zahlenfelds, ohne Windows umzustellen
api TestPoint:l, field:i, char:l
  fastcall num_Get,[field]
  test   rax,rax
  jz     .failed
  mov    ecx,[char]
  mov    [rax+NUMBER.point],ecx
  fastcall num_Put,rax,[rax+CONTROL.value]
.failed:
  ret
endp

; Stellt eine View auf eine andere DPI um, als käme sie auf einen anderen Bildschirm
api TestSetDpi:l, view:i, dpi:l
  fastcall win_Get,[view]
  test   rax,rax
  jz     .failed
  fastcall win_SetDpi,rax,[dpi],[rax+VIEW.zoom]
  mov    eax,1
.failed:
  ret
endp

api TestScale:l, value:i, dpi:l
  imul   edx,[dpi],WIN_ZOOM
  fastcall win_Scale,[value],edx
  ret
endp

; Anzahl der Einträge im Protokoll seit dem letzten Aufruf mit clear = 1
api TestLogCount:l, clear:l
  mov    eax,[test_count]
  cmp    [clear],0
  je     .done
  mov    [test_count],0
.done:
  ret
endp

api TestLogEntry:i, index:l
  mov    eax,[index]
  imul   eax,sizeof.TESTENTRY
  lea    rcx,[test_log]
  add    rax,rcx
  ret
endp

; what: 0 = belegte Blöcke und Objekte, 1 = Aufrufe von free, 2 = Hook aktiv, 3 = COM-Objekte für
; Screenreader, 4 = UI Automation: 0 noch nicht geladen, 1 geladen, -1 fehlt
api TestCounter:l, what:l
  mov    eax,[mem_count]
  cmp    [what],1
  cmove  eax,[test_freed]
  cmp    [what],3
  cmove  eax,[acc_objects]
  cmp    [what],4
  cmove  eax,[acc_state]
  cmp    [what],2
  jne    .done
  xor    eax,eax
  cmp    [win_hook],0
  setne  al
.done:
  ret
endp

; Provider eines Elements, wie ihn UI Automation bekommt. Freigeben muss ihn der Aufrufer
; Eingabe: handle = View oder Control, row = Zeile oder -1
api TestProvider:i, handle:i, row:l
  fastcall acc_Start
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .failed
  mov    rcx,rax
  lea    rax,[win_class]
  cmp    [rcx+OBJECT.class],rax
  je     .make
  fastcall acc_Role,rcx                          ; ein Test-Control hat keinen Provider
  test   eax,eax
  jz     .failed
.make:
  fastcall acc_Element,rcx,[row]
  ret
.failed:
  xor    eax,eax
  ret
endp

; Zeichnet ein Bild in Pixel, die vorher schwarz und durchsichtig waren
api TestPicture:l uses rdi, picture:i, bits:i, width:l, height:l, color:l
  locals
    .canvas GFXCANVAS
    .slot   dq ?
  endl
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
  mov    [picture],rax
  mov    ecx,[width]
  imul   ecx,[height]
  mov    rdi,[bits]
  xor    eax,eax
  rep    stosd
  mov    r8d,[width]
  shl    r8d,2
  fastcall gfx_CanvasInit,addr .canvas,[bits],r8d,[width],[height]
  mov    [.slot],0
  fastcall pic_Draw,addr .slot,[picture],addr .canvas,0,0,[width],[height],[color],255
  fastcall mem_Free,[.slot]
  mov    eax,1
.failed:
  ret
endp

; Tabelle der Funktionen aus imm32.dll, damit der Test eigene einsetzen kann. Reihenfolge wie in ime.inc
api TestImeTable:i
  lea    rax,[ime_functions]
  ret
endp

; Dasselbe für UI Automation, Reihenfolge wie in access.inc
api TestAccessTable:i
  lea    rax,[acc_functions]
  ret
endp

; Hoher Kontrast, ohne dafür Windows umzustellen.
; Eingabe: on = 1 oder 0, colors = fünf Farben in der Reihenfolge von THM_... oder 0 für die echten Antworten
; von Windows. Nur im Testbuild
api TestContrast:l uses rsi rdi, on:l, colors:i
  match =1, GUARD
  { mov    [thm_test],0
     mov    eax,[on]
     mov    [thm_test_flags],eax
     mov    rsi,[colors]
     test   rsi,rsi
     jz     .done
     mov    [thm_test],1
     lea    rdi,[thm_test_colors]
     mov    ecx,5
     rep    movsd
   .done: }
  mov    eax,1
  ret
endp

; Hell oder dunkel und die Akzentfarbe, wie Windows sie nennen würde. Nur im Testbuild
; Eingabe: on = 0 für die echten Antworten, mode = 0 dunkel, 1 hell, accent = 0xAABBGGRR, -1 = unbekannt
api TestSystem:l, on:l, mode:l, accent:l
  match =1, GUARD
  { mov    eax,[mode]
     mov    [thm_test_mode],eax
     mov    eax,[accent]
     mov    [thm_test_accent],eax
     mov    eax,[on]
     mov    [thm_test_system],eax }
  mov    rax,[thm_window]
  test   rax,rax
  setnz  al
  movzx  eax,al
  ret
endp

; Was Windows zu Animationen sagt, und die Uhr dazu. Nur im Testbuild
; Eingabe: on = 1 oder 0, -1 für die echte Antwort, clock = Millisekunden oder 0 für die echte Uhr
api TestAnimation:l, on:l, clock:i
  match =1, GUARD
  { xor    ecx,ecx
     mov    eax,[on]
     mov    [fad_test_on],eax
     cmp    eax,-1
     setne  cl
     mov    [fad_test],ecx
     mov    rax,[clock]
     mov    [fad_test_clock],rax }
  mov    eax,1
  ret
endp

; Ausgabe: so viele Übergänge laufen in dieser View
api TestFades:l, view:i
  fastcall obj_Get,[view],0
  mov    rcx,[rax+VIEW.fades]
  xor    eax,eax
.next:
  test   rcx,rcx
  jz     .done
  inc    eax
  mov    rcx,[rcx+FADE.next]
  jmp    .next
.done:
  ret
endp

; Was zu einer Seite gehört. Eingabe: what = 0 ihr Reiter, 1 das Kreuz darin. Ausgabe: Handle oder 0
api TestTab:i, page:i, what:l
  fastcall obj_Get,[page],addr tab_page_class
  test   rax,rax
  jz     .done
  mov    rax,[rax+TABPAGE.head]
  cmp    [what],0
  je     .handle
  mov    rax,[rax+TABHEAD.close]
  test   rax,rax
  jz     .done
.handle:
  mov    rax,[rax+OBJECT.handle]
.done:
  ret
endp

; Drag-and-drop. what = 0: IDropTarget der View oder 0, 1: Adresse der Tabelle mit den Funktionen von OLE, zum Ersetzen,
; 2: Adresse von drg_mark und allem dahinter, 3: Adresse von drg_test_key
api TestDrag:i, view:i, what:l
  cmp    [what],0
  jne    .table
  fastcall win_Get,[view]
  test   rax,rax
  jz     .done
  mov    rax,[rax+VIEW.drop]
  ret
.table:
  cmp    [what],1
  jne    .mark
  fastcall drg_Load
  lea    rax,[drg_ole_functions]
  ret
.mark:
  lea    rax,[drg_mark]
  cmp    [what],2
  je     .done
  match =1, GUARD
  { lea    rax,[drg_test_key] }
.done:
  ret
endp

; Lage eines Controls in Pixeln der View, box = RECT. Ausgabe: seine Flags WGT_...
api TestBox:l, handle:i, box:i
  fastcall wgt_Get,[handle]
  test   rax,rax
  jz     .done
  mov    [handle],rax
  fastcall scr_Settle,[rax+WIDGET.view]
  mov    rcx,[handle]
  mov    rdx,[box]
  movups xmm0,dqword [rcx+WIDGET.rect]
  movups dqword [rdx],xmm0
  mov    eax,[rcx+WIDGET.flags]
.done:
  ret
endp

; Eine Farbe aus ctl_palette als 0xAARRGGBB
api TestColor:l, index:l
  mov    ecx,[index]
  lea    rdx,[ctl_palette]
  mov    eax,[rdx+rcx*4]
  ret
endp

; Zeichnet ein Bild ohne Control in eigene Pixel, slot wie bei pic_Draw
api TestPictureDraw:l, slot:i, picture:i, canvas:i, x:l, y:l, width:l, height:l, color:l, alpha:l
  fastcall pic_Get,[picture]
  test   rax,rax
  jz     .failed
  fastcall pic_Draw,[slot],rax,[canvas],[x],[y],[width],[height],[color],[alpha]
  mov    eax,1
.failed:
  ret
endp

; Wie PictureLoad, nur liegt der Inhalt der Datei schon im Speicher
api TestPictureOpen:i, bytes:i, size:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall pho_Open,[bytes],[size]
.failed:
  ret
endp

api TestSlotFree:i, slot:i
  mov    rax,[slot]
  fastcall mem_Free,qword [rax]
  mov    rax,[slot]
  mov    qword [rax],0
  ret
endp

; Der wievielte COM-Aufruf scheitert. Ausgabe: 0, wenn es dazu kam. Nur im Testbuild
api TestFailCom:l, number:l
  mov    eax,[number]
  xchg   [com_fail],eax
  ret
endp

; Der wievielte mem_Alloc scheitert. Ausgabe: 0, wenn es dazu kam. Nur im Testbuild
api TestFailAlloc:l, number:l
  mov    eax,[number]
  xchg   [mem_fail],eax
  ret
endp

section '.data' data readable writeable align 16

test_class WGTCLASS <wgt_Destroy>,test_Draw,test_Event,test_Free,0
test_count dd 0
test_freed dd 0
test_log   rb TEST_LOG*sizeof.TESTENTRY
