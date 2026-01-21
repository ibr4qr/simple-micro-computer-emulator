#include "basic.h"

// io system calls start
void sleep()
{
	__asm__(
	"jsr $ff06\n" 
	);
}



// reads a user string from stdin
char* scanf()
{
	__asm__("jsr $FF03");
	return INPUT_BUFFER;
}


// print string to the stdout
void printf(char* message)
{
    unsigned int addr = (unsigned int)message;
    STRING_PTR_LO = addr & 0xFF;
    STRING_PTR_HI = (addr >> 8) & 0xFF;
    __asm__("jsr $FF00");
}

// io system calls end



// utilities
char* digit_to_str(uint8_t value) {
/* * Buffer for 3 digits + null terminator. 
     * Since cc65 often uses 16-bit integers for 'int', 
     * the largest value we need to divide is 255.
     */
    static char buf[4]; 
    
    uint8_t temp_val = value;
    uint8_t hundreds = 0;
    uint8_t tens = 0;

    /* * Calculate hundreds digit using subtraction (safe on 8-bit).
     * 255 / 100 = max 2.
     */
    while (temp_val >= 100) {
        temp_val -= 100;
        hundreds++;
    }

    /* * Calculate tens digit from the remainder.
     * Max remainder is 99 (99 / 10 = max 9).
     */
    while (temp_val >= 10) {
        temp_val -= 10;
        tens++;
    }

    /* * The remaining in temp_val is the units digit (0-9).
     */

    // Convert digits to ASCII characters: '0' + digit
    buf[0] = '0' + hundreds;
    buf[1] = '0' + tens;
    buf[2] = '0' + temp_val; // temp_val now holds the units digit
    buf[3] = '\0';

    return buf;
}

uint8_t match_string(char* a, char* b) {
	uint8_t result = 1;
	uint8_t counter = 0;

	while(a[counter]) {
		if(a[counter] != b[counter]) {
			result = 0;
			break;
		}
		counter++;
	}

	return result;
}

void str_copy(char *dest, char *src) {
    while (*src != '\0') {
        *dest = *src;
        dest++;
        src++;
    }
    *dest = '\0';  /* Null-terminate the destination string */
}

void print_token(Token* token) {
	switch(token->tokenType)
	{	
		case TOK_NUMBER: {
			printf("number\n");
			break;
		}

		case TOK_MINUS: {
			printf("minus\n");
			break;
		}
		case TOK_PLUS: {
			printf("plus\n");
			break;
		}
		case TOK_END: {
			printf("end\n");
			break;
		}
		case TOK_PRINT: {
			printf("print\n");
			break;
		}
	
	 	default: {
			printf("not valid\n");
		}	
	}
}
