/* FPGA Chip-8
	Copyright (C) 2013-2014  Carsten Elton Sorensen

	This program is free software: you can redistribute it and/or modify
	it under the terms of the GNU General Public License as published by
	the Free Software Foundation, either version 3 of the License, or
	(at your option) any later version.

	This program is distributed in the hope that it will be useful,
	but WITHOUT ANY WARRANTY; without even the implied warranty of
	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
	GNU General Public License for more details.

	You should have received a copy of the GNU General Public License
	along with this program.  If not, see <http://www.gnu.org/licenses/>.
*/

// The Chip-8 CPU's dual port memory
module cpu_memory(
	input					a_clk,
	
	input					a_en,
	input					a_write,
	output reg [7:0]	a_data_out,
	input		  [7:0]	a_data_in,
	input		  [11:0]	a_addr,
	
	input					b_clk,
	input					restore,
	output reg			restoring = 1'b1,
	output reg [7:0]	b_data,
	input		 [11:0]	b_addr
);

reg [7:0] ram [0:4095];
reg [7:0] boot_ram [0:511];
reg [8:0] restore_addr = 0;
reg restore_d = 0;
wire [11:0] port_b_addr = restoring ? {3'b000, restore_addr} : b_addr;
integer byte_index;

initial begin
	for (byte_index = 0; byte_index < 512; byte_index = byte_index + 1)
		boot_ram[byte_index] = 0;
	// Pack the fonts at their original SCHIP addresses for direct ROM access.
	$readmemh("../rom/font_small.vh", boot_ram, 0, 79);
	$readmemh("../rom/font_large.vh", boot_ram, 80, 239);
	$readmemh("../rom/reset.vh", boot_ram, 384);
//	$readmemh("../rom/title.vh", ram, 512);
	$readmemh("../rom/logo.vh", ram, 512);
	
//	$readmemh("../games/addition.vh", ram, 512);
//	$readmemh("../games/alien.vh", ram, 512);
//	$readmemh("../games/ant.vh", ram, 512);
//	$readmemh("../games/blinky.vh", ram, 512);
//	$readmemh("../games/car.vh", ram, 512);
//	$readmemh("../games/field.vh", ram, 512);
//	$readmemh("../games/hpiper.vh", ram, 512);
//	$readmemh("../games/joust.vh", ram, 512);
//	$readmemh("../games/laser.vh", ram, 512);
//	$readmemh("../games/loopz.vh", ram, 512);
//	$readmemh("../games/pong.vh", ram, 512);
//	$readmemh("../games/fontdump.vh", ram, 512);
//	$readmemh("../games/rpltest.vh", ram, 512);
end

always @(posedge a_clk)
	if (a_en) begin
		if (a_write)
			ram[a_addr] <= a_data_in;
		else
			a_data_out <= ram[a_addr];
	end

// The blitter's port restores the fonts and reset program while the CPU is held
// in reset. Games can use the entire address range once the copy finishes.
always @(posedge b_clk) begin
	restore_d <= restore;
	if (restoring)
		ram[port_b_addr] <= boot_ram[restore_addr];
	else
		b_data <= ram[port_b_addr];

	if (restore && !restore_d) begin
		restoring <= 1'b1;
		restore_addr <= 0;
	end else if (restoring) begin
		restoring <= !(&restore_addr);
		restore_addr <= restore_addr + 1'b1;
	end
end

endmodule
