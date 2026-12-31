; widget/widget.inc - Grundlage aller Controls
;
; Ein Control ist kein eigenes Fenster, sondern ein Eintrag in der Liste seiner View. Die Reihenfolge
; der Liste ist zugleich Zeichen- und Tab-Reihenfolge. Lage und Größe gibt es zweimal: logisch
; (so wie der Aufrufer sie nennt) und in Pixeln des Fensters. In einem Scrollbereich zählt die
; logische Lage ab dessen Inhalt, siehe scroll.inc.

; Öffentliche Ereignisse, der Build macht daraus zum Beispiel AUI::#Event_Click
AUI_EVENT_CLICK  = 1                             ; Button oder Menüeintrag betätigt, Doppelklick oder Eingabetaste auf einer Zeile
AUI_EVENT_CHANGE = 2                             ; der Benutzer hat Wert oder Text geändert
AUI_EVENT_THEME  = 3                             ; Windows hat andere Farben, EventData() ist eine View
AUI_EVENT_SORT   = 4                             ; der Benutzer hat eine Tabelle sortiert
AUI_EVENT_ZOOM   = 5                             ; der Benutzer hat ein Diagramm vergrößert oder verschoben oder den Zoom einer View geändert
AUI_EVENT_CLOSE  = 6                             ; der Benutzer will eine Seite schließen, EventData() ist die Seite
AUI_EVENT_MOVE   = 7                             ; der Benutzer hat einen Reiter verschoben, EventData() ist seine Seite
AUI_EVENT_DROP   = 8                             ; der Benutzer hat etwas abgelegt, EventData() ist das Ziel
AUI_EVENT_DRAG   = 9                             ; der Benutzer will etwas ziehen, EventData() ist die Quelle
AUI_EVENT_MENU   = 10                            ; der Benutzer will ein Kontextmenü, EventData() ist die Seite des Reiters, die Liste oder die Tabelle
AUI_EVENT_SUBMIT = 11                            ; Eingabetaste in einem Textfeld oder Zahlenfeld, nur nach ViewEnableSubmit
AUI_EVENT_FOCUS  = 12                            ; der Benutzer ist zu einem anderen Control gewechselt, nur nach ViewEnableFocus
AUI_EVENT_LEAVE  = 13                            ; der Benutzer hat ein Control verlassen, nur nach ViewEnableLeave

; WIDGET.flags
WGT_VISIBLE   = 1
WGT_ENABLED   = 2
WGT_FOCUSABLE = 4                                ; nimmt den Tastaturfokus an
WGT_PASSIVE   = 8                                ; die Maus geht hindurch, zum Beispiel beim Label
WGT_HOVER     = 16                               ; Maus steht darüber
WGT_PRESSED   = 32                               ; Maustaste wurde darauf gedrückt und ist noch unten
WGT_FOCUSED   = 64                               ; hat den Tastaturfokus
WGT_COVERED   = 128                              ; liegt in einem versteckten Scrollbereich
WGT_TABSTOP   = WGT_VISIBLE+WGT_ENABLED+WGT_FOCUSABLE
WGT_TABMASK   = WGT_TABSTOP+WGT_COVERED          ; damit verknüpft muss WGT_TABSTOP übrig bleiben

; Nachrichten an WGTCLASS.event mit den Werten a und b
WGT_ON_LAYOUT  = 1                               ; Lage, Größe oder DPI geändert
WGT_ON_STATE   = 2                               ; a = geänderte Flags; neu gezeichnet wird von selbst
WGT_ON_DOWN    = 3                               ; Maus, a und b = x und y in Pixeln der View
WGT_ON_MOVE    = 4                               ; nur zwischen DOWN und UP
WGT_ON_UP      = 5                               ; WGT_HOVER sagt, ob die Maus noch darüber steht
WGT_ON_CANCEL  = 6                               ; statt UP: Mausbindung ging verloren
WGT_ON_KEYDOWN = 7                               ; Tastatur, a und b = wParam und lParam
WGT_ON_KEYUP   = 8
WGT_ON_CHAR    = 9
WGT_ON_IME     = 10                              ; Eingabemethode: a = GCS_... von WM_IME_COMPOSITION
WGT_ON_IMEEDGE = 11                              ; sie beginnt (a = 1) oder endet (a = 0)
WGT_ON_MENU    = 12                              ; Kontextmenü mit der Maus, a und b = x und y
WGT_ON_MENUKEY = 13                              ; Kontextmenü mit der Tastatur
WGT_ON_MOVED   = 14                              ; verschoben, Größe und DPI sind gleich geblieben
WGT_ON_WHEEL   = 15                              ; Mausrad, a = Drehung, 120 je Raste, positiv = hoch
WGT_ON_SCROLL  = 16                              ; von der eigenen Bildlaufleiste, a = gewünschte Stelle, b = 1
                                                 ; von der waagerechten
WGT_ON_BARLESS = 17                              ; die eigene Bildlaufleiste gibt es nicht mehr, a = 1: die
                                                 ; waagerechte
WGT_ON_HOVER   = 18                              ; Maus steht darüber oder bewegt sich dort, a und b = x und y
WGT_ON_CHOOSE  = 19                              ; im Aufklappfenster gewählt, a = Nummer des Eintrags
WGT_ON_DROP    = 20                              ; Alt+Pfeil hoch oder runter
WGT_ON_COMMAND = 21                              ; im Kontextmenü gewählt, a = Befehl
WGT_ON_GLIDE   = 22                              ; nur eigene Controls: Bewegung ohne Taste, a und b = x und y
WGT_ON_SIDEWHEEL = 23                            ; Mausrad waagerecht oder mit Umschalt, a wie WGT_ON_WHEEL,
                                                 ; positiv = nach links
WGT_ON_RIGHTDOWN = 24                            ; nur eigene Controls: rechte Maustaste, a und b = x und y
WGT_ON_RIGHTUP = 25

; Für wgt_CountClick
struct CLICKS
  count dd ?                                     ; 1 bis 3, 0 = der nächste ist wieder der erste
  time  dd ?
  x     dd ?
  y     dd ?
ends

; Anfang jedes Controls
struct WIDGET
  base   OBJECT
  view   dq ?
  prev   dq ?
  next   dq ?
  x      dd ?                                    ; logisch
  y      dd ?
  width  dd ?
  height dd ?
  rect   RECT                                    ; Pixel in der View
  flags  dd ?
  news   dd ?                                    ; für Screenreader vorgemerkt, siehe news.inc
  live   dd ?                                    ; AUI_LIVE_...: Screenreader lesen Änderungen von selbst vor
  said   dd ?                                    ; acc_Hash des Namens, den sie schon kennen, 0 = keiner
  holder dq ?                                    ; LAYOUT, das Lage und Größe bestimmt, oder 0
  group  dq ?                                    ; Optionsfeld: Nummer der Gruppe, sonst 0, siehe option.inc
  area   dq ?                                    ; SCROLL, in dem es liegt, oder 0
  drops  dd ?                                    ; AUI_DROP_...: nimmt an, was der Benutzer darauf zieht, siehe drag.inc
  drags  dd ?                                    ; 1 = und lässt etwas herausziehen
ends

struct WGTCLASS
  base  OBJCLASS                                 ; destroy muss wgt_Destroy sein
  draw  dq ?                                     ; func(Control, GFXCANVAS), der Clip steht schon
  event dq ?                                     ; func(Control, Nachricht, a, b): rax = 0, wenn unbenutzt
  free  dq ?                                     ; func(Control) vor der Freigabe oder 0
  cursor dq ?                                    ; Mauszeiger IDC_... oder 0 für den Pfeil
ends

; Übersetzt das Handle, das eine Create-Funktion als view bekommt: eine View, ein Scrollbereich, die Seite
; eines Reiters oder ein Gruppenrahmen, aber kein Aufklappfenster und nicht die Reiter selbst.
; Ausgabe: rax = VIEW, bei Fehler 0 mit Fehlercode, rdx = SCROLL oder 0, zerstört: flüchtige Register
func wgt_Host, handle:i
  fastcall core_Enter
  test   eax,eax
  jz     .failed
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .failed
  xor    edx,edx
  mov    rcx,[rax+OBJECT.class]
  lea    r8,[win_class]
  cmp    rcx,r8
  je     .view
  lea    r8,[ctl_Free]
  cmp    [rcx+WGTCLASS.free],r8                  ; nur dann ist es eine CTLCLASS
  jne    .wrong_type
  mov    ecx,[rcx+CTLCLASS.caps]
  and    ecx,CTL_AREA+CTL_TABS+CTL_BAR
  cmp    ecx,CTL_AREA
  jne    .wrong_type
  mov    rdx,rax
  mov    rax,[rdx+WIDGET.view]
  ret
.view:
  cmp    [rax+VIEW.popup],0
  je     .failed
.wrong_type:
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.failed:
  ret
endp

; Legt ein Control an und hängt es an die View an, sichtbar und bedienbar.
; Eingabe: class = WGTCLASS, size = Größe einschließlich WIDGET, flags = 0, WGT_FOCUSABLE
;          oder WGT_PASSIVE, area = SCROLL, in dem es liegt, oder 0
; Ausgabe: rax = Zeiger, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func wgt_Create uses rbx, class:i, size:i, view:i, x:l, y:l, width:l, height:l, flags:l, area:i
  fastcall obj_Create,[class],[size]
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  mov    rcx,[view]
  mov    [rbx+WIDGET.view],rcx
  mov    eax,[flags]
  or     eax,WGT_VISIBLE+WGT_ENABLED
  mov    [rbx+WIDGET.flags],eax
  mov    rdx,[area]
  mov    [rbx+WIDGET.area],rdx
  test   rdx,rdx
  jz     .link
  fastcall wgt_CoveredBy,rdx
  neg    eax
  and    eax,WGT_COVERED
  or     [rbx+WIDGET.flags],eax
  mov    rcx,[view]
.link:
  mov    rax,[rcx+VIEW.last]
  mov    [rbx+WIDGET.prev],rax
  mov    [rcx+VIEW.last],rbx
  test   rax,rax
  jz     .first
  mov    [rax+WIDGET.next],rbx
  jmp    .linked
.first:
  mov    [rcx+VIEW.first],rbx
.linked:
  fastcall wgt_Resize,rbx,[x],[y],[width],[height]
  fastcall win_UpdateTabStop,[view]
  fastcall acc_NoteCreated,rbx
  mov    rax,rbx
.failed:
  ret
endp

; Hängt ein Control aus seiner View aus, OBJCLASS.destroy aller Controls.
; Zerstört: flüchtige Register
func wgt_Destroy uses rbx rsi, widget:i
  mov    rbx,[widget]
  mov    rsi,[rbx+WIDGET.view]
  lea    rax,[tab_page_class]
  cmp    [rbx+OBJECT.class],rax
  jne    .no_page
  fastcall tab_PageFree,rbx                      ; solange sie noch da ist, kann der Fokus geordnet wechseln
.no_page:
  mov    [rbx+OBJECT.handle],0                   ; ab jetzt meldet wgt_Post nichts mehr
  fastcall wgt_Invalidate,rbx
  and    [rbx+WIDGET.flags],not (WGT_VISIBLE+WGT_ENABLED)
  fastcall scr_Is,rbx
  test   eax,eax
  jz     .no_area
  fastcall scr_Cover,rbx                         ; sonst wanderte der Fokus durch den ganzen Inhalt
.no_area:
  fastcall win_Forget,rsi,rbx
  fastcall scr_Touch,[rbx+WIDGET.area]
  fastcall acc_NoteChildren,rbx
  fastcall wgt_Unlink,rbx
  fastcall lay_Remove,rbx
  test   [rbx+WIDGET.flags],WGT_COVERED          ; Tab hielt dort ohnehin nicht. Mit 10.000 Controls im
  jnz    .no_stop                                ; Bereich dauerte die Suche jedes Mal lange
  fastcall win_UpdateTabStop,rsi
.no_stop:
  mov    rax,[rbx+OBJECT.class]
  mov    rax,[rax+WGTCLASS.free]
  test   rax,rax
  jz     .done
  fastcall rax,rbx
.done:
  ret
endp

; Nimmt ein Control aus der Liste seiner View. Zerstört: rax, rdx, r8
func wgt_Unlink, widget:i
  mov    r8,[rcx+WIDGET.view]
  mov    rax,[rcx+WIDGET.prev]
  mov    rdx,[rcx+WIDGET.next]
  test   rax,rax
  jz     .was_first
  mov    [rax+WIDGET.next],rdx
  jmp    .next
.was_first:
  mov    [r8+VIEW.first],rdx
.next:
  test   rdx,rdx
  jz     .was_last
  mov    [rdx+WIDGET.prev],rax
  ret
.was_last:
  mov    [r8+VIEW.last],rax
  ret
endp

; Setzt ein Control in der Liste direkt hinter ein anderes derselben View. Zerstört: flüchtige Register
func wgt_MoveBehind, widget:i, other:i
  fastcall wgt_Unlink,rcx
  mov    rcx,[widget]
  mov    rdx,[other]
  mov    rax,[rdx+WIDGET.next]
  mov    [rdx+WIDGET.next],rcx
  mov    [rcx+WIDGET.prev],rdx
  mov    [rcx+WIDGET.next],rax
  test   rax,rax
  jz     .last
  mov    [rax+WIDGET.prev],rcx
  ret
.last:
  mov    rax,[rcx+WIDGET.view]
  mov    [rax+VIEW.last],rcx
  ret
endp

; Übersetzt das Handle eines beliebigen Controls.
; Ausgabe: rax = Zeiger, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func wgt_Get, handle:i
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .done
  mov    rcx,[rax+OBJECT.class]
  lea    rdx,[wgt_Destroy]
  cmp    [rcx+OBJCLASS.destroy],rdx
  je     .done
  fastcall core_Fail,AUI_ERROR_WRONG_TYPE
.done:
  ret
endp

; Setzt Lage und Größe in logischen Einheiten, negative Größen werden 0.
; Zerstört: flüchtige Register
func wgt_Resize uses rbx, widget:i, x:l, y:l, width:l, height:l
  mov    rbx,[widget]
  fastcall wgt_Invalidate,rbx
  xor    edx,edx
  mov    eax,[x]
  mov    [rbx+WIDGET.x],eax
  mov    eax,[y]
  mov    [rbx+WIDGET.y],eax
  mov    eax,[width]
  test   eax,eax
  cmovs  eax,edx
  mov    [rbx+WIDGET.width],eax
  mov    eax,[height]
  test   eax,eax
  cmovs  eax,edx
  mov    [rbx+WIDGET.height],eax
  fastcall wgt_Layout,rbx
  fastcall wgt_Invalidate,rbx
  fastcall scr_Touch,[rbx+WIDGET.area]
  ret
endp

; Rechnet die Pixelmaße aus der DPI der View. Umgerechnet werden die Kanten, nicht die Größen:
; Controls, die sich logisch berühren, haben so bei keiner Skalierung eine Lücke.
; Zerstört: flüchtige Register
func wgt_Layout, widget:i
  fastcall wgt_Place,[widget]
  fastcall wgt_Send,[widget],WGT_ON_LAYOUT,0,0
  ret
endp

; Der Scrollbereich hat sich bewegt: rechnet die Lage neu. Nur an der Grenze WIN_MAX kann sich dabei auch
; die Größe ändern. Zerstört: flüchtige Register
func wgt_Move uses rbx rsi rdi, widget:i
  mov    rbx,[widget]
  mov    esi,[rbx+WIDGET.rect.right]
  sub    esi,[rbx+WIDGET.rect.left]
  mov    edi,[rbx+WIDGET.rect.bottom]
  sub    edi,[rbx+WIDGET.rect.top]
  fastcall wgt_Place,rbx
  add    esi,[rbx+WIDGET.rect.left]
  sub    esi,[rbx+WIDGET.rect.right]
  add    edi,[rbx+WIDGET.rect.top]
  sub    edi,[rbx+WIDGET.rect.bottom]
  mov    edx,WGT_ON_MOVED
  mov    ecx,WGT_ON_LAYOUT
  or     esi,edi
  cmovnz edx,ecx
  fastcall wgt_Send,rbx,edx,0,0
  ret
endp

; Setzt WIDGET.rect. Zerstört: flüchtige Register
func wgt_Place uses rbx rsi rdi r12, widget:i
  mov    rbx,[widget]
  mov    rax,[rbx+WIDGET.view]
  mov    esi,[rax+VIEW.dpi]
  xor    edi,edi                                 ; rdi, r12 = Ursprung in Pixeln der View
  xor    r12d,r12d
  mov    rax,[rbx+WIDGET.area]
  test   rax,rax
  jz     .origin
  movsxd rdi,[rax+WIDGET.rect.left]
  movsxd r12,[rax+WIDGET.rect.top]
  movsxd rcx,[rax+SCROLL.left]
  mov    [widget],rax
  fastcall win_Scale,rcx,esi
  movsxd rax,eax
  sub    rdi,rax
  mov    rax,[widget]
  movsxd rcx,[rax+CONTROL.value]
  fastcall win_Scale,rcx,esi
  movsxd rax,eax
  sub    r12,rax
.origin:
  movsxd rcx,[rbx+WIDGET.x]
  fastcall wgt_Edge,rcx,esi,rdi
  mov    [rbx+WIDGET.rect.left],eax
  movsxd rcx,[rbx+WIDGET.x]
  movsxd rax,[rbx+WIDGET.width]
  add    rcx,rax
  fastcall wgt_Edge,rcx,esi,rdi
  mov    [rbx+WIDGET.rect.right],eax
  movsxd rcx,[rbx+WIDGET.y]
  fastcall wgt_Edge,rcx,esi,r12
  mov    [rbx+WIDGET.rect.top],eax
  movsxd rcx,[rbx+WIDGET.y]
  movsxd rax,[rbx+WIDGET.height]
  add    rcx,rax
  fastcall wgt_Edge,rcx,esi,r12
  mov    [rbx+WIDGET.rect.bottom],eax
  ret
endp

; Eine Kante in Pixeln der View, begrenzt auf WIN_MAX.
; Eingabe: value = logisch, origin = Pixel, Ausgabe: eax, zerstört: flüchtige Register
func wgt_Edge, value:i, dpi:l, origin:i
  fastcall win_Scale,[value],[dpi]
  movsxd rax,eax
  add    rax,[origin]
  mov    ecx,WIN_MAX
  cmp    rax,rcx
  cmovg  rax,rcx
  neg    rcx
  cmp    rax,rcx
  cmovl  rax,rcx
  ret
endp

; Der Teil eines Controls, den seine Scrollbereiche oder ein Menü, das scrollt, zeigen. Ob es versteckt ist, zählt nicht.
; Eingabe: rect = RECT für das Ergebnis, Ausgabe: eax = 0, wenn nichts übrig bleibt, sonst 1
; Zerstört: flüchtige Register
func wgt_Clip uses rbx, widget:i, rect:i
  mov    rax,[widget]
  mov    rdx,[rect]
  movups xmm0,dqword [rax+WIDGET.rect]
  movups dqword [rdx],xmm0
  mov    rbx,[rax+WIDGET.area]
.area:
  test   rbx,rbx
  jz     .clipped
  fastcall wgt_Limit,[rect],addr rbx+WIDGET.rect
  mov    rdx,[rect]
  mov    rax,[rbx+SCROLL.bar]
  test   rax,rax
  jz     .across
  test   [rax+WIDGET.flags],WGT_VISIBLE          ; neben der Leiste ist Schluss
  jz     .across
  mov    ecx,[rax+WIDGET.rect.left]
  cmp    ecx,[rdx+RECT.right]
  jge    .across
  mov    [rdx+RECT.right],ecx
.across:
  mov    rax,[rbx+SCROLL.across]
  test   rax,rax
  jz     .next
  test   [rax+WIDGET.flags],WGT_VISIBLE
  jz     .next
  mov    ecx,[rax+WIDGET.rect.top]
  cmp    ecx,[rdx+RECT.bottom]
  jge    .next
  mov    [rdx+RECT.bottom],ecx
.next:
  mov    rbx,[rbx+WIDGET.area]
  jmp    .area
.clipped:
  mov    rdx,[rect]
  mov    rax,[widget]
  mov    r8,[rax+WIDGET.view]
  mov    ecx,[r8+VIEW.band]
  test   ecx,ecx
  jz     .check
  mov    r9,[r8+VIEW.first]                      ; der Rahmen, er zeichnet auch die Pfeile
  cmp    rax,r9
  je     .check
  mov    eax,ecx
  cmp    eax,[rdx+RECT.top]
  cmovl  eax,[rdx+RECT.top]
  mov    [rdx+RECT.top],eax
  mov    eax,[r9+WIDGET.rect.bottom]
  sub    eax,ecx
  cmp    eax,[rdx+RECT.bottom]
  cmovg  eax,[rdx+RECT.bottom]
  mov    [rdx+RECT.bottom],eax
.check:
  xor    eax,eax
  mov    ecx,[rdx+RECT.left]
  cmp    ecx,[rdx+RECT.right]
  jge    .done
  mov    ecx,[rdx+RECT.top]
  cmp    ecx,[rdx+RECT.bottom]
  jge    .done
  inc    eax
.done:
  ret
endp

; Verkleinert ein Rechteck auf den Teil, der in einem anderen liegt. Zerstört: rax
func wgt_Limit, rect:i, box:i
  mov    eax,[rdx+RECT.left]
  cmp    eax,[rcx+RECT.left]
  cmovl  eax,[rcx+RECT.left]
  mov    [rcx+RECT.left],eax
  mov    eax,[rdx+RECT.top]
  cmp    eax,[rcx+RECT.top]
  cmovl  eax,[rcx+RECT.top]
  mov    [rcx+RECT.top],eax
  mov    eax,[rdx+RECT.right]
  cmp    eax,[rcx+RECT.right]
  cmovg  eax,[rcx+RECT.right]
  mov    [rcx+RECT.right],eax
  mov    eax,[rdx+RECT.bottom]
  cmp    eax,[rcx+RECT.bottom]
  cmovg  eax,[rcx+RECT.bottom]
  mov    [rcx+RECT.bottom],eax
  ret
endp

; Ist der Inhalt eines Scrollbereichs mit ihm versteckt? Ausgabe: eax = 1 oder 0, zerstört: nichts weiter
func wgt_CoveredBy, area:i
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_VISIBLE+WGT_COVERED
  cmp    eax,WGT_VISIBLE
  setne  al
  movzx  eax,al
  ret
endp

; Lässt das Control neu zeichnen, soweit es zu sehen ist. Zerstört: flüchtige Register
func wgt_Invalidate, widget:i
  locals
    .rect RECT
  endl
  cmp    [fad_on],0
  je     .no_fade
  fastcall fad_Note,rcx                          ; sieht sich vorher und nachher an
  mov    rcx,[widget]
.no_fade:
  fastcall cst_Is,rcx
  test   eax,eax
  mov    rax,[widget]
  jz     .marked
  mov    [rax+CUSTOM.stale],1                    ; auch versteckt, dann zeichnet es beim Erscheinen
.marked:
  mov    ecx,[rax+WIDGET.flags]
  and    ecx,WGT_VISIBLE+WGT_COVERED
  cmp    ecx,WGT_VISIBLE
  jne    .done
  mov    rcx,[rax+WIDGET.view]
  cmp    [rcx+VIEW.window],0                     ; 0, wenn Windows das Fenster schon zerstört hat
  je     .done
  lea    rdx,[rax+WIDGET.rect]
  cmp    [rax+WIDGET.area],0
  je     .invalidate
  fastcall wgt_Clip,rax,addr .rect
  test   eax,eax
  jz     .done
  lea    rdx,[.rect]
.invalidate:
  mov    rax,[widget]
  mov    rcx,[rax+WIDGET.view]
  invoke InvalidateRect,[rcx+VIEW.window],rdx,0
.done:
  ret
endp

; Zeigt, versteckt, sperrt oder entsperrt ein Control.
; Eingabe: flag = WGT_VISIBLE oder WGT_ENABLED, on = 0 oder 1, zerstört: flüchtige Register
func wgt_Allow uses rbx, widget:i, flag:l, on:l
  mov    rbx,[widget]
  fastcall wgt_Invalidate,rbx                    ; vor dem Verstecken
  fastcall wgt_SetState,rbx,[flag],[on]
  fastcall scr_Touch,[rbx+WIDGET.area]
  fastcall scr_Is,rbx
  test   eax,eax
  jz     .no_area
  fastcall scr_Cover,rbx
.no_area:
  cmp    [on],0
  jne    .allowed
  fastcall win_Forget,[rbx+WIDGET.view],rbx
.allowed:
  fastcall win_UpdateTabStop,[rbx+WIDGET.view]
  ret
endp

; Ändert Flags, meldet das dem Control und lässt es neu zeichnen, wenn sich etwas geändert hat.
; Zerstört: flüchtige Register
func wgt_SetState uses rbx, widget:i, flags:l, on:l
  mov    rbx,[widget]
  mov    eax,[rbx+WIDGET.flags]
  mov    ecx,eax
  or     ecx,[flags]
  mov    edx,[flags]
  not    edx
  and    edx,eax
  cmp    [on],0
  cmovne edx,ecx
  mov    [rbx+WIDGET.flags],edx
  xor    eax,edx
  jz     .done
  mov    [flags],eax
  fastcall wgt_Send,rbx,WGT_ON_STATE,rax,0
  fastcall wgt_Invalidate,rbx
  fastcall acc_NoteState,rbx,[flags]
.done:
  ret
endp

; Schickt dem Control eine Nachricht.
; Ausgabe: rax = 0, wenn es sie nicht benutzt hat, zerstört: flüchtige Register
func wgt_Send, widget:i, event:l, a:i, b:i
  mov    rax,[widget]
  mov    rax,[rax+OBJECT.class]
  mov    r10,[rax+WGTCLASS.event]
  fastcall r10,[widget],[event],[a],[b]
  ret
endp

; Zählt schnelle Klicks an derselben Stelle.
; Eingabe: clicks = CLICKS, x, y in Pixeln der View; Ausgabe: eax = 1 bis 3, danach wieder 1, zerstört: flüchtige Register
func wgt_CountClick uses rbx rsi rdi, clicks:i, x:l, y:l
  mov    rbx,[clicks]
  invoke GetMessageTime
  mov    esi,eax
  invoke GetDoubleClickTime
  mov    edi,1                                   ; edi = Klicks
  mov    ecx,esi
  sub    ecx,[rbx+CLICKS.time]
  cmp    ecx,eax
  ja     .store
  invoke GetSystemMetrics,SM_CXDOUBLECLK
  mov    ecx,[x]
  sub    ecx,[rbx+CLICKS.x]
  add    ecx,ecx
  add    ecx,eax                                 ; -Breite/2 <= Abstand <= Breite/2
  lea    edx,[rax*2]
  cmp    ecx,edx
  ja     .store
  invoke GetSystemMetrics,SM_CYDOUBLECLK
  mov    ecx,[y]
  sub    ecx,[rbx+CLICKS.y]
  add    ecx,ecx
  add    ecx,eax
  lea    edx,[rax*2]
  cmp    ecx,edx
  ja     .store
  mov    eax,[rbx+CLICKS.count]
  cmp    eax,3
  jae    .store
  lea    edi,[rax+1]
.store:
  mov    [rbx+CLICKS.count],edi
  mov    [rbx+CLICKS.time],esi
  mov    eax,[x]
  mov    [rbx+CLICKS.x],eax
  mov    eax,[y]
  mov    [rbx+CLICKS.y],eax
  mov    eax,edi
  ret
endp

; Meldet dem PureBasic-Programm ein Ereignis. Es landet über PostEvent() in dessen Warteschlange,
; fremder Code läuft also nicht mitten in unserem.
; Eingabe: type = AUI_EVENT_..., zerstört: flüchtige Register
func wgt_Post, widget:i, type:l
  cmp    [wgt_callback],0
  je     .done
  mov    rax,[widget]
  mov    rcx,[rax+WIDGET.view]
  mov    r8,[rax+OBJECT.handle]
  test   r8,r8
  jz     .done
  fastcall [wgt_callback],[rcx+VIEW.parent],[type],r8
.done:
  ret
endp

; Merkt sich die Prozedur, die Ereignisse an PostEvent() übergibt. Das Modul AUI ruft dies beim
; Programmstart selbst auf, also vor Init.
; Eingabe: callback = Prozedur(Fenster.i, Typ.l, Handle.i)
api EventConnect:l, callback:i
  mov    rax,[callback]
  mov    [wgt_callback],rax
  mov    eax,1
  ret
endp

postpone
{
section '.data' data readable writeable align 16

wgt_callback dq 0
}
