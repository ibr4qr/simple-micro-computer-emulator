printf = 			0xff00
scanf = 			0xff03
sleep = 			0xff06
carriage_return = 		0xff09
parse_hex_word =			0xff0c
parse_hex_byte = 			0xff0f
clear_display = 		0xff12
prt_hex = 			0xff15
print_char = 			0xff18
compare_strings = 		0xff1b



string_pointer_lo = 0x0046
string_pointer_hi = 0x0047
input_buffer = 0x0200

string_a_buffer = 0x0012
string_b_buffer = 0x0014
string_compare_result_buffer = 0x0016

;; wozmon parser and interpreter buffers 
PARSER_ADDR_LO  = $004B
PARSER_ADDR_HI  = $004C
PARSER_TEMP     =  $004D ;; this is a pointer to a word
COMMAND         = $0049
JMP_VECTOR   = $0052
PARSER_INDEX    = $004A ;; the index, the kernel parser uses to parse the input line

;; used to iterate over a memory region
CURR_ADDR_LO = $0050
CURR_ADDR_HI = $0051

transform_temp = $0045



	.org $8000 
WOZMON:
	LDA #<WOZMON_GREETING_MESSAGE
	STA string_pointer_lo
	LDA #>WOZMON_GREETING_MESSAGE
	STA string_pointer_hi
	JSR printf 

wozmon_loop:
	JSR scanf 
	JSR WOZMON_PARSER
	JSR WOZMON_RUN_COMMAND
	JMP wozmon_loop

;; TODO: Wozmon features to include
;; - Dump memory cell [DONE]
;; - Dump memory region [DONE]
;; - Deposit to memory cell [DONE]
;; - Deposit to memory region
;; - Execute programs [DONE]
;; - Track most recent memory used    

;; WOZMON Implementation start
;; Simple Finite State Machine 
;; null terminated memory dump (DUMP COMMAND)
;; if ., jump to parse_second_hex (DUMP COMMAND)
;; if :, jump to parse_second_hex (DEPOSIT COMMAND)
;; if space with RUN (RUN COMMAND)
WOZMON_PARSER:
	JSR carriage_return
	LDA #0
	STA PARSER_INDEX
	LDA #0
	STA COMMAND
	
	JSR parse_hex_word
	STA PARSER_ADDR_LO
    	STX PARSER_ADDR_HI
	
	; the string is already terminated?
	LDY PARSER_INDEX
    	LDA input_buffer,Y
	BEQ single_hex_dump

	CMP #'.'
    	BEQ parse_region

	CMP #':'
    	BEQ parse_deposit

	CMP #' '              ; spazio → possibile "RUN"
    	BEQ parse_run

	JMP parse_not_found

single_hex_dump:
	LDA #1
	STA COMMAND
	RTS
parse_region:
	INC PARSER_INDEX       ; skip '.'
   	JSR parse_hex_word       ; secondo indirizzo in A(low),X(high)
    	STA PARSER_TEMP        ; salvo low in TMP (fine low)
   	STX PARSER_TEMP+1      ; salvo high in TMP+1 (fine high)
    	LDA #2                 ; dump command
    	STA COMMAND
    	RTS
; --- caso: FA:10 => deposit ---
parse_deposit:
	INC PARSER_INDEX       ; skip ':'
    	JSR parse_hex_byte       ; valore da scrivere
    	STA transform_temp
    	LDA #3
    	STA COMMAND
    	RTS
; --- caso: FF RUN ---
parse_run:
    ; skip spazio
    INC PARSER_INDEX
    ; confronta con "RUN"
    LDY PARSER_INDEX
    LDA input_buffer,Y
    CMP #'R'
    BNE parse_not_found
    INY
    LDA input_buffer,Y
    CMP #'U'
    BNE parse_not_found
    INY
    LDA input_buffer,Y
    CMP #'N'
    BNE parse_not_found

    ; ok trovato RUN
    LDA #4
    STA COMMAND
    RTS
; --- comando sconosciuto ---
parse_not_found:
    LDA #0
    STA COMMAND
    RTS


WOZMON_RUN_COMMAND:

	JSR IS_CLEAR_COMMAND
	CMP #0
	BEQ is_clear

	LDA COMMAND
	CMP #01
	BEQ dump_memory_cell
	CMP #2
	BEQ dump_memory_region
	CMP #3 
	BEQ deposit_memory_cell
	CMP #4
	BEQ run_code
	RTS
dump_memory_cell:
	JSR DUMP_MEMORY_CELL_ROUTINE
	RTS
dump_memory_region:
	JSR DUMP_MEMORY_REGION_ROUTINE
	RTS
deposit_memory_cell:
	JSR DEPOSIT_MEMORY_CELL_ROUTINE
	RTS
run_code:
	JSR RUN_CODE_ROUTINE
	RTS
is_clear:
	JSR clear_display
	RTS

;; Command routines implementation
RUN_CODE_ROUTINE:
	LDA PARSER_ADDR_LO
	STA JMP_VECTOR
	LDA PARSER_ADDR_HI
	STA JMP_VECTOR+1
	JSR CALL_VECTOR
	RTS

CALL_VECTOR:
	JMP (JMP_VECTOR)

DEPOSIT_MEMORY_CELL_ROUTINE:
	LDA transform_temp
	LDY #0
	STA (PARSER_ADDR_LO), Y
	RTS

DUMP_MEMORY_CELL_ROUTINE:
	LDA PARSER_ADDR_HI
	JSR prt_hex
	LDA PARSER_ADDR_LO
	JSR prt_hex
	LDA #':'
	JSR print_char
	LDA #' '
	JSR print_char

	LDY #0
	LDA (PARSER_ADDR_LO), Y
	JSR prt_hex
	JSR carriage_return
	RTS

DUMP_MEMORY_REGION_ROUTINE:
        ; Initialize current address
        ; ---------------------------
        LDA PARSER_ADDR_LO
        STA CURR_ADDR_LO
        LDA PARSER_ADDR_HI
        STA CURR_ADDR_HI
dump_loop:
	 ; Print current address (optional)
	 ;LDA CURR_ADDR_HI
         ;JSR PrtHex
         ;LDA CURR_ADDR_LO
         ;JSR PrtHex
         ;LDA #':'
         ;JSR PRINT_CHAR

	; Load byte from [CURR_ADDR_HI:LO]
  	LDY #0
        LDA (CURR_ADDR_LO),Y
        JSR prt_hex

	; Print a space
        LDA #' '
        JSR print_char 

	; ---------------------------
        ; Increment address
        ; ---------------------------
        INC CURR_ADDR_LO
        BNE skip_inc_hi
        INC CURR_ADDR_HI
skip_inc_hi:

        ; ---------------------------
        ; Compare with end address
        ; ---------------------------
        LDA CURR_ADDR_HI
        CMP PARSER_TEMP+1
        BNE dump_loop_cont
        LDA CURR_ADDR_LO
        CMP PARSER_TEMP
        BEQ dump_last_byte      ; reached final address

dump_loop_cont:
        BCC dump_loop            ; if less than end address, continue
        BCS dump_done            ; if past end, stop

dump_last_byte:
        ; print final byte (since comparison reached equal)
        LDY #0
        LDA (CURR_ADDR_LO),Y
        JSR prt_hex 
        JSR carriage_return
        RTS

dump_done:
        JSR carriage_return
        RTS


IS_CLEAR_COMMAND:
	LDA #<input_buffer
	STA string_a_buffer 
	LDA #>input_buffer
	STA string_a_buffer+1

	LDA #<CLEAR_COMMAND
	STA string_b_buffer
	LDA #>CLEAR_COMMAND
	STA string_b_buffer+1
	JSR compare_strings
	RTS

WOZMON_GREETING_MESSAGE: .byte "Welcome to WozMon\n"
			.byte 0
CLEAR_COMMAND:
		.byte "clear"
		.byte 0

padding:
	ds 16384 - (* - $8000), $00 
