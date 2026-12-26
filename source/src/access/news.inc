; access/news.inc - Ereignisse für Screenreader, siehe access.inc
;
; Ändert sich etwas, merkt acc_Note es nur vor und schickt der View eine Nachricht. Erst wenn die ankommt,
; geht es an UIA: Dabei fragt UIA zurück, und das soll nicht mitten in einer Änderung geschehen. Zehn
; Änderungen am selben Control ergeben so auch nur eine Meldung. Der Fokus kommt zuletzt, dann stimmt
; schon alles, was der Screenreader dazu vorliest.
;
; Solange kein Screenreader gefragt hat, kostet das alles einen Vergleich.

; WIDGET.news und VIEW.news
ACC_NEW_NAME     = 1
ACC_NEW_VALUE    = 2                             ; Wert, Text oder Auswahl
ACC_NEW_ENABLED  = 4
ACC_NEW_INVOKED  = 8                             ; Button oder Menüeintrag ausgelöst
ACC_NEW_CHILDREN = 16                            ; Controls oder Zeilen kamen oder gingen
ACC_NEW_CARET    = 32
ACC_NEW_EXPANDED = 64                            ; ComboBox oder Menü auf oder zu
ACC_NEW_FOCUS    = 128                           ; nur VIEW, ebenso die folgenden
ACC_NEW_CLOSED   = 256                           ; Aufklappfenster zu
ACC_NEW_BORN     = 512                           ; seit der letzten Meldung angelegt: Das sagt schon alles
ACC_NEW_LIVE     = 1024                          ; anderer Text, den ein Screenreader von selbst vorlesen soll
ACC_NEW_POSTED   = 31                            ; Nummer des Bits: Die Nachricht ist unterwegs

ACC_BATCH = 64                                   ; so viele Controls je Nachricht, dazwischen läuft das Programm

; --- Vormerken: alle zerstören die flüchtigen Register ---

; Eingabe: news = ACC_NEW_...
func acc_Note, widget:i, news:l
  cmp    [acc_state],1
  jne    .deaf
  cmp    [rcx+OBJECT.handle],0                   ; verschwindet gerade
  je     .done
  test   edx,ACC_NEW_NAME
  jz     .store
  cmp    [rcx+WIDGET.live],0
  je     .store
  or     edx,ACC_NEW_LIVE
.store:
  or     [rcx+WIDGET.news],edx
  fastcall acc_NoteView,[rcx+WIDGET.view],0
.done:
  ret
.deaf:                                           ; den neuen Namen kennt niemand
  test   edx,ACC_NEW_NAME
  jz     .done
  mov    [rcx+WIDGET.said],0
  ret
endp

func acc_NoteView, view:i, news:l
  cmp    [acc_state],1
  jne    .done
  or     [rcx+VIEW.news],edx
  cmp    [rcx+VIEW.window],0
  je     .done
  bts    [rcx+VIEW.news],ACC_NEW_POSTED
  jc     .done
  invoke PostMessageW,[rcx+VIEW.window],WIN_MSG_NEWS,0,0
  test   eax,eax
  jnz    .done
  mov    rcx,[view]                              ; dann eben beim nächsten Mal
  btr    [rcx+VIEW.news],ACC_NEW_POSTED
.done:
  ret
endp

; Ein neues Control. Wie es heißt und was es enthält, fragt der Screenreader dann selbst
func acc_NoteCreated, widget:i
  cmp    [acc_state],1
  jne    .done
  or     [rcx+WIDGET.news],ACC_NEW_BORN
  fastcall acc_NoteChildren,rcx
.done:
  ret
endp

; Ein Control kam, ging, erschien oder verschwand. Eine Bildlaufleiste zum Beispiel ist kein Element
func acc_NoteChildren, widget:i
  fastcall acc_Role,rcx
  test   eax,eax
  jz     .done
  mov    rax,[rcx+WIDGET.area]
  test   rax,rax
  jz     .view
  fastcall acc_Note,rax,ACC_NEW_CHILDREN
  ret
.view:
  fastcall acc_NoteView,[rcx+WIDGET.view],ACC_NEW_CHILDREN
.done:
  ret
endp

; Eingabe: changed = geänderte WGT_...
func acc_NoteState uses rbx, widget:i, changed:l
  cmp    [acc_state],1
  jne    .done
  mov    rbx,rcx
  test   [changed],WGT_ENABLED
  jz     .no_enabled
  fastcall acc_Note,rbx,ACC_NEW_ENABLED
.no_enabled:
  test   [changed],WGT_VISIBLE+WGT_COVERED
  jz     .no_visible
  fastcall acc_NoteChildren,rbx
  test   [changed],WGT_VISIBLE                   ; eine Meldung erscheint
  jz     .no_visible
  test   [rbx+WIDGET.flags],WGT_VISIBLE
  jz     .no_visible
  cmp    [rbx+WIDGET.live],0
  je     .no_visible
  mov    [rbx+WIDGET.said],0
  fastcall acc_Note,rbx,ACC_NEW_LIVE
.no_visible:
  mov    rcx,[rbx+WIDGET.view]
  test   [changed],WGT_FOCUSED
  jz     .no_focused
  test   [rbx+WIDGET.flags],WGT_FOCUSED
  jnz    .focus
  mov    [acc_told],0                            ; kommt er zurück, ist das wieder eine Meldung wert
  ret
.no_focused:
  test   [changed],WGT_HOVER                     ; im Menü ist das die Markierung
  jz     .done
  cmp    [rcx+VIEW.popup],0
  je     .done
.focus:
  fastcall acc_NoteView,rcx,ACC_NEW_FOCUS
.done:
  ret
endp

; Neuer Wert. Bei einer Liste ist die gewählte Zeile auch die mit dem Fokus
func acc_NoteValue uses rbx, control:i
  cmp    [acc_state],1
  jne    .done
  mov    rbx,rcx
  fastcall acc_Note,rbx,ACC_NEW_VALUE
  mov    rax,[rbx+OBJECT.class]
  test   [rax+CTLCLASS.caps],CTL_LIST+CTL_ROWS
  jz     .done
  fastcall acc_NoteView,[rbx+WIDGET.view],ACC_NEW_FOCUS
.done:
  ret
endp

; Ein Aufklappfenster hat sich geöffnet oder geschlossen. Dass ein Menü oder Tooltip erscheint, meldet UIA
; selbst, ebenso, wenn ein Tooltip verschwindet: Es sieht ein Fenster, dessen Element eines ist.
; Eingabe: owner = Control, zu dem es gehört, oder 0
func acc_NotePopup uses rbx rsi, view:i, owner:i, open:l
  cmp    [acc_state],1
  jne    .done
  mov    rbx,rcx
  mov    rsi,rdx
  mov    rcx,rbx
  test   r8d,r8d
  jnz    .focus
  fastcall acc_NoteView,rbx,ACC_NEW_CLOSED
  mov    rcx,[rbx+VIEW.owner]
.focus:
  test   rcx,rcx
  jz     .no_focus
  fastcall acc_NoteView,rcx,ACC_NEW_FOCUS
.no_focus:
  cmp    [rbx+VIEW.popup],POP_LIST
  je     .owner
  mov    rsi,[rbx+VIEW.entry]                    ; bei einem Menü sein Eintrag, wenn es einen hat
.owner:
  test   rsi,rsi
  jz     .done
  fastcall acc_Note,rsi,ACC_NEW_EXPANDED
.done:
  ret
endp

; --- Melden ---

func win_OnNews uses rbx rsi rdi r12, view:i, message:l, wparam:i, lparam:i
  mov    rbx,[view]
  mov    rdi,[rbx+OBJECT.handle]
  xor    esi,esi
  xchg   esi,[rbx+VIEW.news]
  cmp    [acc_state],1
  jne    .done
  inc    [core_busy]                             ; UIA fragt zurück, und das kann fremden Code ausführen
  fastcall [acc_UiaClientsAreListening]
  test   eax,eax
  jz     .forget
  fastcall acc_TellView,rdi,esi
  mov    r12d,ACC_BATCH
.next:                                           ; jedes Mal von vorn, inzwischen kann alles anders sein
  fastcall obj_Get,rdi,addr win_class
  mov    rbx,rax
  test   rax,rax
  jz     .leave
  mov    rcx,[rbx+VIEW.first]
.search:
  test   rcx,rcx
  jz     .focus
  cmp    [rcx+WIDGET.news],0
  jne    .found
  mov    rcx,[rcx+WIDGET.next]
  jmp    .search
.found:
  dec    r12d
  js     .later
  xor    edx,edx
  xchg   edx,[rcx+WIDGET.news]
  fastcall acc_Tell,[rcx+OBJECT.handle],edx
  jmp    .next
.later:
  and    esi,ACC_NEW_FOCUS
  fastcall acc_NoteView,rbx,esi
  jmp    .leave
.focus:
  test   esi,ACC_NEW_FOCUS
  jz     .leave
  fastcall acc_TellFocus,rbx
  jmp    .leave
.forget:
  mov    rcx,[rbx+VIEW.first]
.clear:
  test   rcx,rcx
  jz     .leave
  test   [rcx+WIDGET.news],ACC_NEW_LIVE
  jz     .heard
  mov    [rcx+WIDGET.said],0                     ; wie in acc_Note: den neuen Namen kennt niemand
.heard:
  mov    [rcx+WIDGET.news],0
  mov    rcx,[rcx+WIDGET.next]
  jmp    .clear
.leave:
  fastcall obj_Leave
.done:
  xor    eax,eax
  ret
endp

; Meldet, was an einem Control neu ist. Nach jeder Meldung kann es fort sein, deshalb das Handle.
; Zerstört: flüchtige Register
func acc_Tell uses rbx, handle:i, news:l
  test   [news],ACC_NEW_BORN
  jnz    .done
  lea    rbx,[acc_tellers]
.next:
  mov    eax,[rbx]
  test   eax,eax
  jz     .done
  test   [news],eax
  jz     .step
  fastcall obj_Get,[handle],0
  test   rax,rax
  jz     .done
  mov    rcx,rax
  fastcall acc_IsShown,rcx
  test   eax,eax
  jz     .done
  fastcall qword [rbx+8],rcx
.step:
  add    rbx,16
  jmp    .next
.done:
  ret
endp

; Was an der View selbst neu ist. Zerstört: flüchtige Register
func acc_TellView uses rbx rsi, handle:i, news:l
  mov    esi,[news]
  lea    rbx,[acc_view_tellers]
.next:
  mov    eax,[rbx]
  test   eax,eax
  jz     .done
  test   esi,eax
  jz     .step
  fastcall obj_Get,[handle],addr win_class
  test   rax,rax
  jz     .done
  fastcall qword [rbx+8],rax
.step:
  add    rbx,16
  jmp    .next
.done:
  ret
endp

; Meldet ein Ereignis eines Elements. Eingabe: event = UIA_...EventId, zerstört: flüchtige Register
func acc_Raise uses rbx, item:i, row:l, event:l
  fastcall acc_Element,rcx,edx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  fastcall [acc_UiaRaiseAutomationEvent],rbx,[event]
  fastcall acc_Release,rbx
.done:
  ret
endp

; Meldet den neuen Wert einer Eigenschaft. Eingabe: property = UIA_...PropertyId, sonst wie
; acc_SetVariant. Zerstört: flüchtige Register
func acc_RaiseChange uses rbx, item:i, row:l, property:l, type:l, value:i, length:l
  locals
    .new rq 3
    .old rq 3
    .ole rq 1
  endl
  mov    [.old],VT_EMPTY
  mov    [.old+8],0
  mov    [.old+16],0
  mov    [.new+16],0
  fastcall acc_Element,rcx,edx
  mov    rbx,rax
  test   rax,rax
  jz     .done
  fastcall acc_SetVariant,addr .new,[type],[value],[length]
  test   eax,eax
  jnz    .release
  mov    rax,[.new+8]
  mov    [.ole],rax
  fastcall [acc_UiaRaiseAutomationPropertyChangedEvent],rbx,[property],addr .old,addr .new
  cmp    [type],VT_BSTR
  jne    .release
  cmp    [value],0
  je     .release
  fastcall [acc_SysFreeString],[.ole]
.release:
  fastcall acc_Release,rbx
.done:
  ret
endp

; --- Je Neuigkeit eine Funktion: func(item), zerstört: flüchtige Register

func acc_TellName, item:i
  fastcall acc_Name,rcx,-1
  lea    rcx,[txt_empty]
  test   rax,rax
  cmovz  rax,rcx
  mov    r10d,edx
  fastcall acc_RaiseChange,[item],-1,UIA_NamePropertyId,VT_BSTR,rax,r10d
  ret
endp

; Nur was anders klingt als zuletzt, ist eine Meldung, und ein leerer Text ist keine
func acc_TellLive uses rbx, item:i
  mov    rbx,rcx
  fastcall acc_Name,rcx,-1
  mov    r10,rax
  fastcall acc_Hash,rax
  cmp    [rbx+WIDGET.said],eax
  je     .done
  mov    [rbx+WIDGET.said],eax
  test   r10,r10
  jz     .done
  cmp    word [r10],0
  je     .done
  fastcall acc_Raise,rbx,-1,UIA_LiveRegionChangedEventId
.done:
  ret
endp

; Prüfsumme eines Texts (FNV-1a), 0 zählt wie ein leerer. Ausgabe: eax, nie 0, zerstört: rcx, edx
func acc_Hash, text:i
  mov    eax,2166136261
  test   rcx,rcx
  jz     .done
.next:
  movzx  edx,word [rcx]
  test   edx,edx
  jz     .last
  xor    eax,edx
  imul   eax,eax,16777619
  add    rcx,2
  jmp    .next
.last:
  mov    edx,1
  test   eax,eax
  cmovz  eax,edx
.done:
  ret
endp

func acc_TellValue uses rbx, item:i
  locals
    .text dq ?
  endl
  mov    rbx,rcx
  mov    rax,[rbx+OBJECT.class]
  mov    eax,[rax+CTLCLASS.caps]
  test   eax,CTL_RANGE
  jnz    .number
  test   eax,CTL_LINES                           ; bei jedem Zeichen den ganzen Text zu schicken, wäre zu viel
  jnz    .lines
  test   eax,CTL_FIELD
  jnz    .text_value
  test   eax,CTL_LIST
  jnz    .list
  test   eax,CTL_ROWS
  jnz    .rows
  cmp    [rbx+WIDGET.group],0
  jne    .option
  mov    eax,[rbx+CONTROL.value]
  fastcall acc_RaiseChange,rbx,-1,UIA_ToggleToggleStatePropertyId,VT_I4,rax,0
  ret
.option:
  cmp    [rbx+CONTROL.value],0
  je     .done
  mov    edx,-1
  jmp    .selected
.number:
  fastcall num_Scale,rbx
  cvtsi2sd xmm1,[rbx+CONTROL.value]
  divsd  xmm1,xmm0
  movq   rax,xmm1
  mov    rcx,[rbx+OBJECT.handle]
  mov    [item],rcx
  fastcall acc_RaiseChange,rbx,-1,UIA_RangeValueValuePropertyId,VT_R8,rax,0
  jmp    .text_changed
.lines:
  mov    rax,[rbx+OBJECT.handle]
  mov    [item],rax
  jmp    .text_changed
.rows:
  mov    edx,[rbx+CONTROL.value]
  test   edx,edx
  jns    .selected
  ret
.list:
  fastcall cmb_Is,rbx
  test   eax,eax
  jnz    .text_value
  mov    edx,[rbx+CONTROL.value]
  cmp    [rbx+LIST.multi],0
  jne    .several
  test   edx,edx
  js     .done
.selected:
  fastcall acc_Raise,rbx,edx,UIA_SelectionItem_ElementSelectedEventId
  ret
.several:                                        ; der Wert ist dort nur die Zeile mit dem Fokus
  xor    ecx,ecx
  xchg   ecx,[rbx+LIST.changed]
  test   ecx,ecx
  jz     .done
  cmp    [rbx+LIST.selected],1
  je     .only
  mov    edx,-1
  mov    r8d,UIA_Selection_InvalidatedEventId
  cmp    ecx,1
  jne    .raise
.one_row:
  mov    edx,[rbx+LIST.changed_row]
  mov    dword [item],edx
  fastcall lst_IsChosen,rbx,edx
  mov    edx,dword [item]
  mov    r8d,UIA_SelectionItem_ElementRemovedFromSelectionEventId
  mov    ecx,UIA_SelectionItem_ElementAddedToSelectionEventId
  test   eax,eax
  cmovnz r8d,ecx
.raise:
  fastcall acc_Raise,rbx,edx,r8d
  ret
.only:                                           ; wurde sie gewählt oder nur eine andere abgewählt?
  mov    dword [item],ecx
  fastcall lst_NextChosen,rbx,-1
  mov    edx,eax
  cmp    dword [item],1
  jne    .selected
  cmp    edx,[rbx+LIST.changed_row]
  je     .selected
  jmp    .one_row
.text_value:
  mov    [.text],0
  fastcall acc_PutValue,addr .text,rbx
  test   eax,eax
  jnz    .done
  mov    rax,[rbx+OBJECT.handle]
  mov    [item],rax
  fastcall acc_RaiseChange,rbx,-1,UIA_ValueValuePropertyId,VT_BSTR,[.text],-1
  fastcall [acc_SysFreeString],[.text]
.text_changed:
  fastcall obj_Get,[item],0
  test   rax,rax
  jz     .done
  mov    rbx,rax
  fastcall acc_Patterns,rbx,-1
  test   eax,ACC_TEXT
  jz     .done
  fastcall acc_Raise,rbx,-1,UIA_Text_TextChangedEventId
.done:
  ret
endp

func acc_TellEnabled, item:i
  mov    eax,[rcx+WIDGET.flags]
  and    eax,WGT_ENABLED
  shr    eax,1
  fastcall acc_RaiseChange,rcx,-1,UIA_IsEnabledPropertyId,VT_BOOL,rax,0
  ret
endp

func acc_TellInvoked, item:i
  fastcall acc_Raise,rcx,-1,UIA_Invoke_InvokedEventId
  ret
endp

func acc_TellChildren uses rbx, item:i
  fastcall acc_Element,rcx,-1
  mov    rbx,rax
  test   rax,rax
  jz     .done
  fastcall [acc_UiaRaiseStructureChangedEvent],rbx,StructureChangeType_ChildrenInvalidated,0,0
  fastcall acc_Release,rbx
.done:
  ret
endp

func acc_TellCaret, item:i
  fastcall acc_Patterns,rcx,-1
  test   eax,ACC_TEXT
  jz     .done
  fastcall acc_Raise,[item],-1,UIA_Text_TextSelectionChangedEventId
.done:
  ret
endp

func acc_TellExpanded, item:i
  fastcall acc_IsOpen,rcx
  fastcall acc_RaiseChange,[item],-1,UIA_ExpandCollapseExpandCollapseStatePropertyId,VT_I4,rax,0
  ret
endp

func acc_TellClosed, view:i
  cmp    [rcx+VIEW.popup],POP_LIST               ; das meldet die ComboBox
  je     .done
  cmp    [rcx+VIEW.popup],POP_TIP
  je     .done
  fastcall acc_Raise,rcx,-1,UIA_MenuClosedEventId
.done:
  ret
endp

; Meldet das Element mit dem Fokus, wenn es ein anderes ist als beim letzten Mal
func acc_TellFocus, view:i
  fastcall acc_FocusOf,rcx
  test   rax,rax
  jz     .none
  mov    rcx,[rax+OBJECT.handle]
  cmp    rcx,[acc_told]
  jne    .raise
  cmp    edx,[acc_told_row]
  je     .done
.raise:
  mov    [acc_told],rcx
  mov    [acc_told_row],edx
  fastcall acc_Raise,rax,edx,UIA_AutomationFocusChangedEventId
.done:
  ret
.none:
  mov    [acc_told],0
  ret
endp

postpone
{
section '.data' data readable writeable align 16

acc_told     dq 0                                ; Handle und Zeile, zuletzt als Fokus gemeldet
acc_told_row dd 0

align 8
acc_tellers      dq ACC_NEW_NAME,acc_TellName
                 dq ACC_NEW_ENABLED,acc_TellEnabled
                 dq ACC_NEW_CHILDREN,acc_TellChildren
                 dq ACC_NEW_VALUE,acc_TellValue
                 dq ACC_NEW_EXPANDED,acc_TellExpanded
                 dq ACC_NEW_CARET,acc_TellCaret
                 dq ACC_NEW_INVOKED,acc_TellInvoked
                 dq ACC_NEW_LIVE,acc_TellLive
                 dq 0
acc_view_tellers dq ACC_NEW_CHILDREN,acc_TellChildren
                 dq ACC_NEW_CLOSED,acc_TellClosed
                 dq 0
}
