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
init_cursor = 			0xff1e
load_program = 			0xff25

string_pointer_lo = 0x0046
string_pointer_hi = 0x0047
input_buffer = 0x0200

string_a_buffer = 0x0012
string_b_buffer = 0x0014
string_compare_result_buffer = 0x0016
bank_select_register = 0x6000

PROGRAM = $8000

	.org $8000

main:
	lda #<greeting_message
	sta string_pointer_lo
	lda #>greeting_message
	sta string_pointer_hi
	jsr printf
main_loop:
	jsr scanf
	jsr interpret
	jmp main_loop 


interpret:
   	jsr is_clear_command
    	cmp #0
    	beq interpret_clear

    	jsr is_wozmon_command
    	cmp #0
    	beq interpret_wozmon

    	jsr is_basic_command
    	cmp #0
    	beq interpret_basic
interpret_clear:
	jsr clear_display 
	rts
interpret_wozmon:
	lda #1
	jsr load_program 
	rts
interpret_basic:
	lda #2
	jsr load_program
	rts
 
;; routines to check the command inserted
is_wozmon_command:
	lda #<input_buffer
	sta string_a_buffer
	lda #>input_buffer
	sta string_a_buffer+1

	lda #<wozmon_token
	sta string_b_buffer
	lda #>wozmon_token
	sta string_b_buffer+1
	jsr compare_strings
	rts

is_basic_command:
	lda #<input_buffer
	sta string_a_buffer
	lda #>input_buffer
	sta string_a_buffer+1

	lda #<basic_token
	sta string_b_buffer
	lda #>basic_token
	sta string_b_buffer+1
	jsr compare_strings
	rts

is_clear_command:
	LDA #<input_buffer
	STA string_a_buffer
	LDA #>input_buffer
	STA string_a_buffer+1

	LDA #<clear_token
	STA string_b_buffer
	LDA #>clear_token
	STA string_b_buffer+1
	JSR compare_strings
	RTS
	
clear_token: .byte "clear"
		.byte 0

wozmon_token:	.byte "wozmon"
		.byte 0

basic_token: 	.byte "basic"
		.byte 0

greeting_message: .byte "This is the Shell\n"
		  .byte 0

padding:
	ds 16384 - (* - $8000), $00 
