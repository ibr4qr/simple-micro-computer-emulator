#include "basic.h"

typedef struct {
	char name;
	uint8_t value;
} Variable;

typedef struct {
	uint8_t start;
	uint8_t end;
} Line;

Token token;
Scanner scanner;
Parser parser;
VM vm;
Chunk chunk;
ValueArray value_array;
uint8_t previous_value;
ParseRule rules[20];
Variable variables[26];
Line lines[100];


// utility for compare opcode
uint8_t is_equal;




void print_next_list() {
	uint8_t counter = 0;


	while(counter < 20) {
		printf(",");
		printf(digit_to_str(vm.next_code_list[counter]));
		printf(",");
		counter++;
	}
}


void print_init_list() {
	uint8_t counter = 0;


	while(counter < 20) {
		printf(",");
		printf(digit_to_str(vm.init_code_list[counter]));
		printf(",");
		counter++;
	}
}



void trace_bytecode()
{
	uint8_t counter = 0;
	uint8_t opcode = 0;

	printf("There are ");
	printf(digit_to_str(chunk.count));
	printf(" bytes\n");

	while(counter < chunk.count) {
	   opcode = chunk.code[counter];
		switch(opcode) {
			case OP_CONSTANT: {
				printf(" OP_CONSTANT ");
				printf(digit_to_str(value_array.values[chunk.code[counter+1]]));
				counter += 2;
				break;
			}
			case OP_SUM: {
					printf(" OP_SUM ");
					counter++;
					break;
			}
			case OP_SUB: {
				printf(" OP_SUB ");
				counter++;
				break;
			}
			case OP_RETURN: {
				printf(" OP_RETURN ");
				counter++;
				break;
			}
			case OP_PRINT: {
				printf(" OP_PRINT ");
				counter++;
				break;
			}
			case OP_VAR: {
				printf(" OP_VAR ");
				printf(digit_to_str(chunk.code[counter+1]));
				counter += 2;
				break;
			}
			case OP_VAR_IDENTIFIER: {
				printf(" OP_VAR_IDENTIFIER ");
				printf(digit_to_str(chunk.code[counter+1]));
				counter += 2;
				break;
			}
			case OP_CMP: {
				printf(" OP_CMP ");
				counter++;
				break;
			}
			case OP_NEXT: {
				printf(" OP_NEXT ");
				counter++;
				break;
			}
			case OP_JMP_EQUAL: {
				printf(" OP_JMP_EQUAL ");
				counter++;
				break;
			}
		}
	}
}

// scan next token
void scan_token() {
  int lexeme_index = 0;
  char current_char = scanner.line[scanner.current_position];
  uint8_t lexeme_value = 0;
  uint8_t lexeme_transform_counter = 0;
  uint8_t mul_counter = 0;
  uint8_t mul_result = 0;

  if(current_char) {
	  // skip all blank spaces
	 while(current_char == ' ')  {
			scanner.current_position++;
			current_char = scanner.line[scanner.current_position];
	 }
	
	 // is numeric
    	 if(current_char >= '0' && current_char <= '9') {
		token.tokenType = TOK_NUMBER;
		while(current_char >= '0' && current_char <= '9') {
            		token.lexeme[lexeme_index] = current_char; 
			scanner.current_position++;
			lexeme_index++;
			current_char = scanner.line[scanner.current_position];
		}

		token.lexeme[lexeme_index] = '\0';
		


		while(token.lexeme[lexeme_transform_counter] != '\0') {
			// perform value * 10 
			while(mul_counter < 10) {
				mul_result += lexeme_value;
				mul_counter++;
			}

			lexeme_value = mul_result + (token.lexeme[lexeme_transform_counter] - '0');

			lexeme_transform_counter++;
			mul_counter = 0;
			mul_result = 0;
		}



		token.value = lexeme_value;
		lexeme_value = 0;
		lexeme_transform_counter = 0;
		return;
	 } else if(current_char == '+') {
		token.tokenType = TOK_PLUS;
		token.lexeme[0] = '+';
		token.lexeme[1] = '\0';
		scanner.current_position++;
		return;
	 } else if(current_char == '.') {
		token.tokenType = TOK_MINUS;
		token.lexeme[0] = '.';
		token.lexeme[1] = '\0';
		scanner.current_position++;
		return;
	 } else if(current_char == '*') {
		token.tokenType = TOK_MUL;
		token.lexeme[0] = '*';
		token.lexeme[1] = '\0';
		scanner.current_position++;
		return;
	 }  else if(current_char == '=') {
		token.tokenType = TOK_EQUAL;
		token.lexeme[0] = '=';
		token.lexeme[1] = '\0';
		scanner.current_position++;
		return;
	} else if(current_char >= 'a' && current_char <= 'z') {
		while(current_char >= 'a' && current_char <= 'z') {
            		token.lexeme[lexeme_index] = current_char; 
			scanner.current_position++;
			lexeme_index++;
			current_char = scanner.line[scanner.current_position];
		}

		token.lexeme[lexeme_index] = '\0';
		
		if(match_string(token.lexeme, "print")) {
			token.tokenType = TOK_PRINT;
		} else if(match_string(token.lexeme, "let")) {
			token.tokenType = TOK_VAR;
		} else if(match_string(token.lexeme, "for")) {
			token.tokenType = TOK_FOR;	
		} else if(match_string(token.lexeme, "to")) {
			token.tokenType = TOK_TO;
		} else if(match_string(token.lexeme, "next")) {
			token.tokenType = TOK_NEXT;
	 	} else {
			// identifier
			token.tokenType = TOK_IDENTIFIER;
			token.value = token.lexeme[0] - 'a' + 1;
		}

		return;
	 }

  } else {
	token.tokenType = TOK_END;
	token.lexeme[0] = '\0';
  }
}



void advance(Parser* parser, Scanner* scanner, Token* token)
{

	int temp_index;
	char temp;
	
	parser->previous = parser->current;
	parser->previous.value = parser->current.value;
	parser->previous.tokenType = parser->current.tokenType;

	scan_token();
	parser->current.tokenType = token->tokenType;
	parser->current.value = token->value;

	temp_index = 0;
	do {
		temp = token->lexeme[temp_index];
		parser->current.lexeme[temp_index] = temp;
		temp_index++;
	} while(temp);

}


void
write_chunk(uint8_t byte)
{
	chunk.code[chunk.count] = byte;
	chunk.count++;
}

uint8_t
write_value_array(uint8_t value)
{
	value_array.values[value_array.count] = value;
	value_array.count++;
	return value_array.count - 1;
}


void push(uint8_t value) {
	vm.stack[vm.stack_pointer] = value;
	vm.stack_pointer++;
}


uint8_t pop() {
	vm.stack_pointer--;
	return vm.stack[vm.stack_pointer];
}


ParseRule* getRule(enum TokenType tokenType) {
	return &(rules[tokenType]);
}

void binary();
void number();
void identifier();

void call_fn(FnID id) {
	switch(id) {
		case FN_NUMBER: number(); break;
		case FN_BINARY: binary(); break;
		case FN_IDENTIFIER: identifier(); break;
		default: printf("function not found\n");
	}
}

void parsePrecedence(Precedence precedence) {
	advance(&parser, &scanner, &token);
	call_fn(rules[parser.previous.tokenType].prefix);

	while(precedence <= rules[parser.current.tokenType].precedence) {
		advance(&parser, &scanner, &token);
		call_fn(getRule(parser.previous.tokenType)->infix);
	}	
}


void identifier() {
	write_chunk(OP_VAR_IDENTIFIER);
	write_chunk(parser.previous.value);
}

void number(void) {
	write_chunk(OP_CONSTANT);
	write_chunk(write_value_array(parser.previous.value));
}

void binary(void) {
	enum TokenType tokenType = parser.previous.tokenType;
	parsePrecedence(rules[parser.previous.tokenType].precedence + 1);

	// emit
	switch(tokenType) {
		case TOK_PLUS: {
			write_chunk(OP_SUM);
			break;
		};
		case TOK_MINUS: {
			write_chunk(OP_SUB);
			break;
		};
		case TOK_MUL: {
			write_chunk(OP_MUL);
			break;
		}
	}

}

/*uint8_t check(enum TokenType tokenType) {
	return parser.current.type == tokenType;
}*/

void expression() {
	parsePrecedence(PREC_ASSIGNMENT);
}

void print_statement() {
	expression();
	write_chunk(OP_PRINT);
}

uint8_t get_variable_index(char c) {
	return c - 'a';
}

uint8_t var_assignment() {
	uint8_t variable_index = parser.current.value;

	advance(&parser, &scanner, &token);
	
	if(parser.current.tokenType == TOK_EQUAL) {
		// consume equal
		advance(&parser, &scanner, &token);
		expression();
	}

	return variable_index;

}


void var_stmt() {
	uint8_t variable_index = var_assignment();

	write_chunk(OP_VAR);
	write_chunk(variable_index);
}

void 
push_init_index(uint8_t value)
{
	vm.init_code_list[vm.nesting_for] = value;
	vm.nesting_for++;
}

void
push_next_index(uint8_t value)
{
	vm.next_code_list[vm.nesting_next] = value;
	vm.nesting_next++;
}


void for_stmt() {
	// variable index
	uint8_t variable_index = var_assignment();

	// init, i = 0
	write_chunk(OP_CONSTANT);
	write_chunk(write_value_array(1));
	write_chunk(OP_SUB);
	write_chunk(OP_VAR);
	write_chunk(variable_index);

	
	// this is needed so that we can jump to init code
	// increment code
	write_chunk(OP_CONSTANT);
	push_init_index(chunk.count - 1);

	write_chunk(write_value_array(1));
	write_chunk(OP_VAR_IDENTIFIER);
	write_chunk(variable_index);
	write_chunk(OP_SUM);
	write_chunk(OP_VAR);
	write_chunk(variable_index);

	// consume TO token
        if(parser.current.tokenType == TOK_TO) {
		// consume to token and compile following expression
		advance(&parser, &scanner, &token);
		
		// compare code
		write_chunk(OP_VAR_IDENTIFIER);
		write_chunk(variable_index);
		expression();
		write_chunk(OP_CMP);

		// handle jump
		write_chunk(OP_JMP_EQUAL);
	
	} else {
		printf("Expect To\n");
	}
}

// this is the line used to implement control flow
void parse_line_number() {
	if(parser.current.tokenType == TOK_NUMBER) {
		advance(&parser, &scanner, &token);
	} else {
		printf("Error: expect line number\n");
	}
}


// we need to associate every chunk to a line number
void compile() {
	advance(&parser, &scanner,  &token);
	
	// when we put this chunk depends on the line number
	parse_line_number();

	if(parser.current.tokenType == TOK_PRINT) {
		advance(&parser, &scanner, &token);
		print_statement();
	} else if(parser.current.tokenType == TOK_VAR) {
		advance(&parser, &scanner, &token);
		var_stmt();
	} else if(parser.current.tokenType == TOK_FOR) {
		advance(&parser, &scanner, &token);
		for_stmt();
	} 
	else if(TOK_NEXT) {
		// consume it
		advance(&parser, &scanner, &token);
		write_chunk(OP_NEXT);
		push_next_index(chunk.count - 1);
	} else {
		printf("Error: expect statement\n");
	}
}

void
trace_stack(void)
{
	uint8_t stack_pointer_start = 0;
	printf("[");
	while(stack_pointer_start < vm.stack_pointer)
	{
		printf(digit_to_str(vm.stack[stack_pointer_start]));
		printf(",");
		stack_pointer_start++;
	}

	printf("]\n");
	
}

void init() {
   vm.stack_pointer = 0;
   scanner.current_position = 0;
   chunk.count = 0;
   value_array.count = 0;
   parser.previous.tokenType = 0;
   parser.current.tokenType = 0;
   parser.current.lexeme[0] = '\0';

   vm.nesting_for = 0;
   vm.nesting_next = 0;
   vm.next_counter = 0;

   rules[TOK_NUMBER].prefix = FN_NUMBER;
   rules[TOK_NUMBER].precedence = PREC_ASSIGNMENT;

   rules[TOK_PLUS].infix = FN_BINARY;
   rules[TOK_PLUS].precedence = PREC_TERM;

   rules[TOK_MINUS].infix = FN_BINARY;
   rules[TOK_MINUS].precedence = PREC_TERM;

   rules[TOK_MUL].infix = FN_BINARY;
   rules[TOK_MUL].precedence = PREC_FACTOR;
  
   rules[TOK_END].precedence = PREC_NONE;


   rules[TOK_PRINT].precedence = PREC_NONE;
   rules[TOK_VAR].precedence = PREC_NONE;

   rules[TOK_IDENTIFIER].prefix = FN_IDENTIFIER;
   rules[TOK_IDENTIFIER].precedence = PREC_ASSIGNMENT;
}


void main(void) {
	// pointer to the user input string
   char* input;
   uint8_t counter = 0;
   uint8_t chunk_counter = 0;
   uint8_t operand_a = 0;
   uint8_t operand_b = 0;
   uint8_t mul_result = 0;
   uint8_t mul_counter = 0;
   uint8_t opcode;
   uint8_t constant_index = 0;
   uint8_t constant_value = 0;
   uint8_t variable_index = 0;



  init();


	
   while(1) {
	printf(">>");
	input = scanf();
	printf("\n");

	if(match_string("RUN", input)) {

	write_chunk(OP_RETURN);

	/*print_init_list();
	print_next_list();

	printf("\n");
	printf(vm.init_code_list[0]);*/

	// run code
	for(;;) {
		//break;
		opcode = chunk.code[chunk_counter];


		if(opcode == OP_VAR_IDENTIFIER) {
			// this is the index
			printf("");
			operand_a = chunk.code[chunk_counter+1];
			operand_b = variables[operand_a].value;
			push(operand_b);
			chunk_counter += 2;
		} else if(opcode == OP_VAR) {
			//variable_index = chunk.code[chunk_counter+1];
			// for ignore the index we put everything in 0
			printf("");
			operand_a = pop();
			variables[chunk.code[chunk_counter+1]].value = operand_a;
			chunk_counter += 2;
		} else if(opcode == OP_PRINT) {
			printf(">> ");
			printf(digit_to_str(pop()));
			printf("\n");
			chunk_counter++;
		} if(opcode == OP_CONSTANT) {
			constant_index = chunk.code[chunk_counter+1];
			constant_value = value_array.values[constant_index];
			push(constant_value);
			chunk_counter = chunk_counter+2;
		} else if(opcode == OP_SUM) {
			operand_a = pop();
			operand_b = pop();
			push(operand_a + operand_b);
			chunk_counter = chunk_counter+1;
		} else if(opcode == OP_SUB) {
			operand_a = pop();
			operand_b = pop();
			push(operand_b - operand_a);
			chunk_counter++;
		} else if(opcode == OP_CMP) {
			operand_a = pop();
			operand_b = pop();

			if(operand_a == operand_b) {
				is_equal = 1;
			}

			chunk_counter++;
		} else if(opcode == OP_JMP_EQUAL) {
			// address to which we need to jump
			if(is_equal == 1) {
				// interrupting the loop
				chunk_counter = vm.next_code_list[vm.next_counter] + 1;
				vm.nesting_for--;
				vm.next_counter++;

				is_equal = 0;
			} else {
				chunk_counter++;
			}

		}  else if(opcode == OP_NEXT) {
			chunk_counter = vm.init_code_list[vm.nesting_for - 1];
		} else if(opcode == OP_RETURN) {
			break;
		} else if(opcode == OP_MUL) {
			operand_a = pop();
			operand_b = pop();

			while(mul_counter < operand_b) {
				mul_result += operand_a;
				mul_counter++;
			}

			push(mul_result);
			chunk_counter++;
			mul_result = 0;
			mul_counter = 0;
		}
		 //sleep();
		 //trace_stack();
		}
	  //trace_bytecode();

	// we reset the runtime stuff only when we run the program
	chunk.count = 0;
	value_array.count = 0;
	vm.stack_pointer = 0;
	vm.nesting_for = 0;
	vm.nesting_next = 0;
	vm.next_counter = 0;
	chunk_counter = 0;

	} else {
		// init scanner
		scanner.line = input;
		scanner.current_position = 0;
	
		// compile
 		compile();
		
		// parser
		parser.previous.tokenType = 0;
		parser.current.tokenType = 0;
		parser.current.lexeme[0] = '\0';
	
		// token
		token.tokenType = 0;
		token.lexeme[0] = '\0';
		token.value = 0;
	}
   } 
}
