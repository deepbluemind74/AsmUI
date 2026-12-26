; abi/api.inc - Öffentliche Funktionen
;
;   api ButtonCreate:i uses rbx rsi, parent:i, x:l, y:l, w:l, h:l, text:s
;     mov    eax,[x]
;     ret
;   endp
;
; Wie func (proc.inc), dazu der Rückgabetyp hinter dem Namen: i, l, f oder d. In der api-Zeile
; steht die Signatur, und nur dort. Aus ihr entstehen:
;   - das öffentliche Symbol AUI_ButtonCreate und die interne Funktion api_ButtonCreate
;   - im Testbuild der Umweg über den ABI-Wächter (guard.inc)
;   - die PureBasic-Deklaration; dafür liest tools\Build.ps1 dieselbe Zeile

macro api head,[param]
{ common
    define api@head head
    define api@uses
    match front =uses registers, head
    \{ define api@head front
       define api@uses uses registers \}
    match name:result, api@head
    \{ api@export name,param
       func api_\#name api@uses,param \} }

macro api@export name,[param]
{ common
    public api_#name as 'AUI_'#`name }

match =1, GUARD { include 'guard.inc' }
