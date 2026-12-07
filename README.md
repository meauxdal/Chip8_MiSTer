# FPGA SuperChip #

This is a Verilog implementation of the SuperChip virtual machine. The implementation can execute Chip-8 and SuperChip programs. Hybrids, the Chip-8X and MegaChip extensions are not supported.

This core has been ported from MiST to MiSTer by Paul Sajna.
Original core is by Carsten Elton Sørensen.

For an introduction to Chip-8 and SuperChip, please see [the Chip-8 article on Wikipedia](https://en.wikipedia.org/wiki/CHIP-8). 

SuperChip has traditionally been implemented as a virtual machine, but this is a pure Verilog implementation of the CPU, display and blitter. An instruction usually takes five CPU cycles, with some instructions taking longer. The blitter runs at a much faster clock rate than the CPU, 50 MHz on the MiSTer, so sprite and scroll instructions only add a couple of CPU cycles.

# Instructions #

Press F12 to bring up the OSD. From here you can select a .CH8-file to load.

Video output timings match COSMAC VIP (original CHIP-8 target). 15.7kHz support (60Hz SD CRT).
Borders (Audio & Video menu) defaults to Show, which keeps the OSD readable over analog. Hide crops to the active display and scrunches the OSD.

Pixel aspect sets the HDMI pixel shape when Aspect ratio is Original. Auto uses square pixels with SCHIP quirks and the VIP shape with CHIP-8 quirks. Analog output always keeps the VIP shape.

The CPU Speed menu offers Fast (about 1,250 instructions per second), Turbo (6,000), Max (12,000), and Slow (500). These rates are for five-cycle instructions. Turbo and Max target the CHIP-8 database recommendations of 100 and 200 instructions per frame at 60 Hz.

The Quirks menu defaults to Auto, which starts with original CHIP-8 behaviour and switches to SCHIP once the program runs a SCHIP-only instruction. In CHIP-8 mode 8XY6/8XYE shift VY into VX, FX55/FX65 advance I, and BNNN always adds V0. CHIP-8 and SCHIP force either mode.

The SCHIP low-res menu defaults to HP-48: half-pixel scrolling and 8x16 low-resolution `DXY0` sprites, as on the HP-48 and used by Hap's Emutest. Select Modern and reset or reload the program for the low-res behaviour of modern interpreters such as Octo.

Beep (Audio & Video menu) defaults to Auto: the VIP tone (about 1306 Hz) with CHIP-8 quirks and the HP-48 tone (880 Hz) with SCHIP quirks. 440 Hz and 220 Hz are lower A tones.

The Palette menu defaults to Auto: white on black with CHIP-8 quirks, and an HP-48 style LCD with SCHIP quirks.

Custom palettes are supported via [.gbp](https://www.nortakales.com/page/gbpEditor). For examples see the [Palettes](https://github.com/MiSTer-devel/Gameboy_MiSTer/tree/master/Palette) folder in the Gameboy_MiSTer repository.

The Chip-8 machine has a hex keypad for input. This has been mapped to the PC keyboard as follows:

    Chip-8:   PS/2:
    1 2 3 C   1 2 3 4
    4 5 6 D   Q W E R
    7 8 9 E   A S D F
    A 0 B F   Z X C V

There are also several joystick automapping profiles that correspond with many games. Try a few for a given game and you'll often find one that works pretty well.

                    U D L R   A B Y X   L R Se St   UL UR DL DR
    0 8-way         2 8 4 6   5 0 A B   C D E  F    1  3  7  9
    1 SNES          2 8 4 6   A 5 0 B   C D E  F    1  3  7  9
    2 CHIP-8        5 8 7 9   6 4 2 0   C D E  F    1  3  A  B
    3 SCHIP 3-C     E F 3 C   A 0 5 B   4 6 2  1    7  9  8  D
    4 SCHIP 7-8     3 6 7 8   1 4 A 0   C D E  F    -  -  -  -
    5 Paddle        1 4      (U=C & D=D for pad 2)

# Download #
Downloads can be found in the [releases folder](https://github.com/MiSTer-devel/Chip8_MiSTer/tree/master/releases)