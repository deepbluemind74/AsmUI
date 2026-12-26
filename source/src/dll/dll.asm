; dll/dll.asm - was asmui.dll zusätzlich zu asmui.obj braucht
;
; Die DLL besteht aus demselben asmui.obj, das auch PureBasic einbindet, und diesem kleinen Objekt. tools\Build.ps1
; linkt beide. Hier steht nur, was in PureBasic das Modul AUI oder PureBasic selbst erledigt:
;   - Ereignisse: statt PostEvent() ein Rückruf aus der Nachrichtenschleife des Programms
;   - Tasten: Programme mit IsDialogMessage() müssen von der View erfahren, welche sie braucht
;   - Entladen: Die DLL bleibt bis zum Ende des Programms im Speicher

format MS64 COFF

include '../abi/proc.inc'
include '../abi/api.inc'
include '../abi/sdk.inc'

DLL_MSG_EVENT = WM_APP                           ; wParam = Fenster und darüber der Typ, lParam = Handle
DLL_ERROR_SYSTEM           = 7                   ; wie AUI_ERROR_... in core\core.inc, seit 1.0 festgeschrieben
DLL_ERROR_INVALID_CALLBACK = 20

extrn AUI_ErrorSet
extrn AUI_EventConnect
extrn AUI_Shutdown
extrn AUI_ViewCreate
extrn AUI_ViewWindow
extrn '__imp_CallWindowProcW' as CallWindowProcW:qword
extrn '__imp_CreateWindowExW' as CreateWindowExW:qword
extrn '__imp_DefWindowProcW' as DefWindowProcW:qword
extrn '__imp_DestroyWindow' as DestroyWindow:qword
extrn '__imp_GetModuleHandleExW' as GetModuleHandleExW:qword
extrn '__imp_PostMessageW' as PostMessageW:qword
extrn '__imp_RegisterClassExW' as RegisterClassExW:qword
extrn '__imp_SetWindowLongPtrW' as SetWindowLongPtrW:qword
extrn '__imp_VirtualQuery' as VirtualQuery:qword

section '.text' code readable executable align 16

; Einsprung der DLL. Sie hält sich selbst fest: Ein Screenreader darf Objekte von AsmUI länger behalten als das
; Programm, sein nächster Aufruf liefe nach FreeLibrary() ins Leere.
; Ausgabe: eax = 1, 0 = nicht laden
public dll_Main as 'dll_Main'
func dll_Main, instance:i, reason:l, reserved:i
  local  module:QWORD
  cmp    [reason],DLL_PROCESS_ATTACH
  jne    .done
  mov    rax,[instance]
  mov    [dll_instance],rax
  invoke GetModuleHandleExW,GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS+GET_MODULE_HANDLE_EX_FLAG_PIN,addr dll_Main,addr module
  ret
.done:
  mov    eax,1
  ret
endp

; Legt fest, welche Funktion die Ereignisse bekommt. Gibt es nur in asmui.dll. AsmUI ruft sie im UI-Thread auf, sobald
; das Programm seine Nachrichten abholt, nie mitten in einem Aufruf. Sie darf deshalb alles, auch Shutdown(). Danach
; und nach einem neuen Init() muss sie neu gesetzt werden.
; Eingabe: callback = Funktion(Fenster.i, Ereignis.l, Handle.i, info.i), 0 = keine mehr; info = beliebiger Wert für sie
; Ausgabe: 1, bei Fehler 0
api EventSetCallback:l, callback:i, info:i
  fastcall AUI_ErrorSet,0                        ; prüft Init und Thread
  test   eax,eax
  jz     .failed
  cmp    [callback],0
  je     .set
  fastcall dll_IsCode,[callback]
  test   eax,eax
  jz     .no_code
  fastcall dll_Window
  test   rax,rax
  jz     .system
  fastcall AUI_EventConnect,addr dll_Post
.set:
  mov    rax,[callback]
  mov    [dll_callback],rax
  mov    rax,[info]
  mov    [dll_info],rax
  mov    eax,1
  ret
.no_code:
  fastcall AUI_ErrorSet,DLL_ERROR_INVALID_CALLBACK
  xor    eax,eax
  ret
.system:
  fastcall AUI_ErrorSet,DLL_ERROR_SYSTEM
  xor    eax,eax
.failed:
  ret
endp

; Liegt die Adresse in ausführbarem Speicher? Ausgabe: eax = 0, wenn nicht, zerstört: flüchtige Register
func dll_IsCode, address:i
  locals
    .memory MEMORY_BASIC_INFORMATION
  endl
  invoke VirtualQuery,[address],addr .memory,sizeof.MEMORY_BASIC_INFORMATION
  test   rax,rax
  jz     .done
  mov    eax,[.memory.Protect]
  and    eax,PAGE_EXECUTE+PAGE_EXECUTE_READ+PAGE_EXECUTE_READWRITE+PAGE_EXECUTE_WRITECOPY
.done:
  ret
endp

; Legt beim ersten Mal das unsichtbare Fenster an, bei dem die Ereignisse ankommen. Seine Klasse bleibt wie die DLL
; bis zum Ende des Programms.
; Ausgabe: rax = Fenster, bei Fehler 0, zerstört: flüchtige Register
func dll_Window
  locals
    .class WNDCLASSEXW
  endl
  mov    rax,[dll_window]
  test   rax,rax
  jnz    .done
  cmp    [dll_atom],0
  jne    .create
  xor    eax,eax
  mov    [.class.cbSize],sizeof.WNDCLASSEXW
  mov    [.class.style],eax
  lea    rcx,[dll_EventProc]
  mov    [.class.lpfnWndProc],rcx
  mov    [.class.cbClsExtra],eax
  mov    [.class.cbWndExtra],eax
  mov    rcx,[dll_instance]
  mov    [.class.hInstance],rcx
  mov    [.class.hIcon],rax
  mov    [.class.hCursor],rax
  mov    [.class.hbrBackground],rax
  mov    [.class.lpszMenuName],rax
  lea    rcx,[dll_class_name]
  mov    [.class.lpszClassName],rcx
  mov    [.class.hIconSm],rax
  invoke RegisterClassExW,addr .class
  movzx  eax,ax
  mov    [dll_atom],eax
  test   eax,eax
  jz     .done
.create:
  invoke CreateWindowExW,0,addr dll_class_name,0,0,0,0,0,0,HWND_MESSAGE,0,[dll_instance],0
  mov    [dll_window],rax
.done:
  ret
endp

; Bekommt jedes Ereignis von wgt_Post, mitten aus AsmUI heraus. Wie PostEvent() in PureBasic stellt es sich nur an.
; Ist die Warteschlange von Windows voll (10.000 Nachrichten), geht es verloren.
; Zerstört: flüchtige Register
func dll_Post, parent:i, type:l, handle:i
  mov    rcx,[dll_window]
  test   rcx,rcx
  jz     .done
  mov    r8d,[type]
  shl    r8,32
  mov    eax,dword [parent]                      ; Fensterhandles haben nur 32 bedeutsame Bits
  or     r8,rax
  invoke PostMessageW,rcx,DLL_MSG_EVENT,r8,[handle]
.done:
  ret
endp

func dll_EventProc, window:i, message:l, wparam:i, lparam:i
  cmp    [message],DLL_MSG_EVENT
  jne    .default
  mov    r10,[dll_callback]
  test   r10,r10
  jz     .done
  movsxd rcx,dword [wparam]
  fastcall r10,rcx,dword [wparam+4],[lparam],[dll_info]
.done:
  xor    eax,eax
  ret
.default:
  invoke DefWindowProcW,[window],[message],[wparam],[lparam]
  ret
endp

; Wie ViewCreate, dazu beantwortet die View WM_GETDLGCODE. Scheitert das, fehlen nur Pfeiltasten in Programmen mit
; IsDialogMessage().
public dll_ViewCreate as 'dll_ViewCreate'
func dll_ViewCreate uses rbx, parent:i, x:l, y:l, width:l, height:l
  fastcall AUI_ViewCreate,[parent],[x],[y],[width],[height]
  mov    rbx,rax
  test   rax,rax
  jz     .done
  fastcall AUI_ViewWindow,rbx
  invoke SetWindowLongPtrW,rax,GWLP_WNDPROC,addr dll_ViewProc
  test   rax,rax
  jz     .done
  mov    [dll_view_proc],rax                     ; für alle Views dieselbe
.done:
  mov    rax,rbx
  ret
endp

; Alle Tasten außer Tab gehören der View. Tab nimmt sie sich selbst, siehe win_HookProc, am Rand gehört es dem Dialog.
func dll_ViewProc, window:i, message:l, wparam:i, lparam:i
  cmp    [message],WM_GETDLGCODE
  jne    .other
  mov    eax,DLGC_WANTARROWS+DLGC_WANTCHARS+DLGC_WANTALLKEYS
  mov    rcx,[lparam]                            ; MSG, um die es geht, oder 0
  test   rcx,rcx
  jz     .done
  cmp    [rcx+MSG.message],WM_KEYDOWN
  jne    .done
  cmp    [rcx+MSG.wParam],VK_TAB
  jne    .done
  mov    eax,DLGC_WANTARROWS+DLGC_WANTCHARS
.done:
  ret
.other:
  invoke CallWindowProcW,[dll_view_proc],[window],[message],[wparam],[lparam]
  ret
endp

; Wie Shutdown, dazu verschwinden Rückruf und Fenster samt allen Ereignissen, die noch warten.
public dll_Shutdown as 'dll_Shutdown'
func dll_Shutdown uses rbx
  fastcall AUI_Shutdown
  mov    ebx,eax
  cmp    eax,-1
  je     .done
  mov    [dll_callback],0
  mov    rcx,[dll_window]
  test   rcx,rcx
  jz     .done
  mov    [dll_window],0
  invoke DestroyWindow,rcx
  test   eax,eax
  jnz    .done
  inc    ebx                                     ; ein Fenster ist übrig
.done:
  mov    eax,ebx
  ret
endp

section '.data' data readable writeable align 16

dll_instance  dq 0
dll_window    dq 0
dll_callback  dq 0
dll_info      dq 0
dll_view_proc dq 0
dll_atom      dd 0
dll_class_name du 'AsmUI.Events',0
