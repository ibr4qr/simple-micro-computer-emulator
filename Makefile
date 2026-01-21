CC = gcc
CFLAGS = -Wall -Wextra -g -I../6502/src $(shell sdl2-config --cflags)
LIB_DIR = ../6502/build
SDL_LIBS = $(shell sdl2-config --libs)

all: rom micro_computer_emulator

micro_computer_emulator: main.o display_sdl.o
	$(CC) -o $@ $^ -L$(LIB_DIR) -lsy6502 $(SDL_LIBS) -Wl,-rpath,@loader_path/../6502/build

kernel:
	 vasm6502_oldstyle -dotdir -Fbin -o kernel.o kernel.s
shell:
	vasm6502_oldstyle -dotdir -Fbin -o shell.o shell.s 
wozmon:
	 vasm6502_oldstyle -dotdir -Fbin -o wozmon.o wozmon.s
basic:
	/Users/iqronfli/dev/emulation/cc65/bin/cc65 -t none -O -o c_basic.s c_basic.c
	/Users/iqronfli/dev/emulation/cc65/bin/cc65 -t none -O -o c_basic_intermediate.s basic.c
	/Users/iqronfli/dev/emulation/cc65/bin/ca65 -o c_basic.o c_basic.s
	/Users/iqronfli/dev/emulation/cc65/bin/ca65 -o basic_intermediate.o c_basic_intermediate.s 
	/Users/iqronfli/dev/emulation/cc65/bin/ca65 -o crt0.o crt0.s
	/Users/iqronfli/dev/emulation/cc65/bin/ld65 -C flat.cfg crt0.o c_basic.o basic_intermediate.o -o basic.bin -m c_basic.map


rom: kernel shell basic wozmon
	cat shell.o wozmon.o basic.bin kernel.o > rom.bin

main.o: main.c display_sdl.h
	$(CC) $(CFLAGS) -c $< -o $@

display_sdl.o: display_sdl.c display_sdl.h
	$(CC) $(CFLAGS) -c $< -o $@


clean:
	rm -f *.o micro_computer_emulator rom.bin kernel.o basic.o wozmon.o c_basic.bin basic.bin shell.o display_sdl.o
	rm -f basic.s c_basic.map c_basic.s c_basic_intermediate.s

run:
	./micro_computer_emulator
