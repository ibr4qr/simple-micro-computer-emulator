#ifndef DISPLAY_SDL_H
#define DISPLAY_SDL_H

#include <SDL.h>
#include <stdbool.h>
#include <stdint.h>

// Character cell dimensions (8x16 pixels per character)
#define CHAR_WIDTH  8
#define CHAR_HEIGHT 16

// Display context structure
typedef struct {
    SDL_Window *window;
    SDL_Renderer *renderer;
    SDL_Texture *font_texture;
    
    int display_width;    // columns
    int display_height;   // rows
    int total_rows;       // total rows including scrollback
    
    uint8_t *vram;        // pointer to video RAM
    uint16_t vram_start;  // start address in RAM
    int scroll_base;      // current scroll offset
    
    // Cursor
    bool cursor_enabled;
    bool cursor_visible;
    int cursor_x;
    int cursor_y;
    
    // Colors (can be customized)
    SDL_Color fg_color;
    SDL_Color bg_color;
} DisplaySDL;

// Initialize the SDL display
// Returns NULL on failure
DisplaySDL* display_sdl_init(int width, int height, int total_rows);

// Destroy the display and free resources
void display_sdl_destroy(DisplaySDL *display);

// Set the VRAM pointer and start address
void display_sdl_set_vram(DisplaySDL *display, uint8_t *ram, uint16_t start_address);

// Set scroll base row
void display_sdl_set_scroll(DisplaySDL *display, int scroll_base);

// Set cursor position and state
void display_sdl_set_cursor(DisplaySDL *display, int x, int y, bool enabled);

// Toggle cursor visibility (for blinking)
void display_sdl_toggle_cursor(DisplaySDL *display);

// Render the display
void display_sdl_render(DisplaySDL *display);

// Poll SDL events (returns false if quit requested)
bool display_sdl_poll_events(DisplaySDL *display, uint8_t *key_out);

// Set display colors
void display_sdl_set_colors(DisplaySDL *display, SDL_Color fg, SDL_Color bg);

#endif // DISPLAY_SDL_H
