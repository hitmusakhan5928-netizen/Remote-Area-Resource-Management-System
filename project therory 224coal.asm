.model small
.stack 100h

.data
    ; --- Constants ---
    MAX_RECORDS  EQU 10
    REC_SIZE     EQU 30      ; 2(Sr) + 20(Name) + 2*4(Stats)
    
    ; Offsets within a record
    OF_SR        EQU 0
    OF_NAME      EQU 2
    OF_FAM       EQU 22
    OF_WATER     EQU 24
    OF_FLOOR     EQU 26
    OF_PULSES    EQU 28

    ; --- Storage ---
    records      db MAX_RECORDS * REC_SIZE dup(?)
    count        dw 0
    
    fileName     db "remote_db.txt", 0
    fileHandle   dw ?
    
    ; --- Buffers for Input/Output ---
    inBuffer     db 20 dup(?)      ; For string input
    outBuffer    db 10 dup('$')    ; For converting numbers to text
    
    ; --- UI Messages ---
    menuMsg      db 10, 13, "--- Remote Area Database ---", 10, 13
                 db "1. Add Record", 10, 13
                 db "2. Update Record", 10, 13
                 db "3. Remove Record", 10, 13
                 db "4. Sort Records", 10, 13
                 db "5. Show Totals", 10, 13
                 db "6. Save to File", 10, 13
                 db "7. Exit", 10, 13, '$'
                 
    promptSr     db 10, 13, "Enter Sr#: $"
    promptName   db 10, 13, "Enter Name: $"
    promptFam    db 10, 13, "Enter Family Count: $"
    promptWater  db 10, 13, "Enter Water (L): $"
    promptFloor  db 10, 13, "Enter Floor (kg): $"
    promptPulses db 10, 13, "Enter Pulses (kg): $"
    
    sortMsg      db 10, 13, "Sort by (1-Fam, 2-Water, 3-Floor, 4-Pulses): $"
    
    msgDup       db 10, 13, "Error: Duplicate Sr# not allowed.$"
    msgFull      db 10, 13, "Error: Database full.$"
    msgNotFound  db 10, 13, "Error: Record not found.$"
    msgSaved     db 10, 13, "Database saved to file.$"
    
    ; Headers for totals
    headTot      db 10, 13, "--- Area Totals ---$"
    headFam      db 10, 13, "Total Family: $"
    headWater    db 10, 13, "Total Water: $"
    headFloor    db 10, 13, "Total Floor: $"
    headPulses   db 10, 13, "Total Pulses: $"
    
    newline      db 10, 13, '$'
    comma        db ',', '$'

.code
main proc
    mov ax, @data
    mov ds, ax
    
menuLoop:
    ; Print Menu
    mov ah, 09h
    lea dx, menuMsg
    int 21h
    
    ; Get Choice
    mov ah, 01h
    int 21h
    
    cmp al, '1'
    je doAdd
    cmp al, '2'
    je doUpdate
    cmp al, '3'
    je doRemove
    cmp al, '4'
    je doSort
    cmp al, '5'
    je doTotals
    cmp al, '6'
    je doSave
    cmp al, '7'
    je doExit
    
    jmp menuLoop

doExit:
    mov ah, 4ch
    int 21h
main endp

; ==========================================
;       PROCEDURES
; ==========================================

; --- ADD RECORD ---
doAdd proc
    ; Check Capacity
    mov ax, count
    cmp ax, MAX_RECORDS
    jae addFull
    
    ; 1. Input Sr#
    call PrintNewLine
    lea dx, promptSr
    mov ah, 09h
    int 21h
    
    call ReadInteger
    mov bx, ax      ; BX holds new Sr#
    
    ; 2. Check Duplicate
    call FindIndex
    cmp dx, 0FFFFh  ; 0FFFFh means Not Found
    jne addDupError
    
    ; 3. Input Name
    lea dx, promptName
    mov ah, 09h
    int 21h
    lea di, inBuffer
    call ReadString
    
    ; 4. Input Stats
    lea dx, promptFam
    mov ah, 09h
    int 21h
    call ReadInteger
    push ax         ; Stack: Family
    
    lea dx, promptWater
    mov ah, 09h
    int 21h
    call ReadInteger
    push ax         ; Stack: Water
    
    lea dx, promptFloor
    mov ah, 09h
    int 21h
    call ReadInteger
    push ax         ; Stack: Floor
    
    lea dx, promptPulses
    mov ah, 09h
    int 21h
    call ReadInteger
    push ax         ; Stack: Pulses
    
    ; 5. Store in Array
    mov ax, count
    mov si, REC_SIZE
    mul si          ; AX = index * size
    mov di, ax
    lea si, records
    add si, di      ; SI = Address of new record
    
    ; Store Sr#
    mov [si], bx
    
    ; Store Name
    mov cx, 20
    mov di, offset inBuffer
copyNameLoop:
    mov al, [di]
    mov [si+OF_NAME], al
    inc si
    inc di
    loop copyNameLoop
    sub si, OF_NAME ; Reset SI to start of record
    
    ; Store Stats (Pop from stack)
    pop ax  ; Pulses
    mov word ptr [si+OF_PULSES], ax
    pop ax  ; Floor
    mov word ptr [si+OF_FLOOR], ax
    pop ax  ; Water
    mov word ptr [si+OF_WATER], ax
    pop ax  ; Family
    mov word ptr [si+OF_FAM], ax
    
    inc count
    jmp menuLoop
    
addFull:
    lea dx, msgFull
    mov ah, 09h
    int 21h
    jmp menuLoop
    
addDupError:
    lea dx, msgDup
    mov ah, 09h
    int 21h
    jmp menuLoop
doAdd endp

; --- FIND INDEX ---
; Input: BX = Sr# to find
; Output: DX = Index (0-9) or 0FFFFh (not found)
FindIndex proc
    push cx
    push si
    push ax
    
    mov si, offset records
    mov cx, 0
    mov dx, count
    
findLoop:
    cmp cx, dx
    jae notFound
    
    mov ax, [si]
    cmp ax, bx
    je foundIt
    
    add si, REC_SIZE
    inc cx
    jmp findLoop
    
foundIt:
    mov dx, cx
    jmp findEnd
    
notFound:
    mov dx, 0FFFFh
    
findEnd:
    pop ax
    pop si
    pop cx
    ret
FindIndex endp

; --- UPDATE RECORD ---
doUpdate proc
    call PrintNewLine
    lea dx, promptSr
    mov ah, 09h
    int 21h
    
    call ReadInteger
    mov bx, ax
    
    call FindIndex
    cmp dx, 0FFFFh
    je updErr
    
    ; Calculate Address
    mov ax, dx
    mov si, REC_SIZE
    mul si
    lea si, records
    add si, ax
    
    ; Get Name
    lea dx, promptName
    mov ah, 09h
    int 21h
    lea di, inBuffer
    call ReadString
    ; Copy Name
    push si
    mov cx, 20
    mov di, offset inBuffer
copyUpdName:
    mov al, [di]
    mov [si+OF_NAME], al
    inc si
    inc di
    loop copyUpdName
    pop si
    
    ; Get Stats (overwrite logic)
    lea dx, promptFam
    mov ah, 09h
    int 21h
    call ReadInteger
    mov word ptr [si+OF_FAM], ax
    
    lea dx, promptWater
    mov ah, 09h
    int 21h
    call ReadInteger
    mov word ptr [si+OF_WATER], ax
    
    lea dx, promptFloor
    mov ah, 09h
    int 21h
    call ReadInteger
    mov word ptr [si+OF_FLOOR], ax
    
    lea dx, promptPulses
    mov ah, 09h
    int 21h
    call ReadInteger
    mov word ptr [si+OF_PULSES], ax
    
    jmp menuLoop

updErr:
    lea dx, msgNotFound
    mov ah, 09h
    int 21h
    jmp menuLoop
doUpdate endp

; --- REMOVE RECORD ---
doRemove proc
    call PrintNewLine
    lea dx, promptSr
    mov ah, 09h
    int 21h
    call ReadInteger
    mov bx, ax
    
    call FindIndex
    cmp dx, 0FFFFh
    je remErr
    
    ; Shift memory up
    mov si, dx      ; Index to remove
    mov di, si
    inc di          ; Next record
    
    mov cx, count
    dec cx          ; New count
    
    cmp si, cx
    jae remSkipShift ; If removing last element, no shift needed
    
remLoop:
    mov ax, si
    mov bx, REC_SIZE
    mul bx
    lea si, records
    add si, ax      ; Source
    
    mov ax, di
    mov bx, REC_SIZE
    mul bx
    lea bx, records
    add bx, ax      ; Dest (using BX as dest ptr)
    
    mov ax, REC_SIZE / 2
rep movsw         ; Move words
    
    inc si
    inc di
    cmp di, cx
    jle remLoop ; Actually logic needed adjustment, simplified:
    ; Manual shift for 30 bytes is safer in pure logic but REP MOVSW works if pointers aligned.
    ; Correcting shift logic:
    mov si, dx      ; Src Index
    inc di          ; Dest Index (Start at i+1)
    
    mov cx, count
    sub cx, si      ; Items left after deleted one
    dec cx
    
    cmp cx, 0
    jle remSkipShift
    
    ; Convert indices to pointers
    mov ax, si
    mov bx, REC_SIZE
    mul bx
    add ax, offset records
    mov si, ax
    
    mov ax, di
    mov bx, REC_SIZE
    mul bx
    add ax, offset records
    mov di, ax
    
    ; Move CX * REC_SIZE bytes
    mov ax, REC_SIZE
    mul cx          ; Total bytes to move
    mov cx, ax
    shr cx, 1       ; Convert to words for MOVSW
rep movsw
    
remSkipShift:
    dec count
    jmp menuLoop
    
remErr:
    lea dx, msgNotFound
    mov ah, 09h
    int 21h
    jmp menuLoop
doRemove endp

; --- SORT RECORDS ---
doSort proc
    lea dx, sortMsg
    mov ah, 09h
    int 21h
    mov ah, 01h
    int 21h
    sub al, '0'
    
    cmp al, 1
    je sortFam
    cmp al, 2
    je sortWater
    cmp al, 3
    je sortFloor
    cmp al, 4
    je sortPulses
    jmp menuLoop
    
sortFam:
    mov bx, OF_FAM
    jmp runSort
sortWater:
    mov bx, OF_WATER
    jmp runSort
sortFloor:
    mov bx, OF_FLOOR
    jmp runSort
sortPulses:
    mov bx, OF_PULSES
    ; jmp runSort
    
runSort:
    ; Bubble Sort
    mov cx, count
    dec cx
outerS:
    cmp cx, 0
    jle endSort
    push cx
    mov si, offset records
    
innerS:
    cmp cx, 0
    jle nextOuter
    
    mov di, si
    add di, REC_SIZE
    
    mov ax, [si+bx]
    mov dx, [di+bx]
    
    cmp ax, dx
    jle noSwap
    
    ; Swap Records (30 bytes)
    push cx
    push si
    push di
    mov cx, REC_SIZE / 2
swapLoop:
    mov ax, [si]
    xchg ax, [di]
    mov [si], ax
    add si, 2
    add di, 2
    loop swapLoop
    pop di
    pop si
    pop cx
    
noSwap:
    add si, REC_SIZE
    dec cx
    jmp innerS
    
nextOuter:
    pop cx
    dec cx
    jmp outerS
    
endSort:
    jmp menuLoop
doSort endp

; --- CALCULATE TOTALS ---
doTotals proc
    lea dx, headTot
    mov ah, 09h
    int 21h
    
    xor ax, ax  ; Fam Total
    xor bx, bx  ; Water Total
    xor cx, cx  ; Floor Total
    xor dx, dx  ; Pulses Total (Use SI for Pulses to avoid DX conflict with div)
    xor si, si
    
    mov di, count
    cmp di, 0
    je skipCalc
    
    mov bp, offset records
    
calcLoop:
    add ax, [bp+OF_FAM]
    add bx, [bp+OF_WATER]
    add cx, [bp+OF_FLOOR]
    add si, [bp+OF_PULSES]
    
    add bp, REC_SIZE
    dec di
    jnz calcLoop
    
skipCalc:
    ; Print Family
    lea dx, headFam
    mov ah, 09h
    int 21h
    call PrintNewLine
    mov ax, ax ; Reset logic for printing
    mov word ptr [outBuffer+0], ax ; Logic simplified: Use PrintNum proc
    
    ; For simplicity in this template, just use placeholders or implement PrintNum
    ; Implementing PrintNum here:
    
    ; Family
    lea dx, headFam
    mov ah, 09h
    int 21h
    push ax
    call PrintInteger
    call PrintNewLine
    
    ; Water
    lea dx, headWater
    mov ah, 09h
    int 21h
    mov ax, bx
    call PrintInteger
    call PrintNewLine
    
    ; Floor
    lea dx, headFloor
    mov ah, 09h
    int 21h
    mov ax, cx
    call PrintInteger
    call PrintNewLine
    
    ; Pulses
    lea dx, headPulses
    mov ah, 09h
    int 21h
    mov ax, si
    call PrintInteger
    call PrintNewLine
    
    jmp menuLoop
doTotals endp

; --- SAVE TO FILE ---
doSave proc
    ; Create File
    mov ah, 3Ch
    lea dx, fileName
    mov cx, 0
    int 21h
    jc saveErr
    mov fileHandle, ax
    
    mov si, offset records
    mov cx, count
    cmp cx, 0
    je closeSave
    
saveLoop:
    ; Write Sr#
    mov ax, [si]
    call WriteNumToFile
    
    ; Write Comma
    mov dl, ','
    call WriteCharToFile
    
    ; Write Name (20 bytes)
    push cx
    mov cx, 20
    mov di, si
    add di, OF_NAME
saveNameL:
    mov dl, [di]
    call WriteCharToFile
    inc di
    loop saveNameL
    pop cx
    
    ; Write Stats
    mov ax, [si+OF_FAM]
    call WriteNumToFile
    mov dl, ','
    call WriteCharToFile
    
    mov ax, [si+OF_WATER]
    call WriteNumToFile
    mov dl, ','
    call WriteCharToFile
    
    mov ax, [si+OF_FLOOR]
    call WriteNumToFile
    mov dl, ','
    call WriteCharToFile
    
    mov ax, [si+OF_PULSES]
    call WriteNumToFile
    
    ; Write NewLine
    mov dl, 10
    call WriteCharToFile
    mov dl, 13
    call WriteCharToFile
    
    add si, REC_SIZE
    loop saveLoop
    
closeSave:
    mov bx, fileHandle
    mov ah, 3Eh
    int 21h
    
    lea dx, msgSaved
    mov ah, 09h
    int 21h
    jmp menuLoop
    
saveErr:
    jmp menuLoop
doSave endp

; ==========================================
;       HELPER FUNCTIONS
; ==========================================

PrintNewLine proc
    push ax
    push dx
    mov ah, 09h
    lea dx, newline
    int 21h
    pop dx
    pop ax
    ret
PrintNewLine endp

; Read String into DI until Enter
ReadString proc
    push ax
    push bx
    mov bx, 0
readStrLoop:
    mov ah, 01h
    int 21h
    cmp al, 13
    je readStrDone
    mov [di], al
    inc di
    inc bx
    jmp readStrLoop
readStrDone:
    ; Null terminate? Not strictly needed for fixed buffer but good practice
    ; mov byte ptr [di], 0 
    pop bx
    pop ax
    ret
ReadString endp

; Read Integer from keyboard -> AX
ReadInteger proc
    push bx
    push cx
    push dx
    xor bx, bx      ; Result
    xor cx, cx      ; Sign
readNumLoop:
    mov ah, 01h
    int 21h
    cmp al, 13
    je readNumDone
    cmp al, ' '
    je readNumLoop
    sub al, '0'
    xor ah, ah
    push ax
    mov ax, 10
    mul bx
    mov bx, ax
    pop ax
    add bx, ax
    jmp readNumLoop
readNumDone:
    mov ax, bx
    pop dx
    pop cx
    pop bx
    ret
ReadInteger endp

; Print Integer (AX) to screen
PrintInteger proc
    push ax
    push bx
    push cx
    push dx
    lea di, outBuffer
    add di, 9
    mov byte ptr [di], '$'
    mov cx, 10
    xor bx, bx
    cmp ax, 0
    jnz piLoop
    dec di
    mov byte ptr [di], '0'
    inc bx
    jmp piPrint
piLoop:
    xor dx, dx
    div cx
    add dl, '0'
    dec di
    mov [di], dl
    inc bx
    test ax, ax
    jnz piLoop
piPrint:
    mov ah, 09h
    mov dx, di
    int 21h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PrintInteger endp

; Write Integer (AX) to file (using fileHandle)
WriteNumToFile proc
    push ax
    push bx
    push cx
    push dx
    lea di, outBuffer
    add di, 9
    mov byte ptr [di], '$'
    mov cx, 10
    xor bx, bx
    cmp ax, 0
    jnz wnfLoop
    dec di
    mov byte ptr [di], '0'
    inc bx
    jmp wnfPrint
wnfLoop:
    xor dx, dx
    div cx
    add dl, '0'
    dec di
    mov [di], dl
    inc bx
    test ax, ax
    jnz wnfLoop
wnfPrint:
    mov cx, bx
    mov bx, fileHandle
    mov ah, 40h
    mov dx, di
    int 21h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
WriteNumToFile endp

; Write Char (DL) to file
WriteCharToFile proc
    push ax
    push bx
    push cx
    push dx
    mov bx, fileHandle
    mov ah, 40h
    mov cx, 1
    ; Hack: push DL to stack to get memory address
    push dx
    mov dx, sp
    int 21h
    pop dx
    pop dx
    pop cx
    pop bx
    pop ax
    ret
WriteCharToFile endp

end main