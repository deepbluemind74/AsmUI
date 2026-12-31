; widget/tabs.inc - Reiter: mehrere Seiten auf derselben Fläche, von denen eine zu sehen ist
;
; Drei Arten von Controls gehören zusammen. TABS hält alles, es ist ein SCROLL ohne Leiste, der nie
; scrollt. Darin liegen je Seite ein Reiter (TABHEAD) und die Seite selbst (TABPAGE), ein ganz normaler
; Scrollbereich. Nach außen gehen nur die Handles von TABS und Seite.
;
; Die Reiter bilden eine Gruppe wie Optionsfelder, siehe option.inc: Der gewählte hat den Wert 1, Tab
; hält nur bei ihm, die Pfeiltasten wählen den nächsten. Versteckt wird eine Seite wie jeder andere
; Scrollbereich, ihr Inhalt bekommt dann weder Fokus noch Maus.
;
; Die Breite der Reiter hängt vom Text ab. Gerechnet wird sie erst in scr_Settle.
;
; Mit TabsSetVertical stehen die Reiter links untereinander, alle so breit wie der breiteste. Vorn und hinten heißt dann
; oben und unten, der Strich des gewählten steht an seiner rechten Kante.
;
; Lässt sich eine Seite schließen, steht im Reiter ein Kreuz. Es ist ein eigenes kleines Control (TABCLOSE) und
; kommt in der Liste der View immer gleich hinter seinem Reiter. Verschoben werden beide zusammen. Beim Ziehen mit
; der Maus tauscht der Reiter schon unterwegs den Platz; bricht der Benutzer ab, geht er zurück.

TAB_STRIP = 36                                   ; Höhe der Reiter, stehen sie oben, beginnt darunter die Seite
TAB_SIDE  = 14                                   ; Abstand des Texts zu den Seiten
TAB_LINE  = 3                                    ; Dicke des Strichs unter dem gewählten Reiter
TAB_CLOSE = CTL_BOX                              ; Kantenlänge der Fläche um das Kreuz
TAB_ROOM  = 14                                   ; so viel breiter wird der Reiter dafür

struct TABS
  area  SCROLL                                   ; value und maximum bleiben 0, danach richtet sich der Inhalt
  shown dq ?                                     ; TABHEAD der sichtbaren Seite oder 0
  closable dd ?                                  ; 1 = neue Seiten lassen sich schließen
  movable  dd ?                                  ; 1 = der Benutzer kann die Reiter verschieben
  menu     dd ?                                  ; 1 = Kontextmenü auf einem Reiter meldet AUI_EVENT_MENU
  vertical dd ?                                  ; 1 = die Reiter stehen links, sonst oben
ends

struct TABHEAD
  control CONTROL                                ; value = 1, wenn seine Seite zu sehen ist
  page    dq ?                                   ; TABPAGE oder 0, wenn eines von beiden verschwindet
  close   dq ?                                   ; TABCLOSE oder 0, wenn sich die Seite nicht schließen lässt
  down    dd ?                                   ; x der Maus beim Drücken, y bei Reitern links
  origin  dd ?                                   ; Nummer der Seite beim Drücken
  moving  dd ?                                   ; 0 = nichts, 1 = gedrückt, 2 = wird gezogen
          dd ?
ends

struct TABCLOSE
  control CONTROL
  head    dq ?                                   ; TABHEAD, 0 beim Freigeben
ends

struct TABPAGE
  area SCROLL
  head dq ?                                      ; ebenso TABHEAD
ends

; --- Öffentlich ---

; Fläche mit Reitern, zuerst ohne Seiten. TabsAdd() legt sie an. ControlSetValue und ControlGetValue sind
; die Nummer der sichtbaren Seite ab 0, -1 = keine da. Wechselt der Benutzer sie, kommt
; AUI::#Event_Change. ObjectFree gibt alle Seiten mit frei.
; Ausgabe: Handle, bei Fehler 0. AUI::#ErrorCode_LayoutConflict heißt: mehr als 32 Bereiche ineinander.
api TabsCreate:i, view:i, x:l, y:l, width:l, height:l
  fastcall scr_Create,addr tab_class,[view],[x],[y],[width],[height],0,0
  test   rax,rax
  jz     .failed
  mov    rax,[rax+OBJECT.handle]
.failed:
  ret
endp

; Hängt eine Seite an. Controls kommen hinein, indem sie beim Anlegen statt der View diese Seite bekommen.
; Ihre Lage zählt ab der linken oberen Ecke unter den Reitern, und reicht die Höhe nicht, scrollt die
; Seite. ControlSetText, ControlEnable und ControlSetTooltip gelten bei einer Seite für ihren Reiter,
; ObjectFree nimmt sie heraus.
; Eingabe: text = Beschriftung des Reiters
; Ausgabe: Handle der Seite, bei Fehler 0
api TabsAdd:i uses rbx rsi rdi, tabs:i, text:s
  fastcall ctl_Get,[tabs],CTL_TABS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall scr_IsDeep,rbx
  test   eax,eax
  jnz    .conflict
  fastcall tab_At,rbx,-1
  mov    [tabs],rax                              ; hinter diesen Reiter kommt der neue
  fastcall ctl_CreateIn,addr tab_head_class,[rbx+WIDGET.view],rbx,0,0,0,TAB_STRIP,[text],\
           TXT_CENTER+TXT_MIDDLE+TXT_ELLIPSIS
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rax
  mov    rsi,rax
  cmp    [rbx+TABS.vertical],0
  je     .style
  mov    [rsi+CONTROL.style],TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
.style:
  mov    rax,[rbx+OBJECT.handle]
  mov    [rsi+WIDGET.group],rax
  mov    rdx,[tabs]
  test   rdx,rdx
  cmovz  rdx,rbx
  fastcall tab_Tail,rdx
  fastcall wgt_MoveBehind,rsi,rax
  fastcall tab_SetClosable,rsi,[rbx+TABS.closable]
  test   eax,eax
  jz     .no_page
  mov    r10d,[rbx+WIDGET.height]
  sub    r10d,TAB_STRIP
  fastcall ctl_CreateIn,addr tab_page_class,[rbx+WIDGET.view],rbx,0,TAB_STRIP,[rbx+WIDGET.width],r10d,0,0
  test   rax,rax
  jz     .no_page
  fastcall wgt_Get,rax
  mov    rdi,rax
  fastcall scr_Prepare,rdi
  test   eax,eax
  jz     .no_bar
  mov    [rdi+TABPAGE.head],rsi
  mov    [rsi+TABHEAD.page],rdi
  cmp    [rbx+TABS.shown],0
  je     .first
  fastcall wgt_Allow,rdi,WGT_VISIBLE,0
  jmp    .added
.first:
  fastcall tab_Show,rbx,rsi
.added:
  mov    rax,[rdi+OBJECT.handle]
  ret
.no_bar:
  fastcall obj_Free,[rdi+OBJECT.handle]
.no_page:
  fastcall obj_Free,[rsi+OBJECT.handle]
  xor    eax,eax
  ret
.conflict:
  fastcall core_Fail,AUI_ERROR_LAYOUT_CONFLICT
.failed:
  ret
endp

; Zahl der Seiten.
; Ausgabe: bei Fehler 0
api TabsCount:l, tabs:i
  fastcall ctl_Get,[tabs],CTL_TABS
  test   rax,rax
  jz     .failed
  fastcall tab_At,rax,-1
  test   rax,rax
  jz     .failed
  fastcall tab_IndexOf,rax
  inc    eax
.failed:
  ret
endp

; Die Seite mit dieser Nummer, von links gezählt ab 0, bei Reitern links von oben.
; Ausgabe: Handle der Seite, bei Fehler 0
api TabsGetPage:i, tabs:i, index:l
  fastcall ctl_Get,[tabs],CTL_TABS
  test   rax,rax
  jz     .failed
  mov    edx,[index]
  test   edx,edx
  js     .invalid
  fastcall tab_At,rax,edx
  test   rax,rax
  jz     .invalid
  mov    rax,[rax+TABHEAD.page]
  test   rax,rax
  jz     .invalid
  mov    rax,[rax+OBJECT.handle]
  ret
.invalid:
  fastcall core_Fail,AUI_ERROR_INVALID_INDEX
.failed:
  ret
endp

; Die Nummer einer Seite, gezählt wie bei TabsGetPage. Verschiebt der Benutzer Reiter, ändert sie sich.
; Ausgabe: bei Fehler -1
api TabsGetIndex:l, page:i
  fastcall tab_GetHead,[page]
  test   rax,rax
  jz     .failed
  fastcall tab_IndexOf,rax
  ret
.failed:
  or     eax,-1
  ret
endp

; Setzt eine Seite an eine andere Stelle, begrenzt auf die vorhandenen. Die sichtbare Seite bleibt dieselbe, ein
; Ereignis gibt es nicht.
; Eingabe: index = Nummer, die die Seite danach hat, ab 0
; Ausgabe: 1, bei Fehler 0
api TabsMove:l, page:i, index:l
  fastcall tab_GetHead,[page]
  test   rax,rax
  jz     .failed
  fastcall tab_MoveTo,rax,[index]
  mov    eax,1
.failed:
  ret
endp

; Lässt den Benutzer eine Seite schließen (on <> 0): mit dem Kreuz im Reiter, der mittleren Maustaste, Entf auf dem
; Reiter oder Strg+F4. Dann kommt #Event_Close, und EventData() ist die Seite. Sie verschwindet nicht von selbst: Das
; Programm gibt sie mit ObjectFree frei oder lässt sie stehen, etwa weil noch etwas zu sichern ist.
; Eingabe: object = eine Seite, oder das Handle von TabsCreate für alle, auch die später mit TabsAdd angelegten
; Ausgabe: 1, bei Fehler 0
api TabsSetClosable:l uses rbx rsi, object:i, on:l
  fastcall ctl_Get,[object],0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [on],ecx
  mov    rcx,[rbx+OBJECT.class]
  test   [rcx+CTLCLASS.caps],CTL_TABS
  jnz    .all
  fastcall tab_GetHead,[object]
  test   rax,rax
  jz     .failed
  fastcall tab_SetClosable,rax,[on]
  ret
.all:
  xor    esi,esi
.next:
  fastcall tab_At,rbx,esi
  test   rax,rax
  jz     .done
  inc    esi
  fastcall tab_SetClosable,rax,[on]
  test   eax,eax
  jnz    .next
  ret
.done:
  mov    eax,[on]
  mov    [rbx+TABS.closable],eax
  mov    eax,1
.failed:
  ret
endp

; Lässt den Benutzer Reiter verschieben (on <> 0): durch Ziehen mit der Maus, mit Strg+Umschalt+Pfeil auf dem Reiter
; oder mit Strg+Umschalt+Bild auf und ab von überall in der Seite. Danach kommt #Event_Move, und EventData() ist die
; Seite; ihre neue Nummer sagt TabsGetIndex. Escape beim Ziehen setzt den Reiter zurück.
; Ausgabe: 1, bei Fehler 0
api TabsSetMovable:l, tabs:i, on:l
  fastcall ctl_Get,[tabs],CTL_TABS
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+TABS.movable],ecx
  mov    eax,1
.failed:
  ret
endp

; Stellt die Reiter links untereinander (on <> 0) statt oben nebeneinander. Alle sind so breit wie der breiteste, aber
; höchstens halb so breit wie die Fläche, längerer Text wird gekürzt. Die Seite steht rechts daneben in der vollen Höhe.
; Den nächsten Reiter wählen dann Pfeil auf und ab. Reicht die Höhe nicht, werden alle flacher. Es geht jederzeit, die
; sichtbare Seite bleibt dieselbe, ein Ereignis gibt es nicht.
; Ausgabe: 1, bei Fehler 0
api TabsSetVertical:l uses rbx rsi rdi, tabs:i, on:l
  fastcall ctl_Get,[tabs],CTL_TABS
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  mov    edi,TXT_CENTER+TXT_MIDDLE+TXT_ELLIPSIS
  mov    edx,TXT_LEFT+TXT_MIDDLE+TXT_ELLIPSIS
  cmp    [on],0
  setne  cl
  cmovne edi,edx
  cmp    ecx,[rbx+TABS.vertical]
  je     .done
  mov    [rbx+TABS.vertical],ecx
  mov    rsi,[rbx+WIDGET.next]
.next:
  test   rsi,rsi
  jz     .touch
  mov    rax,[rbx+OBJECT.handle]
  cmp    [rsi+WIDGET.group],rax
  jne    .step
  mov    [rsi+CONTROL.style],edi                 ; tab_Arrange setzt danach auch den Text neu
  cmp    [rsi+TABHEAD.moving],1                  ; down gilt für die andere Richtung
  jne    .step
  mov    [rsi+TABHEAD.moving],0
.step:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .next
.touch:
  fastcall scr_Touch,rbx
.done:
  mov    eax,1
.failed:
  ret
endp

; Meldet, wenn der Benutzer ein Kontextmenü für einen Reiter will (on <> 0): mit der rechten Maustaste, der Menütaste
; oder Umschalt+F10. Dann kommt #Event_Menu, und EventData() ist die Seite. MenuShow mit dieser Seite öffnet ein Menü
; unter ihrem Reiter. Der Rechtsklick wählt den Reiter nicht. Am Anfang ist es aus, dann bekommt das Fenster des
; Programms #WM_CONTEXTMENU.
; Ausgabe: 1, bei Fehler 0
api TabsEnableMenu:l, tabs:i, on:l
  fastcall ctl_Get,[tabs],CTL_TABS
  test   rax,rax
  jz     .failed
  xor    ecx,ecx
  cmp    [on],0
  setne  cl
  mov    [rax+TABS.menu],ecx
  mov    eax,1
.failed:
  ret
endp

; --- Seiten ---

; Sucht einen Reiter. Eingabe: index = Nummer ab 0, -1 = der letzte
; Ausgabe: rax = TABHEAD oder 0, zerstört: rcx, rdx, r8, r9
func tab_At, tabs:i, index:l
  mov    r8,[rcx+OBJECT.handle]
  mov    rcx,[rcx+WIDGET.next]
  xor    eax,eax
.next:
  test   rcx,rcx
  jz     .end
  cmp    [rcx+WIDGET.group],r8                   ; nur Reiter haben diese Nummer
  jne    .step
  mov    rax,rcx
  test   edx,edx
  jz     .done
  dec    edx
.step:
  mov    rcx,[rcx+WIDGET.next]
  jmp    .next
.end:                                            ; -1 zählt weiter abwärts und kommt nie bei 0 an
  xor    ecx,ecx
  test   edx,edx
  cmovns rax,rcx
.done:
  ret
endp

; Ausgabe: eax = Nummer der sichtbaren Seite ab 0 oder -1, zerstört: rcx, rdx
func tab_Index, tabs:i
  fastcall tab_IndexOf,[rcx+TABS.shown]
  ret
endp

; Übersetzt das Handle einer Seite. Ausgabe: rax = ihr TABHEAD, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func tab_GetHead, page:i
  fastcall ctl_Get,[page],CTL_PAGE
  test   rax,rax
  jz     .failed
  mov    rax,[rax+TABPAGE.head]
  test   rax,rax
  jnz    .failed
  fastcall core_Fail,AUI_ERROR_INVALID_HANDLE    ; beide verschwinden gerade
.failed:
  ret
endp

; Was in der Liste der View als Letztes zu einem Reiter gehört. Eingabe: head = TABHEAD, alles andere kommt so zurück
; Ausgabe: rax, zerstört: rcx, rdx
func tab_Tail, head:i
  mov    rax,rcx
  lea    rdx,[tab_head_class]
  cmp    [rcx+OBJECT.class],rdx
  jne    .done
  mov    rcx,[rcx+TABHEAD.close]
  test   rcx,rcx
  cmovnz rax,rcx
.done:
  ret
endp

; Der Reiter daneben. Eingabe: backwards = 1 der links, Ausgabe: rax = TABHEAD oder 0, zerstört: rdx, r8
func tab_Beside, head:i, backwards:l
  mov    rax,rcx
.next:
  mov    r8,[rax+WIDGET.next]
  test   edx,edx
  cmovnz r8,[rax+WIDGET.prev]
  mov    rax,r8
  test   rax,rax
  jz     .done
  mov    r8,[rax+WIDGET.group]
  cmp    r8,[rcx+WIDGET.group]
  jne    .next
.done:
  ret
endp

; Ausgabe: eax = Nummer eines Reiters ab 0, -1, wenn es keinen gibt. Eingabe: head = TABHEAD oder 0, zerstört: rcx, rdx
func tab_IndexOf, head:i
  mov    eax,-1
  test   rcx,rcx
  jz     .done
  mov    rdx,[rcx+WIDGET.group]
.next:
  inc    eax
.back:
  mov    rcx,[rcx+WIDGET.prev]
  test   rcx,rcx
  jz     .done
  cmp    [rcx+WIDGET.group],rdx
  je     .next
  jmp    .back
.done:
  ret
endp

; Zeigt die Seite mit dieser Nummer, begrenzt auf die vorhandenen. Zerstört: flüchtige Register
func tab_Select, tabs:i, index:l
  xor    eax,eax
  test   edx,edx
  cmovs  edx,eax
  fastcall tab_At,rcx,edx
  test   rax,rax
  jnz    .show
  fastcall tab_At,[tabs],-1
  test   rax,rax
  jz     .done
.show:
  fastcall tab_Show,[tabs],rax
  mov    rcx,[tabs]
  fastcall win_NoteFocus,[rcx+WIDGET.view],0
.done:
  ret
endp

; Zeigt die Seite eines Reiters und versteckt die alte. Hatte darin etwas den Fokus, bekommt ihn der
; Reiter: Von dort geht es mit Tab in die neue Seite. Danach fehlt noch win_NoteFocus.
; Ausgabe: eax = 1, wenn sich etwas geändert hat, zerstört: flüchtige Register
func tab_Show uses rbx rsi rdi, tabs:i, head:i
  mov    rbx,[tabs]
  mov    rsi,[head]
  mov    rdi,[rbx+TABS.shown]
  cmp    rsi,rdi
  je     .same
  mov    [rbx+TABS.shown],rsi
  fastcall ctl_SetValue,rsi,1                    ; schaltet den alten aus
  mov    rcx,[rsi+TABHEAD.page]
  fastcall wgt_Allow,rcx,WGT_VISIBLE,1
  test   rdi,rdi
  jz     .shown
  mov    rdi,[rdi+TABHEAD.page]
  test   rdi,rdi
  jz     .shown
  mov    rax,[rbx+WIDGET.view]
  fastcall scr_Contains,rdi,[rax+VIEW.focus]
  test   eax,eax
  jz     .hide
  mov    eax,[rsi+WIDGET.flags]
  and    eax,WGT_TABMASK
  cmp    eax,WGT_TABSTOP
  jne    .hide                                   ; gesperrt: dann sucht win_Forget
  fastcall win_SetFocus,[rbx+WIDGET.view],rsi
.hide:
  fastcall wgt_Allow,rdi,WGT_VISIBLE,0
.shown:
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Der Benutzer hat einen Reiter gewählt. Zerstört: flüchtige Register
func tab_Take uses rbx, head:i
  mov    rdx,[head]
  mov    rbx,[rdx+WIDGET.area]
  test   rbx,rbx
  jz     .done
  fastcall tab_Show,rbx,rdx
  test   eax,eax
  jz     .done
  fastcall win_NoteFocus,[rbx+WIDGET.view],1
  fastcall wgt_Post,rbx,AUI_EVENT_CHANGE
.done:
  ret
endp

; Sucht die Reiter, in denen ein Control liegt, die innersten zuerst.
; Eingabe: widget = Control oder 0, Ausgabe: rax = TABS oder 0, zerstört: rcx, rdx
func tab_Around, widget:i
  mov    rax,rcx
  lea    rdx,[tab_class]
.next:
  test   rax,rax
  jz     .done
  cmp    [rax+OBJECT.class],rdx
  je     .done
  mov    rax,[rax+WIDGET.area]
  jmp    .next
.done:
  ret
endp

; Strg+Tab und Strg+Bild: wechselt zur nächsten oder vorigen Seite, am Ende geht es vorn weiter.
; Ausgabe: eax = 1, wenn der Fokus in Reitern liegt, sonst 0, zerstört: flüchtige Register
func tab_Turn uses rbx rsi, view:i, backwards:l
  mov    rbx,[view]
  fastcall tab_Around,[rbx+VIEW.focus]
  test   rax,rax
  jz     .none
  mov    rcx,[rax+TABS.shown]
  test   rcx,rcx
  jz     .none
  mov    rsi,rcx
  fastcall opt_Neighbour,rcx,[backwards]
  cmp    rax,rsi
  je     .used
  mov    rsi,rax
  fastcall win_SetFocus,rbx,rsi
  fastcall scr_Reveal,rsi
  fastcall tab_Take,rsi
.used:
  mov    eax,1
  ret
.none:
  xor    eax,eax
  ret
endp

; Eine Seite wird freigegeben, ihr Reiter mit ihr. War sie zu sehen, erscheint die nächste, sonst die
; vorige. Zerstört: flüchtige Register
func tab_PageFree uses rbx rsi rdi, page:i
  mov    rcx,[page]
  mov    rsi,[rcx+TABPAGE.head]
  test   rsi,rsi
  jz     .done
  mov    rbx,[rsi+WIDGET.area]
  test   rbx,rbx
  jz     .done
  cmp    [rbx+OBJECT.handle],0                   ; dann gibt scr_Free gleich alles frei
  je     .done
  cmp    [rbx+TABS.shown],rsi
  jne    .free
  fastcall tab_Beside,rsi,0
  mov    rdi,rax
  test   rax,rax
  jnz    .found
  fastcall tab_Beside,rsi,1
  mov    rdi,rax
  test   rax,rax
  jz     .last
.found:
  fastcall tab_Show,rbx,rdi
  mov    rcx,[rbx+WIDGET.view]
  cmp    [rcx+VIEW.focus],rsi
  jne    .free
  mov    eax,[rdi+WIDGET.flags]
  and    eax,WGT_TABMASK
  cmp    eax,WGT_TABSTOP
  jne    .free
  fastcall win_SetFocus,[rbx+WIDGET.view],rdi
  jmp    .free
.last:
  mov    [rbx+TABS.shown],0
.free:
  fastcall win_NoteFocus,[rbx+WIDGET.view],0     ; auch tab_Show kann ihn bewegt haben
  mov    rcx,[page]
  mov    [rcx+TABPAGE.head],0
  mov    [rsi+TABHEAD.page],0
  fastcall obj_Free,[rsi+OBJECT.handle]
.done:
  ret
endp

; Ein Reiter wird freigegeben, sein Kreuz mit ihm. Seine Seite steht danach kurz ohne ihn da, siehe ctl_HeadOf.
; Zerstört: flüchtige Register
func tab_HeadFree uses rbx, head:i
  mov    rbx,rcx
  mov    rax,[rbx+TABHEAD.close]
  test   rax,rax
  jz     .no_close
  fastcall obj_Free,[rax+OBJECT.handle]          ; 0, wenn es gerade selbst verschwindet
.no_close:
  mov    rcx,rbx
  mov    rax,[rcx+WIDGET.area]
  test   rax,rax
  jz     .no_tabs
  cmp    [rax+TABS.shown],rcx
  jne    .no_tabs
  mov    [rax+TABS.shown],0
.no_tabs:
  mov    rcx,[rcx+TABHEAD.page]
  test   rcx,rcx
  jz     .done
  mov    [rcx+TABPAGE.head],0
.done:
  ret
endp

; --- Schließen ---

; Gibt einem Reiter ein Kreuz oder nimmt es ihm.
; Ausgabe: eax = 1, bei Fehler 0 mit Fehlercode, zerstört: flüchtige Register
func tab_SetClosable uses rbx rsi, head:i, on:l
  mov    rbx,[head]
  mov    rsi,[rbx+TABHEAD.close]
  xor    eax,eax
  test   rsi,rsi
  setnz  al
  cmp    eax,[on]
  je     .done
  test   rsi,rsi
  jz     .create
  fastcall obj_Free,[rsi+OBJECT.handle]          ; tab_CloseFree meldet es hier ab
  jmp    .done
.create:
  fastcall ctl_CreateIn,addr tab_close_class,[rbx+WIDGET.view],[rbx+WIDGET.area],0,0,0,0,0,0
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rax
  mov    rsi,rax
  mov    [rsi+TABCLOSE.head],rbx
  mov    [rbx+TABHEAD.close],rsi
  fastcall wgt_MoveBehind,rsi,rbx
  test   [rbx+WIDGET.flags],WGT_ENABLED
  jnz    .touch
  fastcall wgt_Allow,rsi,WGT_ENABLED,0
.touch:
  fastcall scr_Touch,[rbx+WIDGET.area]
.done:
  mov    eax,1
.failed:
  ret
endp

; Das Kreuz eines Reiters wird freigegeben. Zerstört: flüchtige Register
func tab_CloseFree, close:i
  mov    rax,[rcx+TABCLOSE.head]
  test   rax,rax
  jz     .done
  mov    [rax+TABHEAD.close],0
  mov    [rcx+TABCLOSE.head],0
  fastcall scr_Touch,[rax+WIDGET.area]
.done:
  ret
endp

; Platz, den das Kreuz der Beschriftung nimmt. Ausgabe: eax = Pixel, zerstört: flüchtige Register
func tab_CloseRoom, control:i
  xor    eax,eax
  mov    rdx,[rcx+OBJECT.class]
  test   [rdx+CTLCLASS.caps],CTL_HEAD
  jz     .done
  mov    rdx,[rcx+TABHEAD.close]
  test   rdx,rdx
  jz     .done
  cmp    [rdx+WIDGET.width],0                    ; der Reiter ist zu schmal dafür
  je     .done
  fastcall ctl_Px,rcx,TAB_ROOM
.done:
  ret
endp

; Gehört ein Control zu einem Reiter, der sich schließen lässt? Eingabe: widget = Control oder 0
; Ausgabe: rax = TABHEAD oder 0, zerstört: rcx, rdx
func tab_Closable, widget:i
  xor    eax,eax
  test   rcx,rcx
  jz     .done
  lea    rdx,[tab_close_class]
  cmp    [rcx+OBJECT.class],rdx
  jne    .head
  mov    rcx,[rcx+TABCLOSE.head]
  test   rcx,rcx
  jz     .done
.head:
  lea    rdx,[tab_head_class]
  cmp    [rcx+OBJECT.class],rdx
  jne    .done
  cmp    [rcx+TABHEAD.close],0
  cmovne rax,rcx
.done:
  ret
endp

; Der Benutzer will eine Seite schließen: Entscheiden muss das Programm. Eingabe: head = TABHEAD oder 0
; Zerstört: flüchtige Register
func tab_AskClose, head:i
  test   rcx,rcx
  jz     .done
  mov    rcx,[rcx+TABHEAD.page]
  test   rcx,rcx
  jz     .done
  fastcall wgt_Post,rcx,AUI_EVENT_CLOSE
.done:
  ret
endp

; Der Benutzer will ein Kontextmenü für einen Reiter. Solange eine Maustaste etwas festhält, also auch beim Ziehen,
; geschieht nichts. Eingabe: head = TABHEAD oder 0
; Ausgabe: eax = 0: nicht gewünscht, dann bekommt das Programm WM_CONTEXTMENU, sonst 1; zerstört: flüchtige Register
func tab_AskMenu, head:i
  test   rcx,rcx
  jz     .unused
  mov    rax,[rcx+WIDGET.area]
  test   rax,rax
  jz     .unused
  cmp    [rax+TABS.menu],0
  je     .unused
  mov    rax,[rcx+WIDGET.view]
  cmp    [rax+VIEW.capture],0
  jne    .used
  mov    rcx,[rcx+TABHEAD.page]
  test   rcx,rcx
  jz     .used
  fastcall wgt_Post,rcx,AUI_EVENT_MENU
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

; Strg+F4: schließt die Seite, in der der Fokus steht. Geht das bei ihr nicht, die Seite darum herum.
; Eingabe: ask = 0: nur nachsehen, Ausgabe: eax = 1, wenn es eine solche Seite gibt, sonst 0
; Zerstört: flüchtige Register
func tab_CloseAround uses rbx, view:i, ask:l
  mov    rax,[rcx+VIEW.focus]
.next:
  fastcall tab_Around,rax
  test   rax,rax
  jz     .none
  mov    rbx,rax
  mov    rcx,[rbx+TABS.shown]
  test   rcx,rcx
  jz     .outer
  test   [rcx+WIDGET.flags],WGT_ENABLED
  jz     .outer
  cmp    [rcx+TABHEAD.close],0
  jne    .found
.outer:
  mov    rax,[rbx+WIDGET.area]
  jmp    .next
.found:
  cmp    [ask],0
  je     .used
  fastcall tab_AskClose,rcx
.used:
  mov    eax,1
.none:
  ret
endp

; --- Verschieben ---

; Setzt einen Reiter an eine andere Stelle. Eingabe: index = seine Nummer danach, begrenzt auf die vorhandenen
; Ausgabe: eax = 1, wenn er vorher woanders stand, sonst 0, zerstört: flüchtige Register
func tab_MoveTo uses rbx rsi rdi, head:i, index:l
  mov    rsi,[head]
  mov    rbx,[rsi+WIDGET.area]
  xor    edi,edi
  test   edx,edx
  cmovns edi,edx
  fastcall tab_IndexOf,rsi
  cmp    edi,eax
  je     .same
  jg     .later
  mov    rax,rbx                                 ; ganz nach vorn: hinter TABS selbst
  test   edi,edi
  jz     .place
  dec    edi
  fastcall tab_At,rbx,edi
  jmp    .place
.later:
  fastcall tab_At,rbx,edi
  test   rax,rax
  jnz    .place
  fastcall tab_At,rbx,-1
.place:
  cmp    rax,rsi
  je     .same
  fastcall tab_Tail,rax
  fastcall wgt_MoveBehind,rsi,rax
  mov    rcx,[rsi+TABHEAD.close]
  test   rcx,rcx
  jz     .moved
  fastcall wgt_MoveBehind,rcx,rsi
.moved:
  fastcall scr_Touch,rbx
  fastcall acc_NoteChildren,rsi
  mov    eax,1
  ret
.same:
  xor    eax,eax
  ret
endp

; Der Benutzer verschiebt einen Reiter mit der Tastatur um eine Stelle. Am Ende bleibt er stehen.
; Zerstört: flüchtige Register
func tab_Shift uses rbx, head:i, backwards:l
  mov    rbx,[head]
  fastcall tab_IndexOf,rbx
  inc    eax
  mov    ecx,[backwards]
  add    ecx,ecx
  sub    eax,ecx
  js     .done
  fastcall tab_MoveTo,rbx,eax
  test   eax,eax
  jz     .done
  fastcall wgt_Post,[rbx+TABHEAD.page],AUI_EVENT_MOVE
.done:
  ret
endp

; Strg+Umschalt+Bild auf und ab: verschiebt die Seite, in der der Fokus steht.
; Ausgabe: eax = 1, wenn sich die Reiter verschieben lassen, sonst 0, zerstört: flüchtige Register
func tab_ShiftAround, view:i, backwards:l
  fastcall tab_Around,[rcx+VIEW.focus]
  test   rax,rax
  jz     .done
  mov    rcx,[rax+TABS.shown]
  cmp    [rax+TABS.movable],0
  mov    eax,0
  je     .done
  test   rcx,rcx
  jz     .done
  test   [rcx+WIDGET.flags],WGT_ENABLED
  jz     .used
  fastcall tab_Shift,rcx,[backwards]
.used:
  mov    eax,1
.done:
  ret
endp

; Der Benutzer zieht einen Reiter: Er tauscht den Platz mit dem Nachbarn, sobald die Maus über dessen Mitte ist.
; Eingabe: at = Stelle der Maus in Pixeln der View: x, bei Reitern links y, zerstört: flüchtige Register
func tab_Drag uses rbx rsi rdi r12, head:i, at:l
  mov    rbx,[head]
  mov    esi,[at]
  cmp    [rbx+TABHEAD.moving],0
  je     .done
  mov    rax,[rbx+WIDGET.area]
  cmp    [rax+TABS.movable],0
  je     .done
  mov    r12d,[rax+TABS.vertical]                ; r12 = 0 vergleicht left und right, 1 top und bottom
  cmp    [rbx+TABHEAD.moving],1
  jne    .swap
  lea    ecx,[r12+SM_CXDRAG]                     ; dahinter kommt SM_CYDRAG
  invoke GetSystemMetrics,ecx
  mov    ecx,esi
  sub    ecx,[rbx+TABHEAD.down]
  mov    edx,ecx
  neg    edx
  cmovns ecx,edx
  cmp    ecx,eax
  jb     .done                                   ; vielleicht wird es nur ein Klick
  mov    [rbx+TABHEAD.moving],2
.swap:
  fastcall scr_Settle,[rbx+WIDGET.view]
  xor    edi,edi                                 ; zuerst nach vorn
  inc    edi
  fastcall tab_Beside,rbx,edi
  test   rax,rax
  jz     .right
  mov    ecx,[rax+r12*4+WIDGET.rect.left]
  add    ecx,[rax+r12*4+WIDGET.rect.right]
  lea    edx,[rsi*2]
  cmp    edx,ecx
  jl     .move
.right:
  dec    edi
  fastcall tab_Beside,rbx,edi
  test   rax,rax
  jz     .done
  mov    ecx,[rax+r12*4+WIDGET.rect.left]
  add    ecx,[rax+r12*4+WIDGET.rect.right]
  lea    edx,[rsi*2]
  cmp    edx,ecx
  jl     .done
.move:
  fastcall tab_IndexOf,rbx
  inc    eax
  sub    eax,edi
  sub    eax,edi
  fastcall tab_MoveTo,rbx,eax
  test   eax,eax
  jnz    .swap
.done:
  ret
endp

; Das Ziehen ist zu Ende. Eingabe: keep = 0 setzt den Reiter zurück an seinen Platz, 1 meldet den neuen
; Zerstört: flüchtige Register
func tab_Drop uses rbx, head:i, keep:l
  mov    rbx,[head]
  xor    eax,eax
  xchg   eax,[rbx+TABHEAD.moving]
  cmp    eax,2
  jne    .done
  cmp    [rbx+OBJECT.handle],0                   ; er oder alle Reiter verschwinden gerade
  je     .done
  mov    rax,[rbx+WIDGET.area]
  test   rax,rax
  jz     .done
  cmp    [rax+OBJECT.handle],0
  je     .done
  cmp    [keep],0
  jne    .keep
  fastcall tab_MoveTo,rbx,[rbx+TABHEAD.origin]
  ret
.keep:
  fastcall tab_IndexOf,rbx
  cmp    eax,[rbx+TABHEAD.origin]
  je     .done
  fastcall wgt_Post,[rbx+TABHEAD.page],AUI_EVENT_MOVE
.done:
  ret
endp

; --- Anordnen, von scr_Settle aufgerufen ---

; Legt die Reiter nebeneinander, so breit wie ihr Text. Reicht der Platz nicht, werden alle im selben
; Verhältnis schmaler und kürzen ihn. Darunter kommen die Seiten. Reiter links ordnet tab_ArrangeSide an.
; Zerstört: flüchtige Register
func tab_Arrange uses rbx rsi rdi r12 r13, tabs:i
  mov    rbx,[tabs]
  xor    r12d,r12d                               ; r12 = Breite aller Reiter
  xor    r13d,r13d                               ; r13 = Breite des breitesten, edi = ihre Zahl
  xor    edi,edi
  mov    rsi,[rbx+WIDGET.next]
.measure:
  test   rsi,rsi
  jz     .measured
  mov    rax,[rbx+OBJECT.handle]
  cmp    [rsi+WIDGET.group],rax
  jne    .measure_next
  fastcall ctl_TextWidth,[rsi+WIDGET.view],[rsi+CONTROL.text]
  add    eax,2*TAB_SIDE
  lea    ecx,[rax+TAB_ROOM]
  cmp    [rsi+TABHEAD.close],0
  cmovne eax,ecx
  mov    [rsi+CONTROL.grab],eax                  ; dieses Feld braucht sonst nur der Slider
  add    r12,rax
  cmp    r13d,eax
  cmovl  r13d,eax
  inc    edi
.measure_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .measure

.measured:
  cmp    [rbx+TABS.vertical],0
  je     .above
  fastcall tab_ArrangeSide,rbx,r13d,edi
  jmp    .done
.above:
  xor    r13d,r13d                               ; r13 = Breite bis hierher, edi = linke Kante
  xor    edi,edi
  mov    rsi,[rbx+WIDGET.next]
.place:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],rbx
  jne    .place_next
  mov    rax,[rbx+OBJECT.handle]
  cmp    [rsi+WIDGET.group],rax
  jne    .page
  mov    eax,[rsi+CONTROL.grab]
  add    r13,rax
  mov    rax,r13
  mov    ecx,[rbx+WIDGET.width]
  cmp    r12,rcx
  jbe    .fits
  mul    rcx
  div    r12
.fits:
  mov    r9d,eax
  sub    r9d,edi
  mov    r10d,edi
  mov    edi,eax
  mov    [tabs],r10
  fastcall tab_PlaceClose,rsi,edi,r9d,0,TAB_STRIP
  mov    r10,[tabs]
  mov    r9d,edi
  sub    r9d,r10d
  fastcall wgt_Resize,rsi,r10d,0,r9d,TAB_STRIP
  jmp    .place_next
.page:
  lea    rax,[tab_page_class]                    ; auch die Leisten der Seiten liegen hier
  cmp    [rsi+OBJECT.class],rax
  jne    .place_next
  mov    r10d,[rbx+WIDGET.height]
  sub    r10d,TAB_STRIP
  fastcall wgt_Resize,rsi,0,TAB_STRIP,[rbx+WIDGET.width],r10d
.place_next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .place
.done:
  fastcall wgt_Invalidate,rbx
  ret
endp

; Legt die Reiter links untereinander, alle gleich breit und rechts daneben die Seiten. Reicht die Höhe nicht, teilen
; sie sich die Fläche. Eingabe: widest = Breite des breitesten, count = Zahl der Reiter, zerstört: flüchtige Register
func tab_ArrangeSide uses rbx rsi rdi r12 r13 r14, tabs:i, widest:l, count:l
  locals
    .height dd ?
  endl
  mov    rbx,[tabs]
  mov    r12d,[widest]                           ; r12 = Breite des Streifens
  mov    eax,[rbx+WIDGET.width]
  sar    eax,1
  cmp    r12d,eax
  cmovg  r12d,eax
  mov    r13d,[count]
  xor    edi,edi                                 ; edi = Reiter bis hierher, r14 = obere Kante
  xor    r14d,r14d
  mov    rsi,[rbx+WIDGET.next]
.place:
  test   rsi,rsi
  jz     .done
  cmp    [rsi+WIDGET.area],rbx
  jne    .next
  mov    rax,[rbx+OBJECT.handle]
  cmp    [rsi+WIDGET.group],rax
  jne    .page
  inc    edi
  mov    eax,edi
  imul   eax,TAB_STRIP
  mov    ecx,r13d
  imul   ecx,TAB_STRIP
  mov    r8d,[rbx+WIDGET.height]
  cmp    ecx,r8d
  jle    .fits
  mov    eax,edi
  mul    r8
  div    r13
.fits:
  sub    eax,r14d
  mov    [.height],eax
  fastcall tab_PlaceClose,rsi,r12d,r12d,r14d,[.height]
  fastcall wgt_Resize,rsi,0,r14d,r12d,[.height]
  add    r14d,[.height]
  jmp    .next
.page:
  lea    rax,[tab_page_class]                    ; auch die Leisten der Seiten liegen hier
  cmp    [rsi+OBJECT.class],rax
  jne    .next
  mov    r9d,[rbx+WIDGET.width]
  sub    r9d,r12d
  fastcall wgt_Resize,rsi,r12d,0,r9d,[rbx+WIDGET.height]
.next:
  mov    rsi,[rsi+WIDGET.next]
  jmp    .place
.done:
  ret
endp

; Setzt das Kreuz eines Reiters an seinen rechten Rand. Ist der zu schmal oder zu flach dafür, verschwindet es, schließen
; lässt sich die Seite trotzdem. Eingabe: right = rechte Kante des Reiters, width, top und height = seine Breite, obere
; Kante und Höhe, zerstört: flüchtige Register
func tab_PlaceClose, head:i, right:l, width:l, top:l, height:l
  mov    rcx,[rcx+TABHEAD.close]
  test   rcx,rcx
  jz     .done
  sub    edx,TAB_SIDE/2+TAB_CLOSE
  mov    r10d,TAB_CLOSE
  xor    eax,eax
  cmp    r8d,2*TAB_SIDE+TAB_CLOSE
  cmovl  r10d,eax
  mov    r8d,[height]
  sub    r8d,TAB_CLOSE
  cmovl  r10d,eax
  sar    r8d,1
  add    r8d,[top]
  fastcall wgt_Resize,rcx,edx,r8d,r10d,r10d
.done:
  ret
endp

; --- Eingaben und Zeichnen ---

; Ein Reiter reagiert schon auf das Drücken. Links und rechts wählen den nächsten, stehen sie links, auf und ab. Pos1 und Ende den
; ersten und letzten. Mit Strg und Umschalt verschieben die Pfeile ihn, Entf schließt ihn, wenn das erlaubt ist
func tab_HeadEvent uses rbx rsi, head:i, event:l, a:i, b:i
  mov    rbx,[head]
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .take
  cmp    eax,WGT_ON_MOVE
  je     .drag
  cmp    eax,WGT_ON_UP
  je     .up
  cmp    eax,WGT_ON_CANCEL
  je     .cancel
  cmp    eax,WGT_ON_STATE
  je     .state
  cmp    eax,WGT_ON_MENU
  je     .menu
  cmp    eax,WGT_ON_MENUKEY
  je     .menu
  cmp    eax,WGT_ON_KEYDOWN
  jne    .option
  mov    rax,[a]
  cmp    rax,VK_ESCAPE
  je     .escape
  cmp    rax,VK_DELETE
  je     .delete
  xor    esi,esi
  mov    rcx,[rbx+WIDGET.area]
  cmp    [rcx+TABS.vertical],0
  jne    .beside
  cmp    rax,VK_RIGHT
  je     .shift
  inc    esi
  cmp    rax,VK_LEFT
  je     .shift
  cmp    rax,VK_UP                               ; damit scrollt, worin die Reiter liegen
  je     .unused
  cmp    rax,VK_DOWN
  je     .unused
  jmp    .ends
.beside:
  cmp    rax,VK_DOWN
  je     .shift
  inc    esi
  cmp    rax,VK_UP
  je     .shift
  cmp    rax,VK_LEFT
  je     .unused
  cmp    rax,VK_RIGHT
  je     .unused
.ends:
  xor    esi,esi                                 ; Pos1: der nächste hinter dem letzten
  cmp    rax,VK_HOME
  je     .edge
  inc    esi
  cmp    rax,VK_END
  je     .edge
.option:
  fastcall opt_Event,rbx,[event],[a],[b]
  ret
.edge:
  mov    rcx,[rbx+WIDGET.area]
  mov    edx,-1
  test   esi,esi
  jz     .from
  xor    edx,edx
.from:
  fastcall tab_At,rcx,edx
  fastcall opt_Neighbour,rax,esi                 ; dieser Reiter ist bedienbar, also gibt es immer einen
  mov    rsi,rax
  cmp    rax,rbx
  je     .used
  fastcall win_SetFocus,[rbx+WIDGET.view],rsi
  fastcall scr_Reveal,rsi
  fastcall tab_Take,rsi
  jmp    .used
.shift:
  mov    rax,[rbx+WIDGET.area]
  cmp    [rax+TABS.movable],0
  je     .option
  invoke GetKeyState,VK_CONTROL
  test   ax,ax
  jns    .option
  invoke GetKeyState,VK_SHIFT
  test   ax,ax
  jns    .option
  fastcall tab_Shift,rbx,esi
  jmp    .used
.delete:
  cmp    [rbx+TABHEAD.close],0
  je     .option
  bt     dword [b],30                            ; gehalten, sonst schlösse sie eine Seite nach der anderen
  jc     .used
  fastcall tab_AskClose,rbx
  jmp    .used
.escape:
  cmp    [rbx+TABHEAD.moving],2
  jne    .option
  fastcall tab_Drop,rbx,0
  jmp    .used
.state:                                          ; das Kreuz ist gesperrt, wenn der Reiter es ist
  test   [a],WGT_ENABLED
  jz     .option
  mov    rcx,[rbx+TABHEAD.close]
  test   rcx,rcx
  jz     .option
  xor    r8d,r8d
  test   [rbx+WIDGET.flags],WGT_ENABLED
  setnz  r8b
  fastcall wgt_Allow,rcx,WGT_ENABLED,r8d
  jmp    .option
.menu:
  fastcall tab_AskMenu,rbx
  ret
.drag:
  mov    edx,dword [a]
  mov    rcx,[rbx+WIDGET.area]
  cmp    [rcx+TABS.vertical],0
  cmovne edx,dword [b]
  fastcall tab_Drag,rbx,edx
  jmp    .used
.up:
  fastcall tab_Drop,rbx,1
  jmp    .option
.cancel:
  fastcall tab_Drop,rbx,0
  jmp    .option
.take:
  fastcall tab_Take,rbx
  mov    eax,dword [a]
  mov    rcx,[rbx+WIDGET.area]
  cmp    [rcx+TABS.vertical],0
  cmovne eax,dword [b]
  mov    [rbx+TABHEAD.down],eax
  fastcall tab_IndexOf,rbx
  mov    [rbx+TABHEAD.origin],eax
  mov    [rbx+TABHEAD.moving],1
.used:
  mov    eax,1
  ret
.unused:
  xor    eax,eax
  ret
endp

func tab_HeadDraw uses rbx rsi rdi r12 r13, head:i, canvas:i
  mov    rbx,[head]
  mov    rax,[rbx+WIDGET.area]
  mov    r13d,[rax+TABS.vertical]
  mov    edi,[rbx+WIDGET.rect.right]
  sub    edi,[rbx+WIDGET.rect.left]
  fastcall fad_Over,rbx
  mov    r12d,eax
  fastcall fad_Level,rbx                         ; der gewählte hebt sich schon ab
  mov    ecx,FAD_FULL
  sub    ecx,eax
  imul   r12d,ecx
  shr    r12d,FAD_BITS
  jz     .no_hover
  fastcall ctl_Px,rbx,TAB_LINE
  mov    esi,eax
  mov    r10d,[rbx+WIDGET.rect.bottom]
  sub    r10d,[rbx+WIDGET.rect.top]
  test   r13d,r13d
  jnz    .hover_side
  sub    r10d,esi
  jmp    .hover
.hover_side:
  sub    edi,esi                                 ; der Strich steht rechts
.hover:
  mov    [head],r10
  fastcall fad_Alpha,[ctl_colors_row+CTL_HOVER*4],r12d
  mov    r10d,eax
  fastcall ctl_Fill,rbx,[canvas],[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],edi,dword [head],4,r10d
.no_hover:
  mov    rcx,rbx
  fastcall fad_Level,rcx
  test   eax,eax
  jz     .text
  mov    [head],rax
  fastcall ctl_Px,rbx,TAB_LINE
  mov    esi,eax
  mov    edi,[rbx+WIDGET.rect.right]             ; edi = Länge der Kante, an der er steht
  sub    edi,[rbx+WIDGET.rect.left]
  test   r13d,r13d
  jz     .edge
  mov    edi,[rbx+WIDGET.rect.bottom]
  sub    edi,[rbx+WIDGET.rect.top]
.edge:
  fastcall ctl_Px,rbx,TAB_SIDE/2
  test   r13d,r13d
  jz     .inset
  mov    ecx,edi                                 ; in einem flachen Reiter bliebe vom Strich sonst nichts übrig
  shr    ecx,2
  cmp    eax,ecx
  cmovg  eax,ecx
.inset:
  mov    r12d,eax
  sub    edi,eax
  sub    edi,eax
  jle    .text
  mov    eax,edi                                 ; mitten im Übergang ist der Strich noch nicht so breit
  imul   rax,[head]
  shr    rax,FAD_BITS
  sub    edi,eax
  shr    edi,1
  add    r12d,edi
  mov    edi,eax
  test   r13d,r13d
  jnz    .side
  mov    r9d,[rbx+WIDGET.rect.bottom]
  sub    r9d,esi
  add    r12d,[rbx+WIDGET.rect.left]
  fastcall ctl_Shape,rbx,[canvas],r12d,r9d,edi,esi,1,0,addr ctl_colors_accent
  jmp    .text
.side:
  mov    r8d,[rbx+WIDGET.rect.right]
  sub    r8d,esi
  add    r12d,[rbx+WIDGET.rect.top]
  fastcall ctl_Shape,rbx,[canvas],r8d,r12d,esi,edi,1,0,addr ctl_colors_accent
.text:
  fastcall ctl_DrawText,rbx,[canvas]
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

; Das Kreuz eines Reiters verhält sich wie ein Button. Steht die Maus darauf, steht sie auch über dem Reiter
func tab_CloseEvent uses rbx, close:i, event:l, a:i, b:i
  mov    rbx,[close]
  cmp    [event],WGT_ON_MENU
  je     .menu
  cmp    [event],WGT_ON_STATE
  jne    .press
  test   [a],WGT_HOVER
  jz     .press
  mov    rcx,[rbx+TABCLOSE.head]
  test   rcx,rcx
  jz     .press
  xor    r8d,r8d
  test   [rbx+WIDGET.flags],WGT_HOVER
  setnz  r8b
  fastcall wgt_SetState,rcx,WGT_HOVER,r8d
.press:
  fastcall ctl_PressEvent,rbx,[event],[a],[b]
  ret
.menu:
  fastcall tab_AskMenu,[rbx+TABCLOSE.head]
  ret
endp

func tab_CloseDraw uses rbx rsi, close:i, canvas:i
  locals
    .colors rd 4
  endl
  mov    rbx,[close]
  mov    eax,[ctl_colors_item+CTL_PRESSED*4]     ; hebt sich auch vom Reiter unter der Maus ab
  mov    [.colors+CTL_HOVER*4],eax
  and    eax,0FFFFFFh                            ; ganz durchsichtig
  mov    [.colors+CTL_NORMAL*4],eax
  mov    [.colors+CTL_DISABLED*4],eax
  mov    eax,[ctl_colors_accent+CTL_PRESSED*4]
  mov    [.colors+CTL_PRESSED*4],eax
  fastcall ctl_Color,rbx,addr .colors
  test   eax,0FF000000h
  jz     .cross
  mov    esi,eax
  fastcall ctl_Px,rbx,4
  fastcall ctl_Frame,rbx,[canvas],eax,GFX_FILL,esi
.cross:
  fastcall ctl_Cross,[rbx+WIDGET.view]
  test   rax,rax
  jz     .done
  mov    rsi,rax
  mov    eax,[ctl_colors_text]
  mov    [.colors+CTL_NORMAL*4],eax
  mov    eax,[ctl_colors_item_text+CTL_PRESSED*4]
  mov    [.colors+CTL_HOVER*4],eax
  mov    eax,[ctl_colors_on_accent+CTL_PRESSED*4]
  mov    [.colors+CTL_PRESSED*4],eax
  mov    eax,[ctl_colors_text+CTL_DISABLED*4]
  mov    [.colors+CTL_DISABLED*4],eax
  fastcall ctl_Color,rbx,addr .colors
  mov    r10d,eax
  fastcall txt_Draw,[canvas],rsi,[rbx+WIDGET.rect.left],[rbx+WIDGET.rect.top],r10d
.done:
  ret
endp

; Die Linie unter den Reitern oder rechts daneben
func tab_Draw uses rbx rsi, tabs:i, canvas:i
  mov    rbx,[tabs]
  fastcall ctl_Px,rbx,1
  mov    esi,eax
  cmp    [rbx+TABS.vertical],0
  jne    .side
  fastcall ctl_Px,rbx,TAB_STRIP
  add    eax,[rbx+WIDGET.rect.top]
  sub    eax,esi
  mov    r10d,[rbx+WIDGET.rect.right]
  sub    r10d,[rbx+WIDGET.rect.left]
  mov    r11d,eax
  fastcall ctl_Fill,rbx,[canvas],[rbx+WIDGET.rect.left],r11d,r10d,esi,0,[ctl_colors_line]
  ret
.side:
  mov    rax,[rbx+TABS.shown]                    ; alle Reiter enden an derselben Kante
  test   rax,rax
  jz     .done
  mov    r8d,[rax+WIDGET.rect.right]
  sub    r8d,esi
  mov    r10d,[rbx+WIDGET.rect.bottom]
  sub    r10d,[rbx+WIDGET.rect.top]
  fastcall ctl_Fill,rbx,[canvas],r8d,[rbx+WIDGET.rect.top],esi,r10d,0,[ctl_colors_line]
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

tab_class      CTLCLASS <<wgt_Destroy>,tab_Draw,scr_Event,ctl_Free,0>,CTL_SHOW+CTL_VALUE+CTL_TABS+CTL_AREA,\
                        WGT_PASSIVE,0,0,sizeof.TABS,UIA_TabControlTypeId,ACC_SELECTION
tab_head_class CTLCLASS <<wgt_Destroy>,tab_HeadDraw,tab_HeadEvent,ctl_Free,0>,CTL_STATE+CTL_TEXT+CTL_VALUE+CTL_HEAD+CTL_FADE+CTL_GLIDE,\
                        WGT_FOCUSABLE,TAB_SIDE/2,TAB_SIDE/2,sizeof.TABHEAD,UIA_TabItemControlTypeId,ACC_SELECTITEM
tab_close_class CTLCLASS <<wgt_Destroy>,tab_CloseDraw,tab_CloseEvent,ctl_Free,0>,CTL_CLOSE+CTL_FADE,\
                        0,0,0,sizeof.TABCLOSE,UIA_ButtonControlTypeId,ACC_INVOKE
tab_page_class CTLCLASS <<wgt_Destroy>,scr_Draw,scr_Event,ctl_Free,0>,CTL_VALUE+CTL_SCROLL+CTL_PAGE+CTL_AREA,\
                        WGT_PASSIVE+WGT_FOCUSABLE,0,0,sizeof.TABPAGE,UIA_PaneControlTypeId,ACC_SCROLL
}
