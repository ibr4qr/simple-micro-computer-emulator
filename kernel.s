;; display registers to configure
DISPLAY_WIDTH_REGISTER = $2000
DISPLAY_HEIGHT_REGISTER = $2001
;; ram base address the display should use
DISPLAY_VRAM_BASE_LO_REGISTER = $2003
DISPLAY_VRAM_BASE_HI_REGISTER = $2002
;; command register, for scrolling and cleaning
DISPLAY_COMMAND_REGISTER = $2005
;; configure cursor register, currently not used
DISPLAY_CONFIGURE_CURSOR_REGISTER = $2007
;; x and y coordinate for the cursor blinking
DISPLAY_CURSOR_X_REGISTER = $2008
DISPLAY_CURSOR_Y_REGISTER = $2009
;; scroll up and down registers
DISPLAY_SCROLL_BASE_REGISTER = $2004
DISPLAY_TOTAL_ROWS_REGISTER = $2006
;; uart registers
UART_DATA_REGISTER = $2321
UART_AVAILABLE_CHAR_REGISTER = $2322
;; bank selection register
BANK_SELECT_REGISTER = $6000


;; kernel display buffers
DISPLAY_WIDTH_BUFFER       = $0000
DISPLAY_HEIGHT_BUFFER      = $0001
DISPLAY_WIDTH_LAST_BUFFER  = $0002
DISPLAY_HEIGHT_LAST_BUFFER = $0003
;; BUFFERS used by the kernel
;; transform x, y cordinates to linear VRAM address
ADDR_LO    = $0006
ADDR_HI    = $0007
;; cursor x and y
CURSOR_X  = $0010
CURSOR_Y  = $0011
;; pointer to the string we want to print via stdin
STRING_PTR_LO  = $0046
STRING_PTR_HI  = $0047
;; compare strings routine buffers for input and output
STRING_A_BUFFER           = $0012
STRING_B_BUFFER           = $0014
STRING_COMPARE_RESULT_BUFFER = $0016
TMP_STRING_A_CHAR         = $0017
TMP_STRING_B_CHAR         = $0018
;; sleep 
SLP_LO     = $000A
SLP_HI     = $000B

;; the buffer to store the casted hex byte
PARSER_HEX_BYTE_HI = $004E
PARSER_HEX_BYTE_LO = $004F

;; TODO: understand where is this TMP used
TMP       = $000D

transform_temp = $0045
STRING_INDEX   = $0048

;; the input buffer the stdin uses to store
;; the input the user inserted
INPUT_BUFFER = $0200 ;; from $0200 to $0300  
INPUT_BUFFER_INDEX        = $0301  ;; index used to iterate over input buffer

;; any other program should place here the parser logic

;; THIS IS THE KERNEL PARSER 
;; Should be placed in general RAM, ( programs, data )
;; since we always run or the kernel or the programs
TOKEN_STRING = $0302 ;; token string maximum 10 characters
TOKEN_LIST = $0450 ;; the buffer to contain the token list, as plain strings, to $0470
TOKEN_STRING_COUNTER = $0471 ;; the token string counter
TOKEN_LIST_LENGTH = $0472 ;; the length of the token list
TOKEN_LIST_COUNTER = $0473 ;; index used to iterate over token list
TOKEN_LIST_LENGTH_COUNTER = $0474 ;; index 
TOKEN_COUNTER = $0475 ;; index
;; end kernel parser buffers

;; CONSTANTS 
VRAM_BASE = $2011
PROGRAM = $8000

PARSER_TEMP     =  $004D ;; this is a pointer to a word
PARSER_INDEX    = $004A ;; the index, the kernel parser uses to parse the input line

     .org $C000
MAIN:
	JSR INIT_CURSOR
	JSR INIT_DISPLAY
	
	;; load shell rom and jmp to it
	lda #0
	sta BANK_SELECT_REGISTER
	jmp PROGRAM

 
;----------------------------------------------------
; ParseHexWord
; Legge 2 byte HEX consecutivi da INPUT_BUFFER
; - PARSER_INDEX = posizione corrente
; - Restituisce: A = low, X = high
;----------------------------------------------------
ParseHexWordV2:
    ; parse primo byte
    JSR ParseHexByteV2
    STA PARSER_HEX_BYTE_HI 

    ; parse secondo byte
    JSR ParseHexByteV2
    STA PARSER_HEX_BYTE_LO

    LDX PARSER_HEX_BYTE_HI
    LDA PARSER_HEX_BYTE_LO

    LDA #0
    STA TOKEN_COUNTER
    RTS

;----------------------------------------------------
; ParseHexByte
; Converte 2 char ASCII hex in un byte
; - legge da INPUT_BUFFER a PARSER_INDEX
; - Restituisce A = valore
;----------------------------------------------------
ParseHexByteV2:
    ; high nibble
    LDY TOKEN_COUNTER
    LDA TOKEN_STRING,Y
    TAX
    LDA HexToNibbleTable,X
    ASL A
    ASL A
    ASL A
    ASL A
    STA transform_temp
    INC TOKEN_COUNTER

    ; low nibble
    LDY TOKEN_COUNTER 
    LDA TOKEN_STRING,Y
    TAX
    LDA HexToNibbleTable,X
    ORA transform_temp
    INC TOKEN_COUNTER
    RTS

IS_CLEAR_COMMAND:
	LDA #<INPUT_BUFFER
	STA STRING_A_BUFFER
	LDA #>INPUT_BUFFER
	STA STRING_A_BUFFER+1

	LDA #<CLEAR_COMMAND
	STA STRING_B_BUFFER
	LDA #>CLEAR_COMMAND
	STA STRING_B_BUFFER+1
	JSR COMPARE_STRINGS
	RTS



;; KERNEL ROUTINES
;; Read character from uart and put it in accumulator
;; then acknowledge the uart about that
READ_FROM_UART:
	LDA #$0
	STA UART_AVAILABLE_CHAR_REGISTER
	LDA UART_DATA_REGISTER 
	RTS

;; wait until the user enters something
;; put the content in A
GETCHAR:
scan_loop:
	LDA UART_AVAILABLE_CHAR_REGISTER
	CMP #1
	BNE scan_loop
	LDA #0
	STA UART_AVAILABLE_CHAR_REGISTER
	LDA UART_DATA_REGISTER
	CMP #$1B
	BEQ get_char_exit_control 
	RTS
get_char_exit_control:
	JSR CLEAR_SCREEN
	lda #0
	sta BANK_SELECT_REGISTER
	jmp PROGRAM



;; wait till the user input has entered a string
GET_INPUT:
get_input_char:
	JSR GETCHAR
	CMP #$7F
	BEQ get_input_cancel
	CMP #$2D
	BEQ get_input_finish
	JSR ECHO
	JMP get_input_char
get_input_cancel:
	JSR CANCEL_LAST_CHARACTER
	JMP get_input_char
get_input_finish:
	JSR NULL_TERMINATE_INPUT_BUFFER
	RTS

;; Print char in the current cursor position and advance by one
PRINT_CHAR:
   	JSR PUT_CHAR
	JSR ADVANCE_CURSOR
	RTS
;; Print char in the current cursor position
PUT_CHAR:
    	LDY #$0
    	STA (ADDR_LO),Y
	RTS

;; TODO: parse decimal
PRINT_STRING:
	LDA #$0
	STA STRING_INDEX
print_string_print_char:
	LDY STRING_INDEX	
	LDA (STRING_PTR_LO), Y
	BEQ print_string_done
        CMP #$5C ;; example of carriage return
	BEQ print_string_parse_control_char
	CMP #$0A
	BEQ print_string_carriage_return
	JSR PRINT_CHAR
	INC STRING_INDEX 
	JMP print_string_print_char
	
print_string_parse_control_char:
	;; check what control we are dealing with
	INC STRING_INDEX 
	LDA (STRING_PTR_LO), Y
	CMP #$6E
	BEQ print_string_carriage_return

print_string_carriage_return:
	INC CURSOR_X
	LDA #0
	STA CURSOR_Y
	JSR PLACE_CURSOR
	INC STRING_INDEX 
	JMP print_string_print_char

	

print_number:
	INC STRING_INDEX
	LDA (STRING_PTR_LO), Y
	CMP #$78
	BEQ print_hex
print_hex:
	INC STRING_INDEX
	PLA
	LDA #$00
	JSR PrtHex
	JMP print_string_print_char
	

print_string_done:
	RTS


ECHO:
	JSR INSERT_IN_INPUT_BUFFER
	JSR PRINT_CHAR
	RTS

;; Input buffer actions start 
; put in input buffer the value in register A
; then increment the address
INSERT_IN_INPUT_BUFFER:
	LDY INPUT_BUFFER_INDEX
	STA INPUT_BUFFER, Y
	INC INPUT_BUFFER_INDEX
	RTS

NULL_TERMINATE_INPUT_BUFFER:
	LDA #0
	LDY INPUT_BUFFER_INDEX
	STA INPUT_BUFFER, Y
	STA INPUT_BUFFER_INDEX
	RTS

GO_TO_NEXT_ROW:
	LDA CURSOR_X
	CMP DISPLAY_HEIGHT_LAST_BUFFER
	BEQ go_to_next_row_scroll
go_to_next_row_increment:
	INC CURSOR_X
	LDA #0
	STA CURSOR_Y
	JSR PLACE_CURSOR
	RTS

go_to_next_row_scroll:
	JSR SCROLL_DOWN
	JMP go_to_next_row_increment

CANCEL_LAST_CHARACTER:
cancel_last_character_check_x:
	LDA CURSOR_X
	CMP #0
	BEQ cancel_last_character_check_y

cancel_last_character_check_y:
	LDA CURSOR_Y
	CMP #0
	BEQ cancel_last_character_finish
	
	;; This put char is needed to remove the blinking cursor
	;; Find a better solution
	LDA #$00
	JSR PUT_CHAR
	
	;; remove the character from display
	;; and from user input buffer
	JSR BACK_CURSOR
	JSR PUT_CHAR
	DEC INPUT_BUFFER_INDEX	
	LDY INPUT_BUFFER_INDEX
	STA INPUT_BUFFER, Y

cancel_last_character_finish:
	RTS
;; Input buffer actions end



; for example STRING_A_BUFFER and STRING_B_BUFFER
; The callee code, has to put the two string address in STRING_A_BUFFER and STRING_B_BUFFER
; The result is put in STRING_COMPARE_RESULT_BUFFER, 1 is for different strings 0 for same string 

COMPARE_STRINGS:
compare_string_init:
	LDY #0
compare_string_check_equality:
	LDA (STRING_A_BUFFER), Y
 	STA TMP_STRING_A_CHAR
	LDA (STRING_B_BUFFER), Y
	STA TMP_STRING_B_CHAR

	LDA TMP_STRING_A_CHAR
	CMP TMP_STRING_B_CHAR 

	BEQ compare_string_checkend
	JMP compare_string_not_equal

compare_string_not_equal:
	LDA #1
	STA STRING_COMPARE_RESULT_BUFFER
   	RTS

compare_string_checkend:
	CMP #0         
	BEQ compare_string_equal

	INY
	JMP compare_string_check_equality

compare_string_equal:
	LDA #0
	STA STRING_COMPARE_RESULT_BUFFER
	RTS

CLEAR_SCREEN:
	LDA #1
    	STA DISPLAY_COMMAND_REGISTER
	JSR INIT_CURSOR
    	RTS

SCROLL_DOWN:
    LDA #2
    STA DISPLAY_COMMAND_REGISTER
    RTS

;; sleep routines
SLEEP:
sleep_increment:
	INC SLP_LO ; 3 clock cycles
	BEQ sleep_carry ; 2 clock cycles
	JMP sleep_increment
sleep_carry:	
	INC SLP_HI   ; 3 clock cycles
	BEQ sleep_return     ; 2 clock cycles
	JMP sleep_increment 
sleep_return: 
	LDA #$0
	STA SLP_LO
	STA SLP_HI
	RTS ; 1 clock cycle


INIT_DISPLAY:
	LDA DISPLAY_HEIGHT_REGISTER
	STA DISPLAY_HEIGHT_BUFFER
	STA DISPLAY_HEIGHT_LAST_BUFFER
	DEC DISPLAY_HEIGHT_LAST_BUFFER

	LDA DISPLAY_WIDTH_REGISTER
	
	STA DISPLAY_WIDTH_BUFFER
	STA DISPLAY_WIDTH_LAST_BUFFER
	DEC DISPLAY_WIDTH_LAST_BUFFER

	LDA #>VRAM_BASE
	STA DISPLAY_VRAM_BASE_HI_REGISTER
	
	LDA #<VRAM_BASE
	STA DISPLAY_VRAM_BASE_LO_REGISTER
	RTS

INIT_CURSOR:
	LDA #0
	STA CURSOR_X
	LDA #0
	STA CURSOR_Y
	JSR PLACE_CURSOR
	RTS

ADVANCE_CURSOR:
    INC CURSOR_Y
    LDA CURSOR_Y
    CMP DISPLAY_WIDTH_BUFFER
    BCC advance_cursor_commit

    LDA #0
    STA CURSOR_Y
    INC CURSOR_X
    LDA CURSOR_X
    CMP DISPLAY_HEIGHT_BUFFER
    BCC advance_cursor_commit

    ; fine schermo → scroll ring buffer
    LDA #2
    STA DISPLAY_COMMAND_REGISTER

    LDA DISPLAY_HEIGHT_LAST_BUFFER
    STA CURSOR_X
    LDA #0
    STA CURSOR_Y
advance_cursor_commit:
    JSR PLACE_CURSOR
    RTS

;; move back
BACK_CURSOR:
	;; check if the user is pressing back when the
	;; cursor is positioned in the first column
	LDA CURSOR_Y

	;; if so we need to get to the last column of the previous row
	BEQ back_cursor_prev_row
	
	;; go to the previous column
	DEC CURSOR_Y

	;; place cursor
	JMP back_cursor_commit
back_cursor_prev_row:
	LDA DISPLAY_WIDTH_LAST_BUFFER
	STA CURSOR_Y
	LDA CURSOR_X
	BEQ back_cursor_commit ; if at (0,0), stay
	DEC CURSOR_X
back_cursor_commit:
	JSR PLACE_CURSOR
	RTS

; Input: 
;   CURSOR_X 
;   CURSOR_Y
; Output:
;   ADDR_LO / ADDR_HI = indirizzo assoluto in VRAM
PLACE_CURSOR:
    ;; change cursor position in display registers
    LDA CURSOR_X
    STA DISPLAY_CURSOR_X_REGISTER
    LDA CURSOR_Y
    STA DISPLAY_CURSOR_Y_REGISTER

    ; -----------------------------------
    ; Calcola (CURSOR_X + DISPLAY_SCROLL_BASE) % DISPLAY_TOTAL_ROWS
    ; -----------------------------------
    LDA DISPLAY_SCROLL_BASE_REGISTER  ; A = base di scroll
    CLC
    ADC CURSOR_X                      ; somma la riga corrente
   CMP DISPLAY_TOTAL_ROWS_REGISTER
         ; overflow?
    BCC no_wrap_scroll_row
    SBC DISPLAY_TOTAL_ROWS_REGISTER
           ; modulo TOTAL_ROWS
no_wrap_scroll_row:
    STA TMP        ; TMP = riga fisica effettiva

    ; -----------------------------------
    ; Moltiplica TMP * DISPLAY_WIDTH
    ; risultato in ADDR_HI:ADDR_LO
    ; -----------------------------------
    LDA #0
    STA ADDR_LO
    STA ADDR_HI
    LDX TMP
    BEQ MULT_DONE

MULT_LOOP:
    CLC
    LDA ADDR_LO
    ADC DISPLAY_WIDTH_BUFFER 
    STA ADDR_LO
    LDA ADDR_HI
    ADC #0
    STA ADDR_HI
    DEX
    BNE MULT_LOOP
MULT_DONE:

    ; -----------------------------------
    ; Aggiungi CURSOR_Y
    ; -----------------------------------
    CLC
    LDA ADDR_LO
    ADC CURSOR_Y
    STA ADDR_LO
    LDA ADDR_HI
    ADC #0
    STA ADDR_HI

    ; -----------------------------------
    ; Aggiungi VRAM_BASE
    ; -----------------------------------
    CLC
    LDA ADDR_LO
    ADC #<VRAM_BASE
    STA ADDR_LO
    LDA ADDR_HI
    ADC #>VRAM_BASE
    STA ADDR_HI

    RTS


PLACE_CURSOR_AT_START:
	LDA #$0
	STA CURSOR_X
	STA CURSOR_Y
	JSR PLACE_CURSOR
	RTS


;----------------------------------------------------
; ParseHexWord
; Legge 2 byte HEX consecutivi da INPUT_BUFFER
; - PARSER_INDEX = posizione corrente
; - Restituisce: A = low, X = high
;----------------------------------------------------
ParseHexWord:
    ; parse primo byte
    JSR ParseHexByte
    STA PARSER_HEX_BYTE_HI 

    ; parse secondo byte
    JSR ParseHexByte
    STA PARSER_HEX_BYTE_LO

    LDX PARSER_HEX_BYTE_HI
    LDA PARSER_HEX_BYTE_LO
    RTS

;----------------------------------------------------
; ParseHexByte
; Converte 2 char ASCII hex in un byte
; - legge da INPUT_BUFFER a PARSER_INDEX
; - Restituisce A = valore
;----------------------------------------------------
ParseHexByte:
    ; high nibble
    LDY PARSER_INDEX
    LDA INPUT_BUFFER,Y
    TAX
    LDA HexToNibbleTable,X
    ASL A
    ASL A
    ASL A
    ASL A
    STA transform_temp
    INC PARSER_INDEX

    ; low nibble
    LDY PARSER_INDEX
    LDA INPUT_BUFFER,Y
    TAX
    LDA HexToNibbleTable,X
    ORA transform_temp
    INC PARSER_INDEX
    RTS

PrtHex:
    PHA             ; Salva A (valore originale)
    
    ; 1. Stampa il nibble ALTO
    LSR A           ; Sposta i 4 bit alti
    LSR A
    LSR A
    LSR A
    TAX             ; Sposta il nibble alto in X (indice della tabella)
    LDA HEX_CHARS,X ; Carica il carattere ASCII
    JSR PRINT_CHAR      ; Stampa

    ; 2. Stampa il nibble BASSO
    PLA             ; Ripristina A (valore originale)
    AND #$0F        ; Isola il nibble basso
    TAX             ; Sposta il nibble basso in X
    LDA HEX_CHARS,X ; Carica il carattere ASCII
    JSR PRINT_CHAR      ; Stampa
    
    RTS             ; Ritorna


LOAD_PROGRAM_AND_RUN:
	sta BANK_SELECT_REGISTER
	jsr CLEAR_SCREEN 
	jsr INIT_CURSOR
	jmp PROGRAM
	rts


HexToNibbleTable:
        ; Lookup table for 0–F (ASCII → hex nibble)
        ; 00 = invalid (not hex)
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 00–07
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 08–0F
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 10–17
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 18–1F
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 20–27
        .byte $00,$00,$00,$00,$00,$00,$00,$00  ; 28–2F
        .byte $00,$01,$02,$03,$04,$05,$06,$07  ; '0'–'7'
        .byte $08,$09,$00,$00,$00,$00,$00,$00  ; '8','9'
        .byte $00,$0A,$0B,$0C,$0D,$0E,$0F,$00  ; 'A'–'G'
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$0A,$0B,$0C,$0D,$0E,$0F,$00  ; 'a'–'g'
        .byte $00,$00,$00,$00,$00,$00,$00,$00

HEX_CHARS:
    .BYTE "0123456789ABCDEF"

SAY_SOMETHING_STRING: .byte "Hello world\n"
			.byte 0
CLEAR_COMMAND: .byte "clear"
		.byte 0

SAMPLE_STRING:	.byte "Ciao %x\n"
		.byte 0

SCROLL_COMMAND: .byte "scroll"
				.byte 0

BANK_TOKEN: 	.byte "bank"
		.byte 0

WOZMON_TOKEN:	.byte "wozmon"
		.byte 0

BASIC_TOKEN: 	.byte "basic"
		.byte 0


KERNEL_GREETING_MESSAGE: .byte "Welcome to the kernel\n"
			 .byte 0
BASIC_GREETING_MESSAGE: .byte "Welcome to Basic\n"
			.byte 0

EXIT_APPLICATION_COMMAND:  .byte "exit"
			   .byte 0


	.org $FF00
printf: 			JMP PRINT_STRING 		;; FF00
scanf:  			JMP GET_INPUT	  		;; FF03
sleep: 				JMP SLEEP			;; FF06
carriage_return: 		JMP GO_TO_NEXT_ROW		;; FF09
parse_hex_word:			JMP ParseHexWord		;; FF0C
parse_hex_byte:			JMP ParseHexByte		;; FF0F
clear_display:			JMP CLEAR_SCREEN		;; FF12
prt_hex: 			JMP PrtHex			;; FF15
print_char: 			JMP PRINT_CHAR			;; FF18
compare_strings:		JMP COMPARE_STRINGS		;; FF1B
init_cursor: 			JMP INIT_CURSOR			;; FF1E
	.org $FF25
load_program_internal:		JMP LOAD_PROGRAM_AND_RUN	;; FF25

; vectors
    .org $FFFA
NMI_VEC:   .word 0      ; NMI handler (none for now)
RESET_VEC: .word MAIN   ; Reset handler -> your program start
IRQ_VEC:   .word 0      ; IRQ/BRK handler (none for now)
