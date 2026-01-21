; crt0.s - minimal startup for cc65 (bare metal, 6502)

    .export __STARTUP__ : absolute = 1   ; force inclusion
    .import _main                        ; C entry point

; ---------------------------------------------------------------------------
; Zero-page runtime symbols required by cc65
; ---------------------------------------------------------------------------
.segment "ZEROPAGE"
.exportzp ptr1          ; compiler temporary pointer (used for indirects)
ptr1:   .res 2
.exportzp ptr2
ptr2: 	.res 2
.exportzp ptr3
ptr3: 	.res 2
.exportzp ptr4
ptr4:   .res 2

.exportzp sp        ; actual C stack pointer (used by compiler)
sp:     .res 2 

.exportzp sreg      ; temporary storage for A/X 16-bit ops
sreg:   .res 2

.exportzp tmp1      ; compiler temp (used for expressions)
tmp1:   .res 1
.exportzp tmp2
tmp2:	.res 1
.exportzp tmp3
tmp3:	.res 1
.exportzp tmp4
tmp4:	.res 1


; ---------------------------------------------------------------------------

.segment "STARTUP"

_startup:
    lda #$FF         ; Low byte of C stack start
    sta sp           ; Store FF into sp (low byte)
    lda #$02         ; High byte of C stack start
    sta sp+1         ; Store 02 into sp+1 (high byte)

    jsr _main       ; call C main()
    jmp * ; hang if main returns

; ---------------------------------------------------------------------------
; Minimal stubs for routines the compiler expects
; ---------------------------------------------------------------------------

.export incsp2, decsp2, popax, ldax0sp, stax0sp, subysp, addysp, addeq0sp, ldptr10sp,pushw0sp,incsp4,ldaxysp,pusha, addeqysp, decsp4, staxysp, incax2, leaa0sp, leaaxsp, incax1,incsp5, incsp1, pushwysp, tosmula0, mul8x8, incaxy, incsp6, tosdiva0,tosmoda0, incsp8, incsp7, mulax7, incax3, incax4, ldaxi, decsp7, decsp6,ldptr1ysp, ldaxidx,incax7,decsp3,axlong, incax8, negax, pusheax, staspidx,subeqysp,toseqeax,toslcmp,aslax1, decsp5, incsp3, tosaddax, pushwidx, incax6, mulax3, tosicmp, _memcpy, decaxy, decsp1, mulax10, decax1
.exportzp c_sp

.segment "CODE"

; C stack pointer variable (in ZP)
c_sp = sp

.export         push0, pusha0, pushax, jmpvec

jmpvec: jmp     $FFFF

push0:  lda     #0
pusha0: ldx     #0

.proc   pushax

        pha                     ; (3)
        lda     c_sp            ; (6)
        sec                     ; (8)
        sbc     #2              ; (10)
        sta     c_sp            ; (13)
        bcs     @L1             ; (17)
        dec     c_sp+1          ; (+5)
@L1:    ldy     #1              ; (19)
        txa                     ; (21)
        sta     (c_sp),y        ; (27)
        pla                     ; (31)
        dey                     ; (33)
.if .cap(CPU_HAS_ZPIND)
        sta     (c_sp)          ; (37)
.else
        sta     (c_sp),y        ; (38)
.endif
        rts                     ; (44/43)

.endproc


.proc   popax

        ldy     #1
        lda     (c_sp),y        ; get hi byte
        tax                     ; into x
.if .cap(CPU_HAS_ZPIND)
        lda     (c_sp)          ; get lo byte
.else
        dey
        lda     (c_sp),y        ; get lo byte
.endif

.endproc


.proc   incsp2

        inc     c_sp            ; 5
        beq     @L1             ; 2
        inc     c_sp            ; 5
        beq     @L2             ; 2
        rts

@L1:    inc     c_sp            ; 5
@L2:    inc     c_sp+1          ; 5
        rts

.endproc

.proc   decsp2

        lda     c_sp
        sec
        sbc     #2
        sta     c_sp
        bcc     @L1
        rts

@L1:    dec     c_sp+1
        rts

.endproc

ldax0sp:
        ldy     #1
ldaxysp:
        lda     (c_sp),y        ; get high byte
        tax                     ; and save it
        dey                     ; point to lo byte
        lda     (c_sp),y        ; load low byte
        rts


.proc   subysp

        tya
        eor     #$ff
        sec
        adc     c_sp
        sta     c_sp
        bcs     @L1
        dec     c_sp+1
@L1:    rts

.endproc


addysp1:
        iny
addysp: pha                     ; Save A
        clc
        tya                     ; Get the value
        adc     c_sp            ; Add low byte
        sta     c_sp            ; Put it back
        bcc     @L1             ; If no carry, we're done
        inc     c_sp+1          ; Inc high byte
@L1:    pla                     ; Restore A
        rts


.proc   incsp4

        ldy     #4
        jmp     addysp

.endproc


pushw0sp:
        ldy     #3
pushwysp:
        lda     c_sp            ; 3
        sbc     #2              ; 4
        sta     c_sp            ; 3
        bcs     @L1             ; 3(+1)
        dec     c_sp+1          ; (5)
@L1:    lda     (c_sp),y        ; 5 =16
        tax                     ; 2
        dey                     ; 2
        lda     (c_sp),y        ; 5
        ldy     #$00            ; 2
        sta     (c_sp),y        ; 5
        iny                     ; 2
        txa                     ; 2
        sta     (c_sp),y        ; 5
        rts


ldptr10sp:
        ldy     #1
ldptr1ysp:
        lda     (c_sp),y        ; get high byte
        sta     ptr1+1          ; and save it
        dey                     ; point to lo byte
        lda     (c_sp),y        ; load low byte
        sta     ptr1
        rts


addeq0sp:
        ldy     #0
addeqysp:
        clc
        adc     (c_sp),y
        sta     (c_sp),y
        pha
        iny
        txa
        adc     (c_sp),y
        sta     (c_sp),y
        tax
        pla
        rts

stax0sp:
        ldy     #0
staxysp:
        sta     (c_sp),y
        iny
        pha
        txa
        sta     (c_sp),y
        pla
        rts

pusha0sp:
        ldy     #$00
pushaysp:
        lda     (c_sp),y
pusha:  ldy     c_sp            ; (3)
        beq     @L1             ; (6)
        dec     c_sp            ; (11)
        ldy     #0              ; (13)
        sta     (c_sp),y        ; (19)
        rts                     ; (25)

@L1:    dec     c_sp+1          ; (11)
        dec     c_sp            ; (16)
        sta     (c_sp),y        ; (22)
        rts     ; (28)


.proc   decsp4

        lda     c_sp
        sec
        sbc     #4
        sta     c_sp
        bcc     @L1
        rts

@L1:    dec     c_sp+1
        rts

.endproc

.proc   incax2

        adc     #2
        bcc     @L9
        inx
@L9:    rts

.endproc


leaa0sp:
        ldx     #$00
leaaxsp:
        clc
        adc     c_sp
        pha
        txa
        adc     c_sp+1
        tax
        pla
        rts


.proc   incax1
        adc     #1
        bcc     @L9

        inx
@L9:    rts

.endproc


.proc   incsp5

        ldy     #5
        jmp     addysp

.endproc

.proc   incsp1

        inc     c_sp
        bne     @L1
        inc     c_sp+1
@L1:    rts

.endproc

tosmula0:
tosumula0:
        sta     ptr4
mul8x16:jsr     popptr1         ; Get left operand (Y=0 by popptr1)

        tya                     ; Clear byte 1
        ldy     #8              ; Number of bits
        ldx     ptr1+1          ; check if lhs is 8 bit only
        beq     mul8x8          ; Do 8x8 multiplication if high byte zero
mul8x16a:
        sta     ptr4+1          ; Clear byte 2

        lsr     ptr4            ; Get first bit into carry
@L0:    bcc     @L1

        clc
        adc     ptr1
        tax
        lda     ptr1+1          ; hi byte of left op
        adc     ptr4+1
        sta     ptr4+1
        txa

@L1:    ror     ptr4+1
        ror     a
        ror     ptr4
        dey
        bne     @L0
        tax
        lda     ptr4            ; Load the result
        rts



mul8x8:
        lsr     ptr4            ; Get first bit into carry
@L0:    bcc     @L1
        clc
        adc     ptr1
@L1:    ror
        ror     ptr4
        dey
        bne     @L0
        tax
        lda     ptr4            ; Load the result
        rts                     ; Done


.proc   popptr1                 ; 14 bytes (four usages = at least 2 bytes saved)
        ldy     #1
        lda     (c_sp),y        ; get hi byte
        sta     ptr1+1          ; into ptr hi
        dey                     ; dey even for for 65C02 here to have Y=0 at exit!
.if .cap(CPU_HAS_ZPIND)
        lda     (c_sp)          ; get lo byte
.else
        lda     (c_sp),y        ; get lo byte
.endif
        sta     ptr1            ; to ptr lo
        jmp     incsp2
.endproc


incax4: ldy     #4
incaxy: sty     tmp1
        adc     tmp1
        bcc     @L9
        inx
@L9:    rts


.proc   incsp6

        ldy     #6
        jmp     addysp

.endproc


tosdiva0:
        ldx     #0
tosdivax:
        jsr     popsargsudiv16  ; Get arguments from stack, adjust sign
                                ; and do the division
        ldx     ptr1+1          ; Load high byte of result

; Adjust the sign of the result. tmp1 contains the high byte of the left
; operand, tmp2 contains the high byte of the right operand.

        lda     tmp1
        eor     tmp2
        bpl     Pos             ; Jump if sign of result positive

; Result is negative

        lda     ptr1            ; Load low byte of result
        jmp     negax           ; Adjust the sign

; Result is positive

Pos:    lda     ptr1            ; Load low byte of result
        rts

_abs:   cpx     #$00            ; Test hi byte
        bpl     L1              ; Don't touch if positive
negax:  clc
        eor     #$FF
        adc     #1
        pha
        txa
        eor     #$FF
        adc     #0
        tax
        pla
 L1:    rts


 popsargsudiv16:
        stx     tmp2            ; Remember sign
        cpx     #0
        bpl     L11
        jsr     negax           ; Negate accumulator
L11:     sta     ptr4
        stx     ptr4+1          ; Save right operand

        jsr     popax
        stx     tmp1            ; Remember sign
        cpx     #0
        bpl     L22
        jsr     negax
L22:     sta     ptr1
        stx     ptr1+1
        jmp     udiv16            ; Call the division



udiv16: lda     #0
        sta     sreg+1
        ldy     #16
        ldx     ptr4+1
        beq     udiv16by8a

L000:     asl     ptr1
        rol     ptr1+1
        rol     a
        rol     sreg+1

        tax
        cmp     ptr4
        lda     sreg+1
        sbc     ptr4+1
        bcc     L111

        sta     sreg+1
        txa
        sbc     ptr4
        tax
        inc     ptr1

L111:     txa
        dey
        bne     L000
        sta     sreg
        rts


udiv16by8a:
@L00:    asl     ptr1
        rol     ptr1+1
        rol     a
        bcs     @L11

        cmp     ptr4
        bcc     @L22
@L11:    sbc     ptr4
        inc     ptr1

@L22:    dey
        bne     @L00
        sta     sreg
        rts


tosmoda0:
        ldx     #0
tosmodax:
        jsr     popsargsudiv16  ; Get arguments from stack, adjust sign
                                ; and do the division
        lda     sreg            ; Load low byte of result
        ldx     sreg+1          ; Load high byte of result

; Adjust the sign of the result. tmp1 contains the high byte of the left
; operand, tmp2 contains the high byte of the right operand. The sign of
; the result of the modulo operation is the same as that of the left
; operand

        bit     tmp1
        bpl     Poss             ; Jump if sign of result positive

; Result is negative

        jmp     negax           ; Adjust the sign

; Result is positive

Poss:    rts

.proc   incsp8

        ldy     #8
        jmp     addysp

.endproc


.proc   incsp7

        ldy     #7
        jmp     addysp

.endproc

.proc   mulax7

        sta     ptr1
        stx     ptr1+1
        asl     a
        rol     ptr1+1                  ; * 2
        asl     a
        rol     ptr1+1                  ; * 4
        asl     a
        rol     ptr1+1                  ; * 8
        sec
        sbc     ptr1
        pha
        txa
        eor     #$ff
        adc     ptr1+1                  ; * (8 - 1)
        tax
        pla
        rts

.endproc

.proc   incax3

        ldy     #3
        jmp     incaxy

.endproc

ldaxi:  ldy     #1
ldaxidx:
        sta     ptr1
        stx     ptr1+1
        lda     (ptr1),y
        tax
        dey
        lda     (ptr1),y
	rts


.proc   decsp7

        lda     c_sp
        sec
        sbc     #7
        sta     c_sp
        bcc     @L111
        rts

@L111:    dec     c_sp+1
        rts

.endproc

.proc   decsp6

        lda     c_sp
        sec
        sbc     #6
        sta     c_sp
        bcc     @L111111
        rts

@L111111:    dec     c_sp+1
        rts

.endproc

.proc   incax7

        ldy     #7
        jmp     incaxy

.endproc

.proc   decsp3

        lda     c_sp
        sec
        sbc     #3
        sta     c_sp
        bcc     @L12223
        rts

@L12223:    dec     c_sp+1
        rts

.endproc


axlong: ldy     #$ff
        cpx     #$80            ; Positive?
        bcs     store           ; No, apply $FF

axulong:
        ldy     #0
store:  sty     sreg
        sty     sreg+1
        rts

.proc   incax8

        ldy     #8
        jmp     incaxy

.endproc


pushl0:
        lda     #0
        tax
push0ax:
        ldy     #$00
        sty     sreg
        sty     sreg+1
pusheax:
        pha                     ; decsp will destroy A (but not X)
        jsr     decsp4
        ldy     #3
        lda     sreg+1
        sta     (c_sp),y
        dey
        lda     sreg
        sta     (c_sp),y
        dey
        txa
        sta     (c_sp),y
        pla
        dey
        sta     (c_sp),y
        rts

.proc   staspidx

        pha
        sty     tmp1            ; Save Index
        ldy     #1
        lda     (c_sp),y
        sta     ptr1+1
        dey
        lda     (c_sp),y
        sta     ptr1            ; Pointer now in ptr1
        ldy     tmp1            ; Restore offset
        pla                     ; Restore value
        sta     (ptr1),y        ; Store
        jmp     incsp2          ; Drop address

.endproc


subeq0sp:
        ldy     #0
subeqysp:
        sec
        eor     #$FF
        adc     (c_sp),y
        sta     (c_sp),y
        pha                     ; Save low byte
        iny
        txa
        eor     #$FF
        adc     (c_sp),y
        sta     (c_sp),y
        tax
        pla                     ; Restore low byte
        rts

toseqeax:
        jsr     toslcmp         ; Set flags
        jmp     booleq          ; Convert to boolean

boolne: bne     ret1
ret0:   ldx     #$00
        txa
        rts


booleq: bne     ret0
ret1:   ldx     #$00
        lda     #$01
        rts


toslcmp:
        sta     ptr1
        stx     ptr1+1          ; EAX now in sreg:ptr1

        ldy     #$03
        lda     (c_sp),y
        sec
        sbc     sreg+1
        bne     toslcmpL4

        dey
        lda     (c_sp),y
        cmp     sreg
        bne     toslcmpL1

        dey
        lda     (c_sp),y
        cmp     ptr1+1
        bne     toslcmpL1

        dey
        lda     (c_sp),y
        cmp     ptr1

toslcmpL1:     php                     ; Save flags
        jsr     incsp4          ; Drop TOS
        plp                     ; Restore the flags
        beq     toslcmpL2
        bcs     toslcmpL3
        lda     #$FF            ; Set the N flag
toslcmpL2:     rts

toslcmpL3:     lda     #$01            ; Clear the N flag
        rts

toslcmpL4:     bvc     toslcmpL5
        eor     #$FF            ; Fix the N flag if overflow
        ora     #$01            ; Clear the Z flag
toslcmpL5:     php                     ; Save flags
        jsr     incsp4          ; Drop TOS
        plp                     ; Restore flags
        rts


aslax1:
shlax1: stx     tmp1
        asl     A
        rol     tmp1
        ldx     tmp1
        rts


.proc   decsp5

        lda     c_sp
        sec
        sbc     #5
        sta     c_sp
        bcc     @L111r
        rts

@L111r:    dec     c_sp+1
        rts

.endproc


.proc   incsp3

        ldy     #3
        jmp     addysp

.endproc


tosadda0:
        ldx     #0
tosaddax:
        clc                     ; (2)
        ldy     #0              ; (4)
        adc     (c_sp),y        ; (9) lo byte
        iny                     ; (11)
        sta     tmp1            ; (14) save it
        txa                     ; (16)
        adc     (c_sp),y        ; (21) hi byte
        tax                     ; (23)
        clc                     ; (25)
        lda     c_sp            ; (28)
        adc     #2              ; (30)
        sta     c_sp            ; (33)
        bcc     tosadda0L1              ; (36)
        inc     c_sp+1          ; (-1+5)
tosadda0L1:     lda     tmp1            ; (39) restore low byte

        rts                     ; (6502: 45 cycles, 26 bytes <-> 65SC02: 42 cycles, 22 bytes )


pushw:  ldy     #1
pushwidx:
        sta     ptr1
        stx     ptr1+1
pushptr1idx:
        lda     (ptr1),y
        tax
        dey
        lda     (ptr1),y
        jmp     pushax



.proc   incax6

        ldy     #6
        jmp     incaxy

.endproc


.proc   mulax3

        sta     ptr1
        stx     ptr1+1
        asl     a
        rol     ptr1+1
        clc
        adc     ptr1
        pha
        txa
        adc     ptr1+1
        tax
        pla
        rts

.endproc


tosicmp0:
        ldx     #$00

tosicmp:
        sta     sreg
        stx     sreg+1          ; Save ax

        ldy     #$00
        lda     (c_sp),y        ; Get low byte
        tax
        inc     c_sp            ; 5
        bne     @tosicmpL1             ; 3
        inc     c_sp+1          ; (5)
@tosicmpL1:
        lda     (c_sp),y        ; Get high byte
        inc     c_sp            ; 5
        bne     @tosicmpL2             ; 3
        inc     c_sp+1          ; (5)

; Do the compare.

@tosicmpL2:    sec
        sbc     sreg+1          ; Compare high byte
        bne     @tosicmpL4
        cpx     sreg            ; Compare low byte
        beq     @tosicmpL3
        adc     #$FF            ; If the C flag is set then clear the N flag
        ora     #$01            ; else set the N flag
@tosicmpL3:    rts

@tosicmpL4:    bvc     @tosicmpL3
        eor     #$FF            ; Fix the N flag if overflow
        ora     #$01            ; Clear the Z flag
        rts


_memcpy:
        jsr     _memcpy_getparams

_memcpy_upwards:                ; assert Y = 0
        ldx     ptr3+1          ; Get high byte of n
        beq     _memcpy_L2      ; Jump if zero

_memcpy_L1:
        .repeat 2               ; Unroll this a bit to make it faster...
        lda     (ptr1),Y        ; copy a byte
        sta     (ptr2),Y
        iny
        .endrepeat
        bne     _memcpy_L1
        inc     ptr1+1
        inc     ptr2+1
        dex                     ; Next 256 byte block
        bne     _memcpy_L1      ; Repeat if any

        ; the following section could be 10% faster if we were able to copy
        ; back to front - unfortunately we are forced to copy strict from
        ; low to high since this function is also used for
        ; memmove and blocks could be overlapping!
        ; {
_memcpy_L2:                     ; assert Y = 0
        ldx     ptr3            ; Get the low byte of n
        beq     _memcpy_done    ; nothing to copy

_memcpy_L3:
        lda     (ptr1),Y        ; copy a byte
        sta     (ptr2),Y
        iny
        dex
        bne     _memcpy_L3

        ; }

_memcpy_done:
        jmp     popax           ; Pop ptr and return as result


; ----------------------------------------------------------------------
; Get the parameters from stack as follows:
;
;       size            --> ptr3
;       src             --> ptr1
;       dest            --> ptr2
;       First argument (dest) will remain on stack and is returned in a/x!


_memcpy_getparams:              ; IMPORTANT! Function has to leave with Y=0!
        sta     ptr3
        stx     ptr3+1          ; save n to ptr3

        jsr     popptr1         ; save src to ptr1

                                ; save dest to ptr2
        iny                     ; Y=0 guaranteed by popptr1, we need '1' here...
                                ; (direct stack access is three cycles faster
                                ; (total cycle count with return))
        lda     (c_sp),y
        tax
        stx     ptr2+1          ; save high byte of ptr2
        dey                     ; Y = 0
        lda     (c_sp),y        ; Get ptr2 low
        sta     ptr2
        rts



.proc   decaxy

        sty     tmp1
        sbc     tmp1
        bcs     @L9
        dex
@L9:    rts

.endproc


.proc   decsp1

        ldy     c_sp
        bne     @L11111
        sbc     c_sp+1

@L11111: 
	sbc    c_sp
        rts

.endproc


.proc   mulax10

        sta     ptr1
        stx     ptr1+1
        asl     a
        rol     ptr1+1
        asl     a
        rol     ptr1+1
        clc
        adc     ptr1
        sta     ptr1
        txa
        adc     ptr1+1
        asl     ptr1
        rol     a
        tax
        lda     ptr1
        rts

.endproc


.proc   decax1

        sbc     #1
        bcs     @L9
        dex
@L9:    rts

.endproc
