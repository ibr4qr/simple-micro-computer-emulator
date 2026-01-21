
#define STRING_PTR_LO (*(unsigned char*)0x0046)
#define STRING_PTR_HI (*(unsigned char*)0x0047)
#define INPUT_BUFFER ((unsigned char*)0x0200)
#define CURSOR_X (*(unsigned char*)0x0010)
#define CURSOR_Y (*(unsigned char*)0x0011)
#define STACK_MAX 10

typedef unsigned char uint8_t;


// Scanner
enum TokenType {
    TOK_NUMBER = 1,
    TOK_PLUS,
    TOK_MINUS,
    TOK_MUL,
    TOK_DIV,
    TOK_END,
    TOK_PRINT,
    TOK_VAR,
    TOK_FOR,
    TOK_TO,
    TOK_NEXT,
    TOK_EQUAL,
    TOK_IDENTIFIER,
};

typedef struct Token {
    enum TokenType tokenType;
    char lexeme[10];
    uint8_t value;
} Token;


typedef struct {
	uint8_t count;
	uint8_t code[100];
} Chunk;

typedef struct {
	char count;
	char values[100];
} ValueArray;

typedef enum {
	OP_CONSTANT,
	OP_SUM,
	OP_MUL,
	OP_SUB,
	OP_RETURN,
	OP_PRINT,
	OP_VAR,
	OP_VAR_IDENTIFIER,
	OP_CMP,
	OP_BREAK,
	OP_NEXT,
	OP_JMP_EQUAL
} OpCode;

typedef struct {
	uint8_t stack[256];
	uint8_t stack_pointer;
	uint8_t nesting_for;
	uint8_t nesting_next;
	uint8_t init_code_list[20];
	uint8_t next_code_list[20];
	uint8_t next_counter;
} VM;

typedef struct Parser {
	Token current;
	Token previous;
} Parser;

typedef struct Scanner {
	char* line;
	int current_position;
} Scanner;


typedef enum {
	FN_NUMBER,
	FN_BINARY,
	FN_IDENTIFIER
} FnID;

typedef enum  {
	PREC_NONE,
	PREC_ASSIGNMENT,
	PREC_OR,
	PREC_AND,
	PREC_EQUALITY,
	PREC_COMPARISON,
	PREC_TERM,
	PREC_FACTOR,
	PREC_UNARY,
	PREC_CALL,
	PREC_PRIMARY
} Precedence;

typedef struct {
	FnID prefix;
	FnID infix;
	Precedence precedence;
} ParseRule;


// io sys calls
void sleep();
char* scanf();
void printf(char* message);


// utils
char* digit_to_str(uint8_t value);
uint8_t match_string(char* a, char* b);

// scanner
void print_token(Token* token);

// parser



// virtual machine


