; widget/combo.inc - ComboBox: zeigt einen gewählten Eintrag und klappt die übrigen auf
;
; Sie ist eine LIST ohne Leiste, die Einträge verwaltet list.inc. Aufgeklappt zeigt sie eine zweite LIST
; in einem eigenen Fenster, siehe popup.inc. Deren model ist die ComboBox, deren Wert nur die Markierung.
; Gültig wird sie mit einem Klick, der Eingabetaste oder Tab.

CMB_ROWS  = 8                                    ; so viele Zeilen klappen höchstens auf
CMB_INSET = 10                                   ; Abstand des Texts links
CMB_ARROW = 32                                   ; Platz für den Pfeil rechts

; Auswahl aus einer Liste, die erst beim Anklicken aufklappt. Einträge bekommt sie mit ListAdd() und den
; anderen Funktionen für Listen. ControlSetValue und ControlGetValue sind die Nummer des gewählten
; Eintrags, -1 = keiner; ControlGetText liefert seinen Text. Meldet AUI::#Event_Change. Hat sie den Fokus, wählt auch
; das Mausrad über ihr den nächsten oder vorigen Eintrag.
; Ausgabe: Handle, bei Fehler 0
api ComboCreate:i uses rbx, view:i, x:l, y:l, width:l, height:l
  fastcall ctl_Create,addr cmb_class,[view],[x],[y],[width],[height],0,0
  mov    rbx,rax
  test   rax,rax
  jz     .failed
  fastcall wgt_Get,rbx
  mov    [rax+LIST.model],rax
  fastcall lst_Reset,rax
  mov    rax,rbx
.failed:
  ret
endp

; Ausgabe: eax = 1, wenn die Liste eine ComboBox ist, sonst 0, zerstört: rcx
func cmb_Is, list:i
  mov    rcx,[rcx+OBJECT.class]
  lea    rax,[cmb_class]
  cmp    rcx,rax
  sete   al
  movzx  eax,al
  ret
endp

; Klappt auf. Ohne Einträge geschieht nichts, fehlt der Speicher dafür, auch nicht.
; Zerstört: flüchtige Register
func cmb_Open uses rbx rsi rdi, combo:i
  locals
    .anchor RECT
  endl
  mov    rbx,[combo]
  mov    edi,[rbx+LIST.count]
  test   edi,edi
  jz     .done
  mov    rsi,[rbx+LIST.popup]
  test   rsi,rsi
  jnz    .ready
  fastcall pop_Create,[rbx+WIDGET.view],POP_LIST
  mov    rsi,rax
  test   rax,rax
  jz     .done
  fastcall ctl_CreateIn,addr lst_class,rsi,0,0,0,0,0,0,0
  test   rax,rax
  jz     .no_list
  fastcall wgt_Get,rax
  mov    [combo],rax
  fastcall lst_Start,rax
  test   eax,eax
  jz     .no_list
  mov    rax,[combo]
  mov    [rax+LIST.model],rbx
  mov    [rax+LIST.drop],1
  mov    [rbx+LIST.inner],rax
  mov    [rbx+LIST.popup],rsi
.ready:
  mov    rax,[rbx+WIDGET.view]
  fastcall win_SyncDpi,rsi,rax
  mov    rcx,[rbx+LIST.inner]
  mov    [rcx+LIST.top],0
  mov    [rcx+LIST.wheel],0
  mov    [rcx+LIST.typed_count],0
  mov    eax,[rbx+CONTROL.value]
  mov    [rcx+CONTROL.value],eax
  lea    eax,[rdi-1]
  mov    [rcx+CONTROL.maximum],eax
  mov    eax,CMB_ROWS
  cmp    edi,eax
  cmovg  edi,eax
  imul   edi,edi,LST_ROW
  add    edi,2*LST_FRAME
  fastcall wgt_Resize,rcx,0,0,[rbx+WIDGET.width],edi
  mov    rcx,[rbx+LIST.inner]
  fastcall lst_Reveal,rcx,[rbx+CONTROL.value]
  fastcall pop_Anchor,rbx,addr .anchor
  mov    rcx,[rbx+LIST.inner]
  mov    r10d,[rcx+WIDGET.rect.right]
  mov    r11d,[rcx+WIDGET.rect.bottom]
  fastcall pop_Open,rsi,rbx,addr .anchor,r10d,r11d
.done:
  ret
.no_list:
  fastcall obj_Free,[rsi+OBJECT.handle]
  ret
endp

; Ausgabe: eax = 1, wenn sie aufgeklappt ist, sonst 0, zerstört: nichts weiter
func cmb_IsOpen, combo:i
  xor    eax,eax
  mov    rdx,[rcx+LIST.popup]
  test   rdx,rdx
  jz     .done
  cmp    rdx,[pop_view]
  sete   al
.done:
  ret
endp

; Klappt zu, ohne etwas zu wählen. Zerstört: flüchtige Register
func cmb_Close, combo:i
  fastcall cmb_IsOpen,[combo]
  test   eax,eax
  jz     .done
  fastcall pop_Close
.done:
  ret
endp

; Klappt zu und übernimmt einen Eintrag.
; Eingabe: row = Nummer oder -1, zerstört: flüchtige Register
func cmb_Take, combo:i, row:l
  fastcall cmb_Close,[combo]
  cmp    [row],0
  jl     .done
  movsxd rdx,[row]
  fastcall ctl_Change,[combo],rdx
.done:
  ret
endp

; Eine Taste, während sie aufgeklappt ist.
; Ausgabe: eax = 1, wenn sie damit erledigt ist, zerstört: flüchtige Register
func cmb_PopupKey uses rbx, combo:i, key:i
  mov    rbx,[combo]
  mov    rdx,[key]
  mov    rax,[rbx+LIST.inner]
  cmp    rdx,VK_ESCAPE
  je     .cancel
  cmp    rdx,VK_RETURN
  je     .take
  cmp    rdx,VK_F4
  je     .take
  cmp    rdx,VK_TAB
  je     .tab
  fastcall lst_Key,rax,rdx
.used:                                           ; alles andere bleibt ohne Wirkung
  mov    eax,1
  ret
.cancel:
  fastcall cmb_Close,rbx
  jmp    .used
.take:
  fastcall cmb_Take,rbx,[rax+CONTROL.value]
  jmp    .used
.tab:                                            ; übernehmen und zum nächsten Control
  fastcall cmb_Take,rbx,[rax+CONTROL.value]
  xor    eax,eax
  ret
endp

; WGTCLASS.event
func cmb_Event uses rbx, combo:i, event:l, a:i, b:i
  mov    rbx,[combo]
  mov    eax,[event]
  cmp    eax,WGT_ON_DOWN
  je     .open
  cmp    eax,WGT_ON_CHOOSE
  je     .choose
  cmp    eax,WGT_ON_DROP
  je     .drop
  cmp    eax,WGT_ON_KEYDOWN
  je     .key
  cmp    eax,WGT_ON_CHAR
  je     .char
  cmp    eax,WGT_ON_WHEEL
  je     .wheel
  cmp    eax,WGT_ON_STATE
  je     .state
  cmp    eax,WGT_ON_MOVED
  je     .moved
  cmp    eax,WGT_ON_LAYOUT
  jne    .unused
  fastcall lst_Flush,rbx
.moved:                                          ; das Fenster säße sonst an der alten Stelle
  fastcall cmb_Close,rbx
.unused:
  xor    eax,eax
  ret
.state:
  test   dword [a],WGT_FOCUSED
  jz     .unused
  mov    [rbx+LIST.typed_count],0
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jnz    .unused
  jmp    .moved

.key:
  cmp    [a],VK_F4
  je     .open
  cmp    [a],VK_SPACE
  je     .space
  fastcall lst_Key,rbx,[a]
  ret
.space:                                          ; mitten im Tippen gehört sie zum Gesuchten
  fastcall lst_IsTyping,rbx
  test   eax,eax
  jnz    .unused
.open:
  bt     dword [b],30                            ; Wiederholung einer gehaltenen Taste, bei der Maus nie
  jnc    .now
  cmp    [event],WGT_ON_KEYDOWN
  je     .used
.now:
  fastcall cmb_Open,rbx
.used:
  mov    eax,1
  ret
.drop:                                           ; Alt+Pfeil klappt auf und zu
  fastcall cmb_IsOpen,rbx
  test   eax,eax
  jz     .now
  mov    rax,[rbx+LIST.inner]
  fastcall cmb_Take,rbx,[rax+CONTROL.value]
  jmp    .used
.choose:
  fastcall cmb_Take,rbx,dword [a]
  jmp    .used
.char:
  fastcall lst_Type,rbx,dword [a]
  ret
.wheel:                                          ; ein Eintrag je Raste. Ohne Fokus scrollt, worin sie liegt,
  test   [rbx+WIDGET.flags],WGT_FOCUSED          ; aufgeklappt kommt es gar nicht bis hierher
  jz     .unused
  cmp    [rbx+LIST.count],0
  je     .unused
  fastcall win_WheelStep,addr rbx+LIST.wheel,dword [a],1
  test   eax,eax
  jz     .used
  add    eax,[rbx+CONTROL.value]
  fastcall lst_Act,rbx,eax,LST_MOVE,0
  jmp    .used
endp

; WGTCLASS.draw
func cmb_Draw uses rbx rsi rdi r12, combo:i, canvas:i
  mov    rbx,[combo]
  fastcall ctl_DrawButton,rbx,[canvas]
  mov    ecx,[rbx+CONTROL.value]
  test   ecx,ecx
  js     .arrow
  fastcall lst_Indent,rbx
  mov    r12d,eax
  fastcall ctl_Px,rbx,CMB_INSET
  mov    esi,eax
  fastcall ctl_Px,rbx,CMB_ARROW
  mov    r8d,[rbx+WIDGET.rect.right]
  sub    r8d,[rbx+WIDGET.rect.left]
  sub    r8d,eax
  sub    r8d,esi
  sub    r8d,r12d
  mov    r9d,[rbx+WIDGET.rect.bottom]
  sub    r9d,[rbx+WIDGET.rect.top]
  fastcall lst_Layout,rbx,[rbx+CONTROL.value],r8d,r9d
  mov    rdi,rax
  test   rax,rax
  jz     .arrow
  add    esi,[rbx+WIDGET.rect.left]
  fastcall ctl_Plain,rbx,addr ctl_colors_text    ; ohne Übergang, sonst entstünde das Bild bei jedem Schritt neu
  mov    [combo],rax
  fastcall lst_DrawIcon,rbx,[canvas],[rbx+CONTROL.value],esi,[rbx+WIDGET.rect.top],\
           [rbx+WIDGET.rect.bottom],dword [combo]
  add    esi,r12d
  fastcall ctl_Color,rbx,addr ctl_colors_text
  mov    r10d,eax
  fastcall txt_Draw,[canvas],rdi,esi,[rbx+WIDGET.rect.top],r10d
.arrow:
  fastcall ctl_Chevron,[rbx+WIDGET.view]
  mov    rdi,rax
  test   rax,rax
  jz     .focus
  fastcall ctl_Px,rbx,CTL_BOX
  mov    esi,eax
  fastcall ctl_Px,rbx,(CMB_ARROW-CTL_BOX)/2
  add    eax,esi
  neg    eax
  add    eax,[rbx+WIDGET.rect.right]
  xchg   esi,eax                                 ; esi = linke Kante
  fastcall ctl_Middle,rbx,eax
  mov    [combo],rax
  fastcall ctl_Color,rbx,addr ctl_colors_text
  mov    r10d,eax
  fastcall txt_Draw,[canvas],rdi,esi,dword [combo],r10d
.focus:
  fastcall ctl_DrawFocus,rbx,[canvas]
  ret
endp

; Von lst_Free aufgerufen: eine ComboBox nimmt ihr Fenster mit, die LIST darin meldet sich bei ihr ab.
; Zerstört: flüchtige Register
func cmb_Free, list:i
  mov    rcx,[list]
  mov    rdx,[rcx+LIST.popup]
  test   rdx,rdx
  jz     .no_popup
  mov    [rcx+LIST.popup],0
  fastcall obj_Free,[rdx+OBJECT.handle]
.no_popup:
  mov    rcx,[list]
  cmp    [rcx+LIST.drop],0
  je     .done
  mov    rdx,[rcx+LIST.model]
  mov    [rdx+LIST.popup],0
  mov    [rdx+LIST.inner],0
.done:
  ret
endp

postpone
{
section '.data' data readable writeable align 16

cmb_class CTLCLASS <<wgt_Destroy>,cmb_Draw,cmb_Event,ctl_Free,0>,CTL_STATE+CTL_VALUE+CTL_LIST+CTL_FADE,\
          WGT_FOCUSABLE,0,0,sizeof.LIST,UIA_ComboBoxControlTypeId,ACC_VALUE+ACC_SELECTION+ACC_EXPAND
}
