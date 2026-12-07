/********************************************************/
/* Chip8.sv                                             */
/* Original core by Carsten Elton Sørensen              */
/* Ported from MiST to MiSTer by Paul Sajna (sajattack) */
/********************************************************/


module emu
(
	`include "sys/emu_ports.vh"
);


`include "build_id.v"
localparam CONF_STR = {
	"Chip8;;",
	"-;",

	"F1,CH8SC8,Load Program;",
	"-;",

	"O[3:2],CPU Speed,Fast,Turbo,Max,Slow;",
	"O[18:16],Joystick,8-way,SNES,CHIP-8,SCHIP 3-C,SCHIP 7-8,Paddle;",
	"-;",

	"O[22:21],Quirks,Auto,CHIP-8,SCHIP;",
	"O[23],SCHIP low-res,HP-48,Modern;",
	"O[15:13],Palette,Auto,White,Amber,Green,Inverted,HP-48,Custom;",
	"H0F2,GBP,Load Custom Palette;",
	"-;",

	"P1,Audio & Video;",
	"P1-;",
	"P1O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"P1O[25:24],Pixel aspect,Auto,VIP,1:1;",
	"P1-;",
	"P1O[6:5],Scale,Normal,V-Integer,Narrower HV-Integer,Wider HV-Integer;",
	"P1O[10:8],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1O[20],Borders,Show,Hide;",
	"P1-;",
	"P1O[28:26],Beep,Auto,VIP,HP-48,440 Hz,220 Hz;",
	"-;",

	"R0,Reset;",

	"J1,Fire,Extra,Key A,Key B,Key C,Key D,Key E,Key F;",
	"jn,A,B,Y,X,L,R,Select,Start;",
	"V,v",`BUILD_DATE
};



wire [127:0] status;

localparam PAL_CUSTOM = 3'd6;
wire [2:0] palette_sel = status[15:13];
wire       quirk_vip;
wire        forced_scandoubler;

wire        ioctl_wr;
wire [24:0] ioctl_addr;
wire  [7:0] ioctl_data;
wire [15:0] ioctl_index;
wire        ioctl_download;
wire 			ioctl_wait;
//wire [10:0] ps2_key;
wire  [1:0] buttons;
wire [21:0] gamma_bus;

wire [14:0] ldata, rdata;

wire ps2_clk;
wire [31:0] joystick_0, joystick_1;
wire [7:0] ps2_dat;

hps_io #(.CONF_STR(CONF_STR),.PS2DIV(4000)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_data),
	.ioctl_index(ioctl_index),
	.ioctl_wait(ioctl_wait),

	.forced_scandoubler(forced_scandoubler),

	.gamma_bus(gamma_bus),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, palette_sel != PAL_CUSTOM}),

	.ps2_kbd_clk_out(ps2_clk),
	.ps2_kbd_data_out(ps2_dat),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);



wire [15:0] joy1_keys, joy2_keys;
chip8_joystick chip8_joystick
(
	.joy(joystick_0),
	.player(1'b0),
	.mode(status[18:16]),
	.keys(joy1_keys)
);

chip8_joystick chip8_joystick2
(
	.joy(joystick_1),
	.player(1'b1),
	.mode(status[18:16]),
	.keys(joy2_keys)
);

wire [15:0] joy_keys = joy1_keys | joy2_keys;



wire pal_download = ioctl_download && ioctl_index[5:0] == 6'd2;
wire rom_download = ioctl_download && !pal_download;


assign LED_POWER = 0;
assign LED_DISK  = 0;
assign LED_USER  = rom_download;

wire [2:0] scale = status[10:8];
wire [2:0] sl = scale ? scale - 1'd1 : 3'd0;

assign VGA_SL = sl[1:0];
assign VGA_F1 = 0;

assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CKE, SDRAM_CLK, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;

assign USER_OUT = '1;
assign ADC_BUS  = 'Z;
assign BUTTONS = 0;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;



wire clk_sys; // 50MHz
wire clk_video; // 14.08512MHz = 8x the VIP's 1861 dot clock; also CLK_VIDEO
wire locked;
reg cpu_clk = 0;

pll pll
(
	.refclk(CLK_50M),
	.outclk_0(clk_video),
	.locked(locked)
);

reg [13:0] cpu_clk_count = 14'd3999;
always @(posedge clk_sys) begin
	if (cpu_clk_count == 0) begin
		cpu_clk <= ~cpu_clk;
		// Reload at an edge so a speed change never cuts a pulse short
		case (status[3:2])
			2'd0: cpu_clk_count <= 14'd3999; // Fast: 6.25 kHz
			2'd1: cpu_clk_count <= 14'd832;  // Turbo: 30 kHz
			2'd2: cpu_clk_count <= 14'd416;  // Max: 60 kHz
			2'd3: cpu_clk_count <= 14'd9999; // Slow: 2.5 kHz
		endcase
	end else begin
		cpu_clk_count <= cpu_clk_count - 1'b1;
	end
end

assign clk_sys = CLK_50M;
assign CLK_VIDEO = clk_video;

// Square-wave beep from clk_sys. VIP: U15 555, ~1306 Hz. HP-48: 880 Hz.
// Auto follows Quirks.
wire [2:0] beep_sel = status[28:26] != 3'd0 ? status[28:26] :
                      quirk_vip ? 3'd1 : 3'd2;
reg [16:0] beep_count = 0;
reg        beep_wave = 0;
always @(posedge clk_sys) begin
	if (beep_count == 0) begin
		beep_wave <= ~beep_wave;
		// Reload at an edge so a tone change never cuts a half-cycle short
		case (beep_sel)
			3'd1:    beep_count <= 17'd19141;  // VIP: 1306 Hz
			3'd2:    beep_count <= 17'd28408;  // HP-48: 880 Hz
			3'd3:    beep_count <= 17'd56817;  // 440 Hz
			default: beep_count <= 17'd113635; // 220 Hz
		endcase
	end else begin
		beep_count <= beep_count - 1'b1;
	end
end

wire audio_enable;
wire audio = audio_enable && beep_wave;
assign AUDIO_R = audio ? 16'h2000: 16'h0000;
assign AUDIO_L = audio ? 16'h2000: 16'h0000;
assign AUDIO_S = 0;
assign AUDIO_MIX = 0;

// Reset circuit

// Stay in reset until Main first releases status[0], so the core starts with
// the saved settings. Reset sources stretch ~2.5 ms after the last one drops;
// a finished ROM download resets on its falling edge.

reg reset = 1;
reg [16:0] reset_count = 0;
reg rom_download_d = 0;
reg main_reset_seen = 0;
reg configured = 0;

// After a download, zero RAM from the end of the program to 0xFFF. Programs
// expect unused RAM to read as zero (Rule 30 loads registers past its own
// end). The CPU stays in reset; a full fill takes about 72 us.

reg        filling = 0;
reg [11:0] fill_addr = 0;
reg [11:0] load_end = 12'h200;

always @(posedge clk_sys) begin
	if (rom_download) begin
		filling <= 1'b0;
		if (!rom_download_d)
			load_end <= 12'h200;
		else if (ioctl_wr)
			load_end <= ioctl_addr[11:0] + 12'h201;
	end else if (rom_download_d) begin
		// load_end wraps to 0 when the program ran up to 0xFFF
		filling <= (load_end != 12'h000);
		fill_addr <= load_end;
	end else if (filling) begin
		if (fill_addr == 12'hFFF)
			filling <= 1'b0;
		fill_addr <= fill_addr + 1'd1;
	end
end

// rom_download_d bridges the clock between download end and fill start.
wire ram_loading = rom_download | rom_download_d | filling;

wire reset_hold = buttons[1] | status[0] | RESET | ~main_reset_seen | filling;

always @(posedge clk_sys) begin
	rom_download_d <= rom_download;

	if (status[0]) main_reset_seen <= 1'b1;
	else if (main_reset_seen) configured <= 1'b1;

	if (reset_hold || (!rom_download && rom_download_d)) begin
		reset <= 1'b1;
		reset_count <= 0;
	end else if (reset) begin
		if (reset_count == 17'd124999) begin
			reset <= 1'b0;
			reset_count <= 0;
		end else begin
			reset_count <= reset_count + 1'b1;
		end
	end
end



// Chip-8 machine

wire [15:0] current_opcode;

// Quirks Auto: CHIP-8 until the program executes a SCHIP-only opcode. Cleared
// by a new download, kept across resets. cpu_opcode is in the cpu_clk domain:
// accept it only after two equal samples. The CPU clears it in reset, so stale
// values from the previous program are ignored while loading or in reset.
// The reset stub at 0x180 runs 00FF/00FE itself: arm on its final JP 200.

reg [15:0] opcode_q1, opcode_q2;
reg        schip_armed = 0;
reg        schip_seen = 0;

wire schip_opcode =
	(opcode_q2[15:4] == 12'h00C && opcode_q2[3:0] != 4'h0) ||
	(opcode_q2[15:3] == 13'h001F && opcode_q2[2:0] >= 3'd3) ||   // 00FB-00FF
	(opcode_q2[15:12] == 4'hF && (opcode_q2[7:0] == 8'h30 ||
	                              opcode_q2[7:0] == 8'h75 ||
	                              opcode_q2[7:0] == 8'h85));

always @(posedge clk_sys) begin
	opcode_q1 <= current_opcode;
	opcode_q2 <= opcode_q1;
	if (rom_download)
		schip_seen <= 1'b0;
	else if (schip_armed && opcode_q1 == opcode_q2 && schip_opcode)
		schip_seen <= 1'b1;

	if (ram_loading || reset)
		schip_armed <= 1'b0;
	else if (opcode_q1 == opcode_q2 && opcode_q2 == 16'h1200)
		schip_armed <= 1'b1;
end

assign quirk_vip = status[22:21] == 2'd0 ? !schip_seen : status[22:21] == 2'd1;

wire core_hs, core_vs;        // negative sync
wire core_hblank, core_vblank; // these frame the playfield only
wire core_raster_hblank, core_raster_vblank;
wire core_pixel;

chip8 chip8machine(
	.res(reset),

	.disp_clk(clk_video),
	.cpu_clk(cpu_clk),
	.blit_clk(clk_sys),

	.cpu_halt(ram_loading),
	.quirk_vip(quirk_vip),
	.schip_half_pixels(!status[23]),

	.ntsc(1'b1),
	.vga_wide(1'b0),

	.vga_hsync(core_hs),
	.vga_vsync(core_vs),
	.vga_pixel(core_pixel),
	.vga_hblank(core_hblank),
	.vga_raster_hblank(core_raster_hblank),
	.vga_raster_vblank(core_raster_vblank),
	.vga_vblank(core_vblank),

	.cpu_opcode(current_opcode),

	.audio_enable(audio_enable),

	.ps2_data(ps2_dat[0]),
	.ps2_clk(ps2_clk),
	.joy_keys(joy_keys),

	.uploading(ram_loading),
	.upload_en(filling | (ioctl_wr & rom_download)),
	.upload_clk(clk_sys),
	.upload_addr(filling ? fill_addr : ioctl_addr[11:0] + 12'd512),
	.upload_data(filling ? 8'd0 : ioctl_data),

	.error()
);



// .gbp palettes

reg [127:0] pal_stage;
reg  [47:0] pal_custom = {24'hFFFFFF, 24'h000000};

always @(posedge clk_sys) begin
	if (pal_download && ioctl_wr && ioctl_addr < 25'd16) begin
		pal_stage <= {pal_stage[119:0], ioctl_data};
		if (ioctl_addr == 25'd15)
			pal_custom <= {pal_stage[119:96], pal_stage[47:24]};
	end
end

localparam [47:0] PAL_WHITE = {24'hFFFFFF, 24'h000000};
localparam [47:0] PAL_HP48  = {24'h303A34, 24'hA8B49C};

reg [47:0] pal;
always @(*) begin
	case (palette_sel)
		3'd0:    pal = quirk_vip ? PAL_WHITE : PAL_HP48; // Auto: by quirks
		3'd1:    pal = PAL_WHITE;
		3'd2:    pal = {24'hFFBF5A, 24'h000000}; // Amber
		3'd3:    pal = {24'h8FFF63, 24'h000000}; // Green
		3'd4:    pal = {24'h000000, 24'hFFFFFF}; // Inverted
		3'd5:    pal = PAL_HP48;
		3'd6:    pal = pal_custom;
		default: pal = PAL_WHITE;
	endcase
end



wire scandoubler = scale || forced_scandoubler;

reg  [1:0] ce_cnt = 0;
reg        ce_pix = 0;
reg        vid_hs, vid_vs, vid_hblank, vid_vblank;
reg [23:0] vid_rgb;

wire ce_next = scandoubler ? (ce_cnt == 2'd3) : ce_cnt[0];

// Sync runs from power-up. Active video starts, and border changes apply, at
// VSync so the scaler never sees a default-sized playfield.
reg [1:0] configured_v = 0;
reg [1:0] borders_v = 0;
reg       video_ready = 0;
reg       show_borders = 0;

wire hblank_sel = show_borders ? core_raster_hblank : core_hblank;
wire vblank_sel = !video_ready | (show_borders ? core_raster_vblank : core_vblank);

always @(posedge CLK_VIDEO) begin
	configured_v <= {configured_v[0], configured};
	borders_v <= {borders_v[0], ~status[20]};
	ce_cnt <= ce_cnt + 2'd1;
	ce_pix <= ce_next;

	if (ce_next) begin
		vid_hs <= ~core_hs;
		vid_vs <= ~core_vs;
		if (vid_vs && !core_vs && configured_v[1]) begin
			video_ready <= 1'b1;
			show_borders <= borders_v[1];
		end
		vid_hblank <= hblank_sel;
		vid_vblank <= vblank_sel;
		// Analog RGB is not masked by DE: drive black when blanked so the
		// display's black-level clamp never samples the background color.
		vid_rgb <= (hblank_sel | vblank_sel) ? 24'h000000 :
		           core_pixel ? pal[47:24] : pal[23:0];
	end
end

wire vga_de;

video_mixer #(.LINE_LENGTH(256), .GAMMA(1)) video_mixer
(
	.CLK_VIDEO(CLK_VIDEO),
	.CE_PIXEL(CE_PIXEL),
	.ce_pix(ce_pix),
	.scandoubler(scandoubler),
	.hq2x(scale == 1),
	.gamma_bus(gamma_bus),
	.R(vid_rgb[23:16]),
	.G(vid_rgb[15:8]),
	.B(vid_rgb[7:0]),
	.HSync(vid_hs),
	.VSync(vid_vs),
	.HBlank(vid_hblank),
	.VBlank(vid_vblank),
	.HDMI_FREEZE(HDMI_FREEZE),
	.freeze_sync(),
	.VGA_R(VGA_R),
	.VGA_G(VGA_G),
	.VGA_B(VGA_B),
	.VGA_VS(VGA_VS),
	.VGA_HS(VGA_HS),
	.VGA_DE(vga_de)
);



wire [1:0] ar = status[122:121];

// VIP pixels are slightly tall. Square pixels make the playfield 2:1 and the
// bordered raster 360x240. Auto: square for SCHIP, VIP for CHIP-8.
wire par_square = status[25:24] == 2'd0 ? !quirk_vip : status[25:24] == 2'd2;

wire [11:0] arx_orig = !par_square ? 12'd1703 : show_borders ? 12'd3 : 12'd2;
wire [11:0] ary_orig = !par_square ? 12'd980  : show_borders ? 12'd2 : 12'd1;

video_freak video_freak
(
	.CLK_VIDEO(CLK_VIDEO),
	.CE_PIXEL(CE_PIXEL),
	.VGA_VS(VGA_VS),
	.HDMI_WIDTH(HDMI_WIDTH),
	.HDMI_HEIGHT(HDMI_HEIGHT),
	.VGA_DE(VGA_DE),
	.VIDEO_ARX(VIDEO_ARX),
	.VIDEO_ARY(VIDEO_ARY),
	.VGA_DE_IN(vga_de),
	.ARX((!ar) ? arx_orig : (ar - 1'd1)),
	.ARY((!ar) ? ary_orig : 12'd0),
	.CROP_SIZE(12'd0),
	.CROP_OFF(5'd0),
	.SCALE(status[6:5])
);

endmodule
