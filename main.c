#include <stdio.h>
#include <string.h>
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <termios.h>
#include <unistd.h>
#include <time.h>
#include "sy6502.h"
#include "sy6502_opcodes.h"
#include "display_sdl.h"

// Set to 1 to use SDL display, 0 for terminal display
#define USE_SDL_DISPLAY 1

// TODO:
// 1.implement a simple interactive basic interpreter using CC65 toolset
// 2.implement a simlpe floppy disk controller emulator
// 3.implement write and read to file routines

// +----------------------+ $FFFF  <-- Reset/IRQ/NMI vectors here
// |  Fixed ROM (16 KB)   |
// |  (Kernel / Monitor)  |
// +----------------------+ $C000
// |  Banked ROM (16 KB)  |   <-- Window for switching ROM banks
// |  (Cartridge / OS)    |
// +----------------------+ $8000
// |  RAM / I/O / Exp.    |
// |  (or unused space)   |
// +----------------------+ $6001
// |  Bank Select Register|   <-- Write here to switch active ROM bank
// +----------------------+ $6000
// |  I/O + Expansion     |
// |  (Video, Sound, etc) |
// +----------------------+ $2000
// |  General RAM         |
// |  (Programs, Data)    |
// +----------------------+ $0200
// |  Stack RAM (256 B)   |
// +----------------------+ $0100
// |  Zero Page RAM (256B)|
// +----------------------+ $0000


// clocks
#define FRAME_TIME_NS (1000000000 / 60)  // ~16.67 ms
#define CLOCK_FREQ_HZ 1000000  // 1 MHZ
#define CLOCK_TIME_NS (1000000000 / CLOCK_FREQ_HZ)
#define KEYBOARD_FREQ_HZ 100000 // 1KHz
#define KEYBOARD_TIME_NS (1000000000 / KEYBOARD_FREQ_HZ)

// DISPLAY MODULE
#define DISPLAY_WIDTH  140
#define DISPLAY_HEIGHT 40 
#define VRAM_SIZE DISPLAY_WIDTH * DISPLAY_HEIGHT
#define DISPLAY_PAGE_COUNT 2 
#define DISPLAY_TOTAL_ROWS (DISPLAY_HEIGHT * DISPLAY_PAGE_COUNT)

// DISPLAY REGISTERS
#define DISPLAY_WIDTH_REGISTER 0x2000
#define DISPLAY_HEIGHT_REGISTER 0x2001
#define DISPLAY_VRAM_START_ADDRESS_LO 0x2003
#define DISPLAY_VRAM_START_ADDRESS_HI 0x2002
#define DISPLAY_SCROLL_BASE_REGISTER 0x2004
#define DISPLAY_COMMAND_REGISTER 0x2005
#define DISPLAY_TOTAL_ROWS_REGISTER 0x2006
#define DISPLAY_CONFIGURE_CURSOR_REGISTER 0x2007
#define DISPLAY_CURSOR_X_REGISTER 0x2008
#define DISPLAY_CURSOR_Y_REGISTER 0x2009


// UART REGISTERS
#define UART_DATA_REGISTER 0x2321
#define UART_DATA_READY_REGISTER 0x2322

// MEMORY BANKING
#define ROM_FIXED_START 0xC000
#define ROM_BANK_START  0x8000
#define ROM_BANK_SIZE   0x4000
#define ROM_FIXED_SIZE  0x4000
#define ROM_BANK_COUNT  16
#define RAM_SIZE        0x8000 // 32 KB

#define BANK_SELECT_REGISTER 0x6000


uint8_t ram[RAM_SIZE];
uint8_t rom_banks[ROM_BANK_COUNT][ROM_BANK_SIZE];
uint8_t rom_fixed[ROM_FIXED_SIZE];
uint8_t current_bank = 0;


char vram[VRAM_SIZE];
int cursor_x = 0, cursor_y = 0;

// display
uint16_t vram_start_address;
uint16_t vram_end_address;
uint16_t scroll_base_row = 0;

enum {
    DISPLAY_CMD_NONE = 0,
    DISPLAY_CMD_CLEAR = 1,
    DISPLAY_CMD_SCROLL_UP = 2
};


bool is_display_configured = false;
uint8_t is_cursor_enabled = 1;
bool cursor_visible = false;      // actual blink state (toggles)
uint64_t last_cursor_toggle_ns = 0;

#if USE_SDL_DISPLAY
DisplaySDL *sdl_display = NULL;
#endif

// TODO: implement a better uart
typedef struct Uart {
	uint8_t data;
	uint8_t data_ready;
} Uart;

Uart uart;

struct termios orig_termios;


// -----------------------------------------------------------------------------
// UTILITIES
// -----------------------------------------------------------------------------
void disable_raw_mode() { tcsetattr(STDIN_FILENO, TCSAFLUSH, &orig_termios); }

void enable_raw_mode()
{
    tcgetattr(STDIN_FILENO, &orig_termios);

    struct termios raw = orig_termios;
    raw.c_lflag &= ~(ECHO | ICANON);
    raw.c_cc[VMIN] = 0; 
    raw.c_cc[VTIME] = 0;

    tcsetattr(STDIN_FILENO, TCSAFLUSH, &raw);

    atexit(disable_raw_mode);
}


void uart_poll(SY6502* cpu) {
#if USE_SDL_DISPLAY
    // SDL handles keyboard input via display_sdl_poll_events
    // This is called separately in main loop
    (void)cpu;
#else
    uint8_t ch;
    if (read(STDIN_FILENO, &ch, 1) == 1) {
	printf("%02X\n", ch);
        uart.data = ch;
	uart.data_ready = 1;

	sy6502_trigger_irq(cpu);
    }
#endif
}

// Construct full screen buffer as a string and flush
void display_render() {
#if USE_SDL_DISPLAY
    if (sdl_display) {
        display_sdl_set_scroll(sdl_display, scroll_base_row);
        display_sdl_set_cursor(sdl_display, cursor_x, cursor_y, is_cursor_enabled);
        if (cursor_visible) {
            // Ensure cursor visibility state is synced
        }
        display_sdl_render(sdl_display);
    }
#else
    printf("\033[H"); // move cursor home (top-left of terminal)

    // Top border
    putchar('+');
    for (int i = 0; i < DISPLAY_WIDTH; i++) putchar('-');
    putchar('+');
    putchar('\n');

    // Display content with vertical borders
    for (int row = 0; row < DISPLAY_HEIGHT; row++) {
        int physical_row = (scroll_base_row + row) % DISPLAY_TOTAL_ROWS;

        putchar('|');
        for (int column = 0; column < DISPLAY_WIDTH; column++) {
            uint16_t address = vram_start_address + physical_row * DISPLAY_WIDTH + column;
            char c = ram[address];
            if (c == 0) c = ' '; // empty cells as spaces
	    if (is_cursor_enabled && cursor_visible && row == cursor_x && column == cursor_y) {
                c = '_';  // or 0xDB for block █
	    }		 
            putchar(c);
        }
        putchar('|');
        putchar('\n');
    }

    // Bottom border
    putchar('+');
    for (int i = 0; i < DISPLAY_WIDTH; i++) putchar('-');
    putchar('+');
    putchar('\n');

    fflush(stdout);
#endif
}

int load_rom()
{
	FILE *f = fopen("rom.bin", "rb");

	// Determine file size
	fseek(f, 0, SEEK_END);
	long file_size = ftell(f);
	fseek(f, 0, SEEK_SET);

    if (file_size < ROM_FIXED_SIZE) {
        fprintf(stderr, "ROM too small (%ld bytes)\n", file_size);
        fclose(f);
        return -1;
    }

    // Load as many 16 KB banks as the file allows before final 16 KB fixed ROM
    long bankable = file_size - ROM_FIXED_SIZE;
    int num_banks = bankable / ROM_BANK_SIZE;
    if (num_banks > ROM_BANK_COUNT) num_banks = ROM_BANK_COUNT;

    for (int i = 0; i < num_banks; i++) {
        fread(rom_banks[i], 1, ROM_BANK_SIZE, f);
    }

    fread(rom_fixed, 1, ROM_FIXED_SIZE, f);
    fclose(f);

    printf("Loaded ROM: %d banks + 16 KB fixed ROM\n", num_banks);
    return 0;
}

uint8_t
in(uint16_t address)
{

	 // UART
    if (address == UART_DATA_REGISTER) return uart.data;
    if (address == UART_DATA_READY_REGISTER) return uart.data_ready;

    // Display registers
    if (address == DISPLAY_WIDTH_REGISTER)  return DISPLAY_WIDTH;
    if (address == DISPLAY_HEIGHT_REGISTER) return DISPLAY_HEIGHT;

    // Banked ROM
    if (address >= ROM_BANK_START && address < ROM_FIXED_START)
        return rom_banks[current_bank][address - ROM_BANK_START];

    // Fixed ROM
    if (address >= ROM_FIXED_START)
        return rom_fixed[address - ROM_FIXED_START];
    
    if (address == DISPLAY_TOTAL_ROWS_REGISTER)
        return DISPLAY_TOTAL_ROWS;   // = DISPLAY_HEIGHT * DISPLAY_PAGE_COUNT

    // RAM
    return ram[address];
}

void
out(uint16_t address, uint8_t value)
{	
    // Bank select register
    if (address == BANK_SELECT_REGISTER) {
	printf("Selecting %02X bank\n", value);
        current_bank = value % ROM_BANK_COUNT;
        return;
    }

    // UART
    if (address == UART_DATA_READY_REGISTER) { uart.data_ready = value; return; }

    // Display
    
    if(address == DISPLAY_CONFIGURE_CURSOR_REGISTER) {
	is_cursor_enabled = value;
	return;
    }

    if(address == DISPLAY_CURSOR_X_REGISTER) { cursor_x = value; return; }
    if(address == DISPLAY_CURSOR_Y_REGISTER) { cursor_y = value; return; }
    
    if (address == DISPLAY_VRAM_START_ADDRESS_HI) {
        vram_start_address = (value << 8);
        return;
    }

    if (address == DISPLAY_VRAM_START_ADDRESS_LO) {
        vram_start_address |= value;
        vram_end_address = vram_start_address + VRAM_SIZE - 1;
        is_display_configured = true;
        return;
    }

    if (address == DISPLAY_SCROLL_BASE_REGISTER) {
        scroll_base_row = value % DISPLAY_TOTAL_ROWS;
	    return;
    }

    if (address == DISPLAY_COMMAND_REGISTER) {
        switch (value) {
            case DISPLAY_CMD_CLEAR:
                memset(&ram[vram_start_address], 0, VRAM_SIZE * DISPLAY_PAGE_COUNT);
                scroll_base_row = 0;
                break;

            case DISPLAY_CMD_SCROLL_UP:
                scroll_base_row = (scroll_base_row + 1) % DISPLAY_TOTAL_ROWS;
                break;
        }
        return;
    }

    // RAM write
    if (address < ROM_BANK_START) {
        ram[address] = value;
        return;
    }

    // Ignore writes to ROM
}

int
main()
{	
#if USE_SDL_DISPLAY
	// Initialize SDL display
	sdl_display = display_sdl_init(DISPLAY_WIDTH, DISPLAY_HEIGHT, DISPLAY_TOTAL_ROWS);
	if (!sdl_display) {
		fprintf(stderr, "Failed to initialize SDL display\n");
		return 1;
	}
	display_sdl_set_vram(sdl_display, ram, 0);  // Will be updated when configured
#else
	enable_raw_mode();
#endif
	memset(ram, 0, sizeof(ram));
	load_rom();

	SY6502* cpu = sy6502_new(&in, &out);

    if (!cpu) { fprintf(stderr, "Failed to init CPU\n"); return 1; }

	bool running = true;
	while(running) {
		// clocks
		static struct timespec last_render = {0};
		static struct timespec last_clock = {0};
		static struct timespec last_keyboard_clock = {0};
    		
		// get now in nanoseconds
		struct timespec now;
   		clock_gettime(CLOCK_MONOTONIC, &now);
	
#if USE_SDL_DISPLAY
		// Poll SDL events and handle keyboard
		uint8_t key = 0;
		if (!display_sdl_poll_events(sdl_display, &key)) {
			running = false;
			break;
		}
		if (key != 0) {
			uart.data = key;
			uart.data_ready = 1;
			sy6502_trigger_irq(cpu);
		}
#endif

    	long elapsed_ns = (now.tv_sec - last_render.tv_sec) * 1000000000L + (now.tv_nsec - last_render.tv_nsec);
		long elapsed_ns_from_last_clock = (now.tv_sec - last_clock.tv_sec) * 1000000000L + (now.tv_nsec - last_clock.tv_nsec);
		long elapsed_ns_from_last_keyboard_clock = (now.tv_sec - last_keyboard_clock.tv_sec) * 1000000000L + (now.tv_nsec - last_keyboard_clock.tv_nsec);


		if (elapsed_ns >= FRAME_TIME_NS && is_display_configured) {
#if USE_SDL_DISPLAY
			// Update VRAM pointer when display is configured
			display_sdl_set_vram(sdl_display, ram, vram_start_address);
#endif
        		display_render();
        		last_render = now;
    	}
		
		if(elapsed_ns_from_last_clock >= CLOCK_TIME_NS) {
			sy6502_clock(cpu);
			last_clock = now;
		}

#if !USE_SDL_DISPLAY
		if(elapsed_ns_from_last_keyboard_clock >= KEYBOARD_TIME_NS) {
			last_keyboard_clock = now;
			uart_poll(cpu);
		}
#else
		(void)elapsed_ns_from_last_keyboard_clock;
		(void)last_keyboard_clock;
#endif

		// Blink cursor every 500ms
		if (is_cursor_enabled) {
    			long blink_elapsed = (now.tv_sec * 1000000000L + now.tv_nsec) - last_cursor_toggle_ns;
    			if (blink_elapsed >= 500000000L) { // 0.5s
        			cursor_visible = !cursor_visible;
#if USE_SDL_DISPLAY
				display_sdl_toggle_cursor(sdl_display);
#endif
        			last_cursor_toggle_ns = now.tv_sec * 1000000000L + now.tv_nsec;
    			}
		}
	}	

#if USE_SDL_DISPLAY
	display_sdl_destroy(sdl_display);
#endif

	return 0;

}

